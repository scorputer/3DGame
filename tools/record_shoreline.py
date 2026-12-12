"""Record the same real-time controls using Godot's deterministic movie writer."""

import os
import subprocess
import sys
import tempfile
from pathlib import Path


def main():
    destination = Path(sys.argv[1]).resolve()
    scene = {"inheritance": "inheritance_replay", "chase": "chase_replay", "bodies": "body_plans_replay", "courtship": "courtship_replay", "vent": "vent_replay", "editor": "editor_replay",
             "ocean": "ocean_replay", "encounters": "encounters_replay"}.get(
        destination.stem, "shoreline_replay"
    )
    with tempfile.TemporaryDirectory() as directory:
        movie = Path(directory) / "shoreline.avi"
        subprocess.run(
            [os.environ.get("GODOT_BIN", "godot"), "--rendering-method",
             "gl_compatibility", "--resolution", "960x540" if scene in ("body_plans_replay", "courtship_replay", "chase_replay", "inheritance_replay") else "640x360", "--audio-driver",
             "Dummy", "--write-movie", str(movie), "--fixed-fps", "30",
             f"res://tools/{scene}.tscn"],
            # The vent replay spans three full vent cycles on a software renderer.
            cwd=Path(__file__).resolve().parents[1], check=True,
            timeout=600 if scene == "vent_replay" else 330,
        )
        subprocess.run(
            ["ffmpeg", "-v", "error", "-y", "-i", str(movie), "-c:a", "aac",
             "-c:v", "libx264", "-pix_fmt", "yuv420p", "-crf", "20",
             "-movflags", "+faststart", str(destination)], check=True, timeout=120,
        )


if __name__ == "__main__":
    main()
