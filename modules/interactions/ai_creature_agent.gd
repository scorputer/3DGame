class_name AICreatureAgent
extends CharacterBody3D
## Track 3 (Game Interactions): Emergent AI Species Agent.
## Adapts behavior to the active EcologyRuleset:
## - Darwinian Crucible: predators actively stalk & extract; foragers flee.
## - Sanctuary Diversity: zero lethal predation; species inspect curiously & harmonize socially.

enum AIState { FORAGE, CURIOUS_INSPECT, SOCIAL_ORBIT, FLEE, STALK_PREDATE, STUNNED, AVOID_VENT, COURT, GREET }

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
var grazing_target: NutrientSpore
var grazing_scan := 0.0
var acquaintances := {}
var received_markings := ""
var last_caller := ""
var greeting_phase := 0.0
var greeted := ""
var greeting_left := 0.0
var wild_target: Node3D
var hunt_rest := 0.0
var hunt_seconds := 0.0
var burst_left := 0.0
var was_chasing := false
var partner: AICreatureAgent
var courtship_time := 0.0
var budding := false
var meals := 0
var breed_rest := 0.0
var birth_count := 0
var growth_meals := 4
var offspring_dna: CreatureDNA
var kin_dna: CreatureDNA
var visitor_dna: CreatureDNA
var visitor_style := -1
var patrol_time := 0.0
var chasing_player: CreatureRig
var peel_direction := Vector3.ZERO
var peel_away := 0.0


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
	if ocean_size >= 1.0 and not get_parent().is_in_group("directed_calls"):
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
	if budding:
		dna.parts.append({"part_id": "filter_mouth", "surface_t": 0.035, "surface_angle": 0.0})
	if visitor_dna:
		dna = visitor_dna
	if kin_dna:
		dna = kin_dna
	if offspring_dna:
		dna = offspring_dna
	if not received_markings.is_empty():
		dna.highlight_color_hex = received_markings
	dna.recompute_hash()

	_rig_visual = CREATURE_SCENE.instantiate() as CreatureRig
	_rig_visual.driven_by_agent = true
	_rig_visual.collision_layer = 0
	_rig_visual.collision_mask = 0
	_rig_visual.get_node("CollisionShape3D").disabled = true
	_rig_visual.active_dna = dna
	add_child(_rig_visual)


func _physics_process(delta: float) -> void:
	breed_rest = maxf(0.0, breed_rest - delta)
	hunt_rest = maxf(0.0, hunt_rest - delta)
	feeding_pause = maxf(0.0, feeding_pause - delta)
	if stun_timer > 0.0:
		stun_timer = maxf(0.0, stun_timer - delta)
		rotate_z(delta * 4.5)
	else:
		rotation.z = lerpf(rotation.z, 0.0, 6.0 * delta)

	if social_bond_timer > 0.0:
		social_bond_timer -= delta

	var nearest_player := _find_nearest_player()
	if social_bond_timer > 0.0:
		for swimmer in get_tree().get_nodes_in_group("player_creatures"):
			if str(swimmer.name) == last_caller:
				nearest_player = swimmer
				break
	var rules := WorldSaveManager.active_ruleset
	var is_sanctuary := rules != null and rules.zero_punishment_sandbox

	if nearest_player:
		var dist := global_position.distance_to(nearest_player.global_position)
		if dist > 9.0:
			greeted = ""
		greeting_left = maxf(0.0, greeting_left - delta)
		if ocean_size < 1.0 and dist < 7.0 and greeted != str(nearest_player.name) and int(acquaintances.get(str(nearest_player.name), 0)) >= 2:
			greeted = str(nearest_player.name)
			greeting_left = 5.0
		if dist > 44.0:
			# The seafloor near a distant animal can be unloaded while it sleeps.
			velocity = Vector3.ZERO
			return
		if is_instance_valid(chasing_player):
			state = AIState.STALK_PREDATE
			nearest_player = chasing_player
		elif peel_away > 0:
			state = AIState.FORAGE
		elif ocean_size < 1.0 and is_instance_valid(wild_target) and not wild_target.is_queued_for_deletion() and not is_sanctuary and hunt_rest <= 0.0:
			state = AIState.STALK_PREDATE if role == "predator" else AIState.FLEE
		elif is_instance_valid(partner) and not partner.is_queued_for_deletion():
			state = AIState.COURT
		elif social_bond_timer > 0.0 and last_caller == str(nearest_player.name):
			state = AIState.SOCIAL_ORBIT
		elif greeting_left > 0.0 and dist < 7.0 and greeted == str(nearest_player.name):
			state = AIState.GREET
		elif ocean_size >= 1.0 and role == "predator" and not is_sanctuary and dist < 11.0 and not get_parent().is_in_group("directed_calls"):
			state = AIState.STALK_PREDATE
		elif dist < 7.5 and is_sanctuary and not paddle_carrier and (ocean_size >= 1.0 or role == "predator" or meals >= 3):
			state = AIState.CURIOUS_INSPECT
		else:
			state = AIState.FORAGE
	else:
		state = AIState.FORAGE

	var desired_vel := Vector3.ZERO
	var grazing := visitor_style == -1 and not kin_dna and state == AIState.FORAGE and (paddle_carrier or (ocean_size < 1.0 and role == "forager" and meals < 3))
	if grazing:
		grazing_scan -= delta
		if grazing_scan <= 0.0 or not is_instance_valid(grazing_target):
			grazing_scan = 0.45
			grazing_target = null
			var best := INF
			for food: NutrientSpore in get_tree().get_nodes_in_group("nutrient_spores"):
				var distance := global_position.distance_squared_to(food.global_position)
				if distance < best and not food.is_queued_for_deletion():
					grazing_target = food
					best = distance
		if is_instance_valid(grazing_target):
			forage_site = grazing_target.global_position
			# A drifting patch can already overlap the animal when its bite recovers.
			if ocean_size < 1.0 and feeding_pause <= 0.0 and grazing_target.overlaps_body(self):
				grazing_target._on_body_entered(self)
	if state == AIState.FLEE:
		var away := (global_position - wild_target.global_position).slide(Vector3.UP)
		desired_vel = away.normalized() * cruise_speed * 1.55
	elif state == AIState.COURT:
		var to_mate := (partner.position - position).slide(Vector3.UP)
		var sideways := Vector3.UP.cross(to_mate.normalized())
		desired_vel = (to_mate.normalized() * clampf(to_mate.length() - 0.72, -0.6, 1.0) + sideways * 0.5) * cruise_speed
	elif is_instance_valid(chasing_player):
		desired_vel = (chasing_player.position - position).slide(Vector3.UP).normalized() * cruise_speed
	elif peel_away > 0.0:
		peel_away -= delta
		desired_vel = peel_direction * cruise_speed
	elif state == AIState.STALK_PREDATE and nearest_player:
		var target: Node3D = wild_target if ocean_size < 1.0 else nearest_player
		var to_p := (target.global_position - global_position)
		if ocean_size < 1.0:
			hunt_seconds += delta
			if hunt_seconds > 6.0 or to_p.length() < 0.48:
				hunt_rest = 5.0
				hunt_seconds = 0.0
		to_p.y = 0.0
		desired_vel = to_p.normalized() * (cruise_speed * 1.25)
	elif state == AIState.SOCIAL_ORBIT and nearest_player:
		greeting_phase += delta
		var phase := greeting_phase
		var offset: Vector3
		if ocean_size < 1.0:
			# Meet in the viewing direction, with a small side-to-side greeting.
			var front := -nearest_player.camera.global_basis.z.slide(Vector3.UP).normalized()
			offset = front * 0.9 + nearest_player.camera.global_basis.x * sin(phase * 0.6) * 0.45
		else:
			var front := -nearest_player.camera.global_basis.z.slide(Vector3.UP).normalized()
			offset = front * 1.9 + nearest_player.camera.global_basis.x * sin(phase * 0.6) * 0.64
		var to_orbit := (nearest_player.global_position + offset) - global_position
		to_orbit.y = 0.0
		desired_vel = (to_orbit.limit_length(1.0) if ocean_size < 1.0 else to_orbit.normalized()) * cruise_speed
	elif state in [AIState.CURIOUS_INSPECT, AIState.GREET] and nearest_player:
		var to_p := nearest_player.global_position - global_position
		to_p.y = 0.0
		desired_vel = to_p.normalized() * (cruise_speed * 0.55) if to_p.length() > (1.3 if state == AIState.GREET else 3.2) else Vector3.ZERO
	elif visitor_style >= 0 and forage_site.is_finite():
		patrol_time += delta * (0.15 + visitor_style * 0.04)
		var orbit := Vector3(sin(patrol_time),0.0,cos(patrol_time * 1.4)) * (0.9 if ocean_size < 1.0 else 3.0)
		desired_vel = (forage_site + orbit - position).slide(Vector3.UP).limit_length(1.0) * cruise_speed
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
		var chasing := state in [AIState.FLEE, AIState.STALK_PREDATE, AIState.AVOID_VENT]
		if chasing and not was_chasing:
			burst_left = 0.72
		was_chasing = chasing
		burst_left = maxf(0.0, burst_left - delta) if chasing else 0.0
		var effort := 0.40 * _rig_visual.active_dna.spine_length_scale
		if state == AIState.SOCIAL_ORBIT and kin_dna:
			effort = maxf(0.84, effort)
		if chasing:
			effort *= 1.60 if burst_left > 0.0 else 0.86
		if is_instance_valid(chasing_player):
			effort = (1.04 if burst_left > 0 else 0.76) / maxf(0.1, cruise_speed)
		desired_vel = OceanWater.stroke(self, desired_vel * effort, delta, burst_left > 0.0)
		ocean_flow = OceanWater.current(global_position, int(WorldSaveManager.active_world_meta.seed)) * (1.0 - ocean_size)
		# A feeding swimmer can hold station for the final body length of a bite.
		var hold := 0.0
		if grazing and forage_site.is_finite():
			hold = 1.0 - smoothstep(0.45, 2.8, position.distance_to(forage_site))
		elif visitor_style >= 0 and state == AIState.FORAGE:
			hold = 0.84
		elif state == AIState.SOCIAL_ORBIT or is_instance_valid(chasing_player):
			# A caller and respondent drift together while closing the distance.
			var maturity := clampf(nearest_player.nutrition / CreatureRig.ADULT_NUTRITION, 0.0, 1.0)
			ocean_flow = OceanWater.current(nearest_player.position, int(WorldSaveManager.active_world_meta.seed)) * lerpf(1.0, 0.28, maturity)
		desired_vel += ocean_flow * (1.0 - hold)
	var steering := 1.0 - exp(-delta * (0.7 if launch_seconds > 0.0 else 4.0))
	velocity.x = lerpf(velocity.x, desired_vel.x, steering)
	velocity.z = lerpf(velocity.z, desired_vel.z, steering)
	var depth := _rig_visual.water_level_y - (global_position.y + _rig_visual._sample_spine_center(0.5).y)
	_rig_visual.is_submerged = depth > -0.12
	if ocean_size < 1.0:
		var target_y := OceanWater.bed(global_position.x, global_position.z, int(WorldSaveManager.active_world_meta.seed)) + 0.46
		if visitor_style == 0:
			target_y += 0.32 + 0.19 * sin(patrol_time * 3)
		if state == AIState.SOCIAL_ORBIT or is_instance_valid(chasing_player):
			target_y = maxf(target_y, nearest_player.position.y)
		velocity.y += (clampf((target_y - global_position.y) * 8.0, -5.0, 5.0) - 4.0 * velocity.y) * delta
	elif _rig_visual.is_submerged:
		velocity.y += (clampf((depth - 0.28) * 9.0, -8.0, 8.0) - velocity.y * 3.0) * delta
	else:
		velocity.y -= 9.81 * delta
	move_and_slide()
	if ocean_size >= 1.0 and Vector2(velocity.x, velocity.z).length() > 0.25:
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


func can_answer() -> bool:
	var rules := WorldSaveManager.active_ruleset
	if is_instance_valid(chasing_player) or peel_away > 0.0 or is_queued_for_deletion() or (role != "forager" and (rules == null or not rules.zero_punishment_sandbox)):
		return false
	return ocean_size >= 1.0 or (not is_instance_valid(wild_target) and stun_timer <= 0.0 and not is_instance_valid(partner))


func _on_social_call_heard(actor_id: String, call_pos: Vector3, radius: float, _social_power: float) -> void:
	if global_position.distance_to(call_pos) <= radius and can_answer():
		answer_call(actor_id)


func answer_call(actor_id: String, duration: float = 14.0) -> void:
	if social_bond_timer <= 0.0:
		acquaintances[actor_id] = mini(2, int(acquaintances.get(actor_id, 0)) + 1)
	last_caller = actor_id
	social_bond_timer = duration
	greeting_phase = 0.0
	GameEventBus.species_encountered.emit(actor_id, role, "symbiotic_bond")
	GameEventBus.world_toast.emit("A %s answers your call." % role)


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


func eat_spore() -> void:
	feeding_pause = 1.0
	meals = mini(3, meals + 1)
	if offspring_dna and growth_meals < 4 and ocean_size < 1.0:
		growth_meals += 1
		var old_size := ocean_size
		ocean_size = 0.10 + 0.04 * growth_meals
		scale = Vector3.ONE * ocean_size
		cruise_speed *= ocean_size / old_size


func can_mate_player() -> bool:
	return role == "forager" and not budding and growth_meals >= 4 and breed_rest <= 0.0 and retreat_seconds <= 0.0 and stun_timer <= 0.0 and not is_instance_valid(wild_target) and not is_instance_valid(partner) and not is_queued_for_deletion()


func ready_to_breed() -> bool:
	return not visitor_dna and not kin_dna and role == "forager" and meals >= 2 and growth_meals >= 4 and breed_rest <= 0.0 and stun_timer <= 0.0 and retreat_seconds <= 0.0 and not is_instance_valid(wild_target) and not is_queued_for_deletion()


func end_courtship() -> void:
	if is_instance_valid(partner) and partner.partner == self:
		partner.courtship_time = 0
		partner.partner = null
	partner = null
	courtship_time = 0


func receive_markings(pigment: String) -> void:
	received_markings = pigment
	var dna := _rig_visual.active_dna
	dna.highlight_color_hex = pigment
	dna.recompute_hash()
	_rig_visual.apply_dna(dna)


func history() -> Dictionary:
	var record := {"position": [position.x, position.y, position.z], "memory": vent_memory.duplicate(),
		"received_markings": received_markings, "acquaintances": acquaintances.duplicate(), "meals": meals, "breed_rest": breed_rest,
		"birth_count": birth_count, "budding": budding, "paddle_carrier": paddle_carrier}
	if kin_dna:
		record.kin_dna = kin_dna.to_dict()
	if offspring_dna:
		record.offspring_dna = offspring_dna.to_dict()
		record.growth_meals = growth_meals
		record.ocean_size = ocean_size
	return record


func restore_history(record: Dictionary) -> void:
	var p: Array = record.get("position", [])
	if p.size() == 3:
		position = Vector3(p[0], p[1], p[2])
	vent_memory = record.get("memory", {}).duplicate()
	received_markings = str(record.get("received_markings", ""))
	acquaintances = record.get("acquaintances", {}).duplicate()
	meals = int(record.get("meals", 0))
	breed_rest = float(record.get("breed_rest", 0.0))
	birth_count = int(record.get("birth_count", 0))
	budding = bool(record.get("budding", budding))
	paddle_carrier = bool(record.get("paddle_carrier", paddle_carrier))
	if record.has("kin_dna"):
		kin_dna = CreatureDNA.from_dict(record.kin_dna)
	if record.has("offspring_dna"):
		offspring_dna = CreatureDNA.from_dict(record.offspring_dna)
		growth_meals = int(record.growth_meals)
		ocean_size = float(record.ocean_size)
