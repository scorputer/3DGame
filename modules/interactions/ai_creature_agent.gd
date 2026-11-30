class_name AICreatureAgent
extends CharacterBody3D
## Track 3 (Game Interactions): Emergent AI Species Agent.
## Adapts behavior to the active EcologyRuleset:
## - Darwinian Crucible: predators actively stalk & extract; foragers flee.
## - Sanctuary Diversity: zero lethal predation; species inspect curiously & harmonize socially.

enum AIState { FORAGE, CURIOUS_INSPECT, SOCIAL_ORBIT, FLEE, STALK_PREDATE, STUNNED, AVOID_VENT }

@export var role: String = "forager" # "forager" or "predator"
@export var cruise_speed: float = 4.2

## Keys identify vents within this world. Values record the source of learning.
var vent_memory: Dictionary = {}
var retreat_from: Node3D
var retreat_seconds := 0.0
var launch_seconds := 0.0
## Assigned shelf foragers return to the same feeding ground between interactions.
var mantle_color := Color("#121d47")
var forage_site := Vector3.INF
var state: AIState = AIState.FORAGE
var state_timer: float = 0.0
var social_bond_timer: float = 0.0
var stun_timer: float = 0.0
var _wander_dir: Vector3 = Vector3.FORWARD
var _rig_visual: CreatureRig = null
var ocean_size := 1.0
var paddle_carrier := false
var feeding_pause := 0.0


func carries_paddle() -> bool:
	if not _rig_visual:
		return false
	for part in _rig_visual.active_dna.parts:
		if part.part_id == "paddle_fin":
			return true
	return false

const CREATURE_SCENE := preload("res://scenes/creature/creature_rig.tscn")


func _ready() -> void:
	add_to_group("shore_animals")
	GameEventBus.social_call_emitted.connect(_on_social_call_heard)
	GameEventBus.bio_flash_triggered.connect(_on_bio_flash_seen)
	_spawn_dna_body()
	_pick_new_wander()


func _spawn_dna_body() -> void:
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.45
	cap.height = 1.6
	col.shape = cap
	col.position.y = 0.8
	add_child(col)

	var dna := CreatureDNA.create_default()
	if role == "predator":
		dna.species_name = "Devonian Stalker"
		dna.apply_skin_defaults("chitin")
		dna.parts = [
			{"part_id": "mandible", "bone_name": "spine_0", "offset": [0.0, 0.0, 0.44], "rot_deg": [0, 0, 0], "scale": 1.2, "side": 0},
			{"part_id": "plate", "bone_name": "spine_1", "offset": [0.0, 0.34, 0.0], "rot_deg": [0, 0, 0], "scale": 1.1, "side": 0},
			{"part_id": "fin", "bone_name": "spine_1", "offset": [0.44, 0.0, 0.0], "rot_deg": [0, 0, 0], "scale": 1.1, "side": 1},
			{"part_id": "fin", "bone_name": "spine_1", "offset": [-0.44, 0.0, 0.0], "rot_deg": [0, 0, 0], "scale": 1.1, "side": -1},
		]
	else:
		dna.species_name = "Luminous Forager"
		dna.apply_skin_defaults("biolum")
		dna.base_color_hex = "#" + mantle_color.to_html(false)
	if role == "forager":
		if paddle_carrier:
			dna.species_name = "Shelf Paddler"
			for part in dna.parts:
				if part.part_id == "fin":
					part.part_id = "paddle_fin"
		for t in [0.33, 0.67]:
			for side in [-1, 1]:
				dna.parts.append({"part_id": "limb", "surface_t": t, "side": side,
					"surface_angle": -0.62 if side == 1 else PI + 0.62})
	dna.recompute_hash()

	_rig_visual = CREATURE_SCENE.instantiate() as CreatureRig
	_rig_visual.driven_by_agent = true
	_rig_visual.collision_layer = 0
	_rig_visual.collision_mask = 0
	_rig_visual.get_node("CollisionShape3D").disabled = true
	_rig_visual.active_dna = dna
	add_child(_rig_visual)


func _physics_process(delta: float) -> void:
	feeding_pause = maxf(0.0, feeding_pause - delta)
	if stun_timer > 0.0:
		stun_timer = maxf(0.0, stun_timer - delta)
		rotate_z(delta * 4.5)
	else:
		rotation.z = lerpf(rotation.z, 0.0, 6.0 * delta)

	if social_bond_timer > 0.0:
		social_bond_timer -= delta

	var nearest_player := _find_nearest_player()
	var rules := WorldSaveManager.active_ruleset
	var is_sanctuary := rules != null and rules.zero_punishment_sandbox

	if nearest_player:
		var dist := global_position.distance_to(nearest_player.global_position)
		if dist > 44.0:
			# The seafloor near a distant animal can be unloaded while it sleeps.
			velocity = Vector3.ZERO
			return
		if social_bond_timer > 0.0:
			state = AIState.SOCIAL_ORBIT
		elif role == "predator" and not is_sanctuary and dist < 11.0:
			state = AIState.STALK_PREDATE
		elif dist < 7.5 and is_sanctuary and not paddle_carrier:
			state = AIState.CURIOUS_INSPECT
		else:
			state = AIState.FORAGE
	else:
		state = AIState.FORAGE

	var desired_vel := Vector3.ZERO
	if paddle_carrier and state == AIState.FORAGE:
		# Follow real food so a nearby player can observe a meal.
		var nearest_food: Node3D = null
		for food: Node3D in get_tree().get_nodes_in_group("nutrient_spores"):
			if nearest_food == null or global_position.distance_squared_to(food.global_position) < global_position.distance_squared_to(nearest_food.global_position):
				nearest_food = food
		if nearest_food:
			forage_site = nearest_food.global_position
	if state == AIState.STALK_PREDATE and nearest_player:
		var to_p := (nearest_player.global_position - global_position)
		to_p.y = 0.0
		desired_vel = to_p.normalized() * (cruise_speed * 1.25)
	elif state == AIState.SOCIAL_ORBIT and nearest_player:
		var offset := Vector3(cos(Time.get_ticks_msec() * 0.002), 0.0, sin(Time.get_ticks_msec() * 0.002)) * 3.5
		var to_orbit := (nearest_player.global_position + offset) - global_position
		to_orbit.y = 0.0
		desired_vel = to_orbit.normalized() * cruise_speed
	elif state == AIState.CURIOUS_INSPECT and nearest_player:
		var to_p := nearest_player.global_position - global_position
		to_p.y = 0.0
		desired_vel = to_p.normalized() * (cruise_speed * 0.55) if to_p.length() > 3.2 else Vector3.ZERO
	elif forage_site.is_finite():
		var to_food := forage_site - global_position
		to_food.y = 0.0
		desired_vel = to_food.limit_length(1.0) * cruise_speed * 0.75
	else:
		state_timer -= delta
		if state_timer <= 0.0:
			_pick_new_wander()
		desired_vel = _wander_dir * (cruise_speed * 0.75)

	retreat_seconds = maxf(0.0, retreat_seconds - delta)
	if retreat_seconds > 0.0 and is_instance_valid(retreat_from):
		var away := global_position - retreat_from.global_position
		away.y = 0.0
		desired_vel = (away.normalized() if away.length_squared() > 0.0001 else global_basis.z) * cruise_speed
		state = AIState.AVOID_VENT

	if stun_timer > 0.0:
		state = AIState.STUNNED
		desired_vel = Vector3.ZERO

	launch_seconds = maxf(0.0, launch_seconds - delta)
	var ocean_flow := Vector3.ZERO
	if ocean_size < 1.0:
		ocean_flow = OceanWater.current(global_position, int(WorldSaveManager.active_world_meta.seed)) * (1.0 - ocean_size)
		desired_vel += ocean_flow
	var steering := 1.0 - exp(-delta * (0.7 if launch_seconds > 0.0 else 4.0))
	velocity.x = lerpf(velocity.x, desired_vel.x, steering)
	velocity.z = lerpf(velocity.z, desired_vel.z, steering)
	var depth := _rig_visual.water_level_y - (global_position.y + _rig_visual._sample_spine_center(0.5).y)
	_rig_visual.is_submerged = depth > -0.12
	if ocean_size < 1.0:
		var target_y := OceanWater.bed(global_position.x, global_position.z, int(WorldSaveManager.active_world_meta.seed)) + 0.46
		velocity.y += (clampf((target_y - global_position.y) * 8.0, -5.0, 5.0) - 4.0 * velocity.y) * delta
	elif _rig_visual.is_submerged:
		velocity.y += (clampf((depth - 0.28) * 9.0, -8.0, 8.0) - velocity.y * 3.0) * delta
	else:
		velocity.y -= 9.81 * delta
	move_and_slide()
	if Vector2(velocity.x, velocity.z).length() > 0.25:
		rotation.y = lerp_angle(rotation.y, atan2(velocity.x, velocity.z), 1.0 - exp(-6.0 * delta))
	_rig_visual.animate_motion(delta, (get_real_velocity() - ocean_flow) / ocean_size, is_on_floor())


func perceives(point: Vector3, radius: float, target: CollisionObject3D = null) -> bool:
	if stun_timer > 0.0:
		return false
	var eye := global_position + Vector3.UP * 0.75 * ocean_size
	if eye.distance_squared_to(point) > radius * radius:
		return false
	var excluded: Array[RID] = [get_rid()]
	if target:
		excluded.append(target.get_rid())
	var ray := PhysicsRayQueryParameters3D.create(eye, point, 1, excluded)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _on_social_call_heard(actor_id: String, call_pos: Vector3, radius: float, _social_power: float) -> void:
	if global_position.distance_to(call_pos) <= radius:
		var rules := WorldSaveManager.active_ruleset
		if role == "forager" or (rules and rules.zero_punishment_sandbox):
			social_bond_timer = 14.0
			GameEventBus.species_encountered.emit(actor_id, role, "symbiotic_bond")
			GameEventBus.world_toast.emit("A nearby %s harmonized with your social call!" % role)


func _on_bio_flash_seen(_actor_id: String, flash_pos: Vector3, radius: float) -> void:
	if global_position.distance_to(flash_pos) <= radius:
		stun_timer = 3.5


func _find_nearest_player() -> CreatureRig:
	var best: CreatureRig = null
	var best_d := 999.0
	for n in get_tree().get_nodes_in_group("player_creatures"):
		if n is CreatureRig:
			var d := global_position.distance_to(n.global_position)
			if d < best_d:
				best_d = d
				best = n
	return best


func _pick_new_wander() -> void:
	state_timer = randf_range(2.5, 5.5)
	var a := randf_range(0.0, TAU)
	_wander_dir = Vector3(cos(a), 0.0, sin(a))
