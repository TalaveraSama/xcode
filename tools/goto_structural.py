#!/usr/bin/env python3
"""
goto_structural.py - Detecta `goto` que entran en un bucle o switch.

PHP permite saltar casi a cualquier parte de la misma funcion, pero prohibe
entrar DENTRO de un bucle o de un switch ("'goto' into loop or switch statement
is disallowed"). Ese error es de COMPILACION: el fichero completo deja de cargar.

El descompilador de XUI.ONE genera a veces bloques de codigo que quedan dentro
del `switch` al que pertenecian y son referenciados desde fuera.

Estrategia: se calcula la pila de bloques (foreach/for/while/do/switch) de cada
etiqueta y de cada goto. Un goto es ilegal si la pila del destino contiene
bloques que no contiene la pila del salto.

Uso:
    python3 tools/goto_structural.py [--code decoded] [--json out.json]
"""

from __future__ import annotations

import argparse
import json
import os
import re
import sys

LABEL_RE = re.compile(r"^\s*(label\d+):\s*$")
GOTO_RE = re.compile(r"goto\s+(label\d+)\s*;")
LOOP_RE = re.compile(r"\b(foreach|for|while|do|switch)\s*[\(\{]")
FUNC_RE = re.compile(r"^\s*(?:(?:static|public|private|protected|final|abstract)\s+)*function\s+&?\w+\s*\(")


def strip_strings(line: str) -> str:
    """Elimina literales de cadena para no confundir llaves o palabras clave."""
    out = []
    quote = None
    i = 0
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


def analyse(path: str):
    lines = open(path, encoding="utf-8", errors="ignore").read().split("\n")
    stack: list[tuple[str, int]] = []      # (tipo, id_unico) de bloques abiertos
    blocks: list[str] = []
    func_id = 0
    pending = None                          # tipo de bloque esperando su "{"
    labels: dict[str, tuple[set, int, int]] = {}   # nombre -> (pila, funcion, linea)
    gotos: list[tuple[str, set, int, int]] = []    # (destino, pila, funcion, linea)
    problems = []

    for idx, raw in enumerate(lines, 1):
        line = strip_strings(raw)
        if FUNC_RE.search(line):
            stack = []
            func_id += 1
        for match in LOOP_RE.finditer(line):
            pending = match.group(1).upper()
        label = LABEL_RE.match(line)
        if label:
            labels[label.group(1)] = (set(blocks), func_id, idx)
        for match in GOTO_RE.finditer(line):
            gotos.append((match.group(1), set(blocks), func_id, idx))
        for ch in line:
            if ch == "{":
                if pending:
                    blocks.append(pending)
                    pending = None
                else:
                    blocks.append("BLOCK")
            elif ch == "}":
                if blocks:
                    blocks.pop()
                pending = None

    for target, src_blocks, src_func, line in gotos:
        if target not in labels:
            continue          # los saltos rotos los trata goto_audit.py
        dst_blocks, dst_func, dst_line = labels[target]
        if dst_func != src_func:
            continue          # otro ambito: lo trata goto_audit.py
        entered = dst_blocks - src_blocks
        loops_entered = {b for b in entered if b in ("FOREACH", "FOR", "WHILE", "DO", "SWITCH")}
        if loops_entered:
            problems.append({
                "file": path,
                "line": line,
                "target": target,
                "target_line": dst_line,
                "enters": sorted(loops_entered),
            })
    return problems


def main() -> int:
    ap = argparse.ArgumentParser()
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    ap.add_argument("--code", default=os.path.join(root, "decoded"))
    ap.add_argument("--json", default=None)
    args = ap.parse_args()

    files = []
    for dirpath, _dirs, names in os.walk(args.code):
        for n in names:
            if n.endswith(".php") or n in ("status", "tools"):
                files.append(os.path.join(dirpath, n))

    total = 0
    all_problems = []
    for path in sorted(files):
        probs = analyse(path)
        if probs:
            total += len(probs)
            all_problems.extend(probs)
            print(os.path.relpath(path, args.code))
            for p in probs:
                print(f"   linea {p['line']}: goto {p['target']} -> destino en linea "
                      f"{p['target_line']} (entra en {', '.join(p['enters'])})")
    print(f"\nFicheros: {len(files)}  |  saltos ilegales: {total}")
    if args.json:
        json.dump(all_problems, open(args.json, "w"), indent=1)
    return 0


if __name__ == "__main__":
    sys.exit(main())
