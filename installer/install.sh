#!/usr/bin/env bash
# =============================================================================
#  XUI 1.5.13 - Instalador (Ubuntu 22.04 / 24.04, Debian 12)
# =============================================================================
#  Instala el panel completo: nginx + PHP-FPM + MariaDB/MySQL + Redis, esquema,
#  datos semilla, cron, rt-rmp y utilidades de streaming (ffmpeg, yt-dlp).
#
#  Uso rapido:
#      sudo ./install.sh                 # instalacion interactiva
#      sudo ./install.sh --yes           # sin preguntas (valores por defecto)
#      sudo ./install.sh --type lb ...   # nodo de balanceo (sin panel)
#
#  Opciones:
#      --type main|lb        Tipo de nodo (por defecto main)
#      --path /home/xui      Directorio de instalacion
#      --port 80             Puerto HTTP del panel
#      --ssl-port 443        Puerto HTTPS
#      --domain DOMINIO      Dominio (para SSL y URLs publicas)
#      --ssl                 Emitir certificado con certbot
#      --no-ssl              Forzar HTTP
#      --admin-user USUARIO  Usuario admin (por defecto admin)
#      --admin-pass PASS     Contrasena admin (por defecto aleatoria)
#      --brand "Nombre"      Nombre de marca del panel
#      --color "#rrggbb"     Color de marca (por defecto #ff5c8a)
#      --skip-assets         No descargar CSS/JS del panel (instalacion offline)
#      --timezone ZONA       Zona horaria (por defecto la del sistema)
#      --db-pass PASS        Contrasena de la base de datos (aleatoria)
#      --redis-pass PASS     Contrasena de Redis (aleatoria)
#      --yes                 No interactivo
#      --force               Reinstalar sobre una instalacion existente
#      --help                Esta ayuda
#
#  Desinstalacion:  sudo ./installer/uninstall.sh   (ver ese script)
#
#  Variables de entorno equivalentes: XUI_TYPE, XUI_PATH, XUI_HTTP_PORT,
#  XUI_HTTPS_PORT, XUI_DOMAIN, XUI_ADMIN_USER, XUI_ADMIN_PASS, XUI_BRAND,
#  XUI_TIMEZONE, XUI_DB_PASS, XUI_REDIS_PASS.
# =============================================================================

set -Eeuo pipefail

# ---------------------------------------------------------------------------
# Constantes
# ---------------------------------------------------------------------------
XUI_VERSION="1.5.13"
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd -- "$SCRIPT_DIR/.." && pwd)"
LOG_FILE="/var/log/xui-install.log"
STAMP="$(date +%Y%m%d-%H%M%S)"
BACKUP_DIR="/var/backups/xui"

# Valores por defecto (sobrescribibles por opciones o entorno)
XUI_TYPE="${XUI_TYPE:-main}"
XUI_PATH="${XUI_PATH:-/home/xui}"
XUI_HTTP_PORT="${XUI_HTTP_PORT:-80}"
XUI_HTTPS_PORT="${XUI_HTTPS_PORT:-443}"
XUI_DOMAIN="${XUI_DOMAIN:-}"
XUI_SSL="${XUI_SSL:-auto}"
XUI_ADMIN_USER="${XUI_ADMIN_USER:-admin}"
XUI_ADMIN_PASS="${XUI_ADMIN_PASS:-}"
XUI_BRAND="${XUI_BRAND:-XUI Panel}"
XUI_COLOR="${XUI_COLOR:-#ff5c8a}"
XUI_SKIP_ASSETS="${XUI_SKIP_ASSETS:-0}"
XUI_TIMEZONE="${XUI_TIMEZONE:-$(timedatectl show -p Timezone --value 2>/dev/null || cat /etc/timezone 2>/dev/null || echo UTC)}"
XUI_LANG="${XUI_LANG:-en}"
XUI_DB_NAME="${XUI_DB_NAME:-xui}"
XUI_DB_USER="${XUI_DB_USER:-xui}"
XUI_DB_PASS="${XUI_DB_PASS:-}"
XUI_REDIS_PASS="${XUI_REDIS_PASS:-}"
# Version de PHP del sistema (la fija install_php; aqui hay un valor seguro)
PHP_VER="${PHP_VER:-$(php -r 'echo PHP_MAJOR_VERSION.".".PHP_MINOR_VERSION;' 2>/dev/null || echo 8.2)}"
XUI_ASSUME_YES=0
XUI_FORCE=0
XUI_SKIP_STREAMING="${XUI_SKIP_STREAMING:-0}"

# ---------------------------------------------------------------------------
# Salida
# ---------------------------------------------------------------------------
if [[ -t 1 ]]; then
	B=$'\033[1m'; DIM=$'\033[2m'; RED=$'\033[31m'; GRN=$'\033[32m'
	YEL=$'\033[33m'; BLU=$'\033[34m'; NC=$'\033[0m'
else
	B=""; DIM=""; RED=""; GRN=""; YEL=""; BLU=""; NC=""
fi

log()   { printf '%s%s%s\n' "$DIM" "$*" "$NC"; }
info()  { printf '%s[..]%s %s\n' "$BLU" "$NC" "$*"; }
ok()    { printf '%s[ok]%s %s\n' "$GRN" "$NC" "$*"; }
warn()  { printf '%s[!!]%s %s\n' "$YEL" "$NC" "$*" >&2; }
die()   { printf '%s[xx]%s %s\n' "$RED" "$NC" "$*" >&2; exit 1; }
step()  { printf '\n%s==> %s%s\n' "$B" "$*" "$NC"; }

on_error() {
	local line=$1 cmd=$2
	printf '\n%s[xx]%s Fallo en la linea %s: %s\n' "$RED" "$NC" "$line" "$cmd" >&2
	[[ "$LOG_FILE" != "/dev/null" ]] && \
		printf '%s    Registro completo: %s%s\n' "$DIM" "$LOG_FILE" "$NC" >&2
	exit 1
}
trap 'on_error $LINENO "$BASH_COMMAND"' ERR

# Duplica toda la salida al log. Si no se puede escribir (sin root, disco de
# solo lectura) se sigue por consola en lugar de abortar: el primer error real
# que aparezca sera el del requerimiento que falte (root, sistema, etc.).
LOG_TEE=0
if [[ $EUID -eq 0 ]] && mkdir -p "$(dirname "$LOG_FILE")" 2>/dev/null && { : >>"$LOG_FILE"; } 2>/dev/null; then
	exec > >(tee -a "$LOG_FILE") 2>&1
	LOG_TEE=1
else
	LOG_FILE="/dev/null"   # sin root: solo consola (require_root avisa mas adelante)
fi

usage() { sed -n '2,32p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; exit 0; }

# ---------------------------------------------------------------------------
# Argumentos
# ---------------------------------------------------------------------------
while [[ $# -gt 0 ]]; do
	case "$1" in
		--type) XUI_TYPE="${2:?falta el tipo}"; shift 2 ;;
		--path) XUI_PATH="${2:?falta la ruta}"; shift 2 ;;
		--port) XUI_HTTP_PORT="${2:?falta el puerto}"; shift 2 ;;
		--ssl-port) XUI_HTTPS_PORT="${2:?falta el puerto}"; shift 2 ;;
		--domain) XUI_DOMAIN="${2:?falta el dominio}"; shift 2 ;;
		--ssl) XUI_SSL=1; shift ;;
		--no-ssl|--http) XUI_SSL=0; shift ;;
		--admin-user) XUI_ADMIN_USER="${2:?falta el usuario}"; shift 2 ;;
		--admin-pass) XUI_ADMIN_PASS="${2:?falta la contrasena}"; shift 2 ;;
		--brand) XUI_BRAND="${2:?falta la marca}"; shift 2 ;;
		--color) XUI_COLOR="${2:?falta el color (ej. #ff5c8a)}"; shift 2 ;;
		--skip-assets) XUI_SKIP_ASSETS=1; shift ;;
		--timezone) XUI_TIMEZONE="${2:?falta la zona}"; shift 2 ;;
		--lang) XUI_LANG="${2:?se espera en|es}"; shift 2 ;;
		--db-name) XUI_DB_NAME="${2:?}"; shift 2 ;;
		--db-user) XUI_DB_USER="${2:?}"; shift 2 ;;
		--db-pass) XUI_DB_PASS="${2:?}"; shift 2 ;;
		--redis-pass) XUI_REDIS_PASS="${2:?}"; shift 2 ;;
		--skip-streaming) XUI_SKIP_STREAMING=1; shift ;;
		--yes|-y) XUI_ASSUME_YES=1; shift ;;
		--force|-f) XUI_FORCE=1; shift ;;
		--help|-h) usage ;;
		*) die "Opcion desconocida: $1 (usa --help)" ;;
	esac
done

[[ "$XUI_TYPE" =~ ^(main|lb)$ ]] || die "--type debe ser main o lb"
[[ "$XUI_HTTP_PORT" =~ ^[0-9]+$ ]] || die "--port debe ser numerico"

# ---------------------------------------------------------------------------
# Utilidades
# ---------------------------------------------------------------------------
rand() { openssl rand -base64 48 | tr -dc 'A-Za-z0-9' | head -c "${1:-24}"; }

ask() { # ask <pregunta> <valor por defecto> <var>
	local q=$1 def=$2 var=$3 ans=""
	if [[ $XUI_ASSUME_YES -eq 1 ]]; then
		printf -v "$var" '%s' "$def"
		return
	fi
	read -r -p "$(printf '%s%s%s [%s]: ' "$B" "$q" "$NC" "$def")" ans || ans=""
	printf -v "$var" '%s' "${ans:-$def}"
}

ask_secret() { # no muestra lo tecleado
	local q=$1 def=$2 var=$3 ans=""
	if [[ $XUI_ASSUME_YES -eq 1 ]]; then
		printf -v "$var" '%s' "$def"
		return
	fi
	read -r -s -p "$(printf '%s%s%s [%s]: ' "$B" "$q" "$NC" "${def:-auto}")" ans || ans=""
	echo
	printf -v "$var" '%s' "${ans:-$def}"
}

confirm() { # confirm <pregunta>
	[[ $XUI_ASSUME_YES -eq 1 ]] && return 0
	local ans
	read -r -p "$(printf '%s%s%s [s/N]: ' "$B" "$1" "$NC")" ans || ans=""
	[[ "$ans" =~ ^[sSyY]$ ]]
}

require_root() {
	[[ $EUID -eq 0 ]] || die "Ejecuta el instalador como root: sudo $0 $*"
}

detect_os() {
	[[ -r /etc/os-release ]] || die "No se puede leer /etc/os-release"
	# shellcheck disable=SC1091
	. /etc/os-release
	OS_ID="${ID:-}"
	OS_VER="${VERSION_ID:-}"
	OS_NAME="${PRETTY_NAME:-$ID $VERSION_ID}"
	PKG=""
	if [[ "$OS_ID" == "ubuntu" ]]; then
		case "$OS_VER" in
			22.04) PKG="2" ;;
			24.04|24.10) PKG="3" ;;
			20.04) warn "Ubuntu 20.04 esta fuera de soporte; se intentara igualmente."; PKG="1" ;;
			*) warn "Version no validada: $OS_NAME (se continua)."; PKG="3" ;;
		esac
		SERVICE_USER="www-data"
	elif [[ "$OS_ID" == "debian" ]]; then
		case "$OS_VER" in
			12) PKG="3" ;;
			11) PKG="2" ;;
			*) warn "Version no validada: $OS_NAME (se continua)."; PKG="2" ;;
		esac
		SERVICE_USER="www-data"
	else
		die "Sistema no soportado: $OS_NAME (Ubuntu 22.04/24.04 o Debian 12)"
	fi
}

php_bin() {
	if command -v "php${PHP_VER}" >/dev/null 2>&1; then
		echo "php${PHP_VER}"
	else
		echo "php"
	fi
}

# ---------------------------------------------------------------------------
# Comprobaciones previas
# ---------------------------------------------------------------------------
check_environment() {
	step "Comprobando el sistema"
	detect_os
	ok "$OS_NAME"
	command -v systemctl >/dev/null || die "Se requiere systemd"
	[[ -d /run/systemd/system ]] || die "systemd no esta en ejecucion"
	local mem
	mem=$(awk '/MemTotal/ {printf "%d", $2/1024}' /proc/meminfo)
	(( mem >= 1800 )) || warn "Solo ${mem} MB de RAM: el panel necesita >= 2 GB para streaming."
	local free_gb
	free_gb=$(df -Pk / | awk 'NR==2 {printf "%d", $4/1048576}')
	(( free_gb >= 5 )) || warn "Solo ${free_gb} GB libres: se recomiendan 10 GB."
	[[ -d "$REPO_ROOT/decoded" ]] || die "No encuentro decoded/ junto al instalador"
	[[ -d "$SCRIPT_DIR/schema" ]] || die "No encuentro installer/schema/"
	[[ -f "$SCRIPT_DIR/php/functions.php" ]] || die "No encuentro installer/php/functions.php"
}

check_existing() {
	if [[ -f "$XUI_PATH/config/config.ini" && $XUI_FORCE -eq 0 ]]; then
		warn "Ya existe una instalacion en $XUI_PATH"
		if ! confirm "Reinstalar encima (se hara copia de seguridad)?"; then
			die "Cancelado por el usuario"
		fi
		XUI_FORCE=1
	fi
}

prompt_all() {
	step "Configuracion"
	if [[ $XUI_ASSUME_YES -eq 0 ]]; then
		cat <<'EOF'
Se usaran los valores entre corchetes si pulsas Enter.
EOF
	fi
	ask "Tipo de nodo (main/lb)" "$XUI_TYPE" XUI_TYPE
	ask "Directorio de instalacion" "$XUI_PATH" XUI_PATH
	ask "Puerto HTTP del panel" "$XUI_HTTP_PORT" XUI_HTTP_PORT
	ask "Dominio publico (vacio = IP)" "$XUI_DOMAIN" XUI_DOMAIN
	ask "Marca del panel" "$XUI_BRAND" XUI_BRAND
	ask "Idioma (en/es)" "$XUI_LANG" XUI_LANG
	ask "Zona horaria" "$XUI_TIMEZONE" XUI_TIMEZONE
	ask "Usuario administrador" "$XUI_ADMIN_USER" XUI_ADMIN_USER
	ask_secret "Contrasena del administrador (vacio = aleatoria)" "$XUI_ADMIN_PASS" XUI_ADMIN_PASS

	[[ -z "$XUI_ADMIN_PASS" ]] && XUI_ADMIN_PASS="$(rand 18)"
	[[ -z "$XUI_DB_PASS" ]] && XUI_DB_PASS="$(rand 32)"
	[[ -z "$XUI_REDIS_PASS" ]] && XUI_REDIS_PASS="$(rand 32)"
	[[ "$XUI_SSL" == "auto" ]] && XUI_SSL=$([[ -n "$XUI_DOMAIN" ]] && echo 1 || echo 0)

	echo
	log "  Resumen de la instalacion:"
	log "    Tipo:    $XUI_TYPE"
	log "    Ruta:    $XUI_PATH"
	log "    Panel:   http(s)://${XUI_DOMAIN:-<ip>}:$XUI_HTTP_PORT/admin"
	log "    Marca:   $XUI_BRAND"
	log "    Admin:   $XUI_ADMIN_USER"
	log "    BD:      $XUI_DB_NAME @ ${XUI_DB_USER}"
	echo
	if ! confirm "Continuar?"; then die "Cancelado por el usuario"; fi
}

# ---------------------------------------------------------------------------
# Paquetes
# ---------------------------------------------------------------------------
install_packages() {
	step "Instalando paquetes base"
	export DEBIAN_FRONTEND=noninteractive
	apt-get update -qq
	# Imprescindibles: sin ellos no se puede continuar
	local base=(ca-certificates curl gnupg lsb-release apt-transport-https unzip tar git cron procps)
	apt-get install -y -qq "${base[@]}" || die "No se pudieron instalar los paquetes base: ${base[*]}"
	ok "Paquetes base instalados"
	# Accesorios: si el repositorio no los ofrece (imagenes minimas, mirrors
	# incompletos) se avisa y se sigue; el panel funciona sin ellos.
	local extra=(psmisc htop jq ffmpeg) missing=() p
	for p in "${extra[@]}"; do
		dpkg -s "$p" >/dev/null 2>&1 && continue
		apt-get install -y -qq "$p" >/dev/null 2>&1 || missing+=("$p")
	done
	if (( ${#missing[@]} )); then
		warn "No disponibles en el repositorio: ${missing[*]}"
		warn "El panel arrancara, pero sin esos extras (ffmpeg afecta a la transcodificacion)."
	else
		ok "Accesorios instalados (${extra[*]})"
	fi
}

install_php() {
	step "Instalando PHP"
	if [[ "$OS_ID" == "ubuntu" ]]; then
		PHP_VER="8.3"
		if ! apt-cache policy "php${PHP_VER}-fpm" 2>/dev/null | grep -q 'Candidate: [0-9]'; then
			apt-get install -y -qq software-properties-common >/dev/null
			add-apt-repository -y ppa:ondrej/php >/dev/null
			apt-get update -qq
		fi
	elif [[ "$OS_ID" == "debian" ]]; then
		PHP_VER="8.2"
	fi

	apt-get install -y -qq \
		"php${PHP_VER}-cli" "php${PHP_VER}-fpm" "php${PHP_VER}-mysql" "php${PHP_VER}-curl" \
		"php${PHP_VER}-mbstring" "php${PHP_VER}-xml" "php${PHP_VER}-zip" "php${PHP_VER}-gd" \
		"php${PHP_VER}-bcmath" "php${PHP_VER}-intl" "php${PHP_VER}-redis" "php${PHP_VER}-opcache" \
		|| die "No se pudo instalar PHP ${PHP_VER}"

	# Ajustes para que el panel no dependa de allow_url_include ni de errores visibles
	local ini_dir="/etc/php/${PHP_VER}/fpm/conf.d"
	local cli_dir="/etc/php/${PHP_VER}/cli/conf.d"
	mkdir -p "$ini_dir" "$cli_dir"
	cat > /etc/php/"${PHP_VER}"/fpm/conf.d/99-xui.ini <<EOF
; XUI - ajustes del panel ($(date +%F))
memory_limit = 1024M
max_execution_time = 600
max_input_time = 300
post_max_size = 256M
upload_max_filesize = 256M
max_input_vars = 20000
date.timezone = ${XUI_TIMEZONE}
expose_php = Off
display_errors = Off
log_errors = On
error_log = /var/log/xui-php-error.log
allow_url_include = Off
session.cookie_httponly = 1
session.use_strict_mode = 1
session.gc_maxlifetime = 21600
opcache.enable = 1
opcache.memory_consumption = 256
opcache.max_accelerated_files = 20000
opcache.validate_timestamps = 1
opcache.revalidate_freq = 2
EOF
	cp /etc/php/"${PHP_VER}"/fpm/conf.d/99-xui.ini "$cli_dir/99-xui.ini"
	sed -i 's/^display_errors = Off/display_errors = Off/' "$cli_dir/99-xui.ini"
	ok "PHP ${PHP_VER} instalado"
}

install_database() {
	step "Instalando MariaDB"
	apt-get install -y -qq mariadb-server mariadb-client
	systemctl enable --now mariadb
	# Optimizaciones conservadoras segun RAM
	local mem_mb pool
	mem_mb=$(awk '/MemTotal/ {printf "%d", $2/1024}' /proc/meminfo)
	pool=$(( mem_mb / 2 ))
	(( pool < 128 )) && pool=128
	(( pool > 2048 )) && pool=2048
	cat > /etc/mysql/mariadb.conf.d/99-xui.cnf <<EOF
# XUI - parametros del panel ($(date +%F))
[mysqld]
innodb_buffer_pool_size = ${pool}M
innodb_log_file_size = 128M
innodb_flush_log_at_trx_commit = 2
innodb_flush_method = O_DIRECT
max_connections = 500
max_allowed_packet = 64M
innodb_file_per_table = 1
innodb_read_io_threads = 4
innodb_write_io_threads = 4
table_open_cache = 2048
table_definition_cache = 2048
tmp_table_size = 64M
max_heap_table_size = 64M
sql_mode = "NO_ENGINE_SUBSTITUTION"
character-set-server = utf8mb4
collation-server = utf8mb4_unicode_ci
skip-name-resolve = 1
EOF
	sed -i 's/^skip-name-resolve = 1/skip_name_resolve = 1/' /etc/mysql/mariadb.conf.d/99-xui.cnf
	systemctl restart mariadb
	ok "MariaDB listo (pool ${pool}M)"
}

install_redis() {
	step "Instalando Redis"
	apt-get install -y -qq redis-server
	cat > /etc/redis/xui.conf <<EOF
# XUI - Redis del panel ($(date +%F))
bind 127.0.0.1 ::1
port 6379
daemonize yes
supervised systemd
pidfile /run/redis/redis-server.pid
dir /var/lib/redis
logfile /var/log/redis/redis-server.log
requirepass ${XUI_REDIS_PASS}
maxmemory 512mb
maxmemory-policy allkeys-lru
save 900 1
save 300 10
appendonly no
EOF
	chown redis:redis /etc/redis/xui.conf 2>/dev/null || true
	# Conectar el servicio del paquete a nuestra configuracion SIN tocar su
	# unidad: un drop-in es equivalente y el desinstalador solo tiene que
	# borrar /etc/systemd/system/redis-server.service.d/.
	mkdir -p /etc/systemd/system/redis-server.service.d
	cat > /etc/systemd/system/redis-server.service.d/xui.conf <<'EOF'
# XUI - Redis del panel: usa /etc/redis/xui.conf (anade el drop-in)
[Service]
ExecStart=
ExecStart=/usr/bin/redis-server /etc/redis/xui.conf
EOF
	systemctl daemon-reload
	systemctl enable redis-server >/dev/null 2>&1 || true
	if systemctl restart redis-server && redis-cli -a "$XUI_REDIS_PASS" ping 2>/dev/null | grep -q PONG; then
		ok "Redis con contrasena operativo"
	else
		warn "Redis no respondio; el panel funcionara sin cache"
		sleep 2
	fi
}

install_nginx() {
	step "Instalando nginx"
	apt-get install -y -qq nginx
	mkdir -p /etc/nginx/sites-available /etc/nginx/sites-enabled
	ok "nginx instalado"
}

install_streaming() {
	step "Utilidades de streaming"
	command -v ffmpeg >/dev/null && ok "ffmpeg: $(ffmpeg -version | head -1 | cut -d' ' -f1-3)"
	if [[ "$XUI_SKIP_STREAMING" -eq 1 ]]; then
		warn "Streaming omitido (--skip-streaming)"
		return
	fi
	if ! command -v yt-dlp >/dev/null 2>&1; then
		if curl -fsSL --max-time 120 \
			https://github.com/yt-dlp/yt-dlp/releases/latest/download/yt-dlp \
			-o /usr/local/bin/yt-dlp; then
			chmod +x /usr/local/bin/yt-dlp
			ok "yt-dlp instalado ($(yt-dlp --version 2>/dev/null || echo '?'))"
		else
			warn "No se pudo descargar yt-dlp (opcional)"
		fi
	fi
	# Carpeta de binarios donde XUI espera sus herramientas
	mkdir -p "$XUI_PATH/bin/ffmpeg_bin/4.0" "$XUI_PATH/bin/ffmpeg_bin/4.3" \
		"$XUI_PATH/bin/ffmpeg_bin/4.4" "$XUI_PATH/bin/maxmind" "$XUI_PATH/bin/install"
	for v in 4.0 4.3 4.4; do
		for tool in ffmpeg ffprobe; do
			local target="$XUI_PATH/bin/ffmpeg_bin/$v/$tool"
			if [[ ! -x "$target" ]]; then
				ln -sf "$(command -v $tool)" "$target"
			fi
		done
	done
	ln -sf "$(command -v yt-dlp)" "$XUI_PATH/bin/youtube" 2>/dev/null || true
}

# ---------------------------------------------------------------------------
# Copia del codigo y ficheros de soporte
# ---------------------------------------------------------------------------
backup_existing() {
	[[ -f "$XUI_PATH/config/config.ini" ]] || return 0
	step "Copia de seguridad de la instalacion previa"
	mkdir -p "$BACKUP_DIR"
	local dest="$BACKUP_DIR/xui-$STAMP.tar.gz"
	tar -czf "$dest" -C "$(dirname "$XUI_PATH")" "$(basename "$XUI_PATH")/config" \
		--exclude='*.sock' 2>/dev/null || true
	if [[ -f "$dest" ]]; then ok "Copia guardada: $dest"; else warn "No se pudo crear la copia"; fi
}

install_files() {
	step "Copiando el codigo del panel"
	mkdir -p "$XUI_PATH"
	# Copiamos decoded/ como raiz del panel
	tar -C "$REPO_ROOT/decoded" -cf - . | tar -C "$XUI_PATH" -xf -
	ok "Codigo copiado a $XUI_PATH"

	step "Instalando componentes de soporte"
	# Clase Xui\Functions (ausente en el dump original)
	install -m 0755 -o root -g "$SERVICE_USER" "$SCRIPT_DIR/php/functions.php" "$XUI_PATH/includes/functions.php"

	# El dump lleva XUI_HOME escrito a mano en 8 ficheros. Lo sustituimos para
	# que la instalacion funcione en cualquier ruta (--path).
	if [[ "$XUI_PATH" != "/home/xui" ]]; then
		local hits
		hits=$(grep -rl "/home/xui/" "$XUI_PATH" --include='*.php' 2>/dev/null | wc -l)
		if (( hits > 0 )); then
			grep -rl "/home/xui/" "$XUI_PATH" --include='*.php' 2>/dev/null \
				| xargs -r sed -i "s#/home/xui/#${XUI_PATH}/#g"
			ok "Rutas /home/xui reescritas a ${XUI_PATH} (${hits} ficheros)"
		fi
	fi

	# Catalogos de idioma
	mkdir -p "$XUI_PATH/includes/langs"
	for f in "$SCRIPT_DIR"/lang/*.ini; do
		[[ -e "$f" ]] || continue
		install -m 0644 "$f" "$XUI_PATH/includes/langs/$(basename "$f")"
	done
	ln -sfn "$XUI_LANG.ini" "$XUI_PATH/includes/langs/active.ini" 2>/dev/null || true
	ok "Idiomas instalados (activo: $XUI_LANG)"

	# Estructura de directorios que el panel espera
	mkdir -p "$XUI_PATH"/{config,tmp,content,signals,bin,www,includes,crons,admin,player,reseller}
	mkdir -p "$XUI_PATH"/tmp/{cache,cache/streams,cache/series,cache/lines,divergence,flood,player,\
ministra,signals,logs,watch,opened_cons,crons,cidr} \
		"$XUI_PATH"/content/{streams,epg,vod,archive,created,delayed,video,playlists} \
		"$XUI_PATH"/bin/{ffmpeg_bin/4.0,ffmpeg_bin/4.3,ffmpeg_bin/4.4,maxmind,install} \
		"$XUI_PATH"/www/images/admin "$XUI_PATH"/config/backups
	ok "Estructura de directorios creada"

	# Placeholder de GeoIP (el panel lo consulta; sin fichero avisa en logs)
	if [[ ! -f "$XUI_PATH/bin/maxmind/GeoLite2.mmdb" ]]; then
		: > "$XUI_PATH/bin/maxmind/GeoLite2.mmdb"
		warn "GeoLite2.mmdb vacio: el bloqueo por pais no funcionara hasta copiar la base real."
	fi

	# Permisos
	chown -R root:"$SERVICE_USER" "$XUI_PATH"
	find "$XUI_PATH" -type d -exec chmod 0750 {} +
	find "$XUI_PATH" -type f -exec chmod 0640 {} +
	chmod -R 0770 "$XUI_PATH/tmp" "$XUI_PATH/config" "$XUI_PATH/content"
	chmod 0750 "$XUI_PATH/tools" "$XUI_PATH/status" 2>/dev/null || true
	chmod 0640 "$XUI_PATH/tools" "$XUI_PATH/status" 2>/dev/null || true
	find "$XUI_PATH" -name '*.php' -exec chmod 0640 {} +
	ok "Permisos ajustados"
}

# ---------------------------------------------------------------------------
# Base de datos
# ---------------------------------------------------------------------------
create_database() {
	step "Creando la base de datos"
	local mysql_root=""
	# Ubuntu/Debian: root por socket unix
	if mysql -u root -e 'SELECT 1' >/dev/null 2>&1; then
		mysql_root="mysql -u root"
	else
		die "No hay acceso root a MySQL por socket. Define la contrasena y reintenta."
	fi

	$mysql_root <<SQL
CREATE DATABASE IF NOT EXISTS \`${XUI_DB_NAME}\` CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE USER IF NOT EXISTS '${XUI_DB_USER}'@'localhost' IDENTIFIED BY '${XUI_DB_PASS}';
CREATE USER IF NOT EXISTS '${XUI_DB_USER}'@'127.0.0.1' IDENTIFIED BY '${XUI_DB_PASS}';
ALTER USER '${XUI_DB_USER}'@'localhost' IDENTIFIED BY '${XUI_DB_PASS}';
ALTER USER '${XUI_DB_USER}'@'127.0.0.1' IDENTIFIED BY '${XUI_DB_PASS}';
GRANT ALL PRIVILEGES ON \`${XUI_DB_NAME}\`.* TO '${XUI_DB_USER}'@'localhost';
GRANT ALL PRIVILEGES ON \`${XUI_DB_NAME}\`.* TO '${XUI_DB_USER}'@'127.0.0.1';
FLUSH PRIVILEGES;
SQL
	ok "Base de datos ${XUI_DB_NAME} y usuario ${XUI_DB_USER}"

	step "Aplicando el esquema"
	local schema_files=("$SCRIPT_DIR"/schema/*.sql)
	[[ -e "${schema_files[0]}" ]] || die "No hay ficheros de esquema en $SCRIPT_DIR/schema"
	for f in "${schema_files[@]}"; do
		mysql -u root "$XUI_DB_NAME" < "$f" || die "Fallo aplicando $(basename "$f")"
		log "    $(basename "$f") aplicado"
	done
	local tables
	tables=$(mysql -u root -N -B -e "SELECT COUNT(*) FROM information_schema.tables WHERE table_schema='${XUI_DB_NAME}';")
	ok "Esquema aplicado: ${tables} tablas"
}

seed_database() {
	step "Insertando datos iniciales"
	local ip
	ip=$(ip -4 route get 1.1.1.1 2>/dev/null | awk '{print $7; exit}')
	[[ -z "$ip" ]] && ip=$(hostname -I | awk '{print $1}')
	[[ -z "$ip" ]] && ip="127.0.0.1"

	XUI_HOME="$XUI_PATH/" \
	XUI_DB_HOST="127.0.0.1" XUI_DB_PORT="3306" XUI_DB_NAME="$XUI_DB_NAME" \
	XUI_DB_USER="$XUI_DB_USER" XUI_DB_PASS="$XUI_DB_PASS" \
	XUI_ADMIN_USER="$XUI_ADMIN_USER" XUI_ADMIN_PASS="$XUI_ADMIN_PASS" \
	XUI_BRAND="$XUI_BRAND" XUI_TIMEZONE="$XUI_TIMEZONE" XUI_SERVER_IP="$ip" \
	XUI_HTTP_PORT="$XUI_HTTP_PORT" XUI_HTTPS_PORT="$XUI_HTTPS_PORT" XUI_TYPE="$XUI_TYPE" \
	XUI_SEED_RESET="$XUI_FORCE" \
		"$(php_bin)" "$SCRIPT_DIR/php/seed.php" || die "Fallo la semilla de datos"
	ok "Usuario ${XUI_ADMIN_USER} y servidor principal creados"
	SERVER_IP="$ip"
}

# ---------------------------------------------------------------------------
# Configuracion del panel
# ---------------------------------------------------------------------------
write_config() {
	step "Escribiendo config/config.ini"
	local ini="$XUI_PATH/config/config.ini"
	umask 027
	cat > "$ini" <<EOF
; XUI 1.5.13 - configuracion generada el $(date -R)
[database]
host = "127.0.0.1"
port = 3306
dbname = "${XUI_DB_NAME}"
user = "${XUI_DB_USER}"
pass = "${XUI_DB_PASS}"

[redis]
host = "127.0.0.1"
port = 6379
pass = "${XUI_REDIS_PASS}"
db = 0

[server]
id = 1
type = "${XUI_TYPE}"
brand = "${XUI_BRAND}"
timezone = "${XUI_TIMEZONE}"
language = "${XUI_LANG}"

[paths]
home = "${XUI_PATH}/"
tmp = "${XUI_PATH}/tmp/"
logs = "${XUI_PATH}/tmp/logs/"
cache = "${XUI_PATH}/tmp/cache/"
EOF
	chown root:"$SERVICE_USER" "$ini"
	chmod 0640 "$ini"
	ok "config.ini escrito (0640 root:${SERVICE_USER})"
}

write_php_wrapper() {
	step "Configurando el arranque de PHP-FPM"
	local pool="/etc/php/${PHP_VER}/fpm/pool.d/xui.conf"
	cat > "$pool" <<EOF
; XUI - pool del panel ($(date +%F))
[xui]
user = ${SERVICE_USER}
group = ${SERVICE_USER}
listen = /run/php/xui.sock
listen.owner = ${SERVICE_USER}
listen.group = ${SERVICE_USER}
listen.mode = 0660
pm = ondemand
pm.max_children = 75
pm.process_idle_timeout = 20s
pm.max_requests = 500
request_terminate_timeout = 300
chdir = ${XUI_PATH}
catch_workers_output = yes
decorate_workers_output = no
php_admin_value[open_basedir] = ${XUI_PATH}:/tmp:/usr/share/php
php_admin_value[upload_tmp_dir] = ${XUI_PATH}/tmp
php_admin_value[sys_temp_dir] = ${XUI_PATH}/tmp
php_admin_value[error_log] = /var/log/xui-php-error.log
php_admin_flag[log_errors] = on
EOF

	# php.ini del pool: el panel asume que constants.php se carga antes de
	# cualquier script (sesiones, XUI_HOME, autoload de Xui\Functions).
	local prepend="$XUI_PATH/includes/bootstrap.php"
	cat > "$prepend" <<'PHPEOF'
<?php
/* Arranque comun del panel: carga constantes, la clase Xui\Functions y helpers. */
if (!defined('XUI_HOME')) {
	define('XUI_HOME', __DIR__ . '/../');
}
if (!class_exists('Xui\\Functions', false)) {
	require_once __DIR__ . '/functions.php';
}
if (!defined('XUI_BOOTSTRAPPED')) {
	define('XUI_BOOTSTRAPPED', 1);
	@ini_set('display_errors', '0');
	@ini_set('log_errors', '1');
	error_reporting(E_ALL & ~E_DEPRECATED & ~E_NOTICE & ~E_WARNING);
	if (PHP_SAPI !== 'cli' && session_status() === PHP_SESSION_NONE && !headers_sent()) {
		@session_start();
	}
}
PHPEOF
	chown root:"$SERVICE_USER" "$prepend"
	chmod 0640 "$prepend"

	sed -i "s#^;*auto_prepend_file.*#auto_prepend_file = ${prepend}#" /etc/php/"${PHP_VER}"/fpm/php.ini
	if ! grep -q "^auto_prepend_file" /etc/php/"${PHP_VER}"/fpm/php.ini; then
		echo "auto_prepend_file = ${prepend}" >> /etc/php/"${PHP_VER}"/fpm/php.ini
	fi
	# La CLI no usa el prepend (los crons cargan sus propias constantes)
	sed -i "s#^auto_prepend_file.*#auto_prepend_file =#; s#^;*auto_prepend_file.*#auto_prepend_file =#" \
		/etc/php/"${PHP_VER}"/cli/php.ini 2>/dev/null || true

	systemctl enable "php${PHP_VER}-fpm" >/dev/null 2>&1 || true
	if systemctl restart "php${PHP_VER}-fpm"; then
		ok "PHP-FPM con pool xui (socket /run/php/xui.sock)"
	else
		die "PHP-FPM no arranca; revisa /var/log/php${PHP_VER}-fpm.log"
	fi
}

write_nginx() {
	step "Configurando nginx"
	local domain="${XUI_DOMAIN:-_}"
	local ssl_block="" listen_ssl=""
	if [[ "$XUI_SSL" == "1" && -n "$XUI_DOMAIN" ]]; then
		listen_ssl="listen ${XUI_HTTPS_PORT} ssl http2;"
	fi
	local site="/etc/nginx/sites-available/xui"
	local zone_file="/etc/nginx/conf.d/xui-limits.conf"
	cat > "$zone_file" <<'ZEOF'
# XUI - zonas de limitacion (contexto http)
limit_req_zone $binary_remote_addr zone=xui_api:10m rate=50r/s;
limit_conn_zone $binary_remote_addr zone=xui_conn:10m;
ZEOF
	cat > "$site" <<EOF
# XUI - panel 1.5.13 ($(date +%F))
upstream xui_php {
	server unix:/run/php/xui.sock;
	keepalive 32;
}

server {
	listen ${XUI_HTTP_PORT} default_server;
	listen [::]:${XUI_HTTP_PORT} default_server;
	${listen_ssl}
	server_name ${domain};
	root ${XUI_PATH}/www;
	index init.php index.php;
	client_max_body_size 256M;

	server_tokens off;
	add_header X-Content-Type-Options nosniff always;
	add_header X-Frame-Options SAMEORIGIN always;
	add_header Referrer-Policy strict-origin-when-cross-origin always;

	real_ip_header X-Forwarded-For;
	set_real_ip_from 127.0.0.1;

	access_log /var/log/nginx/xui-access.log;
	error_log  /var/log/nginx/xui-error.log warn;

	gzip on;
	gzip_comp_level 5;
	gzip_min_length 512;
	gzip_types text/plain text/css application/json application/javascript text/xml application/xml image/svg+xml;

	# Raiz del panel: todo pasa por PHP (init.php resuelve las rutas)
	location / {
		limit_conn xui_conn 40;
		try_files \$uri \$uri/ /init.php?\$query_string;
	}

	# Interfaces del panel (admin, reseller, jugador web)
	location /admin/ {
		alias ${XUI_PATH}/admin/;
		index index.php;
		# "dashboard" -> dashboard.php (sin sufijo); si no existe, 404 controlado
		try_files \$uri \$uri/ \$uri.php =404;
		location ~ \.php\$ {
			fastcgi_pass xui_php;
			fastcgi_index index.php;
			fastcgi_param SCRIPT_FILENAME \$request_filename;
			include fastcgi_params;
			fastcgi_read_timeout 300;
		}
	}

	location /reseller/ {
		alias ${XUI_PATH}/reseller/;
		index index.php;
		try_files \$uri \$uri/ \$uri.php =404;
		location ~ \.php\$ {
			fastcgi_pass xui_php;
			fastcgi_param SCRIPT_FILENAME \$request_filename;
			include fastcgi_params;
			fastcgi_read_timeout 300;
		}
	}

	location /player/ {
		alias ${XUI_PATH}/player/;
		index index.php;
		try_files \$uri \$uri/ \$uri.php =404;
		location ~ \.php\$ {
			fastcgi_pass xui_php;
			fastcgi_param SCRIPT_FILENAME \$request_filename;
			include fastcgi_params;
			fastcgi_read_timeout 300;
		}
	}

	# Endpoints de streaming (API de clientes)
	location ~ ^/(player_api|playlist|epg|enigma2|xplugin|api)\.php\$ {
		fastcgi_pass xui_php;
		fastcgi_param SCRIPT_FILENAME \$document_root\$fastcgi_script_name;
		include fastcgi_params;
		fastcgi_read_timeout 120;
	}

	location ~ \.php\$ {
		fastcgi_pass xui_php;
		fastcgi_param SCRIPT_FILENAME \$document_root\$fastcgi_script_name;
		include fastcgi_params;
		fastcgi_read_timeout 300;
	}

	# Ficheros sensibles fuera de alcance
	location ~ /(config|includes|crons|content|signals|bin)/ { deny all; return 404; }
	location ~ /\.(git|env|htaccess|seed) { deny all; return 404; }
	# /status es un script PHP del panel (monitorizacion); no debe bloquearse.
	# /tools y /config si son internos.
	location = /tools { deny all; return 404; }

	# Recursos estaticos: www/assets se sirve directamente. Los .css/.js de las
	# interfaces tambien van por aqui (las paginas los referencian como
	# assets/css/... desde /admin, /reseller y /player).
	location /assets/ {
		alias ${XUI_PATH}/www/assets/;
		expires 7d;
		add_header Cache-Control "public";
		access_log off;
		try_files \$uri =404;
	}

	location ~* \.(css|js|png|jpg|jpeg|gif|ico|svg|woff2?|ttf|map)\$ {
		root ${XUI_PATH}/www;
		expires 7d;
		add_header Cache-Control "public";
		access_log off;
		try_files \$uri \$uri =404;
	}
}
EOF
	ln -sfn "$site" /etc/nginx/sites-enabled/xui
	rm -f /etc/nginx/sites-enabled/default
	if nginx -t; then
		systemctl enable nginx >/dev/null 2>&1 || true
		systemctl reload nginx 2>/dev/null || systemctl restart nginx
		ok "nginx configurado (${XUI_HTTP_PORT} -> /run/php/xui.sock)"
	else
		die "Configuracion de nginx invalida (ver arriba)"
	fi
}

write_firewall() {
	step "Ajustando el cortafuegos"
	if command -v ufw >/dev/null 2>&1 && ufw status 2>/dev/null | grep -qi active; then
		ufw allow "${XUI_HTTP_PORT}/tcp" >/dev/null || true
		[[ "$XUI_SSL" == "1" ]] && ufw allow "${XUI_HTTPS_PORT}/tcp" >/dev/null || true
		ok "ufw: puertos ${XUI_HTTP_PORT}${XUI_SSL:+/$XUI_HTTPS_PORT} abiertos"
	else
		log "    ufw no activo: sin cambios"
	fi
}

write_services() {
	step "Creando servicios y tareas programadas"
	# Servicio del panel: mantiene los demonios/watchers del propio XUI
	cat > /etc/systemd/system/xui.service <<EOF
[Unit]
Description=XUI panel ($XUI_BRAND)
After=network-online.target mariadb.service redis-server.service php${PHP_VER}-fpm.service nginx.service
Wants=network-online.target
Requires=mariadb.service

[Service]
Type=oneshot
RemainAfterExit=yes
User=root
WorkingDirectory=${XUI_PATH}
ExecStart=/bin/sh -c 'test -f ${XUI_PATH}/bin/daemons.sh && /bin/bash ${XUI_PATH}/bin/daemons.sh || true'
ExecReload=/bin/sh -c 'nginx -s reload; systemctl restart php${PHP_VER}-fpm'
TimeoutStartSec=60

[Install]
WantedBy=multi-user.target
EOF
	systemctl daemon-reload
	systemctl enable xui.service >/dev/null 2>&1 || true

	# Cron del panel: ejecuta los crons registrados en la tabla crontab
	cat > /etc/cron.d/xui <<EOF
# XUI - tareas del panel ($(date +%F))
SHELL=/bin/bash
PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
*/1 * * * * root cd ${XUI_PATH} && for job in activity.php servers.php stats.php streams.php watchdog.php; do test -f crons/\$job && $(php_bin) crons/\$job >/dev/null 2>&1; done
*/5 * * * * root cd ${XUI_PATH} && for job in cache_engine.php errors.php lines_logs.php streams_logs.php users.php; do test -f crons/\$job && $(php_bin) crons/\$job >/dev/null 2>&1; done
0 0 * * * root cd ${XUI_PATH} && for job in cleanup.php epg.php license.php; do test -f crons/\$job && $(php_bin) crons/\$job >/dev/null 2>&1; done
EOF
	chmod 0644 /etc/cron.d/xui
	systemctl enable cron >/dev/null 2>&1 || true
	systemctl start cron 2>/dev/null || true
	ok "xui.service y /etc/cron.d/xui creados"
}

setup_ssl() {
	[[ "$XUI_SSL" == "1" && -n "$XUI_DOMAIN" ]] || { log "    SSL omitido"; return; }
	step "Emitiendo certificado SSL para $XUI_DOMAIN"
	apt-get install -y -qq certbot python3-certbot-nginx
	if certbot --nginx -d "$XUI_DOMAIN" --non-interactive --agree-tos \
		-m "admin@${XUI_DOMAIN}" --redirect --hsts 2>&1 | tail -5; then
		systemctl enable certbot.timer >/dev/null 2>&1 || true
		ok "SSL activo para $XUI_DOMAIN"
	else
		warn "certbot fallo; el panel sigue por HTTP en el puerto ${XUI_HTTP_PORT}"
		XUI_SSL=0
	fi
}

# ---------------------------------------------------------------------------
# Verificacion
# ---------------------------------------------------------------------------
verify_install() {
	step "Verificando la instalacion"
	local php
	php="$(php_bin)"

	# 1. Sintaxis PHP del panel
	local bad=0
	while IFS= read -r -d '' f; do
		"$php" -l "$f" >/dev/null 2>&1 || { warn "Sintaxis invalida: $f"; bad=$((bad+1)); }
	done < <(find "$XUI_PATH"/{admin,includes,crons,player,reseller,www} -name '*.php' -print0)
	(( bad == 0 )) && ok "Sintaxis PHP correcta ($(find "$XUI_PATH"/{admin,includes,crons,player,reseller,www} -name '*.php' | wc -l) ficheros)"

	# 2. Conexion a la base de datos con la configuracion del panel
	if "$php" -r '
		$c = parse_ini_file($argv[1], true);
		$db = $c["database"];
		new PDO("mysql:host={$db["host"]};port={$db["port"]};dbname={$db["dbname"]}",
			$db["user"], $db["pass"]);
		echo "db-ok";' "$XUI_PATH/config/config.ini" 2>/dev/null | grep -q db-ok; then
		ok "Conexion a la base de datos correcta"
	else
		warn "No se pudo conectar a la base de datos con config.ini"
	fi

	# 3. Endpoints HTTP
	local scheme="http" port="$XUI_HTTP_PORT"
	[[ "$XUI_SSL" == "1" ]] && { scheme="https"; port="$XUI_HTTPS_PORT"; }
	local hosthdr="localhost:${port}"
	local admin_code
	admin_code=$(curl -sk -o /dev/null -w '%{http_code}' -H "Host: ${hosthdr}" \
		"${scheme}://127.0.0.1:${port}/admin/" --max-time 10 || echo 000)
	case "$admin_code" in
		200|302) ok "Panel responde en /admin/ (HTTP ${admin_code})" ;;
		000) warn "El panel no responde; revisa nginx y PHP-FPM" ;;
		*) warn "Panel en /admin/ devuelve HTTP ${admin_code}" ;;
	esac

	# 4. Servicios
	for svc in "php${PHP_VER}-fpm" nginx mariadb; do
		if systemctl is-active --quiet "$svc"; then ok "$svc activo"; else warn "$svc inactivo"; fi
	done

	# 5. Crons
	if "/bin/bash" -c "cd $XUI_PATH && $php -r 'require \"includes/functions.php\"; exit(Xui\\\\Functions::connect(null,true) ? 0 : 1);'" 2>/dev/null; then
		ok "La clase Xui\\Functions conecta con la base de datos"
	else
		warn "Xui\\Functions no pudo conectar (revisa config.ini)"
	fi
}

summary() {
	local scheme="http" port="$XUI_HTTP_PORT"
	[[ "$XUI_SSL" == "1" ]] && { scheme="https"; port="$XUI_HTTPS_PORT"; }
	step "Instalacion completada"
	cat <<EOF

  Panel:      ${scheme}://${XUI_DOMAIN:-${SERVER_IP}}:${port}/admin
  Usuario:    ${XUI_ADMIN_USER}
  Contrasena: ${XUI_ADMIN_PASS}
  Marca:      ${XUI_BRAND}  (${XUI_COLOR})
  Ruta:       ${XUI_PATH}
  Log:        ${LOG_FILE}

  Las credenciales quedan tambien en ${XUI_PATH}/config/.seed.json (0640).
  Borralo cuando las hayas guardado:

      shred -u ${XUI_PATH}/config/.seed.json

  Siguientes pasos recomendados:
    1. Configurar HTTPS (si no lo hiciste): sudo certbot --nginx -d TU_DOMINIO
    2. Copiar GeoLite2.mmdb a ${XUI_PATH}/bin/maxmind/ para bloqueo por pais
    3. Revisar Ajustes > Servidores en el panel (IP y puertos de streaming)
    4. Programar copias: Ajustes > Copias de seguridad
    5. Cambiar la marca cuando quieras:
         XUI_HOME=${XUI_PATH} XUI_BRAND="Mi Marca" XUI_COLOR="#0aa0ff" \
             php ${SCRIPT_DIR}/php/brand.php

EOF
}

# ---------------------------------------------------------------------------
# Ejecucion
# ---------------------------------------------------------------------------
# Fragmentos con funciones adicionales (assets, marca). Se cargan antes de main
# para mantener este fichero legible sin renunciar a un unico punto de entrada.
for __part in "$SCRIPT_DIR"/parts/*.sh; do
	[[ -f "$__part" ]] && source "$__part"
done

main() {
	require_root "$@"
	check_environment
	check_existing
	prompt_all

	install_packages
	install_php
	install_database
	install_redis
	install_nginx
	install_streaming
	backup_existing
	install_files
	install_assets
	create_database
	seed_database
	write_config
	apply_brand
	write_php_wrapper
	write_nginx
	write_services
	write_firewall
	verify_install
	verify_assets
	setup_ssl
	verify_install
	summary
}

main "$@"
