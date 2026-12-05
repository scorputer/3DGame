class_name TutorialDirector
extends Node3D
## Track 5 (UX & Onboarding): Adaptive interactive tutorial director.
## Adapts its action-gated steps to the world's EcologyRuleset (Darwinian vs Sanctuary)
## and player's chosen Simplicity Mode (Basic / Standard / Deep Lab), with a 3D world beacon.

signal tutorial_step_changed(title: String, instruction: String, progress_text: String)

var active: bool = true
var step_index: int = 0
var steps: Array[Dictionary] = []
var _spores_eaten: int = 0
var _beacon: MeshInstance3D = null


func _ready() -> void:
	_build_3d_beacon()
	_configure_adaptive_steps()
	GameEventBus.food_eaten.connect(_on_fed)
	GameEventBus.geyser_launched.connect(_on_geyser)
	GameEventBus.social_call_emitted.connect(_on_social_call)
	GameEventBus.bio_flash_triggered.connect(_on_bio_flash)
	_emit_current_step()


func _build_3d_beacon() -> void:
	_beacon = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.85
	torus.outer_radius = 1.15
	_beacon.mesh = torus
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#2cf5d8")
	mat.emission_enabled = true
	mat.emission = Color("#2cf5d8")
	mat.emission_energy_multiplier = 2.2
	_beacon.material_override = mat
	_beacon.position = Vector3(-6.0, 1.0, 0.0)
	add_child(_beacon)


func _configure_adaptive_steps() -> void:
	var rules := WorldSaveManager.active_ruleset
	var is_sanctuary := rules != null and rules.zero_punishment_sandbox
	var is_darwinian := rules != null and rules.mode == EcologyRuleset.Mode.DARWINIAN_CRUCIBLE

	if WorldSaveManager.in_ocean():
		steps = [
			{"id": "feed", "title": "First waters", "instruction": "Let the current carry you to green food. Steer with WASD or drag. R / V changes depth.", "target": 3},
			{"id": "call", "title": "Other swimmers", "instruction": "Tap Call or press C. Follow the pale ripple toward the swimmer that answers.", "target": 1},
			{"id": "done", "title": "Open ocean", "instruction": "Feeding grows your body and strengthens your swimming stroke.", "target": 1},
		]
		_beacon.hide()
		return
	steps = [
		{
			"id": "feed",
			"title": "1. Forage & Grow",
			"instruction": "Use WASD to swim into 3 glowing green nutrient spores (follow the cyan ring).",
			"target": 3,
		},
		{
			"id": "geyser",
			"title": "2. Ride a Hydrothermal Geyser",
			"instruction": "Swim into an erupting orange vent plume to slingshot toward the Devonian shore!",
			"target": 1,
		},
	]

	if is_darwinian:
		steps.append({
			"id": "flash",
			"title": "3. Survival Defense (Darwinian Crucible)",
			"instruction": "Press [F] to trigger a Bio-Flash stun wave to dazzle stalking predators.",
			"target": 1,
		})
	else:
		steps.append({
			"id": "call",
			"title": "3. Symbiotic Bonding (%s)" % ("Sanctuary" if is_sanctuary else "Co-Evolution"),
			"instruction": "Press [C] near a luminous forager to emit a Social Call and form a bond.",
			"target": 1,
		})

	steps.append({
		"id": "done",
		"title": "Free Evolution Unlocked",
		"instruction": "Open '3D Creature Lab' to evolve Ossified Limbs & Scales, then crawl onto dry land (X > 0)!",
		"target": 1,
	})


func restart_tour() -> void:
	active = true
	step_index = 0
	_spores_eaten = 0
	if _beacon:
		_beacon.visible = not WorldSaveManager.in_ocean()
	_emit_current_step()


func skip_tour() -> void:
	active = false
	if _beacon:
		_beacon.visible = false
	tutorial_step_changed.emit("Free Play", "Tutorial skipped. Click '? Guide' anytime to replay.", "Free")


func _process(delta: float) -> void:
	if not active or _beacon == null or not _beacon.visible:
		return
	_beacon.rotate_y(delta * 2.0)
	var s := 1.0 + sin(Time.get_ticks_msec() * 0.006) * 0.14
	_beacon.scale = Vector3(s, s, s)


func _on_fed(eater: Node3D, food: String) -> void:
	if not eater is CreatureRig or food != "spores":
		return
	if not active or _current_id() != "feed":
		return
	_spores_eaten += 1
	if _spores_eaten >= 3:
		_advance()
	else:
		_emit_current_step()


func _on_geyser(_actor_id: String, _pos: Vector3, _imp: Vector3) -> void:
	if active and not WorldSaveManager.in_ocean():
		GameEventBus.world_toast.emit("Hydrothermal Slingshot! +35 ATP boost toward the shoreline!")
	if active and _current_id() == "geyser":
		_advance()


func _on_social_call(_actor_id: String, _pos: Vector3, _r: float, _sp: float) -> void:
	if active and _current_id() == "call":
		_advance()


func _on_bio_flash(_actor_id: String, _pos: Vector3, _r: float) -> void:
	if active and _current_id() == "flash":
		_advance()


func _current_id() -> String:
	return str(steps[step_index]["id"]) if step_index < steps.size() else "done"


func _advance() -> void:
	step_index = mini(step_index + 1, steps.size() - 1)
	if _current_id() == "done" and _beacon:
		_beacon.visible = false
	_emit_current_step()


func _emit_current_step() -> void:
	if step_index >= steps.size():
		return
	var st: Dictionary = steps[step_index]
	var prog := "%d / %d" % [_spores_eaten, int(st["target"])] if st["id"] == "feed" else ("Ready" if st["id"] == "done" else "0 / 1")
	tutorial_step_changed.emit(str(st["title"]), str(st["instruction"]), prog)
