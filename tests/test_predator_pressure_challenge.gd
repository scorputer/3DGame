extends SceneTree

const Challenge = preload("res://scripts/simulation/predator_pressure_challenge.gd")
const Competition = preload("res://scripts/simulation/habitat_competition.gd")
const OPEN := "open_water"
const REEF := "sheltered_reef"
const PREY := Vector2i(82, 26)
const NONE := Vector3i.ZERO
const ARMOR := Vector3i(6, 0, 0)
const SPEED := Vector3i(0, 6, 0)
const VENOM := Vector3i(0, 0, 6)
const MIX := Vector3i(3, 0, 3)

var _checks := 0
var _failures := 0

func _initialize() -> void:
	_expect(not Challenge.evaluate("unknown", PREY, NONE)["valid"], "unknown habitat is rejected")
	_expect(not Challenge.evaluate(OPEN, PREY, Vector3i(-1, 0, 0))["valid"], "negative spend is rejected")
	_expect(not Challenge.evaluate(OPEN, PREY, Vector3i(2147483647, 2147483647, 1))["valid"],
			"oversized components are rejected")
	var overspend := Challenge.evaluate(OPEN, PREY, Vector3i(3, 3, 1))
	_expect(not overspend["valid"] and overspend["reason"] == "over_budget", "shared budget is enforced")
	_expect(not overspend.has("pressure_after"), "invalid allocation returns no comparison")
	_expect(not Challenge.evaluate(OPEN, Vector2i(64, 26), NONE)["targeted"], "small body not targeted")
	_expect(not Challenge.evaluate(OPEN, Vector2i(82, 45), NONE)["targeted"], "fast body not targeted")
	var boundary := Challenge.evaluate(OPEN, Vector2i(65, 44), SPEED)
	_expect(boundary["targeted"] and not boundary["high_pressure"], "threshold is not automatically high pressure")
	_expect(boundary["pressure_after"] == 0, "mitigation cannot exceed pressure")
	_expect(Challenge.evaluate(OPEN, Vector2i(100, 100), SPEED)["pressure_after"] == 0, "no pressure without targeting")

	# Mild encounters reward saving DNA rather than maxing every defense.
	var threshold_body := Vector2i(65, 44)
	var open_small := Challenge.evaluate(OPEN, threshold_body, Vector3i(0, 2, 0))
	_expect(open_small["pressure_after"] == 0 and open_small["remaining"] == 4,
			"two speed clear the mild open-water threat and save four DNA")
	_expect(Challenge.evaluate(OPEN, threshold_body, Vector3i(0, 1, 0))["pressure_after"] > 0,
			"one speed is not enough against the same open-water threat")
	var reef_small := Challenge.evaluate(REEF, threshold_body, Vector3i(1, 0, 0))
	_expect(reef_small["pressure_after"] == 0 and reef_small["remaining"] == 5,
			"one armor clears the mild reef threat and saves five DNA")
	_expect(Challenge.evaluate(REEF, threshold_body, NONE)["pressure_after"] > 0,
			"the mild reef threat does not clear without defense")

	var prior := Competition.compare(42)
	for habitat in [OPEN, REEF]:
		var baseline := Challenge.evaluate(habitat, PREY, NONE)
		_expect(baseline["targeted"] and baseline["high_pressure"], habitat + " demonstrates high pressure")
		_expect(baseline["pressure_after"] == baseline["pressure_before"], habitat + " no upgrade leaves pressure unchanged")
		_expect(baseline["food_stock"] == prior[habitat]["food"], habitat + " reads existing habitat food stock")
		var best := _check_budget(habitat, int(baseline["pressure_before"]))
		var expected := SPEED if habitat == OPEN else MIX
		_expect(best == [expected], habitat + " has the expected unique best plan across all legal spends")
		for plan in [ARMOR, SPEED, VENOM, MIX]:
			var sample := Challenge.evaluate(habitat, PREY, plan)
			_expect(sample["pressure_after"] < baseline["pressure_after"], habitat + " all presets reduce pressure")
			_expect(sample == Challenge.evaluate(habitat, PREY, plan), habitat + " deterministic replay")
	_expect(Challenge.evaluate(OPEN, PREY, NONE, 42, 0)["pressure_before"]
			< Challenge.evaluate(OPEN, PREY, NONE)["pressure_before"], "sample scarcity raises open-water pressure")
	var extreme := Challenge.evaluate(OPEN, Vector2i(2147483647, -2147483647), SPEED, -9223372036854775807 - 1)
	_expect(extreme["pressure_before"] == 100 and extreme["pressure_after"] >= 0, "extreme inputs remain bounded")
	_expect(Competition.compare(42) == prior, "challenge leaves existing habitat sample untouched")
	print("=== PREDATOR PRESSURE: %d passed, %d failed ===" % [_checks - _failures, _failures])
	quit(0 if _failures == 0 else 1)

func _check_budget(habitat: String, initial: int) -> Array[Vector3i]:
	var best: Array[Vector3i] = []
	var best_pressure := Challenge.SCORE_MAX + 1
	var count := 0
	var valid := true
	for armor in range(Challenge.DNA_BUDGET + 1):
		for speed in range(Challenge.DNA_BUDGET + 1 - armor):
			for venom in range(Challenge.DNA_BUDGET + 1 - armor - speed):
				var plan := Vector3i(armor, speed, venom)
				var sample := Challenge.evaluate(habitat, PREY, plan)
				var pressure: int = sample["pressure_after"]
				valid = valid and sample["valid"] and sample["targeted"] and sample["pressure_before"] == initial \
						and sample["spent"] == armor + speed + venom and sample["remaining"] == Challenge.DNA_BUDGET - sample["spent"] \
						and pressure >= 0 and pressure <= initial and pressure + sample["mitigation"] == initial
				count += 1
				if pressure < best_pressure:
					best.clear()
					best_pressure = pressure
				if pressure == best_pressure:
					best.append(plan)
	_expect(valid and count == 84, habitat + " all 84 legal allocations preserve bounds and budget")
	return best

func _expect(condition: bool, label: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		push_error("Predator pressure: " + label)
