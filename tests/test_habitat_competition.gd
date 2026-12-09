extends SceneTree

const Competition = preload("res://scripts/simulation/habitat_competition.gd")
const Simulation = preload("res://scripts/simulation/multiscale_simulation.gd")

var _failures := 0
var _checks := 0

func _initialize() -> void:
	var simulation := Simulation.new(42)
	var untouched := simulation.snapshot()
	var outlook := simulation.habitat_outlook()
	_expect(simulation.snapshot() == untouched, "habitat outlook does not advance the timeline")
	_expect(outlook == simulation.habitat_outlook(), "same seed replays exactly")
	_expect(outlook != Simulation.new(43).habitat_outlook(), "different seeds vary starting food stock")
	_expect(outlook["open_water"]["streamlined"] > outlook["open_water"]["armored"], "speed wins in open water")
	_expect(outlook["sheltered_reef"]["armored"] > outlook["sheltered_reef"]["streamlined"], "armor wins in sheltered reef")
	var equal_start := Competition.compare(42, 0)
	_expect(equal_start["open_water"] == equal_start["sheltered_reef"], "identical habitat starting points")
	var scarce := {"streamlined": 80, "armored": 40, "food": 0}
	var fed := scarce.duplicate()
	fed["food"] = 78
	_expect(Competition.advance("open_water", scarce)["streamlined"] < Competition.advance("open_water", fed)["streamlined"],
			"a limited food stock restrains growth")
	var alone := scarce.duplicate()
	alone["armored"] = 0
	var next := Competition.advance("open_water", alone)
	_expect(next["food"] > Competition.advance("open_water", scarce)["food"], "shared stock feels competition")
	_expect(next["armored"] == 0 and alone["food"] == 0, "no spontaneous births or input mutation")
	_expect(Competition.advance("not_a_habitat", fed).is_empty(), "unknown habitat rejected")
	for world_seed in [0, 1, 42, -9223372036854775807 - 1, 9223372036854775807]:
		for result in Competition.compare(world_seed, 1000).values():
			for score in result.values():
				_expect(typeof(score) == TYPE_INT and score >= 0 and score <= 100, "bounded integer at extreme seeds and duration")
	for _index in range(160):
		simulation.step()
	_expect(simulation.snapshot()["signals"]["cosmic_exploration"] > 0, "seed 42 still explores")
	_expect(simulation.habitat_outlook() == outlook, "outlook is independent of timeline tick")
	print("=== HABITAT COMPETITION: %d passed, %d failed ===" % [_checks - _failures, _failures])
	quit(0 if _failures == 0 else 1)

func _expect(condition: bool, label: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		push_error("Habitat competition: " + label)
