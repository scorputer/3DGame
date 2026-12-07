extends RefCounted
## Authored game scores, not claims about intelligence, culture or physics.
## Growth requires support in the previous tick; a missing gate pauses growth.

const MAX_SCORE := 100
const Requirements = preload("res://scripts/simulation/milestone_requirements.gd")

static func advance(world_seed: int, previous: Dictionary, blocked_scale: String) -> Dictionary:
	var societies := _score(previous, "societies")
	var civilizations := _score(previous, "civilizations")
	var exploration := _score(previous, "cosmic_exploration")
	var ecology := _score(previous, "ecology")
	var chemistry := _score(previous, "chemistry")
	var planets := _score(previous, "planets")
	var stars := _score(previous, "stellar_systems")
	var profile := posmod(world_seed, 5)
	return {
		"societies": _grow(societies, 2 + profile + floori(ecology / 25.0),
				Requirements.is_ready("societies", previous) and blocked_scale != "societies"),
		"civilizations": _grow(civilizations, 2 + floori(mini(ecology, chemistry) / 20.0),
				Requirements.is_ready("civilizations", previous) and blocked_scale != "civilizations"),
		"cosmic_exploration": _grow(exploration, 1 + floori(mini(planets, stars) / 20.0),
				Requirements.is_ready("cosmic_exploration", previous) and blocked_scale != "cosmic_exploration"),
	}

static func _score(previous: Dictionary, key: String) -> int:
	return clampi(int(previous.get(key, 0)), 0, MAX_SCORE)

static func _grow(current: int, amount: int, ready: bool) -> int:
	return mini(MAX_SCORE, current + amount) if ready else current
