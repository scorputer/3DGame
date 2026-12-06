extends RefCounted
## Toy ordinal rules for independently testable living-system interfaces.
## Not a chemical, genetic, or fitness prediction. Read only the prior snapshot.

const SIGNAL_MAX := 100
const SEED_RANGE := 1009
const WET_SPECIALIST := "wet_specialist"
const DRY_SPECIALIST := "dry_specialist"

static func advance(world_seed: int, previous: Dictionary, blocked_scale: String) -> Dictionary:
	var chemistry := _signal(previous, "chemistry")
	var biology := _signal(previous, "biology")
	var ecology := _signal(previous, "ecology")
	var cognition := _signal(previous, "cognition")
	var seed_part := posmod(world_seed, SEED_RANGE)
	var wetness := _habitat_wetness(seed_part, _signal(previous, "planets"), chemistry)

	# Chemistry enables simple viability; the range describes in-game conditions.
	var viability := 1 + floori(chemistry / 20.0) + floori((100 - absi(50 - wetness)) / 35.0)
	# One of two toy strategies is locally more common, but not globally superior.
	var resident := WET_SPECIALIST if seed_part % 2 == 0 else DRY_SPECIALIST
	var fit := trait_fit(resident, wetness)
	var opportunity := 1 + floori(biology / 20.0) + floori(fit / 18.0)
	# Ecology makes persistent encounters possible. The number is not intelligence.
	var learning := 1 + floori(ecology / 18.0) + seed_part % 3

	return {
		"biology": _next(biology, chemistry, viability, blocked_scale == "biology"),
		"ecology": _next(ecology, biology, opportunity, blocked_scale == "ecology"),
		"cognition": _next(cognition, ecology, learning, blocked_scale == "cognition"),
	}

## Comparing both strategies in two habitats demonstrates that there is no
## universally best trait. A score is a design fixture on a 0..100 scale.
static func trait_fit(strategy: String, wetness: int) -> int:
	var wet := clampi(wetness, 0, SIGNAL_MAX)
	if strategy == WET_SPECIALIST:
		return wet
	if strategy == DRY_SPECIALIST:
		return SIGNAL_MAX - wet
	return 0

static func _habitat_wetness(seed_part: int, planets: int, chemistry: int) -> int:
	return clampi(20 + posmod(seed_part * 31, 61) + floori((planets - chemistry) / 5.0), 0, SIGNAL_MAX)

static func _signal(previous: Dictionary, key: String) -> int:
	return clampi(int(previous.get(key, 0)), 0, SIGNAL_MAX)

static func _next(current: int, upstream: int, delta: int, blocked: bool) -> int:
	return current if blocked or upstream == 0 else mini(SIGNAL_MAX, current + delta)
