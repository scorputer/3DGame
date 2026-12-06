extends SceneTree

const Living = preload("res://scripts/simulation/living_systems_module.gd")
var _failures := 0
var _checks := 0

func _initialize() -> void:
	var previous := {"planets": 62, "chemistry": 60, "biology": 0, "ecology": 0, "cognition": 0}
	var copy := previous.duplicate(true)
	var first := Living.advance(42, previous, "")
	_expect(first.keys() == ["biology", "ecology", "cognition"], "only living scale keys")
	_expect(first["biology"] > 0 and first["ecology"] == 0 and first["cognition"] == 0, "biology activates alone")
	_expect(previous == copy, "caller state remains unchanged")
	_expect(first == Living.advance(42, previous, ""), "same seed and input replay exactly")
	previous.merge(first, true)
	var second := Living.advance(42, previous, "")
	_expect(second["ecology"] > 0 and second["cognition"] == 0, "ecology sees prior biology only")
	previous.merge(second, true)
	_expect(Living.advance(42, previous, "")["cognition"] > 0, "cognition waits for prior ecology")
	_expect(Living.advance(5, previous, "") != Living.advance(42, previous, ""), "different seeds can choose different outcome")
	for blocked in ["chemistry", "biology", "ecology", "cognition"]:
		var fixture := {"planets": 62, "chemistry": 0 if blocked == "chemistry" else 60, "biology": 0, "ecology": 0, "cognition": 0}
		for i in range(12):
			fixture.merge(Living.advance(42, fixture, blocked), true)
		_expect(fixture["cognition"] == 0, "blocked %s prevents cognition reaching nonzero" % blocked)
	_expect(Living.trait_fit(Living.WET_SPECIALIST, 80) > Living.trait_fit(Living.DRY_SPECIALIST, 80), "wet specialist wins wet habitat")
	_expect(Living.trait_fit(Living.WET_SPECIALIST, 20) < Living.trait_fit(Living.DRY_SPECIALIST, 20), "dry specialist wins dry habitat")
	var dry := {"planets": 5, "chemistry": 50, "biology": 35, "ecology": 0, "cognition": 0}
	var wet := dry.duplicate()
	wet["planets"] = 95
	_expect(Living.advance(0, wet, "")["ecology"] > Living.advance(0, dry, "")["ecology"], "wet specialist ecology grows faster in wetter habitat")
	_expect(Living.advance(1, dry, "")["ecology"] > Living.advance(1, wet, "")["ecology"], "dry specialist ecology grows faster in drier habitat")
	var high := {"planets": 100, "chemistry": 100, "biology": 99, "ecology": 99, "cognition": 99}
	var capped := Living.advance(-9223372036854775807 - 1, high, "")
	_expect(capped == {"biology": 100, "ecology": 100, "cognition": 100}, "bounded signals with extreme negative seed")
	_expect(Living.advance(42, high, "ecology")["ecology"] == 99, "block stops growth but does not erase prior signal")
	print("=== LIVING SYSTEMS MODULE: %d passed, %d failed ===" % [_checks - _failures, _failures])
	quit(0 if _failures == 0 else 1)

func _expect(condition: bool, label: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		push_error("Living systems module: " + label)
