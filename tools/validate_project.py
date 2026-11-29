#!/usr/bin/env python3
"""Static, structural, and GDScript 4.x type-inference validator for LUCA: Genesis to Cosmos."""
import os
import re
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
ERRORS = []

VARIANT_RHS_PATTERNS = [
    (r'\.duplicate\s*\(', "duplicate() on untyped/Variant expression"),
    (r'\.get\s*\(', "Dictionary.get() returns Variant"),
    (r'JSON\.parse_string\s*\(', "JSON.parse_string() returns Variant"),
    (r'\.get_item_metadata\s*\(', "get_item_metadata() returns Variant"),
    (r'\.get_meta\s*\(', "get_meta() returns Variant"),
    (r'\bload\s*\(', "load() returns Resource (use explicit type or 'as Type')"),
    (r'\[\s*["\'][^"\']+["\']\s*\]', "Dictionary subscript returns Variant"),
]

CONCRETE_CAST_RE = re.compile(r'^(?:int|float|str|bool|Vector2|Vector3|Color|String)\s*\(')


def check_res_references():
    scan_exts = (".gd", ".tscn", ".tres", ".godot")
    for dirpath, dirnames, filenames in os.walk(ROOT):
        dirnames[:] = [d for d in dirnames if d not in (".git", ".godot", "qa_screenshots", "__pycache__")]
        for fn in filenames:
            if not fn.endswith(scan_exts):
                continue
            full = os.path.join(dirpath, fn)
            rel = os.path.relpath(full, ROOT).replace("\\", "/")
            with open(full, "r", encoding="utf-8", errors="ignore") as f:
                txt = f.read()
            for m in re.finditer(r'res://([A-Za-z0-9_./\-]+)', txt):
                target_rel = m.group(1)
                target_abs = os.path.join(ROOT, target_rel)
                if not os.path.exists(target_abs):
                    ERRORS.append(f"Broken res:// reference in {rel}: res://{target_rel}")


def check_gdscript_structure_and_types():
    for dirpath, dirnames, filenames in os.walk(ROOT):
        dirnames[:] = [d for d in dirnames if d not in (".git", ".godot", "qa_screenshots", "__pycache__")]
        for fn in filenames:
            if not fn.endswith(".gd"):
                continue
            full = os.path.join(dirpath, fn)
            rel = os.path.relpath(full, ROOT).replace("\\", "/")
            with open(full, "r", encoding="utf-8") as f:
                txt = f.read()
            if txt.count("(") != txt.count(")"):
                ERRORS.append(f"{rel}: unbalanced parentheses")
            if txt.count("[") != txt.count("]"):
                ERRORS.append(f"{rel}: unbalanced brackets")
            if txt.count("{") != txt.count("}"):
                ERRORS.append(f"{rel}: unbalanced braces")

            funcs = set()
            loop_vars = []
            for idx, line in enumerate(txt.splitlines(), 1):
                s = line.strip()
                if not s or s.startswith("#"):
                    continue
                indent = len(line) - len(line.lstrip("\t"))
                if line.startswith(" "):
                    ERRORS.append(f"{rel}:{idx}: leading spaces instead of tabs")
                loop_vars = [(li, lv) for (li, lv) in loop_vars if li < indent]

                m_fn = re.match(r'^(?:static\s+)?func\s+([A-Za-z0-9_]+)\s*\(', s)
                if m_fn:
                    if m_fn.group(1) in funcs:
                        ERRORS.append(f"{rel}:{idx}: duplicate function {m_fn.group(1)}")
                    funcs.add(m_fn.group(1))
                    continue

                m_for = re.match(r'^for\s+([A-Za-z0-9_]+)\s+in\b', s)
                if m_for:
                    loop_vars.append((indent, m_for.group(1)))
                    continue

                # Strict Godot 4.x := type-inference guard
                m_var = re.match(r'^var\s+([A-Za-z0-9_]+)\s*:=\s*(.+)$', s)
                if m_var:
                    vname, rhs = m_var.group(1), m_var.group(2).strip()
                    if re.search(r'\bas\s+[A-Za-z0-9_]+$', rhs) or CONCRETE_CAST_RE.match(rhs):
                        continue
                    for pat, reason in VARIANT_RHS_PATTERNS:
                        if re.search(pat, rhs):
                            ERRORS.append(f"{rel}:{idx}: unsafe ':=' type inference on '{vname}' ({reason}) -> use explicit ': Type ='")
                            break
                    else:
                        for _, lv in loop_vars:
                            if re.match(rf'^{re.escape(lv)}\.', rhs):
                                ERRORS.append(f"{rel}:{idx}: unsafe ':=' from untyped loop var '{lv}' on '{vname}' -> use explicit ': Type ='")
                                break


def main():
    if not os.path.exists(os.path.join(ROOT, "project.godot")):
        ERRORS.append("Missing project.godot at repository root")
    check_res_references()
    check_gdscript_structure_and_types()
    if ERRORS:
        for e in ERRORS:
            print(f"ERROR: {e}")
        sys.exit(1)
    print("PASS: Static, structural, and GDScript 4.x type-inference validation succeeded (0 errors).")


if __name__ == "__main__":
    main()
