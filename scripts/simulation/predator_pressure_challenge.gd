extends RefCounted
## Optional fictional challenge, not timeline history or a survival prediction.

const Competition = preload("res://scripts/simulation/habitat_competition.gd")
const DNA_BUDGET := 6
const MIN_TARGET_SIZE := 65
const MAX_TARGET_PACE := 44
const HIGH_PRESSURE := 60
const SCORE_MAX := 100

## Body is (base size, base pace); spend is (armor, speed, venom).
## Targeting uses the unmodified body; spending is a response to the threat.
static func evaluate(habitat: String, body: Vector2i, spend: Vector3i, world_seed: int = 42,
		ticks: int = Competition.SAMPLE_TICKS) -> Dictionary:
	if not Competition.PROFILES.has(habitat):
		return {"valid": false, "reason": "unknown_habitat"}
	if not _is_valid_spend(spend):
		return {"valid": false, "reason": "invalid_allocation"}
	var spent := spend.x + spend.y + spend.z
	if spent > DNA_BUDGET:
		return {"valid": false, "reason": "over_budget"}

	var size := clampi(body.x, 0, SCORE_MAX)
	var pace := clampi(body.y, 0, SCORE_MAX)
	var targeted := size >= MIN_TARGET_SIZE and pace <= MAX_TARGET_PACE
	var ecosystem: Dictionary = Competition.compare(world_seed, ticks)[habitat]
	var profile: Dictionary = Competition.PROFILES[habitat]
	var stock: int = ecosystem["food"]
	var pressure := 0
	var mitigation := 0
	if targeted:
		# Scarcity nudges encounter pressure upward in this authored model.
		pressure = mini(SCORE_MAX, 2 * (size - MIN_TARGET_SIZE) + 2 * (MAX_TARGET_PACE + 1 - pace)
				+ floori((SCORE_MAX - stock) / 4.0))
		mitigation = mini(pressure, _protection(spend, int(profile["speed_weight"])))
	return {
		"valid": true,
		"targeted": targeted,
		"high_pressure": pressure >= HIGH_PRESSURE,
		"food_stock": stock,
		"spent": spent,
		"remaining": DNA_BUDGET - spent,
		"pressure_before": pressure,
		"mitigation": mitigation,
		"pressure_after": pressure - mitigation,
	}

static func _is_valid_spend(spend: Vector3i) -> bool:
	# Bound components before adding so oversized input cannot overflow the sum.
	return spend.x >= 0 and spend.x <= DNA_BUDGET and spend.y >= 0 and spend.y <= DNA_BUDGET \
			and spend.z >= 0 and spend.z <= DNA_BUDGET

static func _protection(spend: Vector3i, speed_weight: int) -> int:
	var armor := spend.x
	var speed := spend.y
	var venom := spend.z
	# Open water favors escape. In cover, armor and fictional deterrence
	# work together against close encounters.
	var pursuit := 2 * armor + 8 * speed + 3 * venom
	var cover := 7 * armor + 2 * speed + 6 * venom + 2 * mini(armor, venom)
	return floori((pursuit * speed_weight + cover * (100 - speed_weight)) / 100.0)
