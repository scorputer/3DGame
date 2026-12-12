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

# Every file must come from this invocation, including both sides of the UI check.
EXPECTED_CAPTURES = {
    "creator_matrix": (
        "00_baseline_scales", "palette_categories", "skin_palette", "palette_options", "paddle_fin",
        "example_octopus", "example_moon_jelly", "example_sea_star", "example_tide_snail",
        "parts_movement", "parts_senses", "parts_defense", "parts_shells", "parts_tails",
        "parts_tentacles", "parts_mouths", "chitin_after_input", "01_mucous_tadpole_3seg",
        "02_scales_swimmer_8seg", "03_chitin_armored_16seg",
        "04_biolum_serpent_24seg", "05_feathers_glider_10seg",
        *(f"stress_{skin}_{girth:03d}"
          for skin in ("mucous", "scales", "chitin", "biolum", "feathers")
          for girth in (40, 100, 220)),
    ),
    "biome_bench": (
        "01_creature_macro_closeup", "02_devonian_shoreline_wide",
        "03_underwater_reef_mood", "04_dry_mudflat_cooksonia",
        "05_hydrothermal_geyser_closeup",
    ),
}


def missing_captures(output):
    """Return evidence paths absent from the per-run output directory."""
    missing = []
    for directory, names in EXPECTED_CAPTURES.items():
        for name in names:
            path = output / directory / f"{name}.png"
            if not path.is_file() or path.stat().st_size == 0:
                missing.append(path)
    return missing


def run(name, command, output, env, summary=None, timeout=240):
    """A Godot script error can leave the process exit code at zero."""
    log = output / f"{name}.log"
    print(f"Running {name}. Log: {log}", flush=True)
    with log.open("w", encoding="utf-8") as stream:
        try:
            result = subprocess.run(
                command, cwd=ROOT, env=env, stdout=stream,
                stderr=subprocess.STDOUT, timeout=timeout, check=False,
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
    simulation = run(
        "multiscale-simulation",
        [GODOT, "--headless", "--script", "tests/test_multiscale_simulation.gd"],
        output, env, r"=== MULTISCALE SIMULATION: [1-9]\d* passed, 0 failed ===",
    )
    environment = run(
        "environment-module", [GODOT, "--headless", "--script", "tests/test_environment_module.gd"],
        output, env, r"=== ENVIRONMENT MODULE: [1-9]\d* passed, 0 failed ===",
    )
    centerline_placement = run(
        "centerline-placement", [GODOT, "--headless", "--script", "tests/test_centerline_placement.gd"],
        output, env, r"=== CENTERLINE PLACEMENT: [1-9]\d* passed, 0 failed ===",
    )
    predator_pressure = run(
        "predator-pressure", [GODOT, "--headless", "--script", "tests/test_predator_pressure_challenge.gd"],
        output, env, r"=== PREDATOR PRESSURE: [1-9]\d* passed, 0 failed ===",
    )
    habitat_competition = run(
        "habitat-competition", [GODOT, "--headless", "--script", "tests/test_habitat_competition.gd"],
        output, env, r"=== HABITAT COMPETITION: [1-9]\d* passed, 0 failed ===",
    )
    living_systems = run(
        "living-systems", [GODOT, "--headless", "--script", "tests/test_living_systems_module.gd"],
        output, env, r"=== LIVING SYSTEMS MODULE: [1-9]\d* passed, 0 failed ===",
    )
    society = run(
        "society-exploration", [GODOT, "--headless", "--script", "tests/test_society_exploration_module.gd"],
        output, env, r"=== SOCIETY AND EXPLORATION: [1-9]\d* passed, 0 failed ===",
    )
    timeline = run(
        "multiscale-timeline", [GODOT, "--headless", "--script", "tests/test_multiscale_timeline.gd"],
        output, env, r"=== MULTISCALE TIMELINE: [1-9]\d* passed, 0 failed ===",
    )
    timeline_lobby = run(
        "timeline-lobby", [GODOT, "--headless", "--script", "tests/test_timeline_lobby.gd"],
        output, env, r"=== TIMELINE LOBBY: [1-9]\d* passed, 0 failed ===",
    )
    # Launch through project.godot so a broken player entry scene fails CI.
    habitat_sandbox_lobby = run(
        "habitat-sandbox-lobby", [GODOT, "--headless", "--script", "tests/test_habitat_sandbox_lobby.gd"],
        output, env, r"=== HABITAT SANDBOX LOBBY: [1-9]\d* passed, 0 failed ===",
    )
    startup = run(
        "startup", [GODOT, "--headless", "--quit-after", "5"], output, env,
    )
    touch = run(
        "mobile-touch",
        [GODOT, "--headless", "--fixed-fps", "60",
         "res://tests/mobile_touch.tscn"],
        output, env, r"=== MOBILE TOUCH SUMMARY: 0 failed ===",
    )
    desktop_movement = run(
        "desktop-movement",
        [GODOT, "--headless", "--fixed-fps", "60", "res://tests/desktop_movement.tscn"],
        output, env, r"=== DESKTOP MOVEMENT: [1-9]\d* passed, 0 failed ===",
    )
    motion = run(
        "creature-motion",
        [GODOT, "--headless", "--fixed-fps", "60",
         "res://tests/creature_motion.tscn"],
        output, env, r"=== MOTION SUMMARY: [1-9]\d* passed, 0 failed ===",
    )
    encounter = run(
        "vent-encounter",
        [GODOT, "--headless", "--fixed-fps", "60",
         "res://tests/vent_encounter.tscn"],
        output, env, r"=== VENT SUMMARY: [1-9]\d* passed, 0 failed ===",
    )
    discovery = run(
        "discovery", [GODOT, "--headless", "--fixed-fps", "60",
                      "res://tests/discovery.tscn"],
        output, env, r"=== DISCOVERY SUMMARY: [1-9]\d* passed, 0 failed ===",
    )
    lobby = run(
        "discovery-route", [GODOT, "--headless", "--fixed-fps", "60",
                            "res://tests/discovery_route.tscn"],
        output, env, r"=== DISCOVERY ROUTE: [1-9]\d* passed, 0 failed ===",
    )
    gestures = run(
        "part-gestures", [GODOT, "--headless", "--fixed-fps", "60",
                          "res://tests/editor_gestures.tscn"],
        output, env, r"=== EDITOR GESTURES: [1-9]\d* passed, 0 failed ===",
    )
    feeding = run(
        "discovery-feeding", [GODOT, "--headless", "--fixed-fps", "60",
                              "res://tests/discovery_feeding.tscn"],
        output, env, r"=== FEEDING SUMMARY: [1-9]\d* passed, 0 failed ===",
    )
    ocean = run(
        "ocean-biome", [GODOT, "--headless", "--fixed-fps", "60",
                        "res://tests/ocean_biome.tscn"],
        output, env, r"=== OCEAN BIOME: [1-9]\d* passed, 0 failed ===",
    )
    props = run(
        "world-prop-clearance", [GODOT, "--headless", "--fixed-fps", "60",
                                 "res://tests/world_prop_clearance.tscn"],
        output, env, r"=== WORLD PROP CLEARANCE: [1-9]\d* passed, 0 failed ===",
    )
    extra_gates = []
    for scene, marker in (("body_plans", "BODY PLANS"),
                          ("life_cycle", "LIFE CYCLE"),
                          ("inheritance", "INHERITANCE"),
                          ("creature_framing", "FRAMING"),
                          ("ocean_encounters", "OCEAN ENCOUNTERS"),
                          ("first_swim", "FIRST SWIM"),
                          ("torso_sculpt", "TORSO SCULPT"),
                          ("contact_rewards", "CONTACT REWARDS")):
        extra_gates.append(run(
            scene, [GODOT, "--headless", "--fixed-fps", "60",
                    f"res://tests/{scene}.tscn"],
            output, env, rf"=== {marker}: [1-9]\d* passed, 0 failed ===",
        ))
    passed = all((units, centerline_placement, simulation, environment, habitat_competition, predator_pressure, living_systems, society, timeline, timeline_lobby, habitat_sandbox_lobby,
                  startup, touch, desktop_movement, motion, encounter, discovery,
                  lobby, gestures, feeding, ocean, props, *extra_gates))
    rendered_timeline = run(
        "rendered-timeline", [GODOT, "--rendering-method", "gl_compatibility",
                              "--audio-driver", "Dummy", "--script", "tests/test_timeline_lobby.gd"],
        output, env, r"=== TIMELINE LOBBY: [1-9]\d* passed, 0 failed ===",
    )
    passed = passed and rendered_timeline and (output / "timeline-preview.png").is_file()
    rendered_habitat = run(
        "rendered-habitat-sandbox", [GODOT, "--rendering-method", "gl_compatibility",
                                      "--audio-driver", "Dummy", "--script", "tests/test_habitat_sandbox_lobby.gd"],
        output, env, r"=== HABITAT SANDBOX LOBBY: [1-9]\d* passed, 0 failed ===",
    )
    passed = passed and rendered_habitat and (output / "habitat-sandbox-portrait.png").is_file()
    rendered_pointer = run(
        "rendered-pointer", [GODOT, "--rendering-method", "gl_compatibility",
                             "--audio-driver", "Dummy", "--fixed-fps", "60",
                             "res://tests/desktop_movement.tscn", "--", "--capture-pointer"],
        output, env, r"=== DESKTOP MOVEMENT: [1-9]\d* passed, 0 failed ===",
    )
    passed = passed and rendered_pointer and (output / "selected-hatchling.png").is_file()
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
    if os.environ.get("GITHUB_ACTIONS") or os.environ.get("LUCA_RECORD_REPLAY"):
        for replay, marker in (("bodies", "BODIES"), ("inheritance", "INHERITANCE"), ("courtship", "COURTSHIP"), ("chase", "CHASE"), ("encounters", "ENCOUNTERS"), ("ocean", "OCEAN"), ("editor", "EDITOR"), ("shoreline", "SHORELINE"), ("vent", "SHELF")):
            clip = output / f"{replay}.mp4"
            recorded = run(
                f"{replay}-replay",
                [sys.executable, "tools/record_shoreline.py", str(clip)],
                output, env,
                rf"=== {marker} REPLAY: PASS ===",
                # Allow the recorder to finish both rendering and video encoding.
                timeout=735 if replay == "vent" else 375,
            )
            passed = passed and recorded and clip.is_file() and clip.stat().st_size > 0
            if replay == "editor":
                passed = passed and all((output / name).is_file() for name in
                                        ("part-box.png", "torso-sculpt.png"))
    missing = missing_captures(output)
    for path in missing:
        print(f"Missing required capture: {path}", file=sys.stderr)
    return 0 if passed and not missing else 1


if __name__ == "__main__":
    sys.exit(main())
