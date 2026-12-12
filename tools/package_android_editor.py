"""Build a clean, editable LUCA project ZIP for Godot's Android editor."""
import argparse
import io
import subprocess
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
PROJECT = ("project.godot", "modules", "resources", "scenes", "scripts", "shaders")


def build(destination: Path, revision: str) -> None:
    version = subprocess.check_output(
        ["git", "rev-parse", "--short=8", revision], cwd=ROOT, text=True
    ).strip()
    archive = subprocess.check_output(
        ["git", "archive", "--format=zip", revision, "--", *PROJECT], cwd=ROOT,
    )
    with zipfile.ZipFile(io.BytesIO(archive)) as source, zipfile.ZipFile(
        destination, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=9
    ) as target:
        # Put the root manifest first. No editor caches or machine-specific paths.
        for path in sorted(source.namelist(), key=lambda name: (name != "project.godot", name)):
            if path.endswith("/"):
                continue
            content = source.read(path)
            if path == "project.godot":
                config = content.decode("utf-8").replace('"Forward Plus"', '"GL Compatibility"')
                config = "\n".join(
                    f'config/version="playtest-{version}"' if line.startswith("config/version=") else line
                    for line in config.split("\n")
                )
                if "[rendering]" in config:
                    raise ValueError("Review existing rendering overrides before packaging")
                config += ('\n[rendering]\n\nrenderer/rendering_method="gl_compatibility"\n'
                           'renderer/rendering_method.mobile="gl_compatibility"\n')
                content = config.encode()
            target.writestr(path, content)
    with zipfile.ZipFile(destination) as result:
        if result.testzip() or not all(p in result.namelist() for p in (
            "project.godot", "modules/audio/first_waters.ogg", "scenes/main/main.tscn"
        )):
            raise RuntimeError("Incomplete project ZIP")
        print(f"{destination.name} · {len(result.namelist())} files")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("destination", type=Path)
    parser.add_argument("--revision", default="HEAD")
    args = parser.parse_args()
    build(args.destination, args.revision)
