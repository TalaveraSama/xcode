#!/usr/bin/env python3
"""
gen_lang.py - Genera los catalogos de idioma que el panel espera en
includes/langs/<locale>.ini (el dump original no los incluye y sin ellos la
interfaz muestra claves vacias o avisos).

Las claves se extraen del propio codigo ($_['clave']). Los textos en ingles se
construyen a partir de la clave; el castellano usa un diccionario curado para
las cadenas visibles y cae al ingles en el resto.

Uso:
    python3 tools/gen_lang.py [--code decoded] [--out installer/lang]
"""

from __future__ import annotations

import argparse
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)

KEY_RE = re.compile(r"""\$_\s*\[\s*['"]([A-Za-z0-9_]+)['"]\s*\]""")

# Traducciones curadas (interfaz visible). El resto se genera del nombre.
ES = {
    "login": "Usuario", "password": "Contrasena", "username": "Nombre de usuario",
    "logout": "Salir", "dashboard": "Panel", "settings": "Ajustes", "server": "Servidor",
    "servers": "Servidores", "stream": "Canal", "streams": "Canales", "movie": "Pelicula",
    "movies": "Peliculas", "series": "Series", "episode": "Episodio", "episodes": "Episodios",
    "radio": "Radio", "radios": "Radios", "line": "Linea", "lines": "Lineas",
    "user": "Usuario", "users": "Usuarios", "group": "Grupo", "groups": "Grupos",
    "bouquet": "Bouquet", "bouquets": "Bouquets", "category": "Categoria",
    "categories": "Categorias", "all_categories": "Todas las categorias",
    "mag_device": "Dispositivo MAG", "mag_devices": "Dispositivos MAG",
    "enigma_device": "Dispositivo Enigma", "enigma_devices": "Dispositivos Enigma",
    "epg": "Guia EPG", "epgs": "Guias EPG", "epg_name": "Nombre de la guia",
    "ticket": "Ticket", "tickets": "Tickets", "package": "Paquete", "packages": "Paquetes",
    "provider": "Proveedor", "providers": "Proveedores", "trial": "Prueba",
    "status": "Estado", "online": "En linea", "offline": "Desconectado",
    "active": "Activo", "enabled": "Activado", "disabled": "Desactivado",
    "expired": "Caducado", "expiration": "Caducidad", "date": "Fecha",
    "date_start": "Fecha de inicio", "date_end": "Fecha de fin", "time": "Hora",
    "ip": "IP", "ip_address": "Direccion IP", "port": "Puerto",
    "mac_address": "Direccion MAC", "owner": "Propietario", "reseller": "Revendedor",
    "is_admin": "Administrador", "is_reseller": "Revendedor",
    "add": "Anadir", "edit": "Editar", "delete": "Eliminar", "save": "Guardar",
    "save_changes": "Guardar cambios", "cancel": "Cancelar", "close": "Cerrar",
    "search": "Buscar", "filter": "Filtrar", "filter_results": "Filtrar resultados",
    "no_filter": "Sin filtro", "all": "Todos", "select_all": "Seleccionar todo",
    "deselect_all": "Deseleccionar todo", "refresh": "Actualizar", "reload": "Recargar",
    "loading": "Cargando", "please_wait": "Espera por favor", "ready": "Listo",
    "error": "Error", "error_occured": "Ha ocurrido un error",
    "no_results_found": "Sin resultados", "next": "Siguiente", "prev": "Anterior",
    "previous": "Anterior", "details": "Detalles", "information": "Informacion",
    "name": "Nombre", "type": "Tipo", "output": "Salida", "size": "Tamano",
    "actions": "Acciones", "clear": "Limpiar", "clear_confirm": "Confirmar limpieza",
    "notes": "Notas", "reason": "Motivo", "message": "Mensaje", "email_address": "Correo",
    "created": "Creado", "uptime": "Tiempo activo", "connections": "Conexiones",
    "live_connections": "Conexiones en vivo", "clients": "Clientes",
    "manage_users": "Gestionar usuarios", "manage_lines": "Gestionar lineas",
    "manage_mag_devices": "Gestionar dispositivos MAG",
    "manage_enigma_devices": "Gestionar dispositivos Enigma",
    "search_streams": "Buscar canales", "search_movies": "Buscar peliculas",
    "search_user": "Buscar usuario", "search_logs": "Buscar en registros",
    "search_episodes": "Buscar episodios", "search_devices": "Buscar dispositivos",
    "a_to_z": "A-Z", "plot": "Sinopsis", "rating": "Valoracion", "runtime": "Duracion",
    "genres": "Generos", "director": "Director", "release_date": "Fecha de estreno",
    "season": "Temporada", "seasons": "Temporadas", "series_name": "Nombre de la serie",
    "category_name": "Nombre de la categoria", "stream_name": "Nombre del canal",
    "direct_source": "Origen directo", "target_container": "Contenedor de destino",
    "transcoding_profile": "Perfil de transcodificacion",
    "transcoding_disabled": "Transcodificacion desactivada",
    "create_symlink": "Crear enlace simbolico", "toggle_page": "Cambiar pagina",
    "device_delete_confirm": "Confirmar eliminacion del dispositivo",
    "mass_delete": "Eliminacion masiva", "mass_edit_info": "Edicion masiva",
    "process_monitor": "Monitor de procesos", "quick_tools": "Herramientas rapidas",
    "backups": "Copias de seguridad", "cache": "Cache", "queue": "Cola",
    "login_logs": "Registros de acceso", "panel_logs": "Registros del panel",
    "client_logs": "Registros de clientes", "user_logs": "Registros de usuarios",
    "credit_logs": "Movimientos de credito", "restream_logs": "Registros de restream",
    "login_message_1": "Usuario o contrasena incorrectos.",
    "login_message_2": "Demasiados intentos. Intentalo mas tarde.",
    "login_message_3": "Tu cuenta esta desactivada.",
    "login_message_4": "Debes introducir un usuario y una contrasena.",
    "login_message_5": "No tienes permisos de administrador.",
    "welcome": "Bienvenido", "you_are_logged_in": "Has iniciado sesion",
    "total_users": "Total de usuarios", "active_connections": "Conexiones activas",
    "free_disk_space": "Espacio libre", "total_disk_space": "Espacio total",
    "cpu": "CPU", "memory": "Memoria", "network": "Red",
}


def english(key: str) -> str:
    custom = {
        "dns": "DNS", "epg": "EPG", "mag": "MAG", "m3u": "M3U", "rtmp": "RTMP",
        "iptv": "IPTV", "api": "API", "ip": "IP", "mac_address": "MAC Address",
        "is_admin": "Administrator", "is_reseller": "Reseller", "vod": "VOD",
        "tmdb": "TMDb", "epgs": "EPG Guides", "id": "ID", "url": "URL", "ua": "User Agent",
        "user_agent": "User Agent", "stb": "STB", "hls": "HLS", "ts": "TS",
        "a_to_z": "A to Z", "xtream": "Xtream", "hmac": "HMAC", "asn": "ASN",
        "isp": "ISP", "isps": "ISPs", "asns": "ASNs", "p2p": "P2P", "ffmpeg": "FFmpeg",
    }
    if key in custom:
        return custom[key]
    words = key.replace("_", " ")
    if key.endswith("_2") or key.endswith("_3") or key.endswith("_4"):
        words = words.rstrip(" 23456789")
    return words[:1].upper() + words[1:]


def ini_escape(value: str) -> str:
    """Los valores se escriben entre comillas dobles: escapamos lo necesario."""
    value = value.replace("\\", "\\\\").replace('"', '\\"')
    value = value.replace("\r", " ").replace("\n", " ")
    return f'"{value}"'


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--code", default=os.path.join(ROOT, "decoded"))
    ap.add_argument("--out", default=os.path.join(ROOT, "installer/lang"))
    args = ap.parse_args()

    keys: set[str] = set()
    for dirpath, _dirs, files in os.walk(args.code):
        for name in files:
            if not name.endswith(".php"):
                continue
            try:
                src = open(os.path.join(dirpath, name), encoding="utf-8", errors="ignore").read()
            except OSError:
                continue
            keys.update(KEY_RE.findall(src))

    os.makedirs(args.out, exist_ok=True)
    for locale, table in (("en", None), ("es", ES)):
        lines = [
            f"; Catalogo {locale} generado por tools/gen_lang.py",
            "; El panel lo carga con parse_ini_file(); no editar a mano el orden.",
            "",
        ]
        for key in sorted(keys):
            value = (table or {}).get(key) or english(key)
            lines.append(f"{key} = {ini_escape(value)}")
        path = os.path.join(args.out, f"{locale}.ini")
        with open(path, "w", encoding="utf-8") as fh:
            fh.write("\n".join(lines) + "\n")
        print(f"  {path}: {len(keys)} claves")

    # Verificacion de parseo con la sintaxis ini de PHP (claves entre corchetes
    # o con caracteres especiales romperian parse_ini_file).
    bad = [k for k in keys if not re.fullmatch(r"[A-Za-z0-9_]+", k)]
    if bad:
        print("  AVISO: claves no validas para parse_ini_file:", bad[:10])
    return 0


if __name__ == "__main__":
    sys.exit(main())
