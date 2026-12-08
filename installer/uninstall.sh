#!/usr/bin/env bash
# =============================================================================
#  XUI 1.5.13 - Desinstalador (Ubuntu 22.04 / 24.04, Debian 12)
# =============================================================================
#  Deshace lo que hizo installer/install.sh: servicios, nginx, pool de PHP-FPM,
#  cron, reglas de cortafuegos, la base de datos y el usuario de MySQL, la
#  carpeta de la instalacion y, opcionalmente, los paquetes del sistema.
#
#  Uso rapido:
#      sudo ./installer/uninstall.sh              # interactivo (pide confirmacion)
#      sudo ./installer/uninstall.sh --dry-run    # solo enseña lo que haria
#      sudo ./installer/uninstall.sh --yes        # panel y datos, sin preguntar
#      sudo ./installer/uninstall.sh --purge      # ademas, nginx/PHP-FPM/Redis
#      sudo ./installer/uninstall.sh --keep-db    # conserva base de datos y usuario
#
#  Opciones:
#      --path /home/xui      Ruta de la instalacion (por defecto /home/xui)
#      --keep-db             No borrar la base de datos ni el usuario de MySQL
#      --keep-config         No tocar nginx, PHP-FPM, cron ni Redis (solo el panel)
#      --purge               Desinstalar tambien nginx, PHP-FPM y Redis
#      --purge-mariadb       Ademas MariaDB (BORRA /var/lib/mysql: todas las bases)
#      --no-backup           No crear copia de seguridad antes de borrar
#      --backup-dir RUTA     Donde dejar la copia (por defecto /var/backups/xui)
#      --dry-run             Enseñar las acciones sin ejecutar ninguna
#      --yes                 No interactivo (acepta todo lo indicado)
#      --force               Seguir aunque no se detecte una instalacion completa
#      --help                Esta ayuda
#
#  Lo que NO toca nunca:
#      * /etc/nginx/sites-enabled/default (si el instalador lo quito, se
#        restaura desde sites-available/default cuando exista)
#      * ficheros de otros sitios, otras bases de datos, otros usuarios
#      * yt-dlp ni las bases GeoIP copiadas por el usuario

#  Salida 0 si no hubo errores, 1 si algo fallo (detalle en el log).
# =============================================================================

set -Eeuo pipefail

XUI_VERSION="1.5.13"
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd -- "$SCRIPT_DIR/.." && pwd)"
LOG_FILE="/var/log/xui-uninstall.log"

XUI_PATH="${XUI_PATH:-/home/xui}"
XUI_ASSUME_YES=0
XUI_DRY=0
XUI_PURGE=0
XUI_PURGE_MARIADB=0
XUI_KEEP_DB=0
XUI_KEEP_CONFIG=0
XUI_BACKUP=1
XUI_FORCE=0
OPENED_PORTS=()
BACKUP_DIR="/var/backups/xui"

ERRORS=0
WARNED=0
ACTIONS=()     # acciones previstas (para el resumen y --dry-run)

# ---------------------------------------------------------------------------
# Salida
# ---------------------------------------------------------------------------
if [[ -t 1 ]]; then
	RED=$'\033[31m'; GRN=$'\033[32m'; YEL=$'\033[33m'; CYA=$'\033[36m'
	B=$'\033[1m'; DIM=$'\033[2m'; NC=$'\033[0m'
else
	RED=""; GRN=""; YEL=""; CYA=""; B=""; DIM=""; NC=""
fi
log()   { printf '%s%s%s\n' "$DIM" "$*" "$NC"; }
info()  { printf '   . %s\n' "$*"; }
ok()    { printf '%s  ok %s %s\n' "$GRN" "$NC" "$*"; }
skip()  { printf '%s   - %s %s%s\n' "$DIM" "$*" "$NC" ""; }
warn()  { printf '%s  !! %s %s\n' "$YEL" "$NC" "$*" >&2; WARNED=$((WARNED+1)); }
fail()  { printf '%s  xx %s %s\n' "$RED" "$NC" "$*" >&2; ERRORS=$((ERRORS+1)); }
step()  { printf '\n%s==> %s%s\n' "$B" "$*" "$NC"; }
die()   { printf '%s[xx]%s %s\n' "$RED" "$NC" "$*" >&2; exit 1; }

on_error() {
	local line=$1 cmd=$2
	printf '\n%s[xx]%s Fallo en la linea %s: %s\n' "$RED" "$NC" "$line" "$cmd" >&2
	[[ "$LOG_FILE" != "/dev/null" ]] && \
		printf '%s    Registro completo: %s%s\n' "$DIM" "$LOG_FILE" "$NC" >&2
	exit 1
}
trap 'on_error $LINENO "$BASH_COMMAND"' ERR

LOG_TEE=0
if [[ $EUID -eq 0 ]] && mkdir -p "$(dirname "$LOG_FILE")" 2>/dev/null && { : >>"$LOG_FILE"; } 2>/dev/null; then
	exec > >(tee -a "$LOG_FILE") 2>&1
	LOG_TEE=1
else
	LOG_FILE="/dev/null"   # sin root: solo consola (require_root avisa despues)
fi

usage() { sed -n '2,35p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; exit 0; }

# ---------------------------------------------------------------------------
# Argumentos
# ---------------------------------------------------------------------------
while [[ $# -gt 0 ]]; do
	case "$1" in
		--path) XUI_PATH="${2:?falta la ruta}"; shift 2 ;;
		--keep-db) XUI_KEEP_DB=1; shift ;;
		--keep-config) XUI_KEEP_CONFIG=1; shift ;;
		--purge) XUI_PURGE=1; XUI_KEEP_PACKAGES=0; shift ;;
		--purge-mariadb) XUI_PURGE_MARIADB=1; shift ;;
		--no-backup) XUI_BACKUP=0; shift ;;
		--backup-dir) BACKUP_DIR="${2:?falta la ruta}"; shift 2 ;;
		--dry-run|-n) XUI_DRY=1; shift ;;
		--yes|-y) XUI_ASSUME_YES=1; shift ;;
		--force) XUI_FORCE=1; shift ;;
		--help|-h) usage ;;
		*) die "Opcion desconocida: $1 (usa --help)" ;;
	esac
done

[[ "$XUI_PATH" == / || "$XUI_PATH" == /home || "$XUI_PATH" == /root ]] && \
	die "Ruta insegura para borrar: $XUI_PATH. Indica la carpeta de la instalacion (--path)."
[[ "$XUI_PATH" == *..* ]] && die "Ruta no valida: $XUI_PATH"
XUI_PATH="${XUI_PATH%/}"

# ---------------------------------------------------------------------------
# Utilidades
# ---------------------------------------------------------------------------
require_root() {
	[[ $EUID -eq 0 ]] || die "Ejecuta el desinstalador como root: sudo $0 $*"
}

confirm() { # confirm <pregunta>
	[[ $XUI_ASSUME_YES -eq 1 ]] && return 0
	local ans
	read -r -p "$(printf '%s%s%s [s/N]: ' "$B" "$1" "$NC")" ans || ans=""
	[[ "$ans" =~ ^[sSyY]$ ]]
}

# run <descripcion> <comando...>  - respeta --dry-run y cuenta errores
run() {
	local desc=$1; shift
	if [[ $XUI_DRY -eq 1 ]]; then
		printf '%s   ~ %s %s%s\n' "$CYA" "$desc" "$NC" ""
		printf '%s     $ %s%s\n' "$DIM" "$*" "$NC"
		return 0
	fi
	if "$@" >/dev/null 2>&1; then
		ok "$desc"
	else
		fail "$desc"   # se anota y se continua: el resto del plan sigue siendo valido
	fi
	return 0
}

# remove_file <ruta> <descripcion>
remove_file() {
	local target=$1 desc=${2:-$1}
	[[ -e "$target" || -L "$target" ]] || { skip "no existe: $target"; return 0; }
	run "$desc" rm -f -- "$target"
}

# remove_tree <ruta> <descripcion>
remove_tree() {
	local target=$1 desc=${2:-$1}
	[[ -d "$target" ]] || { skip "no existe: $target"; return 0; }
	run "$desc" rm -rf -- "$target"
}

# safe <funcion>: ejecuta un paso tolerando fallos (sin disparar el trap ERR)
safe() {
	set +e
	trap - ERR
	"$@"
	local rc=$?
	trap 'on_error $LINENO "$BASH_COMMAND"' ERR
	set -e
	return $rc
}

svc() { # svc <accion> <unidad>
	systemctl "$1" "$2" >/dev/null 2>&1 || true
}

# ---------------------------------------------------------------------------
# Deteccion de la instalacion
# ---------------------------------------------------------------------------
PHP_VER=""
detect() {
	step "Detectando la instalacion en $XUI_PATH"
	local found=0

	if [[ -d "$XUI_PATH" ]]; then
		ok "carpeta del panel: $XUI_PATH"
		found=$((found+1))
	else
		warn "no existe $XUI_PATH (¿otra ruta? usa --path)"
	fi

	if [[ -f "$XUI_PATH/config/config.ini" ]]; then
		ok "config/config.ini encontrado"
		DB_NAME=$(sed -n 's/^dbname *= *"\{0,1\}\([^"]*\)"\{0,1\}.*/\1/p' "$XUI_PATH/config/config.ini" 2>/dev/null | head -1)
		DB_USER=$(sed -n 's/^user *= *"\{0,1\}\([^"]*\)"\{0,1\}.*/\1/p' "$XUI_PATH/config/config.ini" 2>/dev/null | head -1)
		[[ -n "${DB_NAME:-}" ]] && info "base de datos: $DB_NAME (usuario ${DB_USER:-?})"
	else
		skip "sin config/config.ini (se conservara la base de datos si la hay)"
	fi

	if [[ -f /etc/nginx/sites-available/xui ]]; then
		ok "vhost de nginx: /etc/nginx/sites-available/xui"
		found=$((found+1))
	else
		skip "sin vhost de nginx"
	fi

	if [[ -f /etc/systemd/system/xui.service ]]; then
		ok "servicio xui.service"
		found=$((found+1))
	else
		skip "sin xui.service"
	fi

	if [[ -f /etc/cron.d/xui ]]; then
		ok "cron: /etc/cron.d/xui"
	fi

	# version de PHP usada por el pool del panel
	if [[ -f /etc/php/*/fpm/pool.d/xui.conf ]] 2>/dev/null; then
		PHP_VER=$(ls -d /etc/php/*/fpm/pool.d/xui.conf 2>/dev/null | head -1 | cut -d/ -f4)
		[[ -n "$PHP_VER" ]] && info "PHP: $PHP_VER (pool xui)"
	fi

	if (( found == 0 )) && [[ $XUI_FORCE -eq 0 ]]; then
		printf '\n'
		warn "No parece haber una instalacion de XUI en $XUI_PATH."
		warn "Si estas seguro, repite con --force o indica otra ruta con --path."
		[[ $XUI_DRY -eq 1 ]] || die "Nada que desinstalar."
	fi
}

# ---------------------------------------------------------------------------
# Plan
# ---------------------------------------------------------------------------
plan() {
	step "Resumen de lo que se va a hacer"
	ACTIONS=(
		"parar y deshabilitar xui.service"
		"borrar /etc/systemd/system/xui.service"
		"quitar el vhost de nginx y su enlace (se restaura el sitio por defecto)"
		"borrar /etc/nginx/conf.d/xui-limits.conf"
		"quitar el pool de PHP-FPM y sus ajustes 99-xui.ini"
		"borrar /etc/cron.d/xui"
		"quitar el drop-in de Redis y restaurar el servicio original"
		"cerrar con ufw los puertos que abrio el panel"
	)
	[[ $XUI_KEEP_CONFIG -eq 1 ]] && ACTIONS+=("(nginx, PHP-FPM, cron y Redis: CONSERVADOS por --keep-config)")
	if [[ $XUI_KEEP_DB -eq 0 ]]; then
		ACTIONS+=("borrar la base de datos ${DB_NAME:-del panel} y su usuario ${DB_USER:-de MySQL}")
	else
		ACTIONS+=("(base de datos: CONSERVADA por --keep-db)")
	fi
	if [[ $XUI_BACKUP -eq 1 ]]; then
		ACTIONS+=("copia de seguridad en $BACKUP_DIR antes de borrar")
	fi
	ACTIONS+=("borrar la carpeta $XUI_PATH")
	if [[ $XUI_PURGE -eq 1 ]]; then
		ACTIONS+=("desinstalar paquetes: nginx, php*-fpm, redis-server")
		[[ $XUI_PURGE_MARIADB -eq 1 ]] && ACTIONS+=("desinstalar MariaDB (BORRA /var/lib/mysql)")
	else
		ACTIONS+=("(paquetes del sistema: CONSERVADOS; usa --purge para quitarlos)")
	fi

	local a
	for a in "${ACTIONS[@]}"; do printf '   - %s\n' "$a"; done
	echo
	log "  Log: $LOG_FILE"
}

# ---------------------------------------------------------------------------
# Pasos
# ---------------------------------------------------------------------------
backup() {
	[[ $XUI_BACKUP -eq 1 ]] || { skip "copia omitida (--no-backup)"; return 0; }
	step "Copia de seguridad"
	local stamp dest
	stamp=$(date +%Y%m%d-%H%M%S)
	dest="$BACKUP_DIR/xui-uninstall-$stamp.tar.gz"
	if [[ $XUI_DRY -eq 1 ]]; then
		printf '%s   ~ copia en %s %s\n' "$CYA" "$dest" "$NC"
		return 0
	fi
	mkdir -p "$BACKUP_DIR"
	# Datos que duelen: configuracion del panel y base de datos
	local items=()
	[[ -d "$XUI_PATH/config" ]] && items+=(-C "$XUI_PATH" config)
	[[ -d "$XUI_PATH/content" ]] && items+=(-C "$XUI_PATH" content)
	if ((${#items[@]})); then
		if tar -czf "$dest" "${items[@]}" 2>/dev/null; then
			ok "config y content en $dest"
		else
			warn "no se pudo crear la copia de los datos (se continua)"
		fi
	fi
	# Volcado SQL si hay base de datos (independiente de --keep-db)
	if [[ -n "${DB_NAME:-}" ]] && command -v mysqldump >/dev/null 2>&1; then
		if (umask 077; mysqldump --single-transaction --routines --triggers "$DB_NAME" \
				>"$BACKUP_DIR/xui-db-$stamp.sql" 2>/dev/null); then
			ok "base de datos en $BACKUP_DIR/xui-db-$stamp.sql"
		else
			warn "no se pudo volcar la base de datos (¿clave root?)"
		fi
	fi
	[[ -d "$BACKUP_DIR" ]] && info "copia conservada: no la borra este script"
}

stop_services() {
	step "Servicios"
	if systemctl list-unit-files xui.service >/dev/null 2>&1; then
		if [[ $XUI_DRY -eq 1 ]]; then
			printf '%s   ~ parar y deshabilitar xui.service %s\n' "$CYA" "$NC"
		else
			svc stop xui.service; svc disable xui.service
			ok "xui.service parado y deshabilitado"
		fi
	else
		skip "xui.service no esta instalado"
	fi
	remove_file /etc/systemd/system/xui.service "unidad xui.service borrada"
	[[ $XUI_DRY -eq 1 ]] || systemctl daemon-reload >/dev/null 2>&1 || true
}

nginx_site() {
	step "nginx"
	if [[ $XUI_KEEP_CONFIG -eq 1 ]]; then skip "conservado por --keep-config"; return 0; fi
	# Puertos que abrio el instalador: se leen del vhost antes de borrarlo
	local vhost=/etc/nginx/sites-available/xui
	if [[ -f "$vhost" ]]; then
		mapfile -t OPENED_PORTS < <(grep -oE '^[[:space:]]*listen[[:space:]]+([0-9]+)' "$vhost" \
			| grep -oE '[0-9]+' | sort -u)
	fi
	remove_file /etc/nginx/sites-enabled/xui "enlace sites-enabled/xui quitado"
	remove_file /etc/nginx/sites-available/xui "vhost sites-available/xui borrado"
	remove_file /etc/nginx/conf.d/xui-limits.conf "zonas de limitacion borradas"
	# El instalador elimino sites-enabled/default: se restaura lo antes posible
	# para no dejar nginx sirviendo un 404 vacio en el puerto 80.
	if [[ -f /etc/nginx/sites-available/default && ! -e /etc/nginx/sites-enabled/default ]]; then
		run "sitio por defecto restaurado" ln -sfn /etc/nginx/sites-available/default /etc/nginx/sites-enabled/default
	fi
	if command -v nginx >/dev/null 2>&1; then
		if [[ $XUI_DRY -eq 1 ]]; then
			printf '%s   ~ nginx -t && recargar nginx %s\n' "$CYA" "$NC"
		elif nginx -t >/dev/null 2>&1; then
			svc reload nginx
			ok "nginx recargado"
		else
			warn "nginx -t falla tras el borrado: revisa /etc/nginx (no se recarga)"
		fi
	fi
}

php_pool() {
	step "PHP-FPM"
	if [[ $XUI_KEEP_CONFIG -eq 1 ]]; then skip "conservado por --keep-config"; return 0; fi
	local pool
	for pool in /etc/php/*/fpm/pool.d/xui.conf; do
		[[ -e "$pool" ]] || continue
		remove_file "$pool" "pool borrado: $pool"
	done
	local ini
	for ini in /etc/php/*/fpm/conf.d/99-xui.ini /etc/php/*/cli/conf.d/99-xui.ini; do
		[[ -e "$ini" ]] || continue
		remove_file "$ini" "ajustes borrados: $ini"
	done
	if [[ -n "$PHP_VER" ]]; then
		if [[ $XUI_DRY -eq 1 ]]; then
			printf '%s   ~ reiniciar php%s-fpm %s\n' "$CYA" "$PHP_VER" "$NC"
		elif systemctl is-active "php${PHP_VER}-fpm" >/dev/null 2>&1; then
			svc restart "php${PHP_VER}-fpm"
			ok "php${PHP_VER}-fpm reiniciado sin el pool xui"
		fi
	fi
	remove_file /var/log/xui-php-error.log "log de errores de PHP borrado"
}

cron_jobs() {
	step "Tareas programadas"
	if [[ $XUI_KEEP_CONFIG -eq 1 ]]; then skip "conservado por --keep-config"; return 0; fi
	remove_file /etc/cron.d/xui "cron del panel borrado"
}

redis_dropin() {
	step "Redis"
	if [[ $XUI_KEEP_CONFIG -eq 1 ]]; then skip "conservado por --keep-config"; return 0; fi
	local d=/etc/systemd/system/redis-server.service.d
	if [[ -f "$d/xui.conf" ]]; then
		remove_file "$d/xui.conf" "drop-in de Redis borrado"
		[[ $XUI_DRY -eq 1 ]] || rmdir "$d" 2>/dev/null || true
		remove_file /etc/redis/xui.conf "config /etc/redis/xui.conf borrada"
		if [[ $XUI_DRY -eq 1 ]]; then
			printf '%s   ~ restaurar redis-server con su configuracion original %s\n' "$CYA" "$NC"
		else
			systemctl daemon-reload >/dev/null 2>&1 || true
			svc restart redis-server
			ok "redis-server restaurado a su configuracion original"
		fi
	else
		skip "Redis no estaba modificado"
	fi
}

firewall() {
	step "Cortafuegos"
	if command -v ufw >/dev/null 2>&1 && ufw status 2>/dev/null | grep -qi active; then
		local ports=("${OPENED_PORTS[@]}") p
		((${#ports[@]})) || ports=(80 443)   # sin vhost: los puertos por defecto
		for p in "${ports[@]}"; do
			[[ "$p" =~ ^[0-9]+$ ]] || continue
			if [[ $XUI_DRY -eq 1 ]]; then
				printf '%s   ~ ufw delete allow %s/tcp %s\n' "$CYA" "$p" "$NC"
			else
				ufw delete allow "$p/tcp" >/dev/null 2>&1 || true
			fi
		done
		ok "reglas de ufw de los puertos ${ports[*]} retiradas (si existian)"
	else
		skip "ufw no activo"
	fi
}

database() {
	step "Base de datos"
	if [[ $XUI_KEEP_DB -eq 1 ]]; then
		skip "conservada por --keep-db"
		return 0
	fi
	if [[ -z "${DB_NAME:-}" || -z "${DB_USER:-}" ]]; then
		skip "sin datos de conexion en config.ini: no se toca ninguna base"
		return 0
	fi
	if [[ "$DB_NAME" == "mysql" || "$DB_NAME" == "information_schema" \
		|| "$DB_NAME" == "performance_schema" || "$DB_NAME" == "sys" ]]; then
		warn "nombre de base de datos del sistema ($DB_NAME): no se borra"
		return 0
	fi
	if [[ ! "$DB_NAME" =~ ^[A-Za-z0-9_$]+$ ]]; then
		warn "nombre de base no valido en config.ini ($DB_NAME): no se borra"
		return 0
	fi
	if ! command -v mysql >/dev/null 2>&1; then
		skip "cliente mysql no instalado: la base se queda"
		return 0
	fi
	if ! mysql -u root -e 'SELECT 1' >/dev/null 2>&1; then
		warn "sin acceso root a MySQL: la base $DB_NAME se conserva"
		return 0
	fi
	if [[ $XUI_DRY -eq 1 ]]; then
		printf '%s   ~ DROP DATABASE %s; DROP USER %s %s\n' "$CYA" "$DB_NAME" "$DB_USER" "$NC"
		return 0
	fi
	if mysql -u root -e "DROP DATABASE IF EXISTS \`${DB_NAME}\`;" 2>/dev/null; then
		ok "base de datos ${DB_NAME} borrada"
	else
		fail "no se pudo borrar la base de datos ${DB_NAME}"
	fi
	# El usuario podria ser de otra instalacion: solo se borra si es 'xui' o si
	# no tiene privilegios sobre ninguna otra base.
	if [[ "$DB_USER" == "xui" ]]; then
		mysql -u root -e "DROP USER IF EXISTS '${DB_USER}'@'localhost'; DROP USER IF EXISTS '${DB_USER}'@'127.0.0.1';" 2>/dev/null \
			&& ok "usuario ${DB_USER} borrado" \
			|| fail "no se pudo borrar el usuario ${DB_USER}"
	else
		skip "usuario ${DB_USER} conservado (no es 'xui': puede ser compartido)"
	fi
}

files() {
	step "Ficheros de la instalacion"
	[[ -d "$XUI_PATH" ]] || { skip "$XUI_PATH no existe"; return 0; }
	local size files
	size=$(du -sh "$XUI_PATH" 2>/dev/null | cut -f1)
	files=$(find "$XUI_PATH" -type f 2>/dev/null | wc -l)
	if [[ $XUI_DRY -eq 1 ]]; then
		printf '%s   ~ rm -rf %s (%s, %s ficheros) %s\n' "$CYA" "$XUI_PATH" "$size" "$files" "$NC"
		return 0
	fi
	if rm -rf -- "$XUI_PATH"; then
		ok "borrados $XUI_PATH ($size, $files ficheros)"
	else
		fail "no se pudo borrar $XUI_PATH (¿procesos abiertos? prueba: fuser -vm $XUI_PATH)"
	fi
}

packages() {
	step "Paquetes del sistema"
	if [[ $XUI_PURGE -eq 0 ]]; then
		skip "conservados (usa --purge para desinstalarlos)"
		return 0
	fi
	# mariadb-server solo con --purge-mariadb: apt purge borra /var/lib/mysql
	# (todas las bases del servidor, no solo las de este panel).
	local pkgs=(nginx redis-server) p installed=()
	if [[ $XUI_PURGE_MARIADB -eq 1 ]]; then
		pkgs+=(mariadb-server mariadb-client)
	else
		warn "mariadb-server se conserva; para quitarlo: --purge-mariadb (BORRA TODAS las bases)"
	fi
	for p in "${pkgs[@]}"; do
		dpkg -s "$p" >/dev/null 2>&1 && installed+=("$p")
	done
	# PHP: solo las versiones que uso el instalador
	local pv
	for pv in /etc/php/*/; do
		[[ -d "$pv" ]] || continue
		local v; v=$(basename "$pv")
		dpkg -s "php${v}-fpm" >/dev/null 2>&1 && installed+=("php${v}-fpm")
	done
	if ((${#installed[@]} == 0)); then
		skip "no hay paquetes del instalador instalados"
		return 0
	fi
	warn "Se van a desinstalar: ${installed[*]}"
	warn "MariaDB: --purge de apt elimina TAMBIEN /var/lib/mysql (todas las bases)."
	if ! confirm "¿Desinstalar estos paquetes?"; then
		skip "cancelado por el usuario: los paquetes se quedan"
		return 0
	fi
	if [[ $XUI_DRY -eq 1 ]]; then
		printf '%s   ~ apt-get purge -y %s %s\n' "$CYA" "${installed[*]}" "$NC"
		return 0
	fi
	DEBIAN_FRONTEND=noninteractive apt-get purge -y -qq "${installed[@]}" >/dev/null 2>&1 \
		&& ok "paquetes desinstalados" \
		|| fail "apt-get purge fallo (ver $LOG_FILE)"
	DEBIAN_FRONTEND=noninteractive apt-get autoremove -y -qq >/dev/null 2>&1 || true
}

# ---------------------------------------------------------------------------
# Programa principal
# ---------------------------------------------------------------------------
main() {
	local t0=$SECONDS
	trap 'on_error $LINENO "$BASH_COMMAND"' ERR
	printf '%s\n' '============================================================================='
	printf ' XUI %s - Desinstalador\n' "$XUI_VERSION"
	printf '%s\n' '============================================================================='

	require_root "$@"

	[[ -r /etc/os-release ]] || die "No se puede leer /etc/os-release"
	# shellcheck disable=SC1091
	. /etc/os-release
	info "$PRETTY_NAME"

	detect
	plan

	echo
	if [[ $XUI_DRY -eq 1 ]]; then
		warn "MODO SIMULACION: no se borra nada (--dry-run)"
	else
		if ! confirm "¿Desinstalar XUI de $XUI_PATH?"; then
			die "Cancelado por el usuario. No se ha tocado nada."
		fi
		if [[ $XUI_BACKUP -eq 1 ]]; then
			backup
		fi
	fi

	# Cada paso se aisla: si uno falla se anota y el resto continua.
	# (Sin subshell: los pasos comparten variables como OPENED_PORTS.)
	for __paso in stop_services nginx_site php_pool cron_jobs redis_dropin \
			firewall database files packages; do
		safe "$__paso"
	done

	local mins=$(( (SECONDS - t0) / 60 ))
	step "Resultado"
	if (( ERRORS == 0 )); then
		if [[ $XUI_DRY -eq 1 ]]; then
			ok "Simulacion correcta: nada se ha modificado."
		else
			ok "Desinstalacion completada en ${mins}m$(( (SECONDS - t0) % 60 ))s."
			(( WARNED > 0 )) && info "${WARNED} avisos: revisalos arriba."
		fi
	else
		warn "${ERRORS} pasos fallaron. Detalle en $LOG_FILE"
		[[ $LOG_TEE -eq 1 ]] && info "Repite el script: es idempotente y continuara donde fallo."
	fi
	[[ "$LOG_FILE" != "/dev/null" ]] && log "  Log: $LOG_FILE"
	if (( ERRORS == 0 )); then exit 0; else exit 1; fi
}

main "$@"
