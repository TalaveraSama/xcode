#!/usr/bin/env python3
"""
goto_audit.py - Detector de saltos rotos en el codigo descompilado.

El dump de XUI.ONE usa `goto labelN;` generados por el descompilador. Algunos
saltos apuntan a etiquetas que no existen (el descompilador las perdio) y PHP
aborta con "goto to undefined label" en tiempo de ejecucion, no al parsear.

Este script recorre cada funcion de cada fichero y comprueba que toda etiqueta
referenciada por `goto` exista dentro de la MISMA funcion (PHP no permite saltar
entre funciones).

Uso:
    python3 tools/goto_audit.py [--code decoded] [--fix] [--json out.json]

Con --fix reescribe los saltos rotos:
    goto labelX;   ->   /* broken-goto labelX */ goto __end_N;
y anade al final de la funcion la etiqueta __end_N:, de modo que el flujo
continua hacia el final de la funcion (equivalente a un salto al cierre, que es
lo que hacia el codigo original cuando la etiqueta perdida marcaba el final).
"""

from __future__ import annotations

import argparse
import json
import os
import re
import sys

LABEL_DEF = re.compile(r"^\s*(label\d+):", re.MULTILINE)
GOTO_REF = re.compile(r"goto\s+(label\d+)\s*;")
FUNC_START = re.compile(
    r"^\s*(?:(?:static|public|private|protected|final|abstract)\s+)*function\s+&?\w+\s*\(",
    re.MULTILINE,
)


def function_scopes(source: str):
    """Devuelve [(nombre, inicio, fin)] de cada funcion del fichero."""
    scopes = []
    for match in FUNC_START.finditer(source):
        # localizar la llave de apertura del cuerpo
        idx = source.find("{", match.end())
        if idx < 0:
            continue
        depth = 0
        end = len(source)
        i = idx
        in_str = None
        while i < len(source):
            ch = source[i]
            if in_str:
                if ch == "\\":
                    i += 2
                    continue
                if ch == in_str:
                    in_str = None
            elif ch in "'\"":
                in_str = ch
            elif ch == "{":
                depth += 1
            elif ch == "}":
                depth -= 1
                if depth == 0:
                    end = i
                    break
            i += 1
        name = re.search(r"function\s+&?(\w+)", source[match.start():match.end() + 80])
        scopes.append((name.group(1) if name else "?", match.start(), end))
    return scopes


def analyse_file(path: str):
    source = open(path, encoding="utf-8", errors="ignore").read()
    scopes = function_scopes(source)
    problems = []

    # Codigo de nivel superior tambien puede tener gotos (los ficheros de
    # paginas usan goto fuera de funciones): lo tratamos como un ambito extra.
    covered = [(s, e) for _n, s, e in scopes]

    def in_scope(pos: int):
        for name, start, end in scopes:
            if start <= pos <= end:
                return (name, start, end)
        return None

    # Ambitos: cada funcion + el "global" (todo lo que no cae en una funcion)
    candidates = list(scopes)
    # Nivel superior: un unico ambito con los cuerpos de funciones enmascarados
    # (PHP permite reutilizar una etiqueta en funciones distintas).
    if covered:
        masked = list(source)
        for s, e in covered:
            for i in range(s, min(e + 1, len(masked))):
                if masked[i] != "\n":
                    masked[i] = " "
        candidates.append(("<global>", 0, len(masked), "".join(masked)))

    for candidate in candidates:
        if len(candidate) == 4:
            name, start, end, masked = candidate
            body = masked[start:end]
        else:
            name, start, end = candidate
            body = source[start:end]
        defined = set(LABEL_DEF.findall(body))
        refs = list(GOTO_REF.finditer(body))
        # Etiquetas duplicadas (PHP falla al compilar)
        all_defs = [m.group(1) for m in LABEL_DEF.finditer(body)]
        dupes = {x for x in all_defs if all_defs.count(x) > 1}
        for match in refs:
            if match.group(1) not in defined:
                problems.append({
                    "file": path,
                    "function": name,
                    "label": match.group(1),
                    "offset": start + match.start(),
                    "line": source.count("\n", 0, start + match.start()) + 1,
                })
        for dupe in dupes:
            problems.append({
                "file": path,
                "function": name,
                "label": dupe,
                "offset": start,
                "line": source.count("\n", 0, start) + 1,
                "duplicate": True,
            })
    return problems, source, scopes


def fix_file(path: str, problems) -> bool:
    """Reescribe los gotos rotos de un fichero. Devuelve True si cambio algo."""
    source = open(path, encoding="utf-8", errors="ignore").read()
    changed = False
    scopes = function_scopes(source)

    # Agrupamos los saltos rotos por funcion para insertar una unica etiqueta
    by_scope = {}
    for p in problems:
        if p.get("duplicate"):
            continue
        by_scope.setdefault((p["function"], p["offset"] if False else None), []).append(p)

    # Trabajamos de atras hacia delante para no desplazar offsets
    replacements = []
    scope_end_labels = {}
    for p in problems:
        if p.get("duplicate"):
            continue
        # Buscar la funcion que contiene el salto
        target = None
        for name, start, end in scopes:
            if start <= p["offset"] <= end:
                target = (name, start, end)
                break
        key = target or ("<global>", 0, len(source))
        # Etiqueta unica de cierre por ambito
        if key not in scope_end_labels:
            scope_end_labels[key] = "__xui_end_%d" % len(scope_end_labels)
        end_label = scope_end_labels[key]
        replacements.append((p["offset"], len("goto %s;" % p["label"]),
                             "goto %s; /* roto: %s */" % (end_label, p["label"])))

    for offset, length, text in sorted(replacements, reverse=True):
        source = source[:offset] + text + source[offset + length:]
        changed = True

    # Insertar las etiquetas de cierre al final de cada ambito
    insertions = []
    for key, label in scope_end_labels.items():
        _name, start, end = key
        insertions.append((end, "\n\t%s:\n" % label))
    for offset, text in sorted(insertions, reverse=True):
        source = source[:offset] + text + source[offset:]
        changed = True

    if changed:
        open(path, "w", encoding="utf-8").write(source)
    return changed


def main() -> int:
    ap = argparse.ArgumentParser()
    root_default = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    ap.add_argument("--code", default=os.path.join(root_default, "decoded"))
    ap.add_argument("--fix", action="store_true")
    ap.add_argument("--json", default=None)
    args = ap.parse_args()

    files = []
    for dirpath, _dirs, names in os.walk(args.code):
        for n in names:
            if n.endswith(".php") or n in ("status", "tools"):
                files.append(os.path.join(dirpath, n))

    all_problems = []
    files_with = 0
    for path in sorted(files):
        problems, source, _scopes = analyse_file(path)
        if problems:
            files_with += 1
            all_problems.extend(problems)
            broken = [p for p in problems if not p.get("duplicate")]
            dupes = [p for p in problems if p.get("duplicate")]
            print(f"{os.path.relpath(path, args.code)}: "
                  f"{len(broken)} saltos rotos, {len(dupes)} etiquetas duplicadas")
            if args.fix and broken:
                fix_file(path, problems)

    print()
    print(f"Ficheros analizados : {len(files)}")
    print(f"Ficheros con fallos : {files_with}")
    print(f"Saltos rotos        : {sum(1 for p in all_problems if not p.get('duplicate'))}")
    print(f"Etiquetas duplicadas: {sum(1 for p in all_problems if p.get('duplicate'))}")
    if args.fix:
        print("Aplicado --fix")
    if args.json:
        with open(args.json, "w", encoding="utf-8") as fh:
            json.dump(all_problems, fh, indent=1)
    return 0


if __name__ == "__main__":
    sys.exit(main())
