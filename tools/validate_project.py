"""Fast static & structural CI validator for LUCA Godot 4.7.2 project."""

import os
import re
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
SKIP_DIRS = {".git", ".godot", ".github"}


def main() -> int:
    all_files = set()
    for dirpath, dirnames, filenames in os.walk(ROOT):
        dirnames[:] = [d for d in dirnames if d not in SKIP_DIRS]
        for fn in filenames:
            rel = os.path.relpath(os.path.join(dirpath, fn), ROOT).replace("\\", "/")
            all_files.add(rel)

    errors = []

    # 1. Verify project.godot exists and has no hand-serialized Object(InputEventKey) blocks
    proj_path = os.path.join(ROOT, "project.godot")
    if not os.path.exists(proj_path):
        errors.append("Missing project.godot at repository root")
    else:
        with open(proj_path, "r", encoding="utf-8") as f:
            proj_txt = f.read()
        if "Object(InputEventKey" in proj_txt:
            errors.append("project.godot contains fragile hand-serialized Object(InputEventKey) blocks")
        if 'config/features=PackedStringArray("4.7"' not in proj_txt:
            errors.append("project.godot missing Godot 4.7 feature declaration")

    # 2. Verify all res:// references resolve & .tscn load_steps match
    for rel in sorted(all_files):
        if not rel.endswith((".gd", ".tscn", ".tres", ".godot", ".gdshader")):
            continue
        with open(os.path.join(ROOT, rel), "r", encoding="utf-8") as f:
            txt = f.read()
        for match in re.findall(r'res://([A-Za-z0-9_./-]+)', txt):
            if match not in all_files:
                errors.append(f"Broken res:// reference in {rel}: res://{match}")
        if rel.endswith(".tscn"):
            ext_cnt = len(re.findall(r'^\[ext_resource ', txt, re.M))
            sub_cnt = len(re.findall(r'^\[sub_resource ', txt, re.M))
            expected = ext_cnt + sub_cnt + 1
            m_ls = re.search(r'load_steps=(\d+)', txt)
            if m_ls and int(m_ls.group(1)) != expected:
                errors.append(f"{rel}: load_steps={m_ls.group(1)} does not match expected {expected}")

    if errors:
        for e in errors:
            print("ERROR:", e, file=sys.stderr)
        return 1

    print(f"STATIC VALIDATION PASS: {len(all_files)} files checked, 0 broken res:// refs, 0 .tscn mismatches.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
