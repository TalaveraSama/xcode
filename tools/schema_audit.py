#!/usr/bin/env python3
"""
schema_audit.py - Auditoria de compatibilidad de esquema para XUI.ONE 1.5.13 decoded.

El panel lee y escribe columnas en muchas tablas. Este script:

  1. Extrae del codigo PHP (decoded/) todas las tablas y columnas SQL usadas.
  2. Parsea un esquema base (installer/schema/xcvm-base.sql, derivado de XC_VM).
  3. Reporta tablas faltantes, columnas faltantes y columnas huerfanas.

Uso:
    python3 tools/schema_audit.py [--base installer/schema/xcvm-base.sql]
                                  [--code decoded]
                                  [--json out.json]
"""

from __future__ import annotations

import argparse
import json
import os
import re
import sys
from collections import defaultdict

# --------------------------------------------------------------------------
# 1. Parseo del esquema base
# --------------------------------------------------------------------------

CREATE_RE = re.compile(
    r"CREATE\s+TABLE(?:\s+IF\s+NOT\s+EXISTS)?\s+`?(\w+)`?\s*\((.*?)\n\)\s*ENGINE",
    re.IGNORECASE | re.DOTALL,
)
COL_RE = re.compile(r"^\s*`(\w+)`\s+([A-Za-z]+)", re.MULTILINE)


def parse_schema(path: str) -> dict[str, dict[str, str]]:
    # Acepta un fichero .sql o un directorio con los fragmentos numerados
    if os.path.isdir(path):
        sql = "\n".join(
            open(os.path.join(path, name), encoding="utf-8", errors="ignore").read()
            for name in sorted(os.listdir(path)) if name.endswith(".sql")
        )
    else:
        with open(path, encoding="utf-8", errors="ignore") as fh:
            sql = fh.read()
    tables: dict[str, dict[str, str]] = {}
    for match in CREATE_RE.finditer(sql):
        table = match.group(1).lower()
        cols = {}
        for col, ctype in COL_RE.findall(match.group(2)):
            cols[col.lower()] = ctype.upper()
        tables[table] = cols
    return tables


# --------------------------------------------------------------------------
# 2. Extraccion de uso desde el codigo
# --------------------------------------------------------------------------

# Tablas del motor MySQL y palabras SQL que el analizador confunde con tablas
SYSTEM_TABLES = {
    "information_schema", "mysql", "performance_schema", "sys",
    "current_timestamp", "ignore", "dual", "xui",
}
# Tablas de instalaciones antiguas que el propio panel migra (includes/cli/migrate.php)
LEGACY_TABLES = {
    "access_output", "admin_settings", "epg_sources", "groups", "isp_addon",
    "lines_output", "member_groups", "members", "output_devices", "packages",
    "reg_users", "stream_categories", "stream_servers", "streaming_servers",
    "streams_sys", "transcoding_profiles", "user_output",
}

SQL_START_RE = re.compile(
    r"^\s*(SELECT|INSERT|UPDATE|DELETE|REPLACE|ALTER|CREATE|TRUNCATE|SHOW|DROP)\b",
    re.IGNORECASE,
)
TABLE_IN_SQL_RE = re.compile(
    r"(?:FROM|JOIN|INTO|UPDATE)\s+`?(\w+)`?", re.IGNORECASE
)
IDENT_RE = re.compile(r"`(\w+)`")

# Palabras que aparecen entre backticks y no son columnas
SQL_KEYWORDS = {
    "select", "insert", "update", "delete", "from", "where", "and", "or", "set",
    "values", "order", "by", "group", "limit", "offset", "join", "left", "right",
    "inner", "outer", "on", "as", "in", "not", "null", "like", "between", "case",
    "when", "then", "else", "end", "desc", "asc", "distinct", "count", "sum",
    "max", "min", "avg", "if", "ifnull", "coalesce", "concat", "json_contains",
    "json_extract", "json_length", "json_unquote", "now", "interval", "day",
    "days", "month", "year", "hour", "minute", "second", "dual", "true", "false",
}


def php_files(root: str):
    for dirpath, _dirnames, filenames in os.walk(root):
        for name in filenames:
            if name.endswith(".php") or name in ("status", "tools"):
                yield os.path.join(dirpath, name)


def sql_strings(source: str):
    """Devuelve literales de cadena de PHP que parecen SQL."""
    out = []
    # cadenas entre comillas dobles (con escapes) y simples
    for match in re.finditer(r"""(?s)(["'])((?:\\.|(?!\1).)*)\1""", source):
        body = match.group(2)
        if SQL_START_RE.match(body.strip()):
            out.append(body)
    return out


def analyse_code(root: str):
    tables: dict[str, dict[str, set]] = defaultdict(lambda: defaultdict(set))
    queries = 0
    for path in php_files(root):
        try:
            with open(path, encoding="utf-8", errors="ignore") as fh:
                source = fh.read()
        except OSError:
            continue
        for body in sql_strings(source):
            queries += 1
            body_tables = [t.lower() for t in TABLE_IN_SQL_RE.findall(body)]
            if not body_tables:
                continue
            idents = {i.lower() for i in IDENT_RE.findall(body)} - SQL_KEYWORDS
            if not idents:
                continue
            for table in set(body_tables):
                for ident in idents:
                    tables[table]["cols"].add(ident)
                tables[table]["files"].add(os.path.relpath(path, root))
    return tables, queries


# --------------------------------------------------------------------------
# 3. Comparacion
# --------------------------------------------------------------------------

def main() -> int:
    parser = argparse.ArgumentParser()
    default_root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    parser.add_argument("--base", default=os.path.join(default_root, "installer/schema/xcvm-base.sql"))
    parser.add_argument("--code", default=os.path.join(default_root, "decoded"))
    parser.add_argument("--json", default=None)
    args = parser.parse_args()

    base = parse_schema(args.base)
    used, queries = analyse_code(args.code)

    all_base_cols = {c for cols in base.values() for c in cols}
    missing_tables = []
    missing_cols: dict[str, list[str]] = {}
    used_tables = {t for t, d in used.items() if d["cols"]}

    legacy_seen = []
    for table in sorted(used_tables):
        if table in SYSTEM_TABLES:
            continue
        if table not in base:
            if table in LEGACY_TABLES:
                legacy_seen.append(table)
                continue
            missing_tables.append(table)
            continue
        # Una "columna" con el mismo nombre que la tabla es en realidad el
        # nombre de la tabla capturado como columna en SELECT * FROM `tabla`.
        cols_used = used[table]["cols"] - {table}
        missing = sorted(cols_used - set(base[table]) - all_base_cols)
        # columnas que existen en otra tabla del esquema: probablemente JOIN
        ambiguous = sorted(cols_used - set(base[table]) - set(missing))
        if missing:
            missing_cols[table] = missing
        if ambiguous:
            missing_cols.setdefault(f"{table} (?)", []).extend(ambiguous)

    print(f"Sentencias SQL analizadas : {queries}")
    print(f"Tablas base (XC_VM)       : {len(base)}")
    print(f"Tablas usadas por el codigo: {len(used_tables)}")
    print()
    if legacy_seen:
        print(f"Tablas heredadas que migra el panel ({len(legacy_seen)}): {' '.join(legacy_seen)}")
        print()
    print(f"Tablas FALTANTES ({len(missing_tables)}):")
    for t in missing_tables:
        files = sorted(used[t]["files"])[:3]
        print(f"  - {t}  ({len(used[t]['cols'])} cols)  [{', '.join(files)}]")
    print()
    total_missing = sum(len(v) for k, v in missing_cols.items())
    print(f"Tablas con COLUMNAS faltantes: {len(missing_cols)}  (total {total_missing})")
    for table in sorted(missing_cols):
        cols = sorted(set(missing_cols[table]))
        print(f"  - {table}: {', '.join(cols)}")

    if args.json:
        with open(args.json, "w", encoding="utf-8") as fh:
            json.dump(
                {
                    "missing_tables": missing_tables,
                    "missing_columns": {k: sorted(set(v)) for k, v in missing_cols.items()},
                    "used": {t: sorted(d["cols"]) for t, d in used.items() if d["cols"]},
                    "base": {t: sorted(c) for t, c in base.items()},
                },
                fh,
                indent=1,
            )
        print(f"\nJSON escrito en {args.json}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
