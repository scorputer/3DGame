extends Node
## Headless CLI Test Runner Scene Script for Godot 4.7.2 CI/CD.
## Usage: godot --headless --path . res://tests/run_tests.tscn

const SUITES := [
	"res://tests/suites/test_creature_dna.gd",
	"res://tests/suites/test_dna_storage_png.gd",
	"res://tests/suites/test_ecology_and_world.gd",
	"res://tests/suites/test_biome_and_interactions.gd",
	"res://tests/suites/test_creator_limits_smoke.gd",
]


func _ready() -> void:
	print("=== LUCA: Genesis to Cosmos — Godot 4.7.2 Built-In Test Suite ===")
	var total_pass := 0
	var total_fail := 0

	for suite_path in SUITES:
		var script := load(suite_path)
		if script == null:
			push_error("Failed to load test suite: %s" % suite_path)
			total_fail += 1
			continue
		var suite = script.new()
		suite.run_all()
		total_pass += suite.passed
		total_fail += suite.failed
		print("[SUITE] %s -> %d passed, %d failed" % [suite_path.get_file(), suite.passed, suite.failed])
		for err in suite.failures:
			printerr("  ", err)

	print("=== SUMMARY: %d passed, %d failed ===" % [total_pass, total_fail])
	get_tree().quit(0 if total_fail == 0 else 1)
