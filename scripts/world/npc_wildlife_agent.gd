extends CharacterBody3D
class_name NPCWildlifeAgent
## Procedural Devonian AI wildlife agent that reacts to Social Call and Bio-Flash.

enum AIState { WANDER, FLOCK, STALK, DAZZLED, FLEE }

@export var archetype: String = "grazer" # "grazer", "schooler", "predator"
@export var water_level_y: float = 0.25
@export var move_speed: float = 2.6

var ai_state: AIState = AIState.WANDER
var state_timer: float = 0.0
var target_pos: Vector3 = Vector3.ZERO
var home_pos: Vector3 = Vector3.ZERO
var rig: CreatureRig = null
var _status_label: Label3D = null
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	home_pos = global_position
	target_pos = home_pos + Vector3(_rng.randf_range(-4.0, 4.0), 0.0, _rng.randf_range(-4.0, 4.0))

	var col := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.55
	col.shape = sphere
	col.position = Vector3(0.0, 0.45, 0.0)
	add_child(col)

	_status_label = Label3D.new()
	_status_label.position = Vector3(0.0, 1.45, 0.0)
	_status_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_status_label.font_size = 24
	_status_label.text = archetype.capitalize()
	add_child(_status_label)

	GameEventBus.social_call_emitted.connect(_on_social_call_emitted)
	GameEventBus.bio_flash_triggered.connect(_on_bio_flash_triggered)


func setup_species(dna: CreatureDNA, role: String, spawn_pos: Vector3) -> void:
	archetype = role
	global_position = spawn_pos
	home_pos = spawn_pos
	match archetype:
		"schooler":
			move_speed = 3.4
		"predator":
			move_speed = 3.0
		_:
			move_speed = 2.1

	var rig_scene := load("res://scenes/creature/creature_rig.tscn") as PackedScene
	if rig_scene:
		rig = rig_scene.instantiate() as CreatureRig
		rig.preview_mode = true
		add_child(rig)
		if rig.camera:
			rig.camera.current = false
		rig.apply_dna(dna)
		if _status_label:
			_status_label.text = "%s (%s)" % [dna.species_name, archetype]


func _on_social_call_emitted(_cname: String, pos: Vector3, radius: float, _power: float) -> void:
	if global_position.distance_to(pos) > radius:
		return
	if archetype == "predator":
		ai_state = AIState.STALK
		state_timer = 5.0
		target_pos = pos
		_update_label("Stalking Call!")
	else:
		ai_state = AIState.FLOCK
		state_timer = 6.0
		target_pos = pos + Vector3(_rng.randf_range(-2.2, 2.2), 0.0, _rng.randf_range(-2.2, 2.2))
		_update_label("Flocking!")


func _on_bio_flash_triggered(_cname: String, pos: Vector3, radius: float) -> void:
	if global_position.distance_to(pos) > radius:
		return
	var away: Vector3 = (global_position - pos)
	away.y = 0.0
	if away.length() < 0.1:
		away = Vector3(1.0, 0.0, 0.0)
	away = away.normalized()

	if archetype == "grazer":
		ai_state = AIState.DAZZLED
		state_timer = 3.0
		_update_label("Dazzled!")
	else:
		ai_state = AIState.FLEE
		state_timer = 4.5
		target_pos = global_position + away * 10.0
		_update_label("Fleeing Flash!")


func _update_label(status_txt: String) -> void:
	if _status_label:
		_status_label.text = "%s: %s" % [archetype.capitalize(), status_txt]


func _physics_process(delta: float) -> void:
	if state_timer > 0.0:
		state_timer -= delta
		if state_timer <= 0.0:
			ai_state = AIState.WANDER
			_update_label("Wandering")
			target_pos = home_pos + Vector3(_rng.randf_range(-5.5, 5.5), 0.0, _rng.randf_range(-5.5, 5.5))

	var is_submerged: bool = global_position.y < water_level_y
	if not is_on_floor():
		velocity.y -= (3.5 if is_submerged else 12.0) * delta

	if ai_state == AIState.DAZZLED:
		velocity.x = move_toward(velocity.x, 0.0, 6.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 6.0 * delta)
		move_and_slide()
		return

	var to_target: Vector3 = target_pos - global_position
	to_target.y = 0.0
	if to_target.length() < 1.1:
		if ai_state == AIState.WANDER:
			target_pos = home_pos + Vector3(_rng.randf_range(-5.5, 5.5), 0.0, _rng.randf_range(-5.5, 5.5))
		velocity.x = move_toward(velocity.x, 0.0, 4.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 4.0 * delta)
	else:
		var dir: Vector3 = to_target.normalized()
		var speed_mult: float = 1.45 if ai_state == AIState.FLEE else (1.15 if ai_state == AIState.STALK else 1.0)
		velocity.x = dir.x * move_speed * speed_mult
		velocity.z = dir.z * move_speed * speed_mult
		var target_yaw: float = atan2(dir.x, dir.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, clampf(delta * 5.0, 0.0, 1.0))

	move_and_slide()
	# Keep wildlife inside biome sanctuary bounds
	global_position.x = clampf(global_position.x, -18.0, 18.0)
	if archetype == "schooler":
		global_position.z = clampf(global_position.z, -4.0, 15.0)
	else:
		global_position.z = clampf(global_position.z, -35.0, 15.0)
