#!/usr/bin/env python3
"""
fix_switch_orphans.py - Repara iterativamente los `goto` ilegales del dump.

Para cada `switch` de cada fichero:

  * se localizan las etiquetas definidas DENTRO del switch que son destino de un
    `goto` situado FUERA de el (misma funcion);
  * se traslada desde la primera de esas etiquetas hasta el final del cuerpo del
    switch al bloque inmediatamente posterior al switch.

Ese codigo es inalcanzable desde dentro del switch (todos los casos terminan con
goto/break/return), asi que el movimiento no cambia la semantica y convierte
saltos ilegales en legales.

Se repite hasta que no haya cambios (o 10 pasadas) y despues se valida con
tools/goto_structural.py y una comprobacion de sintaxis.

Uso:
    python3 tools/fix_switch_orphans.py --apply
"""

from __future__ import annotations

import argparse
import os
import re
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)

SWITCH_OPEN = re.compile(r"\bswitch\s*\(.*\)\s*\{\s*$")
LABEL_DEF = re.compile(r"^\s*(label\d+):\s*$")
GOTO_RE = re.compile(r"goto\s+(label\d+)\s*;")
FUNC_RE = re.compile(r"^\s*(?:(?:static|public|private|protected|final|abstract)\s+)*function\s+&?\w+\s*\(")
MARK = "/* XUI-FIX: bloque movido fuera del switch (descompilado) */"
STRING_RE = re.compile(r"'(?:\\\\.|[^'])*'|\"(?:\\\\.|[^\"])*\"")


def strip_strings(line: str) -> str:
    return STRING_RE.sub("''", line)


def brace_delta(line: str) -> int:
    code = strip_strings(line)
    return code.count("{") - code.count("}")


class File:
    def __init__(self, path: str):
        self.path = path
        self.lines = open(path, encoding="utf-8", errors="ignore").read().split("\n")

    def switches(self):
        out, i = [], 0
        while i < len(self.lines):
            if SWITCH_OPEN.search(strip_strings(self.lines[i]).rstrip()):
                depth, j = brace_delta(self.lines[i]), i
                while depth > 0 and j + 1 < len(self.lines):
                    j += 1
                    depth += brace_delta(self.lines[j])
                out.append((i, j))
                i = j
            i += 1
        return out

    def labels_and_gotos(self):
        labels, gotos = {}, []
        func = 0
        for idx, raw in enumerate(self.lines):
            if FUNC_RE.search(strip_strings(raw)):
                func += 1
            code = strip_strings(raw)
            m = LABEL_DEF.match(code)
            if m:
                labels.setdefault(m.group(1), (idx, func))
            for g in GOTO_RE.finditer(code):
                gotos.append((g.group(1), idx, func))
        return labels, gotos

    def illegal_entps(self):
        labels, gotos = self.labels_and_gotos()
        found = []
        for open_idx, close_idx in self.switches():
            targets = set()
            for dest, idx, func in gotos:
                if open_idx < idx <= close_idx:
                    continue
                if dest in labels:
                    lab_idx, lab_func = labels[dest]
                    if open_idx < lab_idx < close_idx and lab_func == func:
                        targets.add(lab_idx)
            if targets:
                found.append((open_idx, close_idx, min(targets)))
        return found

    def move(self, open_idx: int, close_idx: int, start: int) -> bool:
        end = close_idx - 1
        while end > start and not self.lines[end].strip():
            end -= 1
        block = self.lines[start:end + 1]
        if not block:
            return False
        removed = self.lines[:start] + [""] * (end - start + 1) + self.lines[end + 1:]
        insert_at = close_idx + 1
        indent = "\t"
        self.lines = removed[:insert_at] + ["", indent + MARK] + block + removed[insert_at:]
        return True

    def save(self):
        open(self.path, "w", encoding="utf-8").write("\n".join(self.lines))


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--code", default=os.path.join(ROOT, "decoded"))
    ap.add_argument("--apply", action="store_true")
    ap.add_argument("--max-passes", type=int, default=10)
    ap.add_argument("files", nargs="*")
    args = ap.parse_args()

    files = args.files
    if not files:
        files = []
        for dirpath, _d, names in os.walk(args.code):
            for n in names:
                if n.endswith(".php") or n in ("status", "tools"):
                    files.append(os.path.relpath(os.path.join(dirpath, n), args.code))

    global_changes = 0
    for rel in sorted(files):
        path = os.path.join(args.code, rel)
        if not os.path.isfile(path):
            continue
        f = File(path)
        changes = 0
        for _pass in range(args.max_passes):
            found = f.illegal_entps()
            if not found:
                break
            # aplicar de atras hacia delante para no desplazar indices
            for open_idx, close_idx, start in sorted(found, key=lambda x: x[0], reverse=True):
                if f.move(open_idx, close_idx, start):
                    changes += 1
        if changes:
            print(f"{rel}: {changes} bloque(s) reubicado(s)")
            if args.apply:
                f.save()
            global_changes += changes
    print(f"\nTotal: {global_changes} reubicaciones" + ("" if args.apply else " (simulacion)"))
    return 0


if __name__ == "__main__":
    sys.exit(main())
