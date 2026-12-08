#!/usr/bin/env python3
"""
gen_schema.py - Genera el esquema SQL de XUI.ONE 1.5.13 a partir del PROPIO codigo
del panel (decoded/). No copia SQL de terceros: deduce tablas y columnas leyendo
las sentencias SQL embebidas en el codigo PHP y les asigna tipos razonables.

Salida:
    installer/schema/01-core.sql     usuarios, grupos, acceso, tickets
    installer/schema/02-streams.sql  streams, bouquets, categorias, EPG
    installer/schema/03-clients.sql  lineas, MAG, enigma2, actividad
    installer/schema/04-vod.sql      VOD, series, watch folders
    installer/schema/05-system.sql   settings, servers, crontab, logs, colas

Los datos semilla (admin, grupos, servidor, settings, crontab) los genera el
instalador (installer/lib.sh) porque dependen de la instalacion.

Uso:
    python3 tools/gen_schema.py [--code decoded] [--out installer/schema]
"""

from __future__ import annotations

import argparse
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)

# ----------------------------------------------------------------------------
# Tablas que NO son tablas reales (falsos positivos del analisis) o que solo
# usa el importador de Xtream UI (cli/migrate.php) y no queremos replicar.
# ----------------------------------------------------------------------------
IGNORE_TABLES = {
    "0", "1", "a", "an", "and", "as", "at", "all", "available", "both", "button",
    "changes", "contextmenu", "count", "cover", "current_timestamp", "data_type",
    "database", "date", "disabled", "distinct", "divergence", "epg_id", "existing",
    "from_base64", "group_id", "id", "ignore", "individual", "information_schema",
    "ip", "is", "is_mag", "json_contains", "language", "license", "mag_id", "max",
    "md5", "member_id", "min", "mode", "monitor_pid", "movie", "movie_properties",
    "movie_propeties", "multiple", "name", "noti", "once", "output_devices",
    "owner_id", "pair_id", "pid", "placeholder", "process", "proxy", "proxy_id",
    "redis_password", "relevant", "reseller", "reseller_dns", "season_num",
    "series_id", "server", "server_id", "server_ip", "server_name",
    "server_stream_id", "signal_id", "ssl", "stationid", "stream",
    "stream_display_name", "stream_icon", "stream_id", "stream_info",
    "stream_source", "sum", "t1", "t2", "the", "this", "time", "title", "tmdb_id",
    "to", "type", "user_id", "username", "uuid", "what", "which", "xui", "your",
    # Solo presentes en el importador legacy (Xtream UI / StreamCreed)
    "admin_settings", "blocked_user_agents", "categories", "epg_sources",
    "groups", "isp_addon", "member_groups", "members", "packages", "reg_users",
    "stream_categories", "stream_servers", "streaming_servers", "streams_sys",
    "transcoding_profiles", "user_output", "access_output", "database",
}

# Ficheros que no aportan esquema (importador legacy y utilidades de sistema)
SKIP_FILES = {"includes/cli/migrate.php"}

# Tablas propias del esquema de XUI (no las crea ninguna sentencia SQL porque
# se crean en el instalador). Se declaran a mano aqui para completar el esquema.
EXTRA_TABLES = {
    "access_codes": ["code", "type", "enabled", "groups", "whitelist"],
    "blocked_ips": ["ip", "notes", "date"],
    "blocked_isps": ["isp", "notes", "date"],
    "blocked_uas": ["user_agent", "notes", "date"],
    "blocked_asns": ["asn", "notes", "date"],
    "blocked_servers": ["ip", "notes", "date"],
    "blocked_user_agents": ["user_agent", "notes", "date"],
    "hmac_keys": ["key", "notes", "enabled", "date"],
    "rtmp_ips": ["ip", "notes", "date"],
    "proxies": ["proxy_ip", "proxy_port", "proxy_user", "proxy_pass", "enabled"],
    "certbot_ssl": ["domain", "cert_path", "key_path", "date"],
    "sysctl": ["name", "value"],
    "categories": ["category_type", "category_name", "cat_order", "parent_id", "is_adult"],
    "users_subreseller": ["user_id", "subreseller_id", "date"],
    "streams_types": ["type_name", "type_key", "output_key"],
    "crontab": ["filename", "time", "enabled"],
    "panel_settings": ["name", "value"],
    "devices": ["user_id", "device_key", "device_name", "ip", "date"],
}

# ----------------------------------------------------------------------------
# Ficheros -> modulo (para repartir el SQL)
# ----------------------------------------------------------------------------
MODULE_RULES = [
    ("05-system.sql", {"settings", "servers", "servers_stats", "crontab", "panel_logs",
                       "panel_stats", "login_logs", "mysql_syslog", "queue", "signals",
                       "backups", "blocked_ips", "blocked_isps", "blocked_uas",
                       "blocked_asns", "blocked_servers", "blocked_user_agents",
                       "hmac_keys", "rtmp_ips", "proxies", "proxy", "certbot_ssl",
                       "sysctl", "iptables", "binaries", "detect_restream_logs",
                       "panel_settings", "crontab_logs", "line_ips", "lines_ips"}),
    ("04-vod.sql", {"streams_series", "streams_episodes", "watch_folders", "watch_logs",
                    "watch_categories", "watch_refresh", "vod_import_logs",
                    "streams_epg", "epg_data", "epg_channels", "epg_api",
                    "epg_languages", "epg", "recordings", "ondemand_check",
                    "movie_properties", "streams_arguments"}),
    ("03-clients.sql", {"lines", "lines_activity", "lines_live", "lines_logs",
                        "lines_divergence", "mag_devices", "mag_events", "mag_claims",
                        "mag_logs", "enigma2_devices", "enigma2_actions",
                        "user_activity", "devices", "webplayer_data",
                        "users_subreseller", "users_logs", "users_credits_logs",
                        "users_packages", "users_groups", "users", "tickets",
                        "tickets_replies", "credit_logs", "client_logs", "login_logs"}),
    ("02-streams.sql", {"streams", "streams_servers", "streams_categories",
                        "streams_options", "streams_errors", "streams_logs",
                        "streams_stats", "streams_types", "streams_servers_arguments",
                        "bouquets", "categories", "series", "series_episodes",
                        "cseries", "transcoding_profiles", "lines_output"}),
]

DEFAULT_MODULE = "01-core.sql"


def assign_module(table: str) -> str:
    for module, tables in MODULE_RULES:
        if table in tables:
            return module
    return DEFAULT_MODULE


# ----------------------------------------------------------------------------
# Extraccion
# ----------------------------------------------------------------------------
SQL_START_RE = re.compile(
    r"^\s*(SELECT|INSERT|UPDATE|DELETE|REPLACE|ALTER|CREATE|TRUNCATE)\b", re.I
)
TABLE_RE = re.compile(r"(?:FROM|JOIN|INTO|UPDATE)\s+`?(\w+)`?", re.I)
IDENT_RE = re.compile(r"`(\w+)`")
KEYWORDS = {
    "select", "insert", "update", "delete", "from", "where", "and", "or", "set",
    "values", "order", "by", "group", "limit", "offset", "join", "left", "right",
    "inner", "outer", "on", "as", "in", "not", "null", "like", "between", "case",
    "when", "then", "else", "end", "desc", "asc", "distinct", "count", "sum",
    "max", "min", "avg", "if", "ifnull", "coalesce", "concat", "json_contains",
    "json_extract", "json_length", "json_unquote", "now", "interval", "day",
    "days", "month", "year", "hour", "minute", "second", "dual", "true", "false",
}


def php_sources(root: str):
    for dirpath, _dirs, files in os.walk(root):
        for name in files:
            if not (name.endswith(".php") or name in ("status", "tools")):
                continue
            path = os.path.join(dirpath, name)
            rel = os.path.relpath(path, root).replace(os.sep, "/")
            if rel in SKIP_FILES:
                continue
            yield path, rel


def collect(code_root: str):
    """Devuelve {tabla: {columnas:set, idx:set, files:set}}"""
    usage: dict[str, dict[str, set]] = {}
    for table, cols in EXTRA_TABLES.items():
        usage[table] = {"cols": set(cols), "files": {"installer"}}
    for path, rel in php_sources(code_root):
        try:
            src = open(path, encoding="utf-8", errors="ignore").read()
        except OSError:
            continue
        for match in re.finditer(r"""(?s)(["'])((?:\\.|(?!\1).)*)\1""", src):
            body = match.group(2)
            if not SQL_START_RE.match(body.strip()):
                continue
            tables = {t.lower() for t in TABLE_RE.findall(body)}
            tables = {t for t in tables if t not in IGNORE_TABLES and not t.isdigit()}
            if not tables:
                continue
            idents = {i.lower() for i in IDENT_RE.findall(body)} - KEYWORDS
            for table in tables:
                slot = usage.setdefault(table, {"cols": set(), "files": set()})
                slot["cols"] |= idents
                slot["files"].add(rel)
    return usage


# ----------------------------------------------------------------------------
# Inferencia de tipos
# ----------------------------------------------------------------------------
def sql_type(col: str) -> str:
    c = col.lower()
    if c == "id":
        return "int(11) NOT NULL AUTO_INCREMENT"
    if c in ("server_id", "stream_id", "line_id", "mag_id", "user_id", "member_id",
             "owner_id", "group_id", "category_id", "bouquet_id", "epg_id",
             "series_id", "episode_id", "proxy_id", "hmac_id", "activity_id",
             "provider_id", "pid", "parent_id", "pair_id", "signal_id",
             "device_id", "created_id", "access_code_id", "block_id", "e2_id",
             "movie_id", "channel_id", "source_id", "access_output_id"):
        return "int(11) NULL DEFAULT NULL"
    if c.endswith("_id"):
        return "int(11) NULL DEFAULT NULL"
    if c in ("status", "type", "enabled", "exp_date", "date_start", "date_end"):
        return "int(11) NULL DEFAULT NULL"
    if any(k in c for k in ("time", "date", "added", "created", "updated",
                            "expires", "last_", "_at", "_ago", "timestamp",
                            "uptime", "duration", "seconds", "minutes")):
        if "format" in c or "string" in c:
            return "varchar(64) NULL DEFAULT NULL"
        return "int(11) NULL DEFAULT NULL"
    if c in ("password", "hash", "token", "key", "secret", "salt", "session"):
        return "varchar(255) NULL DEFAULT NULL"
    if any(k in c for k in ("notes", "description", "json", "data", "args",
                            "arguments", "html", "custom", "config", "output",
                            "options", "allowed_", "bouquet", "groups", "list")):
        return "mediumtext NULL DEFAULT NULL"
    if c.startswith(("is_", "can_", "allow", "enable", "disable", "show", "hide",
                     "has_", "bypass", "save_", "use_", "force", "block", "ban",
                     "only", "require", "restrict", "auto_", "notify", "send_",
                     "debug", "legacy", "ignore")):
        return "tinyint(1) NULL DEFAULT '0'"
    if c in ("ip", "user_ip", "login_ip", "private_ip", "public_ip", "ip_address"):
        return "varchar(64) NULL DEFAULT NULL"
    if c in ("mac", "mag_mac", "e2_mac"):
        return "varchar(32) NULL DEFAULT NULL"
    if c in ("user_agent", "ua") or c.endswith("_agent"):
        return "varchar(512) NULL DEFAULT NULL"
    if c in ("url", "source", "source_url", "direct_source", "stream_source",
             "domain_name", "server_url", "epg_file", "path", "file", "filename"):
        return "varchar(1024) NULL DEFAULT NULL"
    if c in ("bytes", "total", "count", "credits", "balance", "size", "bitrate",
             "divergence", "progress", "percentage", "offset", "cpu", "mem",
             "connections", "total_clients", "max_connections"):
        return "decimal(16,4) NULL DEFAULT NULL" if c in ("credits", "balance") else "int(11) NULL DEFAULT NULL"
    if c in ("username", "email", "name", "title", "bouquet_name", "genre", "code",
             "access_code", "uuid", "device_key", "identifier", "country_code",
             "language", "lang", "stb_type", "container", "hue", "genre_id"):
        return "varchar(255) NULL DEFAULT NULL"
    if c in ("message", "error", "log", "trace", "extra"):
        return "mediumtext NULL DEFAULT NULL"
    return "varchar(512) NULL DEFAULT NULL"


def default_for(col: str) -> str:
    return "int(11) NOT NULL AUTO_INCREMENT" if col == "id" else sql_type(col)


def render_table(table: str, cols: set, indent: str = "") -> str:
    cols = sorted(cols)
    if "id" not in cols:
        cols = ["id"] + cols
    lines = []
    for col in cols:
        if col == "id":
            lines.append(f"{indent}  `id` int(11) NOT NULL AUTO_INCREMENT")
        else:
            lines.append(f"{indent}  `{col}` {sql_type(col)}")
    keys = [f"{indent}  PRIMARY KEY (`id`)"]
    for col in cols:
        if col != "id" and (col.endswith("_id") or col in ("username", "mac", "code", "uuid")):
            keys.append(f"{indent}  KEY `{col}` (`{col}`)")
    return (
        f"{indent}CREATE TABLE IF NOT EXISTS `{table}` (\n"
        + ",\n".join(lines + keys)
        + f"\n{indent}) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;\n"
    )


HEADER = """-- ===========================================================================
--  {name}  |  esquema generado por tools/gen_schema.py
-- ---------------------------------------------------------------------------
--  Tablas: {tables}
--  Derivado del codigo PHP incluido en decoded/ (Apache-2.0).
--  NO editar a mano: regenerar con `python3 tools/gen_schema.py`.
--
--  Los tipos son deliberadamente permisivos (varchar/mediumtext) para aceptar
--  cualquier dato que el panel escriba. Los indices cubren las claves ajenas
--  mas usadas.
-- ===========================================================================

SET NAMES utf8mb4;
SET FOREIGN_KEY_CHECKS = 0;
"""

FOOTER = "\nSET FOREIGN_KEY_CHECKS = 1;\n"


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--code", default=os.path.join(ROOT, "decoded"))
    parser.add_argument("--out", default=os.path.join(ROOT, "installer/schema"))
    parser.add_argument("--rerender", action="store_true",
                        help="re-renderiza el SQL a partir de los .sql existentes")
    args = parser.parse_args()

    os.makedirs(args.out, exist_ok=True)
    usage = collect(args.code)

    modules: dict[str, list[str]] = {}
    for table in sorted(usage):
        if len(usage[table]["cols"]) < 2:
            continue
        modules.setdefault(assign_module(table), []).append(table)

    total_tables, total_cols = 0, 0
    for module, tables in sorted(modules.items()):
        body = [HEADER.format(name=module, tables=", ".join(tables))]
        for table in tables:
            body.append("\n-- " + table + "\n")
            body.append(render_table(table, usage[table]["cols"]))
            total_tables += 1
            total_cols += len(usage[table]["cols"])
        body.append(FOOTER)
        with open(os.path.join(args.out, module), "w", encoding="utf-8") as fh:
            fh.write("".join(body))
        print(f"  {module:16s} {len(tables):3d} tablas")

    print(f"\nTotal: {total_tables} tablas, {total_cols} columnas -> {args.out}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
