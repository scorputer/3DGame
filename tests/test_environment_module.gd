extends SceneTree

const EnvironmentRules = preload("res://scripts/simulation/environment_module.gd")
const KEYS := ["cosmology", "stellar_systems", "planets", "chemistry"]

var _failures := 0
var _checks := 0

func _initialize() -> void:
	var empty := {"cosmology": 0, "stellar_systems": 0, "planets": 0, "chemistry": 0}
	var one := EnvironmentRules.advance(42, empty, "")
	_expect(one.size() == KEYS.size() and one.has_all(KEYS), "exact interface")
	_expect(int(one["cosmology"]) > 0 and one["stellar_systems"] == 0, "no same-tick propagation")
	_expect(empty["cosmology"] == 0, "input preserved")
	var two := EnvironmentRules.advance(42, one, "")
	_expect(int(two["stellar_systems"]) > 0 and two["planets"] == 0, "stellar gate uses prior tick")
	_expect(_run(42, 16) == _run(42, 16), "same seed, same trajectory")
	_expect(_run(42, 5) != _run(43, 5), "different profiles change the trajectory")
	var favorable := _run(42, 30)
	_expect(int(favorable["chemistry"]) > 0, "favorable world reaches chemistry")
	var low_suitability := _run(0, 100)
	_expect(int(low_suitability["stellar_systems"]) > 0 and int(low_suitability["planets"]) > 0,
			"low suitability still forms stars and planets")
	_expect(low_suitability["chemistry"] == 0, "low suitability stalls before chemistry without a forced block")
	var blocked := _run(42, 100, "planets")
	_expect(int(blocked["stellar_systems"]) > 0 and blocked["planets"] == 0 and blocked["chemistry"] == 0,
			"forced block does not change predecessors or enable successors")
	var saturated := _run(-1, 100)
	for key in KEYS:
		_expect(typeof(saturated[key]) == TYPE_INT and saturated[key] >= 0 and saturated[key] <= 100,
				"bounded integer at " + key)
	print("=== ENVIRONMENT MODULE: %d passed, %d failed ===" % [_checks - _failures, _failures])
	quit(0 if _failures == 0 else 1)

func _run(world_seed: int, ticks: int, blocked_scale: String = "") -> Dictionary:
	var state: Dictionary = {}
	for i in range(ticks):
		state = EnvironmentRules.advance(world_seed, state, blocked_scale)
	return state

func _expect(condition: bool, label: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		push_error("Environment module failed: " + label)
