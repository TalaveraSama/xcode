#!/usr/bin/env python3
"""
goto_fix_switch.py - Saca del `switch` los bloques huerfanos del descompilador.

Patron del dump:

    switch ($x) {
    case 'a':
        ...
    default:
        ...
        goto label570;
        goto label570;

        label422:        <-- desde aqui el codigo es ORFANDO del switch
        ...
    }

PHP no permite `goto` hacia dentro de un switch; como el resto de la funcion
salta a esas etiquetas, el fichero entero no compila ("'goto' into loop or
switch statement is disallowed").

Regla de reparacion: si una etiqueta definida dentro de un switch es destino de
un `goto` situado FUERA del switch (misma funcion), se traslada desde esa
etiqueta hasta el final del cuerpo del switch al bloque inmediatamente
posterior al switch. El codigo movido se marca con un comentario.

Uso:
    python3 tools/goto_fix_switch.py            # informe (no modifica nada)
    python3 tools/goto_fix_switch.py --apply    # aplica
    python3 tools/goto_fix_switch.py --apply includes/admin_api.php
"""

from __future__ import annotations

import argparse
import os
import re
import sys

SWITCH_OPEN = re.compile(r"\bswitch\s*\(.*\)\s*\{\s*$")
LABEL_DEF = re.compile(r"^\s*(label\d+):\s*$")
GOTO_RE = re.compile(r"goto\s+(label\d+)\s*;")
FUNC_RE = re.compile(r"^\s*(?:(?:static|public|private|protected|final|abstract)\s+)*function\s+&?\w+\s*\(")
MARK = "/* XUI-FIX: bloque reubicado fuera del switch (descompilado) */"


def strip_strings(line: str) -> str:
    out, quote, i = [], None, 0
    while i < len(line):
        ch = line[i]
        if quote:
            if ch == "\\":
                i += 2
                continue
            if ch == quote:
                quote = None
            i += 1
            continue
        if ch in "'\"":
            quote = ch
            i += 1
            continue
        out.append(ch)
        i += 1
    return "".join(out)


def brace_delta(line: str) -> int:
    code = strip_strings(line)
    return code.count("{") - code.count("}")


def switch_ranges(lines):
    """[(indice_apertura, indice_cierre)] 0-based."""
    out, i = [], 0
    while i < len(lines):
        if SWITCH_OPEN.search(strip_strings(lines[i]).rstrip()):
            depth, j = brace_delta(lines[i]), i
            while depth > 0 and j + 1 < len(lines):
                j += 1
                depth += brace_delta(lines[j])
            out.append((i, j))
            i = j
        i += 1
    return out


def gotos_and_labels(lines):
    """Devuelve (gotos[(destino, indice)], etiquetas{nombre: indice})."""
    gotos, labels = [], {}
    for idx, raw in enumerate(lines):
        code = strip_strings(raw)
        m = LABEL_DEF.match(code)
        if m:
            labels.setdefault(m.group(1), idx)
        for g in GOTO_RE.finditer(code):
            gotos.append((g.group(1), idx))
    return gotos, labels


def find_orphans(lines):
    """Devuelve [(inicio, fin)] 0-based de los fragmentos a mover."""
    gotos, labels = gotos_and_labels(lines)
    plan = []
    for open_idx, close_idx in switch_ranges(lines):
        # etiquetas dentro del switch que se saltan desde fuera
        targets = set()
        for dest, idx in gotos:
            if open_idx < idx < close_idx:
                continue
            if dest in labels and open_idx < labels[dest] < close_idx:
                targets.add(dest)
        if not targets:
            continue
        first = min(labels[t] for t in targets)
        # el fragmento llega hasta el cierre del switch (sin incluir la llave)
        plan.append((first, close_idx - 1, close_idx))
    return plan


def fix_file(path: str, apply: bool) -> int:
    lines = open(path, encoding="utf-8", errors="ignore").read().split("\n")
    plan = find_orphans(lines)
    if not plan:
        return 0
    applied = 0
    for first, last, close_idx in sorted(plan, key=lambda p: p[0], reverse=True):
        # recortar blancos del final del fragmento
        while last > first and not lines[last].strip():
            last -= 1
        block = lines[first:last + 1]
        if not block:
            continue
        removed = lines[:first] + [""] * (last - first + 1) + lines[last + 1:]
        insert_at = close_idx + 1                     # tras la llave del switch
        moved = ["", "\t\t" + MARK] + block
        lines = removed[:insert_at] + moved + removed[insert_at:]
        applied += 1
        print(f"  {os.path.basename(path)}: {len(block)} lineas reubicadas "
              f"(desde la linea {first + 1}, tras el switch que cierra en {close_idx + 1})")
    if apply and applied:
        open(path, "w", encoding="utf-8").write("\n".join(lines))
    return applied


def main() -> int:
    ap = argparse.ArgumentParser()
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    ap.add_argument("--code", default=os.path.join(root, "decoded"))
    ap.add_argument("--apply", action="store_true")
    ap.add_argument("files", nargs="*")
    args = ap.parse_args()

    targets = args.files
    if not targets:
        targets = []
        for dirpath, _d, names in os.walk(args.code):
            for n in names:
                if n.endswith(".php") or n in ("status", "tools"):
                    targets.append(os.path.relpath(os.path.join(dirpath, n), args.code))

    total = 0
    for rel in sorted(targets):
        path = os.path.join(args.code, rel)
        if os.path.isfile(path):
            total += fix_file(path, args.apply)
    print(f"\nFragmentos reubicados: {total}" + ("" if args.apply else "  (simulacion; usa --apply)"))
    return 0


if __name__ == "__main__":
    sys.exit(main())
