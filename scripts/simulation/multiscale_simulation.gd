extends RefCounted
## Deterministic multiscale scaffold. Each scale reads only the prior tick.
## Signals are bounded development fixtures, not physical units or accuracy claims.

const EnvironmentRules = preload("res://scripts/simulation/environment_module.gd")
const HabitatCompetition = preload("res://scripts/simulation/habitat_competition.gd")
const LivingSystems = preload("res://scripts/simulation/living_systems_module.gd")
# The new transition rules change replay semantics. Do not restore older fixtures
# and silently advance them under the wrong model. No player saves use this schema.
const SocietyExploration = preload("res://scripts/simulation/society_exploration_module.gd")
const SCHEMA_VERSION := 3
const Requirements = preload("res://scripts/simulation/milestone_requirements.gd")
const SCALES: Array[String] = [
	"cosmology", "stellar_systems", "planets", "chemistry", "biology",
	"ecology", "cognition", "societies", "civilizations", "cosmic_exploration",
]
const SIGNAL_MAX := 100

var _seed: int
var _tick: int = 0
var _blocked_scale: String
var _signals: Dictionary = {}

func _init(world_seed: int = 1, blocked_scale: String = "") -> void:
	_seed = world_seed
	_blocked_scale = blocked_scale if SCALES.has(blocked_scale) else ""
	for scale in SCALES:
		_signals[scale] = 0

## Advance one logical tick using independent modules and prior-tick inputs only.
func step() -> void:
	var previous := _signals
	var next := EnvironmentRules.advance(_seed, previous, _blocked_scale)
	next.merge(LivingSystems.advance(_seed, previous, _blocked_scale))
	next.merge(SocietyExploration.advance(_seed, previous, _blocked_scale))
	_signals = next
	_tick += 1

## Read-only view of the first milestone not yet reached, using the growth rules.
func next_milestone() -> Dictionary:
	for scale in SCALES:
		if int(_signals[scale]) > 0:
			continue
		var unmet := Requirements.unmet(scale, _signals)
		for entry in unmet:
			if entry["scale"] == "planets":
				var capacity := EnvironmentRules.planet_capacity(_seed)
				if capacity < int(entry["needed"]):
					entry["seed_limit"] = capacity
		return {"scale": scale, "unmet": unmet, "forced_block": scale == _blocked_scale}
	return {}

## Read-only experiment for the current seed, independent of the timeline tick.
func habitat_outlook() -> Dictionary:
	return HabitatCompetition.compare(_seed)

func snapshot() -> Dictionary:
	return {
		"schema_version": SCHEMA_VERSION,
		"seed": _seed,
		"tick": _tick,
		"blocked_scale": _blocked_scale,
		"signals": _signals.duplicate(true),
	}

## Validate before replacing any live state. Snapshots are in-memory values.
func restore(saved: Dictionary) -> bool:
	if typeof(saved.get("schema_version")) != TYPE_INT or saved["schema_version"] != SCHEMA_VERSION:
		return false
	if typeof(saved.get("seed")) != TYPE_INT or typeof(saved.get("tick")) != TYPE_INT:
		return false
	if int(saved["tick"]) < 0 or typeof(saved.get("signals")) != TYPE_DICTIONARY:
		return false
	if typeof(saved.get("blocked_scale")) != TYPE_STRING:
		return false
	var blocked: String = saved["blocked_scale"]
	if not blocked.is_empty() and not SCALES.has(blocked):
		return false
	var signals: Dictionary = saved["signals"]
	if signals.size() != SCALES.size():
		return false
	var validated: Dictionary = {}
	for scale in SCALES:
		var value: Variant = signals.get(scale)
		if typeof(value) != TYPE_INT or int(value) < 0 or int(value) > SIGNAL_MAX:
			return false
		validated[scale] = value
	_seed = saved["seed"]
	_tick = saved["tick"]
	_blocked_scale = blocked
	_signals = validated
	return true
