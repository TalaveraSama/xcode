# ---------------------------------------------------------------------------
# Recursos front-end (CSS/JS/iconos del panel)
# ---------------------------------------------------------------------------
#  El dump del panel no incluye www/assets: sin esa carpeta la interfaz sale
#  sin estilos y los DataTables, modales, tooltips y datepickers no funcionan.
#  tools/fetch_assets.sh la reconstruye a partir del registro de npm, y aqui
#  solo nos aseguramos de que el resultado exista y tenga permisos correctos.
install_assets() {
	step "Instalando recursos del panel (CSS, JS, iconos)"

	if [[ "$XUI_SKIP_ASSETS" == "1" ]]; then
		warn "Omitido por --skip-assets: el panel funcionara pero sin estilos."
		return 0
	fi

	local assets="$XUI_PATH/www/assets" fetcher="$REPO_ROOT/tools/fetch_assets.sh"

	if [[ ! -d "$assets" || ! -f "$assets/css/app.css" ]]; then
		if [[ -x "$fetcher" ]]; then
			info "Descargando dependencias (jQuery, Bootstrap, DataTables, iconos...)"
			# ASSETS_DIR apunta a la instalacion real; la cache queda en /var/cache
			if ASSETS_DIR="$assets" XUI_ASSET_CACHE="/var/cache/xui-assets" \
				XUI_LOG="$LOG_FILE" bash "$fetcher" >>"$LOG_FILE" 2>&1; then
				ok "Recursos instalados en $assets"
			else
				warn "No se pudieron descargar todos los recursos: revisa $LOG_FILE"
				warn "El panel arranca, pero sin iconos o sin alguna libreria."
			fi
		else
			warn "No se encuentra tools/fetch_assets.sh: el panel quedara sin estilos."
		fi
	else
		ok "Recursos ya presentes en la instalacion"
	fi

	# El color de marca y el logo los genera brand.php (necesita PHP + GD)
	if [[ -f "$SCRIPT_DIR/php/brand.php" ]]; then
		info "Aplicando la marca \"$XUI_BRAND\" ($XUI_COLOR)"
		if XUI_HOME="$XUI_PATH" XUI_BRAND="$XUI_BRAND" XUI_COLOR="$XUI_COLOR" \
			XUI_SITE="${XUI_DOMAIN:-localhost}" "$(php_bin)" "$SCRIPT_DIR/php/brand.php" \
			>>"$LOG_FILE" 2>&1; then
			ok "Logo, favicon y custom.css generados"
		else
			warn "brand.php fallo: se conserva el logo por defecto (ver $LOG_FILE)"
		fi
	fi

	# Ajuste de propietario/permisos de los recursos (los sirve nginx)
	if [[ -d "$assets" ]]; then
		chown -R root:"$SERVICE_USER" "$assets" 2>/dev/null || true
		find "$assets" -type d -exec chmod 0755 {} + 2>/dev/null || true
		find "$assets" -type f -exec chmod 0644 {} + 2>/dev/null || true
	fi
}

# ---------------------------------------------------------------------------
# Aplicacion de la marca (logo, favicon, color)
# ---------------------------------------------------------------------------
apply_brand() {
	step "Personalizando la identidad del panel"
	local brander="$SCRIPT_DIR/php/brand.php"
	if [[ ! -f "$brander" ]]; then
		warn "No se encuentra installer/php/brand.php; se omite la personalizacion."
		return 0
	fi
	if ! "$(php_bin)" -m 2>/dev/null | grep -qx 'gd'; then
		warn "PHP no tiene la extension gd: el logo se genera sin imagen (solo texto)."
	fi
	XUI_HOME="$XUI_PATH" XUI_BRAND="$XUI_BRAND" XUI_COLOR="$XUI_COLOR" \
		XUI_SITE="${XUI_DOMAIN:-localhost}" "$(php_bin)" "$brander" >>"$LOG_FILE" 2>&1 \
		&& ok "Marca aplicada: $XUI_BRAND ($XUI_COLOR)" \
		|| warn "brand.php devolvio un error; revisa $LOG_FILE"

	# El nombre de marca y el color se guardan como pares clave/valor en
	# panel_settings para que el panel y los scripts los puedan leer.
	if command -v mysql >/dev/null 2>&1; then
		mysql -u root "${XUI_DB_NAME}" <<SQL >/dev/null 2>&1 || true
INSERT INTO panel_settings (name, value) VALUES ('brand_name', '${XUI_BRAND}') ON DUPLICATE KEY UPDATE value = VALUES(value);
INSERT INTO panel_settings (name, value) VALUES ('brand_color', '${XUI_COLOR}') ON DUPLICATE KEY UPDATE value = VALUES(value);
SQL
	fi
}

# ---------------------------------------------------------------------------
# Verificacion de los recursos del panel
# ---------------------------------------------------------------------------
verify_assets() {
	step "Verificando los recursos del panel"
	local assets="$XUI_PATH/www/assets" faltan=0
	local requeridos=(
		js/jquery.min.js js/bootstrap.min.js js/app.min.js js/vendor.min.js
		css/bootstrap.css css/app.css css/theme.css css/icons.css css/custom.css
		css/extra.css css/modal.css css/listings.css
		css/bootstrap.dark.css css/app.dark.css css/custom.dark.css css/listings.dark.css
		libs/datatables/jquery.dataTables.min.js libs/jbox/jBox.all.min.js
		libs/select2/select2.min.js libs/jquery-nice-select/jquery.nice-select.min.js
		images/logo.png images/logo-topbar.png images/favicon.png images/favicon.ico
		js/listings.js
	)
	for f in "${requeridos[@]}"; do
		[[ -s "$assets/$f" ]] || { warn "falta assets/$f"; faltan=$((faltan+1)); }
	done
	if (( faltan == 0 )); then
		local total size
		total=$(find "$assets" -type f 2>/dev/null | wc -l)
		size=$(du -sh "$assets" 2>/dev/null | cut -f1)
		ok "Recursos completos: ${total} ficheros (${size})"
	else
		warn "${faltan} recursos del panel no se instalaron: la interfaz saldra sin estilos."
		warn "Se pueden regenerar en cualquier momento con:"
		warn "    ASSETS_DIR=$assets bash $REPO_ROOT/tools/fetch_assets.sh"
	fi
}
