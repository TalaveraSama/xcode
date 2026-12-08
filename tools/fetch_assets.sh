#!/usr/bin/env bash
# =============================================================================
# fetch_assets.sh  -  Dependencias front-end del panel
# =============================================================================
#  El dump de XUI.ONE no trae www/assets (CSS, JS, iconos, tipografias), asi que
#  el panel se ve sin estilos y los DataTables, tooltips, modales, datepickers,
#  etc. no funcionan. Este script reconstruye esa carpeta completa.
#
#  Fuente: registry.npmjs.org (HTTP 443, normalmente permitido incluso cuando
#  los CDN estan bloqueados). Si el servidor tampoco tiene salida a npm, el
#  script avisa de lo que falta pero NO aborta: el panel arranca igual.
#
#  Uso:
#     ./tools/fetch_assets.sh              descarga en decoded/www/assets
#     ./tools/fetch_assets.sh --check      solo verifica
#     ASSETS_DIR=/tmp/a ./tools/fetch_assets.sh
#     XUI_ASSET_CACHE=/var/cache ./tools/fetch_assets.sh
#
#  Requiere: curl, tar, gzip.  (python3 no es necesario)
# =============================================================================
set -Eeuo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(dirname "$SCRIPT_DIR")"
ASSETS_DIR="${ASSETS_DIR:-$ROOT/decoded/www/assets}"
CACHE="${XUI_ASSET_CACHE:-${TMPDIR:-/tmp}/xui-assets}"
REGISTRY="${XUI_NPM_REGISTRY:-https://registry.npmjs.org}"
CHECK_ONLY=0
LOG_FILE="${XUI_LOG:-/dev/null}"   # el instalador lo apunta a /var/log/xui-install.log
[[ "${1:-}" == "--check" ]] && CHECK_ONLY=1

if [[ -t 1 ]]; then G=$'\033[32m'; Y=$'\033[33m'; R=$'\033[31m'; D=$'\033[2m'; N=$'\033[0m'; else G=""; Y=""; R=""; D=""; N=""; fi
ok()   { printf '%s  ok %s %s\n' "$G" "$N" "$*"; }
warn() { printf '%s  !! %s %s\n' "$Y" "$N" "$*" >&2; }
die()  { printf '%s  xx %s %s\n' "$R" "$N" "$*" >&2; exit 1; }
info() { printf '%s   . %s %s\n' "$D" "$N" "$*"; }

# ---------------------------------------------------------------------------
# Ficheros imprescindibles: si falta uno, el panel queda roto
# ---------------------------------------------------------------------------
REQUIRED=(
	js/vendor.min.js js/jquery.min.js js/bootstrap.min.js js/app.min.js js/listings.js
	css/app.css css/theme.css css/bootstrap.css css/icons.css css/custom.css css/extra.css
	libs/jquery-ui/jquery-ui.min.js
	libs/datatables/jquery.dataTables.min.js
	libs/datatables/dataTables.bootstrap4.js
	libs/jbox/jBox.all.min.js
	libs/jquery-nice-select/jquery.nice-select.min.js
	libs/select2/select2.min.js
	libs/jquery-toast/jquery.toast.min.js
	libs/moment/moment.min.js
	images/logo.png images/logo-topbar.png
)

if [[ $CHECK_ONLY -eq 1 ]]; then
	missing=0
	for f in "${REQUIRED[@]}"; do
		[[ -s "$ASSETS_DIR/$f" ]] || { echo "  FALTA  $f"; missing=$((missing+1)); }
	done
	if [[ $missing -eq 0 ]]; then
		total=$(find "$ASSETS_DIR" -type f | wc -l)
		size=$(du -sh "$ASSETS_DIR" | cut -f1)
		ok "assets completos: $total ficheros, $size"
		exit 0
	fi
	die "$missing ficheros requeridos faltan en $ASSETS_DIR"
fi

command -v curl >/dev/null 2>&1 || warn "curl no disponible: solo se copiara el tema propio"
command -v tar  >/dev/null 2>&1 || warn "tar no disponible: no se pueden descomprimir las librerias"
mkdir -p "$CACHE" 2>/dev/null || CACHE="${TMPDIR:-/tmp}/xui-assets"
mkdir -p "$CACHE"

info "destino: $ASSETS_DIR"
mkdir -p "$ASSETS_DIR"/{js,css,images,fonts,libs}
FAILED=()

# ===========================================================================
# fetch_pkg <pkg> <version>   ->  $CACHE/<pkg>-<version>
# ===========================================================================
fetch_pkg() {
	local name=$1 version=$2
	local src="$CACHE/$name-$version"
	local tarball="$CACHE/${name//\//_}-$version.tgz"
	local enc="${name/\//%2F}" base="${name##*/}"
	if [[ -d "$src" && -n "$(ls -A "$src" 2>/dev/null)" ]]; then return 0; fi
	info "descargando $name@$version"
	[[ -s "$tarball" ]] || curl -fsSL --max-time 180 --retry 2 \
		"$REGISTRY/$enc/-/$base-$version.tgz" -o "$tarball" 2>/dev/null \
		|| { warn "no se pudo descargar $name@$version"; return 1; }
	mkdir -p "$src"
	tar -xzf "$tarball" -C "$src" --strip-components=1 2>/dev/null \
		|| { warn "tarball ilegible: $name@$version"; return 1; }
	return 0
}

# ===========================================================================
# place <ruta-destino> <pkg> <version> <ruta-en-paquete...>
#    Copia el primer origen que exista. Si ninguno existe, se anota en FAILED
#    y se continua: una libreria ausente degrada una funcion, no el panel.
# ===========================================================================
place() {
	local dest="$ASSETS_DIR/$1" pkg=$2 ver=$3; shift 3
	local src="$CACHE/$pkg-$ver" candidate found name
	mkdir -p "$(dirname "$dest")"
	for candidate in "$@"; do
		if [[ -f "$src/$candidate" ]]; then cp -f "$src/$candidate" "$dest"; return 0; fi
	done
	name="$(basename "$dest")"
	found=$(cd "$src" 2>/dev/null && find . -name "$name" -type f -print -quit 2>/dev/null || true)
	if [[ -n "$found" ]]; then cp -f "$src/$found" "$dest"; return 0; fi
	FAILED+=("$1 <- $pkg@$ver")
	return 1
}

# ===========================================================================
# 1. NUCLEO: jQuery + Popper + Bootstrap + Moment
# ===========================================================================
fetch_pkg jquery 3.6.4    && place js/jquery.min.js jquery 3.6.4 dist/jquery.min.js
fetch_pkg bootstrap 4.6.2 && {
	place js/bootstrap.min.js           bootstrap 4.6.2 dist/js/bootstrap.bundle.min.js dist/js/bootstrap.min.js
	place css/bootstrap.css             bootstrap 4.6.2 dist/css/bootstrap.css
	place css/bootstrap-grid.min.css    bootstrap 4.6.2 dist/css/bootstrap-grid.min.css
}
fetch_pkg moment 2.30.1 && {
	place js/moment.min.js          moment 2.30.1 moment.js min/moment.min.js
	place libs/moment/moment.min.js moment 2.30.1 moment.js min/moment.min.js
}
fetch_pkg "@popperjs/core" 2.11.8 && place js/popper.min.js "@popperjs/core" 2.11.8 dist/umd/popper.min.js

# jQuery 3 retiro .unbind()/.bind() y el panel aun los usa (24 llamadas)
if [[ -f "$ASSETS_DIR/js/jquery.min.js" ]] && ! grep -q "XUI-COMPAT" "$ASSETS_DIR/js/jquery.min.js"; then
	cat >> "$ASSETS_DIR/js/jquery.min.js" <<'JS'

/* XUI-COMPAT: jQuery 3 elimino .unbind()/.bind(). El panel los usa; se
   reinstalan como alias de .off()/.on(), y .size() como alias de .length. */
(function ($) {
	if (!$ || !$.fn) return;
	if (!$.fn.unbind) $.fn.unbind = function (t, f) { return this.off(t, f); };
	if (!$.fn.bind)   $.fn.bind   = function (t, f) { return this.on(t, f); };
	if (!$.fn.size)   $.fn.size   = function () { return this.length; };
})(window.jQuery);
JS
	ok "jquery $(grep -o 'jQuery v[0-9.]*' "$ASSETS_DIR/js/jquery.min.js" | head -1) + compat .unbind/.bind/.size"
fi

# js/vendor.min.js : bundle que el panel carga antes que nada
{
	printf '/* XUI vendor bundle - generado por tools/fetch_assets.sh\n   jQuery + Popper + Bootstrap en un solo fichero: el panel lo carga antes de\n   las librerias de cada pagina. */\n'
	for f in js/jquery.min.js js/popper.min.js js/bootstrap.min.js; do
		[[ -s "$ASSETS_DIR/$f" ]] || continue
		printf '\n/* ==== %s ==== */\n' "$(basename "$f")"
		cat "$ASSETS_DIR/$f"
	done
} > "$ASSETS_DIR/js/vendor.min.js"
[[ -s "$ASSETS_DIR/js/vendor.min.js" ]] && ok "js/vendor.min.js ($(du -h "$ASSETS_DIR/js/vendor.min.js" | cut -f1))"

# ===========================================================================
# 2. LIBRERIAS - una linea por fichero que referencia el HTML del panel
# ===========================================================================
# --- DataTables (core, extensiones y estilos Bootstrap 4) -------------------
fetch_pkg datatables.net 1.13.8 && place libs/datatables/jquery.dataTables.min.js datatables.net 1.13.8 js/jquery.dataTables.min.js
fetch_pkg datatables.net-dt 1.13.8 && place libs/datatables/jquery.dataTables.min.css datatables.net-dt 1.13.8 css/jquery.dataTables.min.css
fetch_pkg datatables.net-bs4 1.13.8 && {
	place libs/datatables/dataTables.bootstrap4.js  datatables.net-bs4 1.13.8 js/dataTables.bootstrap4.min.js
	place libs/datatables/dataTables.bootstrap4.css datatables.net-bs4 1.13.8 css/dataTables.bootstrap4.min.css
}
fetch_pkg datatables.net-buttons 2.4.2 && {
	place libs/datatables/dataTables.buttons.min.js datatables.net-buttons 2.4.2 js/dataTables.buttons.min.js
	place libs/datatables/buttons.html5.min.js      datatables.net-buttons 2.4.2 js/buttons.html5.min.js
	place libs/datatables/buttons.print.min.js      datatables.net-buttons 2.4.2 js/buttons.print.min.js
}
fetch_pkg datatables.net-buttons-bs4 2.4.2 && {
	place libs/datatables/buttons.bootstrap4.min.js datatables.net-buttons-bs4 2.4.2 js/buttons.bootstrap4.min.js
	place libs/datatables/buttons.bootstrap4.css    datatables.net-buttons-bs4 2.4.2 css/buttons.bootstrap4.min.css
}
fetch_pkg datatables.net-responsive 2.5.0 && place libs/datatables/dataTables.responsive.min.js datatables.net-responsive 2.5.0 js/dataTables.responsive.min.js
fetch_pkg datatables.net-responsive-bs4 2.5.0 && {
	place libs/datatables/responsive.bootstrap4.min.js datatables.net-responsive-bs4 2.5.0 js/responsive.bootstrap4.min.js
	place libs/datatables/responsive.bootstrap4.css    datatables.net-responsive-bs4 2.5.0 css/responsive.bootstrap4.min.css
}
fetch_pkg datatables.net-select 1.7.0 && place libs/datatables/dataTables.select.min.js datatables.net-select 1.7.0 js/dataTables.select.min.js
fetch_pkg datatables.net-select-bs4 1.7.0 && place libs/datatables/select.bootstrap4.css datatables.net-select-bs4 1.7.0 css/select.bootstrap4.min.css
fetch_pkg datatables.net-keytable 2.10.0 && place libs/datatables/dataTables.keyTable.min.js datatables.net-keytable 2.10.0 js/dataTables.keyTable.min.js
fetch_pkg datatables.net-rowreorder 1.4.1 && place libs/datatables/dataTables.rowReorder.js datatables.net-rowreorder 1.4.1 js/dataTables.rowReorder.min.js
# El boton Flash de DataTables 1.x ya no existe (Flash EOL). Stub para que el
# <script> no genere un 404 en los registros del servidor.
printf '/* XUI: DataTables Buttons Flash - obsoleto (Flash EOL), stub vacio */\n' \
	> "$ASSETS_DIR/libs/datatables/buttons.flash.min.js"

# --- Widgets ---------------------------------------------------------------
fetch_pkg jquery-ui-dist 1.13.2 && {
	place libs/jquery-ui/jquery-ui.min.js  jquery-ui-dist 1.13.2 jquery-ui.min.js
	place libs/jquery-ui/jquery-ui.min.css jquery-ui-dist 1.13.2 jquery-ui.min.css
}
fetch_pkg select2 4.0.13 && {
	place libs/select2/select2.min.js  select2 4.0.13 dist/js/select2.min.js
	place libs/select2/select2.min.css select2 4.0.13 dist/css/select2.min.css
}
fetch_pkg jquery-nice-select 1.1.0 && {
	place libs/jquery-nice-select/jquery.nice-select.min.js jquery-nice-select 1.1.0 js/jquery.nice-select.min.js
	place libs/jquery-nice-select/nice-select.css           jquery-nice-select 1.1.0 css/nice-select.css
}
fetch_pkg switchery-latest 0.8.2 && {
	place libs/switchery/switchery.min.js  switchery-latest 0.8.2 dist/switchery.min.js
	place libs/switchery/switchery.min.css switchery-latest 0.8.2 dist/switchery.min.css
}
fetch_pkg jquery-toast-plugin 1.3.2 && {
	place libs/jquery-toast/jquery.toast.min.js  jquery-toast-plugin 1.3.2 dist/jquery.toast.min.js
	place libs/jquery-toast/jquery.toast.min.css jquery-toast-plugin 1.3.2 dist/jquery.toast.min.css
}
fetch_pkg jbox 1.3.3 && {
	place libs/jbox/jBox.all.min.js  jbox 1.3.3 dist/jBox.all.min.js
	place libs/jbox/jBox.all.min.css jbox 1.3.3 dist/jBox.all.min.css
}
fetch_pkg emodal 1.2.69        && place libs/emodal/emodal.js emodal 1.2.69 dist/eModal.min.js
fetch_pkg magnific-popup 1.1.0 && {
	place libs/magnific-popup/jquery.magnific-popup.min.js magnific-popup 1.1.0 dist/jquery.magnific-popup.min.js
	place libs/magnific-popup/magnific-popup.css           magnific-popup 1.1.0 dist/magnific-popup.css
}

# --- Formularios -----------------------------------------------------------
fetch_pkg parsleyjs 2.9.2           && place libs/parsleyjs/parsley.min.js parsleyjs 2.9.2 dist/parsley.min.js
fetch_pkg bootstrap-maxlength 1.6.0 && place libs/bootstrap-maxlength/bootstrap-maxlength.min.js bootstrap-maxlength 1.6.0 dist/bootstrap-maxlength.min.js
fetch_pkg bootstrap-touchspin 4.6.2 && {
	place libs/bootstrap-touchspin/jquery.bootstrap-touchspin.min.js bootstrap-touchspin 4.6.2 dist/jquery.bootstrap-touchspin.min.js
	place libs/bootstrap-touchspin/jquery.bootstrap-touchspin.css    bootstrap-touchspin 4.6.2 dist/jquery.bootstrap-touchspin.css
}
fetch_pkg clockpicker 0.0.7 && {
	place libs/clockpicker/bootstrap-clockpicker.min.js  clockpicker 0.0.7 dist/bootstrap-clockpicker.min.js
	place libs/clockpicker/bootstrap-clockpicker.min.css clockpicker 0.0.7 dist/bootstrap-clockpicker.min.css
}
fetch_pkg daterangepicker 3.1.0 && {
	place libs/daterangepicker/daterangepicker.js  daterangepicker 3.1.0 daterangepicker.js
	place libs/daterangepicker/daterangepicker.css daterangepicker 3.1.0 daterangepicker.css
}
fetch_pkg bootstrap-colorpicker 3.4.0 && {
	place libs/bootstrap-colorpicker/bootstrap-colorpicker.min.js  bootstrap-colorpicker 3.4.0 dist/js/bootstrap-colorpicker.min.js
	place libs/bootstrap-colorpicker/bootstrap-colorpicker.min.css bootstrap-colorpicker 3.4.0 dist/css/bootstrap-colorpicker.min.css
}
fetch_pkg jquery-number 2.1.6 && place libs/jquery-number/jquery.number.js jquery-number 2.1.6 jquery.number.min.js jquery.number.js
fetch_pkg jquery-knob 1.2.11  && place libs/jquery-knob/jquery.knob.min.js jquery-knob 1.2.11 dist/jquery.knob.min.js
fetch_pkg quill 1.3.7 && {
	place libs/quill/quill.min.js  quill 1.3.7 dist/quill.min.js
	place libs/quill/quill.min.css quill 1.3.7 dist/quill.snow.css
}
fetch_pkg jquery-steps 1.1.0 && place libs/twitter-bootstrap-wizard/jquery.bootstrap.wizard.min.js jquery-steps 1.1.0 build/jquery.steps.min.js
fetch_pkg nestable2 1.6.0 && {
	place libs/nestable2/jquery.nestable.min.js  nestable2 1.6.0 jquery.nestable.js
	place libs/nestable2/jquery.nestable.min.css nestable2 1.6.0 jquery.nestable.css
}
fetch_pkg jstree 3.3.16 && {
	place libs/treeview/jstree.min.js jstree 3.3.16 dist/jstree.min.js
	place libs/treeview/style.css     jstree 3.3.16 dist/themes/default/style.min.css
	mkdir -p "$ASSETS_DIR/libs/treeview/themes/default"
	find "$CACHE/jstree-3.3.16/dist/themes/default" -maxdepth 1 -type f \
		-exec cp -f {} "$ASSETS_DIR/libs/treeview/themes/default/" \; 2>/dev/null || true
}

# --- Graficos y varios -----------------------------------------------------
fetch_pkg apexcharts 3.45.2 && {
	place libs/apexcharts/apexcharts.min.js apexcharts 3.45.2 dist/apexcharts.min.js
	cp -f "$ASSETS_DIR/libs/apexcharts/apexcharts.min.js" "$ASSETS_DIR/libs/apexcharts/apexcharts.js" 2>/dev/null || true
}
fetch_pkg peity 3.3.0 && place libs/peity/jquery.peity.min.js peity 3.3.0 jquery.peity.min.js
fetch_pkg lazyload 2.0.0-beta.2 && place libs/lazyload/lazyload.min.js lazyload 2.0.0-beta.2 lazyload.min.js

# --- Vector map: build 1.2.2 no publicado en npm ---------------------------
if [[ ! -s "$ASSETS_DIR/libs/jquery-vectormap/jquery-jvectormap-1.2.2.min.js" ]]; then
	mkdir -p "$ASSETS_DIR/libs/jquery-vectormap"
	cat > "$ASSETS_DIR/libs/jquery-vectormap/jquery-jvectormap-1.2.2.min.js" <<'JS'
/* XUI-FALLBACK: jquery-jvectormap-1.2.2 (el build 1.2.2 no esta en npm).
   Implementacion minima compatible con la API que usa el dashboard:
   $('#mapa').vectorMap({series:{regions:[{values:{...}}]}}) dibuja una nube de
   puntos cuya intensidad es proporcional a los datos, en vez del mapa real.
   Si se dispone del jvectormap original, basta con copiarlo encima. */
(function (w, $) {
	if (!$) return;
	$.fn.vectorMap = function (opts) {
		var el = this.get(0);
		if (!el) return this;
		opts = opts || {};
		var series = (opts.series && opts.series.regions && opts.series.regions[0]) || null;
		var values = (series && series.values) || {};
		var keys = Object.keys(values), max = 1, i;
		for (i = 0; i < keys.length; i++) { if (values[keys[i]] > max) max = values[keys[i]]; }
		var fill = (opts.regionStyle && opts.regionStyle.initial && opts.regionStyle.initial.fill) || '#c9d3df';
		var dots = '', cols = 44, rows = 20, n = cols * rows;
		for (i = 0; i < n; i++) {
			var x = ((i % cols) + 0.5) / cols * 100;
			var y = (Math.floor(i / cols) + 0.5) / rows * 100;
			var d = keys.length ? (values[keys[i % keys.length]] || 0) : 0;
			var o = keys.length ? 0.15 + (d / max) * 0.8 : 0.25;
			dots += '<circle cx="' + x.toFixed(2) + '" cy="' + y.toFixed(2) + '" r="1.15" fill="' +
				fill + '" opacity="' + o.toFixed(2) + '"/>';
		}
		el.innerHTML = '<div class="jvectormap-container"><svg viewBox="0 0 100 100" ' +
			'preserveAspectRatio="none" style="width:100%;height:100%;display:block">' + dots + '</svg></div>';
		return this;
	};
})(window, window.jQuery || null);
JS
	cp -f "$ASSETS_DIR/libs/jquery-vectormap/jquery-jvectormap-1.2.2.min.js" \
		"$ASSETS_DIR/libs/jquery-vectormap/jquery-jvectormap-world-mill-en.js"
	cat > "$ASSETS_DIR/libs/jquery-vectormap/jquery-jvectormap-1.2.2.css" <<'CSS'
/* XUI-FALLBACK: estilos de jquery-jvectormap (ver .js) */
.jvectormap-container { width: 100%; height: 100%; overflow: hidden; position: relative; }
.jvectormap-container svg { display: block; }
CSS
	ok "jquery-vectormap (sustituto compatible)"
fi

# --- JW Player: build comercial, no redistribuible -------------------------
if [[ ! -s "$ASSETS_DIR/libs/jwplayer/jwplayer.js" ]]; then
	mkdir -p "$ASSETS_DIR/libs/jwplayer"
	cat > "$ASSETS_DIR/libs/jwplayer/jwplayer.js" <<'JS'
/* XUI-FALLBACK: JW Player no se puede redistribuir (licencia comercial).
   Se expone una API compatible que reproduce con el <video> nativo, suficiente
   para previsualizar canales y VOD desde el panel. Para usar el reproductor
   oficial, copiar el build con licencia en assets/libs/jwplayer/jwplayer.js. */
window.jwplayer = window.jwplayer || function (target) {
	var el = typeof target === 'string' ? document.querySelector(target) : target;
	var events = {}, video = null;

	function fire(ev) { (events[ev] || []).forEach(function (cb) { try { cb({}); } catch (e) {} }); }

	var api = {
		setup: function (cfg) {
			if (!el || !cfg) return api;
			video = document.createElement('video');
			video.controls = true;
			video.autoplay = !!cfg.autostart;
			video.muted = !!cfg.mute;
			video.playsInline = true;
			video.style.cssText = 'width:100%;height:100%;background:#000;display:block';
			if (cfg.image) video.poster = cfg.image;
			if (cfg.sources && cfg.sources.length) video.src = cfg.sources[0].file;
			else if (cfg.file) video.src = cfg.file;
			['play', 'pause', 'ended', 'loadedmetadata', 'error'].forEach(function (ev) {
				video.addEventListener(ev, function () { fire(ev === 'ended' ? 'complete' : ev); });
			});
			el.innerHTML = '';
			el.appendChild(video);
			return api;
		},
		on: function (ev, cb) { (events[ev] = events[ev] || []).push(cb); return api; },
		off: function (ev) { events[ev] = []; return api; },
		load: function (cfg) { return api.setup(cfg); },
		play: function () { if (video) video.play(); return api; },
		pause: function () { if (video) video.pause(); return api; },
		stop: function () { if (video) { video.pause(); video.currentTime = 0; } return api; },
		seek: function (t) { if (video) video.currentTime = t; return api; },
		setVolume: function (v) { if (video) video.volume = Math.max(0, Math.min(1, v)); return api; },
		getVolume: function () { return video ? video.volume : 0; },
		getPosition: function () { return video ? video.currentTime : 0; },
		getDuration: function () { return video ? video.duration : 0; },
		getState: function () { return video ? (video.paused ? 'paused' : 'playing') : 'idle'; },
		remove: function () { if (el) el.innerHTML = ''; video = null; return api; }
	};
	return api;
};
JS
	cp -f "$ASSETS_DIR/libs/jwplayer/jwplayer.js" "$ASSETS_DIR/libs/jwplayer/jwplayer.core.controls.js"
	ok "jwplayer (sustituto sobre <video>)"
fi

# ===========================================================================
# 3. ICONOS Y TIPOGRAFIA
# ===========================================================================
fetch_pkg "@mdi/font" 7.4.47 && {
	place css/materialdesignicons.min.css "@mdi/font" 7.4.47 css/materialdesignicons.min.css
	mkdir -p "$ASSETS_DIR/fonts"
	find "$CACHE/@mdi/font-7.4.47/fonts" -maxdepth 1 -type f \
		-exec cp -f {} "$ASSETS_DIR/fonts/" \; 2>/dev/null || true
	ok "iconos Material Design"
}
fetch_pkg "@fortawesome/fontawesome-free" 6.5.2 && {
	place css/font-awesome.min.css "@fortawesome/fontawesome-free" 6.5.2 css/all.min.css
	mkdir -p "$ASSETS_DIR/fonts"
	find "$CACHE/@fortawesome/fontawesome-free-6.5.2/webfonts" -maxdepth 1 -type f \
		-exec cp -f {} "$ASSETS_DIR/fonts/" \; 2>/dev/null || true
	sed -i 's#\.\./webfonts/#../fonts/#g' "$ASSETS_DIR/css/font-awesome.min.css" 2>/dev/null || true
	ok "iconos Font Awesome"
}
# Feather (iconos usados en el panel como <i data-feather="..."> o .fe-*)
fetch_pkg feather-icons 4.29.2 && {
	place libs/feather/feather.min.js feather-icons 4.29.2 dist/feather.min.js
	cp -f "$CACHE/feather-icons-4.29.2/dist/feather-sprite.svg" "$ASSETS_DIR/libs/feather/" 2>/dev/null || true
	ok "iconos Feather"
}
# Line Awesome (los .la-* de las paginas publicas de listas)
fetch_pkg line-awesome 2.1.0 && {
	place css/line-awesome.min.css line-awesome 2.1.0 dist/line-awesome/css/line-awesome.min.css
	mkdir -p "$ASSETS_DIR/fonts"
	find "$CACHE/line-awesome-2.1.0/dist/line-awesome/fonts" -maxdepth 1 -type f -name '*.woff2' \
		-exec cp -f {} "$ASSETS_DIR/fonts/" \; 2>/dev/null || true
	sed -i 's#\.\./fonts/#../fonts/#g' "$ASSETS_DIR/css/line-awesome.min.css" 2>/dev/null || true
	ok "iconos Line Awesome"
}
# Ionicons 4 (los .ion-ios-* de las listas)
fetch_pkg ionicons 4.6.3 && {
	place css/ionicons.min.css ionicons 4.6.3 dist/css/ionicons.min.css
	mkdir -p "$ASSETS_DIR/fonts"
	find "$CACHE/ionicons-4.6.3/dist/fonts" -maxdepth 1 -type f -name '*.woff2' \
		-exec cp -f {} "$ASSETS_DIR/fonts/" \; 2>/dev/null || true
	ok "iconos Ionicons"
}
# svg-inject: pinta los .isvg / isvg-loader de las vistas
fetch_pkg "@iconfu/svg-inject" 2.0.1 && place js/svg-inject.min.js "@iconfu/svg-inject" 2.0.1 dist/svg-inject.min.js
fetch_pkg "@fontsource/nunito" 5.2.7 && {
	mkdir -p "$ASSETS_DIR/fonts/nunito"
	find "$CACHE/@fontsource/nunito-5.2.7/files" -maxdepth 1 -type f \
		\( -name '*latin-400-normal.woff2' -o -name '*latin-600-normal.woff2' -o -name '*latin-700-normal.woff2' \) \
		-exec cp -f {} "$ASSETS_DIR/fonts/nunito/" \; 2>/dev/null || true
	cat > "$ASSETS_DIR/css/nunito.css" <<'CSS'
/* Tipografia del panel: Nunito servida desde assets/fonts/nunito (sin CDN) */
@font-face { font-family: "Nunito"; font-style: normal; font-weight: 400; font-display: swap;
	src: url("../fonts/nunito/nunito-latin-400-normal.woff2") format("woff2"); }
@font-face { font-family: "Nunito"; font-style: normal; font-weight: 600; font-display: swap;
	src: url("../fonts/nunito/nunito-latin-600-normal.woff2") format("woff2"); }
@font-face { font-family: "Nunito"; font-style: normal; font-weight: 700; font-display: swap;
	src: url("../fonts/nunito/nunito-latin-700-normal.woff2") format("woff2"); }
CSS
	: # el @import ya viene dentro de installer/assets/css/app.css
	ok "tipografia Nunito (autoalojada)"
}

# ===========================================================================
# 4. TEMA PROPIO (css/app.css, extra, icons, modal, listings, js)
#    Va al final para que sobrescriba cualquier version previa.
# ===========================================================================
THEME_SRC="$ROOT/installer/assets"
if [[ -d "$THEME_SRC" ]]; then
	for f in "$THEME_SRC"/css/*.css "$THEME_SRC"/js/*.js; do
		[[ -f "$f" ]] || continue
		dst="$ASSETS_DIR/$(basename "$(dirname "$f")")/$(basename "$f")"
		case "$(basename "$f")" in
			app.js) dst="$ASSETS_DIR/js/app.min.js" ;;   # el HTML pide app.min.js
			listings.js) cp -f "$f" "$ASSETS_DIR/js/listings.min.js" ;;
		esac
		cp -f "$f" "$dst"
	done
	# Si el tema trae su propia custom.css, no pisar la marca ya generada
	[[ -s "$ASSETS_DIR/css/custom.css" ]] || cp -f "$THEME_SRC/css/custom.css" "$ASSETS_DIR/css/custom.css"
	ok "tema propio: app.css, theme.css, extra.css, icons.css, modal.css, listings.css + js"
else
	warn "no se encuentra $THEME_SRC (tema propio): el panel quedara sin estilos"
fi

# Alias que el HTML del panel pide con otros nombres cuando la cookie theme=1.
# El tema oscuro vive dentro de app.css/theme.css (selector body.dark), asi que
# estos ficheros son shims de una linea: se evita duplicar bootstrap.css (200 KB).
shim() {  # shim <alias> <destino> <comentario>
	[[ -s "$ASSETS_DIR/css/$1" ]] && return 0
	printf '/* XUI-FALLBACK: %s -> %s */\n@import url("%s");\n' "$1" "$3" "$2" > "$ASSETS_DIR/css/$1"
}
shim app.dark.css app.css "app.css ya incluye el tema oscuro (body.dark)"
shim custom.dark.css custom.css "custom.css contiene la marca; el modo oscuro usa las mismas variables"
shim listings.dark.css listings.css "las listas heredan las variables de tema (claro/oscuro)"
shim bootstrap.dark.css bootstrap.css "bootstrap.css + overrides de body.dark en app.css"
[[ -s "$ASSETS_DIR/css/custom.css" ]] || cp -f "$ASSETS_DIR/css/app.css" "$ASSETS_DIR/css/custom.css"

# ===========================================================================
# 5. IMAGENES DEL PANEL (logo, favicon) - las definitivas las pinta brand.php
# ===========================================================================
if [[ ! -s "$ASSETS_DIR/images/logo.png" ]]; then
	mkdir -p "$ASSETS_DIR/images"
	if command -v php >/dev/null 2>&1 && [[ -f "$ROOT/installer/php/brand.php" ]]; then
		XUI_HOME="$ROOT/decoded" XUI_BRAND="${XUI_BRAND:-StreamHub Pro}" XUI_COLOR="${XUI_COLOR:-#ff5c8a}" \
			php "$ROOT/installer/php/brand.php" >/dev/null 2>&1 || true
	fi
	# ultimo recurso: PNG 1x1 transparente para que no haya <img> rotas
	if [[ ! -s "$ASSETS_DIR/images/logo.png" ]]; then
		printf '\x89PNG\r\n\x1a\n\x00\x00\x00\rIHDR\x00\x00\x00\x01\x00\x00\x00\x01\x08\x06\x00\x00\x00\x1f\x15\xc4\x89\x00\x00\x00\nIDATx\x9cc\x00\x01\x00\x00\x05\x00\x01\r\n-\xb4\x00\x00\x00\x00IEND\xaeB`\x82' \
			> "$ASSETS_DIR/images/logo.png"
		cp -f "$ASSETS_DIR/images/logo.png" "$ASSETS_DIR/images/logo-topbar.png"
		cp -f "$ASSETS_DIR/images/logo.png" "$ASSETS_DIR/images/favicon.png"
		warn "logo de reserva instalado: ejecutar installer/php/brand.php para la marca real"
	else
		ok "imagenes de marca generadas"
	fi
fi

# ===========================================================================
# 5b. FAVICON TRADICIONAL Y BANDERAS DE PAIS
#     El HTML del panel enlaza assets/images/favicon.ico (no .png) y las tablas
#     de ISP/GeoIP pintan assets/images/countries/<cc>.png.
# ===========================================================================
if [[ -s "$ASSETS_DIR/images/favicon.png" && ! -s "$ASSETS_DIR/images/favicon.ico" ]]; then
	cp -f "$ASSETS_DIR/images/favicon.png" "$ASSETS_DIR/images/favicon.ico"
	ok "favicon.ico (copia del PNG; los navegadores lo aceptan)"
fi

# Banderas: se rasterizan si hay Node y el paquete disponible; si no, el panel
# muestra el icono roto solo en las columnas de pais (no es bloqueante).
if [[ ! -d "$ASSETS_DIR/images/countries" || -z "$(ls -A "$ASSETS_DIR/images/countries" 2>/dev/null)" ]]; then
	mkdir -p "$ASSETS_DIR/images/countries"
	if command -v node >/dev/null 2>&1 && command -v npm >/dev/null 2>&1; then
		info "generando banderas de pais (flag-icons + resvg)"
		( cd "$CACHE" && npm install --silent --no-save flag-icons @resvg/resvg-js >/dev/null 2>&1 ) || true
		if [[ -d "$CACHE/node_modules/flag-icons" ]]; then
			# el script busca las dependencias en la raiz del repo o en la cache
			OUT="$ASSETS_DIR/images/countries" NODE_PATH="$CACHE/node_modules" \
				node "$ROOT/tools/gen_flags.js" >>"$LOG_FILE" 2>&1 \
				&& ok "banderas de pais ($(ls "$ASSETS_DIR/images/countries" | wc -l) ficheros)" \
				|| warn "no se pudieron generar las banderas de pais"
		fi
	else
		warn "sin Node/npm: las banderas de pais no se generan (columnas de pais sin icono)"
	fi
fi

# ===========================================================================
# 6. LIMPIEZA: quitar formatos de fuente obsoletos y duplicados
#    (eot/ttf solo los entiende IE<=11; woff2 cubre todos los navegadores
#    actuales). Reduce assets de ~9 MB a ~5 MB.
# ===========================================================================
find "$ASSETS_DIR/fonts" -type f \( -name '*.eot' -o -name '*.ttf' -o -name '*.svg' \) -delete 2>/dev/null || true
rm -f "$ASSETS_DIR/libs/apexcharts/apexcharts.js" 2>/dev/null || true
rm -f "$ASSETS_DIR"/libs/datatables/*.xui-placeholder 2>/dev/null || true

# ===========================================================================
# 7. INFORME Y COMPROBACION FINAL
# ===========================================================================
echo
if [[ ${#FAILED[@]} -gt 0 ]]; then
	warn "librerias opcionales que no se pudieron colocar (${#FAILED[@]}):"
	printf '     - %s\n' "${FAILED[@]}" >&2
	echo "     El panel arranca sin ellas; la funcion que las usa queda degradada." >&2
fi
exec "$0" --check
