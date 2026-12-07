extends RefCounted
## Authored game scores, not claims about intelligence, culture or physics.
## Growth requires support in the previous tick; a missing gate pauses growth.

const MAX_SCORE := 100
const SOCIETY_COGNITION := 24
const SOCIETY_ECOLOGY := 18
const CIVILIZATION_SOCIETY := 40
const CIVILIZATION_ECOLOGY := 38
const CIVILIZATION_CHEMISTRY := 30
const EXPLORATION_CIVILIZATION := 60
const EXPLORATION_ECOLOGY := 60
const EXPLORATION_PLANETS := 78
const EXPLORATION_STARS := 60

static func advance(world_seed: int, previous: Dictionary, blocked_scale: String) -> Dictionary:
	var societies := _score(previous, "societies")
	var civilizations := _score(previous, "civilizations")
	var exploration := _score(previous, "cosmic_exploration")
	var ecology := _score(previous, "ecology")
	var cognition := _score(previous, "cognition")
	var chemistry := _score(previous, "chemistry")
	var planets := _score(previous, "planets")
	var stars := _score(previous, "stellar_systems")
	var profile := posmod(world_seed, 5)
	var society_ready := cognition >= SOCIETY_COGNITION and ecology >= SOCIETY_ECOLOGY
	var civilization_ready := (societies >= CIVILIZATION_SOCIETY
			and ecology >= CIVILIZATION_ECOLOGY and chemistry >= CIVILIZATION_CHEMISTRY)
	var exploration_ready := (civilizations >= EXPLORATION_CIVILIZATION
			and ecology >= EXPLORATION_ECOLOGY and planets >= EXPLORATION_PLANETS
			and stars >= EXPLORATION_STARS)
	return {
		"societies": _grow(societies, 2 + profile + floori(ecology / 25.0),
				society_ready and blocked_scale != "societies"),
		"civilizations": _grow(civilizations, 2 + floori(mini(ecology, chemistry) / 20.0),
				civilization_ready and blocked_scale != "civilizations"),
		"cosmic_exploration": _grow(exploration, 1 + floori(mini(planets, stars) / 20.0),
				exploration_ready and blocked_scale != "cosmic_exploration"),
	}

static func _score(previous: Dictionary, key: String) -> int:
	return clampi(int(previous.get(key, 0)), 0, MAX_SCORE)

static func _grow(current: int, amount: int, ready: bool) -> int:
	return mini(MAX_SCORE, current + amount) if ready else current
