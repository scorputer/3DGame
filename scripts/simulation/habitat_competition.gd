extends RefCounted
## Experimental game scores, not biological predictions. Two fictional body
## plans compete for one food stock. Each transition uses only prior state.

const SAMPLE_TICKS := 24
const SCORE_MAX := 100
const PROFILES := {
	"open_water": {"speed_weight": 85, "food_cap": 90, "food_regen": 13},
	"sheltered_reef": {"speed_weight": 20, "food_cap": 100, "food_regen": 16},
}
const STREAMLINED := Vector2i(90, 30) # Speed, armor.
const ARMORED := Vector2i(38, 92)

## Compare two independent habitats from an equal starting population.
static func compare(world_seed: int, ticks: int = SAMPLE_TICKS) -> Dictionary:
	var count := clampi(ticks, 0, SCORE_MAX)
	var initial_food := 68 + posmod(posmod(world_seed, 1009) * 31, 13)
	var results := {}
	for habitat in PROFILES:
		var state := {"streamlined": 34, "armored": 34, "food": initial_food}
		for _index in range(count):
			state = advance(habitat, state)
		results[habitat] = state
	return results

## Simulation fixture: no creature spawns, save writes, or live game inputs.
static func advance(habitat: String, previous: Dictionary) -> Dictionary:
	if not PROFILES.has(habitat):
		return {}
	var profile: Dictionary = PROFILES[habitat]
	var food_cap: int = profile["food_cap"]
	var speed_weight: int = profile["speed_weight"]
	var streamlined := clampi(int(previous.get("streamlined", 0)), 0, SCORE_MAX)
	var armored := clampi(int(previous.get("armored", 0)), 0, SCORE_MAX)
	var food := clampi(int(previous.get("food", 0)), 0, food_cap)
	var density := floori((streamlined + armored) / 19.0)
	var forage := floori(food / 18.0)
	# Reef cover rewards protection; open water rewards speed. Armor
	# costs more to maintain in both, and neither body plan grows from zero.
	var swift_fit := _fit(STREAMLINED, speed_weight)
	var armored_fit := _fit(ARMORED, speed_weight)
	return {
		"streamlined": _grow(streamlined, 1 + floori(swift_fit / 12.0) + forage - density),
		"armored": _grow(armored, floori(armored_fit / 12.0) + forage - density),
		"food": clampi(food + int(profile["food_regen"]) - ceili((streamlined + armored) / 10.0), 0, food_cap),
	}

static func _fit(stats: Vector2i, speed_weight: int) -> int:
	return floori((stats.x * speed_weight + stats.y * (100 - speed_weight)) / 100.0)

static func _grow(current: int, delta: int) -> int:
	return clampi(current + delta, 0, SCORE_MAX) if current > 0 else 0
