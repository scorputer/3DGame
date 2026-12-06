extends RefCounted
## Environment rules for the multiscale simulation. Scores are game abstractions.
## Each domain reads only the previous tick and a stable, seed-authored profile.

const SCORE_MAX := 100
const STELLAR_GATE := 12
const PLANET_GATE := 18
const CHEMISTRY_GATE := 28
const PROFILE_COUNT := 5

static func advance(world_seed: int, previous: Dictionary, blocked_scale: String) -> Dictionary:
	var profile := posmod(world_seed, PROFILE_COUNT)
	var cosmology: int = previous.get("cosmology", 0)
	var stars: int = previous.get("stellar_systems", 0)
	var planets: int = previous.get("planets", 0)
	var chemistry: int = previous.get("chemistry", 0)

	# Profile 0 supports star and planet formation but not chemistry-ready niches.
	var planet_limit := 18 if profile == 0 else 65 + profile * 8
	var chemistry_limit := 50 + profile * 10

	return {
		"cosmology": _grow(cosmology, 13 + profile, SCORE_MAX, blocked_scale != "cosmology"),
		"stellar_systems": _grow(stars, 9 + profile, SCORE_MAX,
				cosmology >= STELLAR_GATE and blocked_scale != "stellar_systems"),
		"planets": _grow(planets, 7 + profile, planet_limit,
				stars >= PLANET_GATE and blocked_scale != "planets"),
		"chemistry": _grow(chemistry, 5 + profile, chemistry_limit,
				planets >= CHEMISTRY_GATE and blocked_scale != "chemistry"),
	}

static func _grow(current: int, amount: int, limit: int, enabled: bool) -> int:
	var bounded := clampi(current, 0, SCORE_MAX)
	if not enabled:
		return bounded
	# Preserve existing scores restored from a snapshot even above the profile cap.
	return maxi(bounded, mini(limit, bounded + amount))
