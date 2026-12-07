extends SceneTree

const Rules = preload("res://scripts/simulation/society_exploration_module.gd")
const SCALES := ["societies", "civilizations", "cosmic_exploration"]
var _failures := 0
var _checks := 0

func _initialize() -> void:
	var cold := Rules.advance(42, {}, "")
	_expect(cold.size() == 3 and cold.has_all(SCALES), "exact output contract")
	_expect(cold.values() == [0, 0, 0], "cold start has no unearned progress")
	var base := {"stellar_systems": 60, "planets": 78, "chemistry": 30,
			"ecology": 60, "cognition": 24}
	var society_start := Rules.advance(42, base, "")
	_expect(society_start["societies"] > 0 and society_start["civilizations"] == 0,
			"support starts societies but does not bypass the civilization gate")
	_expect(society_start == Rules.advance(42, base, "") and base.size() == 5,
			"deterministic result without input mutation")
	_expect(society_start != Rules.advance(43, base, ""), "seed changes growth rates")
	var no_cognition := base.duplicate()
	no_cognition["cognition"] = 23
	_expect(Rules.advance(42, no_cognition, "")["societies"] == 0, "cognition support required")
	var no_ecology := base.duplicate()
	no_ecology["ecology"] = 17
	_expect(Rules.advance(42, no_ecology, "")["societies"] == 0, "ecological support required")
	var pre_threshold := base.duplicate()
	pre_threshold["societies"] = 39
	var crossing := Rules.advance(42, pre_threshold, "")
	_expect(crossing["societies"] >= 40 and crossing["civilizations"] == 0,
			"threshold crossed this tick does not unlock a downstream stage")
	var civilization_start := base.duplicate()
	civilization_start["societies"] = 40
	_expect(Rules.advance(42, civilization_start, "")["civilizations"] > 0, "civilization boundary unlocks")
	var no_chemistry := civilization_start.duplicate()
	no_chemistry["chemistry"] = 29
	_expect(Rules.advance(42, no_chemistry, "")["civilizations"] == 0, "civilization needs chemistry")
	var supported := civilization_start.duplicate()
	supported["civilizations"] = 60
	_expect(Rules.advance(42, supported, "")["cosmic_exploration"] > 0, "full support starts exploration")
	for gate in ["stellar_systems", "planets", "ecology", "civilizations"]:
		var unsupported := supported.duplicate()
		unsupported[gate] = int(unsupported[gate]) - 1
		_expect(Rules.advance(42, unsupported, "")["cosmic_exploration"] == 0,
				"exploration stops below the gate: " + gate)
	var limited := base.duplicate()
	limited["planets"] = 73
	for i in range(100):
		limited.merge(Rules.advance(1, limited, ""), true)
	_expect(limited["societies"] == 100 and limited["civilizations"] == 100
			and limited["cosmic_exploration"] == 0, "viable civilization can remain planet-bound")
	for scale in SCALES:
		var blocked := Rules.advance(42, supported, scale)
		_expect(blocked[scale] == supported.get(scale, 0), "forced block pauses " + scale)
	var saturated := supported.duplicate()
	for scale in SCALES:
		saturated[scale] = 99
	var bounded := Rules.advance(-9223372036854775807, saturated, "")
	for scale in SCALES:
		_expect(typeof(bounded[scale]) == TYPE_INT and bounded[scale] == 100, "bounded integer: " + scale)
	print("=== SOCIETY AND EXPLORATION: %d passed, %d failed ===" % [_checks - _failures, _failures])
	quit(0 if _failures == 0 else 1)

func _expect(condition: bool, label: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		push_error("Society and exploration failed: " + label)
