extends RefCounted
## Shared thresholds for progression and for explaining the next milestone.
## The numbers are authored game scores, not physical observations.

const BY_SCALE := {
	"stellar_systems": {"cosmology": 12},
	"planets": {"stellar_systems": 18},
	"chemistry": {"planets": 28},
	"biology": {"chemistry": 1},
	"ecology": {"biology": 1},
	"cognition": {"ecology": 1},
	"societies": {"cognition": 24, "ecology": 18},
	"civilizations": {"societies": 40, "ecology": 38, "chemistry": 30},
	"cosmic_exploration": {"civilizations": 60, "ecology": 60, "planets": 78, "stellar_systems": 60},
}

static func is_ready(scale: String, signals: Dictionary) -> bool:
	var requirements: Dictionary = BY_SCALE.get(scale, {})
	for key in requirements:
		if int(signals.get(key, 0)) < int(requirements[key]):
			return false
	return true

static func unmet(scale: String, signals: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var requirements: Dictionary = BY_SCALE.get(scale, {})
	for key in requirements:
		var current := int(signals.get(key, 0))
		var needed := int(requirements[key])
		if current < needed:
			result.append({"scale": key, "current": current, "needed": needed})
	return result
