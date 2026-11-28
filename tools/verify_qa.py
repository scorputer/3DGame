"""Run LUCA's QA gates and retain fresh evidence, including failed runs."""

import os
import re
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
GODOT = os.environ.get("GODOT_BIN", "godot")
ENGINE_ERROR = re.compile(r"^\s*(?:SCRIPT ERROR|SHADER ERROR|ERROR):", re.M)


def run(name, command, output, env, summary=None):
    """A Godot script error can leave the process exit code at zero."""
    log = output / f"{name}.log"
    print(f"Running {name}. Log: {log}", flush=True)
    with log.open("w", encoding="utf-8") as stream:
        try:
            result = subprocess.run(
                command, cwd=ROOT, env=env, stdout=stream,
                stderr=subprocess.STDOUT, timeout=240, check=False,
            )
        except (OSError, subprocess.TimeoutExpired) as error:
            print(error, file=stream)
            print(error, file=sys.stderr)
            return False
    report = log.read_text(encoding="utf-8", errors="replace")
    print(report, flush=True)
    return (
        result.returncode == 0
        and ENGINE_ERROR.search(report) is None
        and (summary is None or re.search(summary, report) is not None)
    )


def main():
    output = Path(tempfile.mkdtemp(prefix="luca-qa-"))
    print(f"QA evidence: {output}", flush=True)
    if os.environ.get("GITHUB_OUTPUT"):
        with open(os.environ["GITHUB_OUTPUT"], "a", encoding="utf-8") as stream:
            print(f"evidence={output}", file=stream)
    env = dict(os.environ, LUCA_QA_OUTPUT=str(output))
    if not run("static", [sys.executable, "tools/validate_project.py"],
               output, env):
        return 1
    if not run("import", [GODOT, "--headless", "--import"], output, env):
        return 1
    units = run(
        "unit", [GODOT, "--headless", "res://tests/run_tests.tscn"],
        output, env, r"=== SUMMARY: [1-9]\d* passed, 0 failed ===",
    )
    passed = units
    for name, scene, summary in (
        ("creator", "visual_creator_qa", "VISUAL CONTROLS QA"),
        ("biome", "visual_qa_bench", "BIOME VISUAL QA"),
    ):
        command = [
            GODOT, "--rendering-method", "gl_compatibility",
            "--audio-driver", "Dummy", f"res://tools/{scene}.tscn",
        ]
        ok = run(name, command, output, env,
                 rf"=== {summary} SUMMARY: [1-9]\d* passed, 0 failed ===")
        passed = passed and ok
    return 0 if passed else 1


if __name__ == "__main__":
    sys.exit(main())
