extends SceneTree

const Simulation = preload("res://scripts/simulation/multiscale_simulation.gd")
var _failures: int = 0
var _checks: int = 0

func _initialize() -> void:
	var first := Simulation.new(42)
	var second := Simulation.new(42)
	var other := Simulation.new(-1)
	var blocked := Simulation.new(42, "chemistry")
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
	var resumed := Simulation.new()
	_expect(resumed.restore(checkpoint), "versioned snapshot restores")
	checkpoint["signals"]["cosmology"] = -42
	_expect(not resumed.restore(checkpoint), "invalid signal rejected")
	_expect(first.snapshot() == resumed.snapshot(), "rejection leaves state unchanged")
	for i in range(11):
		first.step()
		second.step()
		resumed.step()
		blocked.step()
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
