extends SceneTree

const Simulation = preload("res://scripts/simulation/multiscale_simulation.gd")
var _failures: int = 0
var _checks: int = 0

func _initialize() -> void:
	var first := Simulation.new(42)
	var second := Simulation.new(42)
	var other := Simulation.new(-1)
	var blocked := Simulation.new(42, "chemistry")
	var barren := Simulation.new(0)
	var grounded := Simulation.new(1)
	var first_signal_ticks: Dictionary = {"cosmology": 1}
	_expect(first.snapshot()["signals"].size() == 10, "ten scale signals exist")
	first.step()
	second.step()
	other.step()
	blocked.step()
	var signals: Dictionary = first.snapshot()["signals"]
	_expect(int(signals["cosmology"]) > 0, "the root scale advances")
	_expect(signals["stellar_systems"] == 0, "downstream waits for a prior tick")
	_expect(signals != other.snapshot()["signals"], "seed affects the trajectory")
	var checkpoint := first.snapshot()
	var old_schema := checkpoint.duplicate(true)
	old_schema["schema_version"] = 2
	_expect(not Simulation.new().restore(old_schema), "v2 transition rules are not restored as v3")
	var resumed := Simulation.new()
	_expect(resumed.restore(checkpoint), "versioned snapshot restores")
	checkpoint["signals"]["cosmology"] = -42
	_expect(not resumed.restore(checkpoint), "invalid signal rejected")
	_expect(first.snapshot() == resumed.snapshot(), "rejection leaves state unchanged")
	for i in range(255):
		first.step()
		second.step()
		resumed.step()
		blocked.step()
		barren.step()
		grounded.step()
		var snapshot := first.snapshot()
		for scale in Simulation.SCALES:
			if not first_signal_ticks.has(scale) and int(snapshot["signals"][scale]) > 0:
				first_signal_ticks[scale] = snapshot["tick"]
	for index in range(1, Simulation.SCALES.size()):
		var before: String = Simulation.SCALES[index - 1]
		var after: String = Simulation.SCALES[index]
		_expect(first_signal_ticks.get(after, -1) > first_signal_ticks.get(before, -1),
			after + " follows prior-tick " + before)
	_expect(first_signal_ticks.get("societies") == 24
		and first_signal_ticks.get("civilizations") == 31
		and first_signal_ticks.get("cosmic_exploration") == 43,
		"shared read-only diagnostics preserve the original seed-42 history")
	var barren_signals: Dictionary = barren.snapshot()["signals"]
	_expect(barren_signals["planets"] > 0 and barren_signals["chemistry"] == 0,
		"some seeded worlds have planets but no suitable chemistry")
	_expect(barren_signals["biology"] == 0 and barren_signals["cosmic_exploration"] == 0,
		"natural suitability failure propagates across modules")
	var grounded_signals: Dictionary = grounded.snapshot()["signals"]
	_expect(grounded_signals["civilizations"] > 0 and grounded_signals["cosmic_exploration"] == 0,
		"some civilizations remain planet-bound on their own world")
	_expect(first.snapshot() == second.snapshot(), "same seed and ticks are deterministic")
	_expect(first.snapshot() == resumed.snapshot(), "restore continues the same trajectory")
	_expect(int(first.snapshot()["signals"]["cosmic_exploration"]) > 0, "signal crosses all ten interfaces")
	_expect(int(blocked.snapshot()["signals"]["planets"]) > 0, "blocked prerequisite leaves upstream active")
	_expect(int(blocked.snapshot()["signals"]["biology"]) == 0, "no biology without chemistry")
	_expect(int(blocked.snapshot()["signals"]["cosmic_exploration"]) == 0, "no exploration while prerequisite is blocked")
	var blocked_resumed := Simulation.new()
	_expect(blocked_resumed.restore(blocked.snapshot()), "blocked snapshot restores")
	blocked.step()
	blocked_resumed.step()
	_expect(blocked.snapshot() == blocked_resumed.snapshot(), "blocked state persists on replay")
	print("=== MULTISCALE SIMULATION: %d passed, %d failed ===" % [_checks - _failures, _failures])
	quit(0 if _failures == 0 else 1)

func _expect(condition: bool, label: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		push_error("Multiscale simulation failed: " + label)
