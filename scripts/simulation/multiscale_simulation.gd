extends RefCounted
## Deterministic multiscale scaffold. Each scale reads only the prior tick.
## Signals are bounded development fixtures, not physical units or accuracy claims.

const EnvironmentRules = preload("res://scripts/simulation/environment_module.gd")
const LivingSystems = preload("res://scripts/simulation/living_systems_module.gd")
# The new transition rules change replay semantics. Do not restore v1 fixtures
# and silently advance them under the wrong model. No player saves use this schema.
const SCHEMA_VERSION := 2
const SCALES: Array[String] = [
	"cosmology", "stellar_systems", "planets", "chemistry", "biology",
	"ecology", "cognition", "societies", "civilizations", "cosmic_exploration",
]
const SEED_MODULUS := 1009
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
	# Social and exploration signals still use the original ordinal fixtures.
	for i in range(7, SCALES.size()):
		var scale: String = SCALES[i]
		var current: int = previous[scale]
		var upstream: int = int(previous[SCALES[i - 1]])
		var base := 1 + posmod(posmod(_seed, SEED_MODULUS) + i * 17, 5)
		var growth := 0 if upstream == 0 or scale == _blocked_scale else base + int(upstream / 20.0)
		next[scale] = mini(SIGNAL_MAX, current + growth)
	_signals = next
	_tick += 1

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
