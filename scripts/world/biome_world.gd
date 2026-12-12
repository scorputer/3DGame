extends Node3D
const Heredity := preload("res://resources/creature/inheritance.gd")
## Active 3D Biome World integrating Track 2 (DevonianTidalShore), Track 3 (Geysers, Spores, AI),
## Track 5 (DiegeticHUD), and Track 6 (BioAcousticSynth) via GameEventBus.

const CREATURE_SCENE := preload("res://scenes/creature/creature_rig.tscn")
var observed_food := ""
var observer_lineage := ""
var observation_left := 0.0
var matched_swim := 0.0
var _shoal_cell := Vector2i(2147483647, 2147483647)
var _wandering_animals := {}
var _outer_vents := {}
var _sense := preload("res://scripts/world/thermal_sense.gd").new()
var _echo: Control
var _meeting_camera := preload("res://scripts/world/encounter_camera.gd").new()
var _approaching: AICreatureAgent
var _mate: AICreatureAgent
const Lineage := preload("res://scripts/world/lineage_encounters.gd")
var _banner := preload("res://modules/ux/encounter_banner.gd").new()
var _reproduce: Button
var _greet := Button.new()
var _social_only := false
var _arrival := 0.0
var _court_seconds := 0.0
var _visit := {}
var _animal_records := {}
var _wildlife := preload("res://scripts/world/reef_visitors.gd").new()
var _chase := preload("res://scripts/world/gentle_chase.gd").new()
var _encounters := preload("res://scripts/world/ocean_encounters.gd").new()

@onready var players_root: Node3D = $Players
@onready var entities_root: Node3D = $WorldEntities
@onready var hud_label: Label = $CanvasLayer/HudPanel/StatusLabel
@onready var save_button: Button = $CanvasLayer/HudPanel/SaveButton
@onready var lab_button: Button = $CanvasLayer/HudPanel/LabButton


func _ready() -> void:
	entities_root.add_to_group("directed_calls")
	$CanvasLayer.add_child(_sense)
	$CanvasLayer.add_child(_banner)
	GameEventBus.social_call_emitted.connect(_handle_call)
	add_child(_meeting_camera)
	if WorldSaveManager.in_ocean():
		_configure_ocean_view()
		_echo = preload("res://scripts/world/call_echo.gd").new()
		$CanvasLayer.add_child(_echo)
	else:
		var shore_env := ($WorldEnvironment.environment as Environment).duplicate() as Environment
		$WorldEnvironment.environment = shore_env
		shore_env.fog_mode = Environment.FOG_MODE_DEPTH
		shore_env.fog_depth_begin = 23.0
		shore_env.fog_depth_end = 51.0
		shore_env.fog_density = 1.0
	$CanvasLayer/HudPanel.add_child(OceanScore.make_button())
	hud_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hud_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save_button.pressed.connect(_on_save_pressed)
	lab_button.pressed.connect(_on_open_lab_pressed)
	if WorldSaveManager.in_discovery():
		var lobby := Button.new()
		lobby.text = "Lobby"
		lobby.name = "LobbyButton"
		lobby.pressed.connect(func():
			_save_world(false)
			get_tree().change_scene_to_file("res://scenes/main/main.tscn"))
		$CanvasLayer/HudPanel.add_child(lobby)
	_visit = WorldSaveManager.load_player_state("peer_1").get("evolution_visit", {})
	var feed := $CanvasLayer/HudPanel/FeedButton as Button
	feed.visible = WorldSaveManager.active_ruleset != null and WorldSaveManager.active_ruleset.allow_predatory_extraction
	feed.pressed.connect(_feed_on_animal)
	if WorldSaveManager.in_discovery():
		GameEventBus.food_eaten.connect(_on_food_eaten)
	NetworkManager.peer_list_changed.connect(_on_peers_changed)
	NetworkManager.peer_dna_synced.connect(_on_peer_dna_synced)
	multiplayer.peer_connected.connect(_spawn_peer_creature)
	multiplayer.peer_disconnected.connect(_despawn_peer_creature)

	_populate_vertical_slice_entities()
	if multiplayer.multiplayer_peer == null or multiplayer.is_server():
		_spawn_peer_creature(1)
	var local := _local_player()
	if local and not _visit.is_empty() and (_visit.get("lineage") != local.active_dna.lineage_id or _visit.get("parent") != local.active_dna.recompute_hash()):
		_visit = {}
	_install_actions()
	if not WorldSaveManager.in_discovery() and WorldSaveManager.active_ruleset and WorldSaveManager.active_ruleset.zero_punishment_sandbox:
		var chases := CheckButton.new()
		chases.text = "Chases"
		chases.name = "ChaseButton"
		chases.tooltip_text = "Short playful chases with a harmless bump."
		chases.button_pressed = WorldSaveManager.active_world_meta.get("gentle_chases", false)
		chases.toggled.connect(func(on: bool): WorldSaveManager.active_world_meta.gentle_chases = on)
		$CanvasLayer/HudPanel.add_child(chases)


func _populate_vertical_slice_entities() -> void:
	# Spawn 3 Hydrothermal Geysers in the submerged coastal shelf (X < -3)
	var geyser_coords := [Vector2(-10.0, -7.0), Vector2(-8.0, 5.0), Vector2(-13.0, 0.0)]
	for idx in range(geyser_coords.size()):
		var pt: Vector2 = geyser_coords[idx]
		_add_vent("shelf_%d" % idx, pt, 0.0 if idx == 1 else (idx + 1) * 2.1)

	# Spawn 18 collectible Nutrient Spores across water and shoreline
	for i in range(18):
		var sx := randf_range(-16.0, 14.0)
		var sz := randf_range(-16.0, 16.0)
		var sp := NutrientSpore.new()
		if WorldSaveManager.in_discovery() and i < 4:
			sx = -11.0 - float(i % 2) * 2.0
			sz = -5.0 + float(i) * 3.0
		sp.position = Vector3(sx, DevonianTidalShore.get_terrain_height(sx, sz) + 0.85, sz)
		if WorldSaveManager.in_discovery():
			sp.position.y = maxf(-0.32, sp.position.y)
		if WorldSaveManager.in_ocean():
			var heading := OceanWater.current(Vector3(OceanWater.START.x, 0, OceanWater.START.y), int(WorldSaveManager.active_world_meta.seed)).normalized()
			var start := Vector3(OceanWater.START.x, 0, OceanWater.START.y)
			if i < 8:
				sp.position = start + heading * (0.50 + 0.51 * i) + Vector3(0, 0, sin(float(i) * 0.8) * 0.10)
			sp.position.y = $DevonianTidalShore.basin.height_at(sp.position.x, sp.position.z) + 0.45
			sp.scale = Vector3.ONE * 0.18
			sp.ocean_patch = true
			sp.patch_seed = 145000 + i
		entities_root.add_child(sp)

	# Spawn 6 Emergent AI Creatures (4 Foragers, 2 Predators)
	_animal_records = WorldSaveManager.load_shore_animals()
	for i in range(6):
		if ("animal_%d" % i) in WorldSaveManager.active_world_meta.get("consumed_animals", []):
			continue
		var ai := AICreatureAgent.new()
		ai.name = "animal_%d" % i
		ai.role = "predator" if i % 3 == 0 else "forager"
		var ax := randf_range(-14.0, 6.0)
		var az := randf_range(-14.0, 14.0)
		ai.position = Vector3(ax, DevonianTidalShore.get_terrain_height(ax, az) + 1.0, az)
		if WorldSaveManager.in_discovery() and i in [4, 5]:
			ai.paddle_carrier = true
			ai.position = Vector3(-12.0, -0.8, float(i - 4) * 7.0 - 3.0)
		if i == 1 or i == 2:
			# Put two foragers within encounter range of the central shelf on a fresh world.
			ai.position = Vector3(-8.0 if i == 1 else -5.0, -0.65, 5.0)
			ai.forage_site = ai.position
			# Stable mantle colors let a player recognize these individuals across visits.
			ai.mantle_color = Color("#769ba4") if i == 1 else Color("#54978a")
		if WorldSaveManager.in_ocean():
			# Two feeding residents cross the default view at the hatchling's depth.
			# Saved positions are restored below, including animals that moved on.
			if i in [1, 2]:
				var offset := Vector2(0.60, -0.72) if i == 1 else Vector2(-0.72, -1.18)
				ai.position.x = OceanWater.START.x + offset.x
				ai.position.z = OceanWater.START.y + offset.y
			elif ai.role == "predator":
				ai.position.x = -15.0
				ai.position.z = -9.0 if i == 0 else 8.0
			ai.budding = i == 2
			ai.ocean_size = 0.16 + 0.045 * i
			ai.scale = Vector3.ONE * ai.ocean_size
			ai.cruise_speed *= ai.ocean_size
			ai.position.y = $DevonianTidalShore.basin.height_at(ai.position.x, ai.position.z) + 0.48
			if ai.forage_site.is_finite():
				ai.forage_site = ai.position
		ai.restore_history(_animal_records.get(str(ai.name), {}))
		entities_root.add_child(ai)


func _spawn_peer_creature(peer_id: int) -> void:
	if not multiplayer.is_server() and multiplayer.multiplayer_peer != null:
		return
	if players_root.has_node(str(peer_id)):
		return
	var rig := CREATURE_SCENE.instantiate() as CreatureRig
	rig.name = str(peer_id)
	var saved := WorldSaveManager.load_player_state("peer_%d" % peer_id)
	rig.ocean_life = WorldSaveManager.in_ocean()
	rig.remembered_vents = saved.get("remembered_vents", {}).duplicate()
	if rig.ocean_life:
		rig.nutrition = clampf(saved.get("nutrition", 0.0), 0.0, CreatureRig.ADULT_NUTRITION)
		rig.swim_height = float(saved.get("swim_height", 0.40))
	if saved.has("pos"):
		var p: Array = saved["pos"]
		rig.position = Vector3(p[0], p[1], p[2])
	elif rig.ocean_life:
		var start := OceanWater.START
		rig.position = Vector3(start.x, $DevonianTidalShore.basin.height_at(start.x, start.y) + rig.swim_height, start.y)
	else:
		rig.position = Vector3(-6.0 + randf_range(-2.0, 2.0), 0.6, randf_range(-3.0, 3.0))

	if peer_id == 1 and DNAStorage.active_player_dna:
		rig.active_dna = DNAStorage.active_player_dna
	elif NetworkManager.peer_dna_registry.has(peer_id):
		rig.active_dna = CreatureDNA.from_dict(NetworkManager.peer_dna_registry[peer_id])
	elif saved.has("dna"):
		rig.active_dna = CreatureDNA.from_dict(saved["dna"])

	if rig.ocean_life:
		var spawn_points: Array[Vector3] = [rig.position]
		$DevonianTidalShore.basin.follow(spawn_points)
	players_root.add_child(rig, true)
	if rig.is_multiplayer_authority():
		WorldSaveManager.register_lineage(rig.active_dna)
		rig.touch_navigation.zoom_changed.connect(_meeting_camera.finish)
	if not WorldSaveManager.in_discovery():
		rig.evolution_points = int(saved.get("ep", rig.evolution_points))
		rig.hydration = float(saved.get("hydration", rig.hydration))
	if peer_id == 1 and WorldSaveManager.in_discovery():
		WorldSaveManager.register_lineage(rig.active_dna)
		rig.evolution_points = int(saved.get("ep", rig.evolution_points))
		rig.hydration = float(saved.get("hydration", rig.hydration))
		rig.powered_swim.connect(_on_powered_swim.bind(rig))
	_refresh_hud()


func _on_peer_dna_synced(peer_id: int, dna_dict: Dictionary) -> void:
	if players_root.has_node(str(peer_id)):
		var rig := players_root.get_node(str(peer_id)) as CreatureRig
		if rig:
			rig.apply_dna(CreatureDNA.from_dict(dna_dict))


func _despawn_peer_creature(peer_id: int) -> void:
	if players_root.has_node(str(peer_id)):
		players_root.get_node(str(peer_id)).queue_free()
	_refresh_hud()


func _on_peers_changed(_peers: Array) -> void:
	_refresh_hud()


func _install_actions() -> void:
	var bar := $CanvasLayer/HudPanel
	_reproduce = lab_button
	if not WorldSaveManager.in_discovery():
		_reproduce = Button.new()
		_reproduce.name = "CallButton"
		bar.add_child(_reproduce)
		_reproduce.pressed.connect(_request_reproduction)
	_greet.name = "GreetButton"
	_greet.text = "Greet"
	_greet.tooltip_text = "Meet another species for friendship, EP and shared DNA."
	bar.add_child(_greet)
	bar.move_child(_greet, _reproduce.get_index() + 1)
	_greet.pressed.connect(_greet_neighbor)
	for button in [_reproduce, _greet]:
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = Vector2(88, 42)
	_update_mate_button()


func _local_player() -> CreatureRig:
	return players_root.get_node_or_null(str(multiplayer.get_unique_id())) as CreatureRig


func _greet_neighbor() -> void:
	var local := _local_player()
	if local and _court_seconds <= 0.0:
		_social_only = true
		local.social_call()
		_social_only = false


func _request_reproduction() -> void:
	var local := _local_player()
	if not local or _court_seconds > 0.0 or _arrival > 0.0:
		return
	if not _visit.is_empty():
		_on_open_lab_pressed()
		return
	if local.active_dna.budding:
		_approaching = null
		_court_seconds = 0.55
	elif _can_mate_here(local):
		_approaching = null
		_court_seconds = 0.7
		_mate.social_bond_timer = 6.0
		_meeting_camera.show_meeting(local, _mate)
	else:
		local.social_call()
		return
	_update_mate_button()


func _on_open_lab_pressed() -> void:
	if _arrival > 0.0:
		return
	if WorldSaveManager.in_discovery() and _visit.is_empty():
		_request_reproduction()
		return
	if not WorldSaveManager.active_world_id.is_empty():
		_save_world(false)
		var player := players_root.get_node_or_null("1") as CreatureRig
		if player:
			DNAStorage.active_player_dna = player.active_dna.duplicate(true)
	DNAStorage.opening_offspring = not _visit.is_empty()
	get_tree().change_scene_to_file("res://scenes/creator/creature_sculpting_lab.tscn")


func _on_save_pressed() -> void:
	_save_world(true)


func _save_world(notify: bool) -> bool:
	var saved := true
	for animal in entities_root.get_children():
		if animal is AICreatureAgent and not animal.is_queued_for_deletion():
			_remember_animal(animal)
	WorldSaveManager.save_shore_animals(_animal_records)
	for child in players_root.get_children():
		if child is CreatureRig:
			saved = WorldSaveManager.save_player_state("peer_" + child.name, {
				"evolution_visit": _visit if child.name == &"1" else {},
				"pos": [child.global_position.x, child.global_position.y, child.global_position.z],
				"ep": child.evolution_points,
				"nutrition": child.nutrition,
				"remembered_vents": child.remembered_vents,
				"swim_height": child.swim_height,
				"hydration": child.hydration,
				"dna": child.active_dna.to_dict() if child.active_dna else {},
			}) and saved
	if notify:
		_refresh_hud("World & DNA Saved!" if saved else "Could not save this world.")
	return saved


func _refresh_hud(extra: String = "") -> void:
	var w_name: String = WorldSaveManager.active_world_meta.get("world_name", "Devonian World")
	var eco_name: String = WorldSaveManager.active_ruleset.display_name if WorldSaveManager.active_ruleset else "Balanced"
	if WorldSaveManager.in_ocean():
		eco_name = "Early Ocean · " + eco_name
	var peer_cnt := maxi(1, NetworkManager.connected_peers.size())
	if WorldSaveManager.in_discovery():
		eco_name = "Discovery · " + eco_name
	hud_label.text = "World: %s | Mode: %s | Peers: %d %s" % [w_name, eco_name, peer_cnt, extra]


func _physics_process(delta: float) -> void:
	observation_left = maxf(0.0, observation_left - delta)
	var player := players_root.get_node_or_null(str(multiplayer.get_unique_id())) as CreatureRig
	if not player:
		_sense.hide()
		return
	_wildlife.stream(player, entities_root, _animal_records)
	var rules := WorldSaveManager.active_ruleset
	var playful: bool = not WorldSaveManager.in_discovery() and WorldSaveManager.active_world_meta.get("gentle_chases", false)
	var hunt: bool = rules and rules.allow_predatory_extraction and not rules.zero_punishment_sandbox
	var busy := _arrival > 0 or _court_seconds > 0 or is_instance_valid(_mate) or is_instance_valid(_approaching) or _meeting_camera.current
	_chase.update(delta, player, entities_root, (playful or hunt) and not busy and multiplayer.is_server())
	if _arrival > 0.0:
		_arrival = maxf(0.0, _arrival - delta)
		if _arrival == 0.0:
			_on_open_lab_pressed()
		return
	if _visit.is_empty() and (_court_seconds > 0.0 or _mate != null):
		_tick_courtship(delta, player)
	if is_instance_valid(_approaching):
		if _approaching.social_bond_timer <= 0 or not _approaching.can_answer() or _approaching.last_caller != str(player.name):
			_approaching = null
		elif _can_see(player, _approaching, _contact_range(player, _approaching)):
			var arrived := _approaching
			_approaching = null
			_complete_meeting(player, arrived)
	if WorldSaveManager.in_ocean():
		var current_cell := OceanBasin.cell(player.position)
		if current_cell != _shoal_cell:
			_shoal_cell = current_cell
			for animal in entities_root.get_children():
				if animal is AICreatureAgent and animal.kin_dna and animal.position.distance_to(player.position) > 35.0:
					_remember_animal(animal)
					entities_root.remove_child(animal)
					animal.queue_free()
			_stream_foragers(current_cell)
			_stream_vents(current_cell)
			_encounters.stream_young(current_cell, entities_root, _animal_records)
		if multiplayer.is_server():
			_encounters.update(delta, entities_root, player, _animal_records)
	if player.senses_heat:
		_sense.sense(player, get_tree().get_nodes_in_group("thermal_vents"))
	else:
		_sense.hide()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("feed"):
		_feed_on_animal()


func _can_see(player: CreatureRig, animal: AICreatureAgent, radius: float) -> bool:
	if animal.is_queued_for_deletion() or player.global_position.distance_squared_to(animal.global_position) > radius * radius:
		return false
	var eyes := Vector3.UP * 0.75
	# A passing swimmer should not interrupt an otherwise valid meeting.
	var skip: Array[RID] = [player.get_rid()]
	for other in get_tree().get_nodes_in_group("shore_animals"):
		skip.append(other.get_rid())
	var ray := PhysicsRayQueryParameters3D.create(player.global_position + eyes * player.body_size, animal.global_position + eyes * animal.ocean_size, 1, skip)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _on_powered_swim(seconds: float, player: CreatureRig) -> void:
	if WorldSaveManager.part_available("paddle_fin", player.active_dna):
		return
	var direction := player.get_real_velocity().slide(Vector3.UP).normalized()
	for animal: AICreatureAgent in get_tree().get_nodes_in_group("shore_animals"):
		if not animal.paddle_carrier or not animal._rig_visual.is_submerged or animal.stun_timer > 0 or animal.launch_seconds > 0:
			continue
		var travel := animal.get_real_velocity().slide(Vector3.UP)
		if travel.length() > 0.5 and travel.normalized().dot(direction) > 0.7 and _can_see(player, animal, 6.0):
			matched_swim += seconds
			if matched_swim >= 3.0:
				WorldSaveManager.unlock_paddle(player.active_dna, "Swimming alongside a paddler")
			break
	WorldSaveManager.record_powered_swim(seconds, player.active_dna)


func _on_food_eaten(eater: Node3D, food: String) -> void:
	var player := players_root.get_node_or_null("1") as CreatureRig
	if not player or WorldSaveManager.part_available("paddle_fin", player.active_dna):
		return
	if eater is AICreatureAgent and eater.carries_paddle() and _can_see(player, eater, 6.0):
		observed_food = food
		observer_lineage = player.active_dna.lineage_id
		observation_left = 30.0
	elif eater == player and food == observed_food and observation_left > 0.0 and observer_lineage == player.active_dna.lineage_id:
		observation_left = 0.0
		WorldSaveManager.unlock_paddle(player.active_dna, "Matching a paddler's meal")


func _feed_on_animal() -> void:
	if WorldSaveManager.active_ruleset == null or not WorldSaveManager.active_ruleset.allow_predatory_extraction:
		return
	var player := players_root.get_node_or_null("1") as CreatureRig
	if not player:
		return
	var prey: AICreatureAgent = null
	for animal: AICreatureAgent in get_tree().get_nodes_in_group("shore_animals"):
		if _can_see(player, animal, (player.body_size + animal.ocean_size) if player.ocean_life else 2.0) and (not prey or player.position.distance_squared_to(animal.position) < player.position.distance_squared_to(prey.position)):
			prey = animal
	if not prey:
		GameEventBus.world_toast.emit("Move within biting distance to feed.")
		return
	var tissue_gain := roundi(18.0 * player.active_dna.food_efficiency("tissue"))
	player.consume_nutrients(tissue_gain)
	var consumed: Array = WorldSaveManager.active_world_meta.get("consumed_animals", [])
	consumed.append(str(prey.name))
	WorldSaveManager.active_world_meta["consumed_animals"] = consumed
	var carried := prey.carries_paddle()
	_meeting_camera.show_meeting(player, prey)
	prey.queue_free()
	GameEventBus.creature_fed.emit(player.name, tissue_gain, player.global_position)
	GameEventBus.food_eaten.emit(player, "tissue")
	_save_world(false)
	GameEventBus.world_toast.emit("Animal tissue · +%d EP" % tissue_gain)
	if carried and not WorldSaveManager.part_available("paddle_fin", player.active_dna):
		WorldSaveManager.unlock_paddle(player.active_dna, "Dietary DNA")

func _configure_ocean_view() -> void:
	var env := ($WorldEnvironment.environment as Environment).duplicate() as Environment
	$WorldEnvironment.environment = env
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#387583")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#a4d9d5")
	env.ambient_light_energy = 0.80
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 2.0
	env.fog_depth_end = 34.0
	env.fog_density = 1.0
	env.fog_light_color = env.background_color
	env.fog_light_energy = 1.0
	env.fog_sky_affect = 1.0
	for up in [true, false]:
		var button := Button.new()
		button.text = "↑" if up else "↓"
		button.focus_mode = Control.FOCUS_NONE
		button.tooltip_text = "Ascend (R)" if up else "Descend (V)"
		button.accessibility_name = button.tooltip_text
		button.custom_minimum_size = Vector2(44, 34)
		$CanvasLayer/HudPanel.add_child(button)
		button.button_down.connect(_set_depth.bind(1.0 if up else -1.0))
		button.button_up.connect(_set_depth.bind(0.0))


func _contact_range(player: CreatureRig, animal: AICreatureAgent) -> float:
	var reach := 0.95 if Lineage.related(player, animal) else 1.45
	return (reach if player.ocean_life else 1.6) + player.body_size + animal.ocean_size


func _handle_call(actor_id: String, origin: Vector3, radius: float, _power: float) -> void:
	var caller := players_root.get_node_or_null(NodePath(actor_id)) as CreatureRig
	if not caller or not caller.is_multiplayer_authority() or _court_seconds > 0.0 or _arrival > 0.0:
		return
	var pairing := not _social_only and not caller.active_dna.budding and _visit.is_empty()
	var nearest: AICreatureAgent
	var best := radius
	for animal: AICreatureAgent in entities_root.get_children().filter(func(n): return n is AICreatureAgent):
		if not animal.can_answer():
			continue
		if pairing and not Lineage.compatible(caller, animal):
			continue
		if not pairing and Lineage.related(caller, animal):
			continue
		var distance := origin.distance_to(animal.global_position)
		if distance <= best:
			nearest = animal
			best = distance
	# Draw one member of the local population into view. Never substitute a
	# stranger, or teleport an existing swimmer when a call is repeated.
	if pairing and not nearest and radius >= 4.0 and origin.is_equal_approx(caller.global_position):
		nearest = Lineage.invite(caller, entities_root, _animal_records)
	if _echo:
		_echo.listen(null, caller.camera)
	if not nearest or nearest.global_position.distance_to(origin) > radius:
		_approaching = null
		$CanvasLayer/DiegeticHUD.hold_outcome("No available mate here. Try another area." if pairing else "No friendly reply nearby.")
		return
	if not pairing and nearest.social_bond_timer > 0 and nearest.last_caller == actor_id and _approaching != nearest:
		# A second tap during a finished greeting should not restart the camera.
		if str(nearest.name) in WorldSaveManager.active_world_meta.get("meetings", {}).get(caller.active_dna.lineage_id, {}):
			return
	if is_instance_valid(_approaching) and _approaching != nearest:
		_approaching.social_bond_timer = 0
	_approaching = nearest
	var travel_time := origin.distance_to(nearest.global_position) / maxf(nearest.cruise_speed * 0.40, 0.10)
	nearest.answer_call(actor_id, clampf(travel_time + 6.0, 8.0, 115.0))
	if _echo:
		_echo.listen(nearest, caller.camera)
	$CanvasLayer/DiegeticHUD.hold_outcome("A mate is approaching." if pairing else "A neighbor answered. Meet at the ripple.")


func _update_mate_button() -> void:
	var local := _local_player()
	if not local or not _reproduce:
		return
	var solo := local.active_dna.budding
	if not _visit.is_empty():
		_reproduce.text = "Evolution Lab"
	elif _court_seconds > 0.0:
		_reproduce.text = "Budding…" if solo else "Courting…"
	elif solo:
		_reproduce.text = "Bud"
	elif is_instance_valid(_mate):
		_reproduce.text = "Mate"
	else:
		_reproduce.text = "Call mate"
	_reproduce.disabled = _court_seconds > 0.0 or _arrival > 0.0
	_greet.disabled = _reproduce.disabled
	_reproduce.tooltip_text = "Open the offspring editor." if not _visit.is_empty() else (
		"Reproduce without a partner." if solo else "Call your own lineage (C), then tap Mate when close.")


func _can_mate_here(player: CreatureRig) -> bool:
	return is_instance_valid(_mate) and Lineage.compatible(player, _mate) and _can_see(player, _mate, (2.0 if player.ocean_life else 2.6) + player.body_size + _mate.ocean_size)


func _tick_courtship(delta: float, player: CreatureRig) -> void:
	if not player.active_dna.budding and not _can_mate_here(player):
		if _court_seconds > 0.0:
			$CanvasLayer/DiegeticHUD.hold_outcome("Courtship interrupted. Call again when close.")
		_court_seconds = 0.0
		_mate = null
		_update_mate_button()
		return
	if _court_seconds <= 0.0:
		return
	_court_seconds = maxf(0.0, _court_seconds - delta)
	if _court_seconds > 0.0:
		return
	var dna := player.active_dna
	var visit := {"lineage": dna.lineage_id, "parent": dna.recompute_hash(), "budding": dna.budding}
	var donor: CreatureDNA
	if not dna.budding:
		donor = _mate._rig_visual.active_dna
		visit.mate = donor.recompute_hash()
		visit.mate_dna = donor.to_dict()
		_mate.breed_rest = 12.0
	# Freeze a single roll in the same save as the visit. Revisiting the
	# editor, quitting or importing a shape must never re-roll an offspring.
	var birth_seed := hash([int(WorldSaveManager.active_world_meta.get("seed", 0)), visit.parent, visit.get("mate", ""), dna.generation])
	var offspring := Heredity.conceive(dna, donor, birth_seed)
	visit.child = offspring.to_dict()
	visit.mutated = not offspring.adaptation.is_empty() and dna.adaptation.is_empty() and (not donor or donor.adaptation.is_empty())
	_visit = visit
	if not _save_world(false):
		_visit = {}
		if is_instance_valid(_mate):
			_mate.breed_rest = 0.0
		$CanvasLayer/DiegeticHUD.hold_outcome("Could not save offspring. Try again.")
		_update_mate_button()
		return
	_mate = null
	_arrival = 1.65
	GameEventBus.offspring_arrived.emit()
	var reward := "Budding complete" if dna.budding else "Mating complete"
	reward += "  ·  %d EP available" % player.evolution_points if WorldSaveManager.in_discovery() else "  ·  Free editing"
	if visit.mutated:
		reward = "New mutation  ·  " + CreatureDNA.ADAPTATIONS[offspring.adaptation][0]
	_announce("An offspring has arrived!", reward, true)
	_update_mate_button()


func _complete_meeting(player: CreatureRig, animal: AICreatureAgent) -> void:
	var donor := animal._rig_visual.active_dna
	var dna := player.active_dna
	var ledger: Dictionary = WorldSaveManager.active_world_meta.get("meetings", {})
	var met: Dictionary = ledger.get(dna.lineage_id, {})
	var new_contact := not met.has(str(animal.name))
	var shared := ""
	var gained := 0
	var gifts := PackedStringArray()
	var kin := Lineage.related(player, animal)
	var friendly := animal.role == "forager" and not kin
	if new_contact:
		gained = 6
		player.evolution_points += gained
		gifts.append("+6 EP")
		var samples := WorldSaveManager.shared_pigments(dna)
		var choices := []
		for color in [donor.base_color_hex, donor.highlight_color_hex, donor.biolum_color_hex]:
			if color not in choices and color not in samples and color not in [dna.base_color_hex, dna.highlight_color_hex, dna.biolum_color_hex]:
				choices.append(color)
		if not kin and not choices.is_empty():
			var rng := RandomNumberGenerator.new()
			rng.seed = hash([int(WorldSaveManager.active_world_meta.get("seed", 0)), dna.lineage_id, str(animal.name)])
			shared = choices[rng.randi_range(0, choices.size() - 1)]
			animal.receive_markings(dna.highlight_color_hex)
			gifts.append("DNA pigment")
		if not kin and animal.carries_paddle() and not WorldSaveManager.part_available("paddle_fin", dna):
			WorldSaveManager.unlock_paddle(dna, "Social DNA exchange")
			gifts.append("Paddle fin")
		met[str(animal.name)] = shared
		ledger[dna.lineage_id] = met
		WorldSaveManager.active_world_meta["meetings"] = ledger
	if friendly:
		var previous := int(animal.acquaintances.get(str(player.name), 0))
		animal.acquaintances[str(player.name)] = 2
		if new_contact or previous < 2:
			gifts.append("Friendship")
	if new_contact or friendly:
		_save_world(false)
	if _visit.is_empty() and Lineage.compatible(player, animal):
		_mate = animal
		_update_mate_button()
		gifts.append("Tap Mate")
	if gifts.is_empty():
		gifts.append(donor.species_name.left(32))
	_meeting_camera.show_meeting(player, animal)
	GameEventBus.close_encounter.emit(str(player.name), gained, shared)
	var heading := "New friend" if new_contact and friendly else ("First meeting" if new_contact else "Welcome back")
	_announce("Mate found" if kin else heading, "  ·  ".join(gifts))


func _announce(headline: String, reward: String, birth := false) -> void:
	_banner.celebrate(headline, reward, birth)
	var hint := "Watch your offspring grow in the Creator." if birth else "Pinch or scroll to return to your view."
	if not birth and reward.contains("DNA pigment"):
		hint = "Try the new color in Skin → Exchanged pigments."
	elif not birth and is_instance_valid(_mate):
		hint = "Stay close and tap Mate to start a new generation."
	$CanvasLayer/DiegeticHUD.hold_outcome(hint)


func _set_depth(amount: float) -> void:
	var rig := players_root.get_node_or_null("1") as CreatureRig
	if rig:
		rig.depth_control = amount

func _remember_animal(animal: AICreatureAgent) -> void:
	_animal_records[str(animal.name)] = animal.history()


func _stream_foragers(center: Vector2i) -> void:
	var keep := {}
	var seed_value := int(WorldSaveManager.active_world_meta.seed)
	for z in range(center.y - 1, center.y + 2):
		for x in range(center.x - 1, center.x + 2):
			var key := Vector2i(x, z)
			# The four tiles touching the hatch already have a resident population.
			if x in [-1, 0] and z in [-1, 0]:
				continue
			var tag := "ocean_forager_%d_%d" % [x, z]
			if tag in WorldSaveManager.active_world_meta.get("consumed_animals", []):
				continue
			keep[key] = true
			if _wandering_animals.has(key):
				continue
			var rng := RandomNumberGenerator.new()
			rng.seed = hash([seed_value, x, z, "forager"])
			var wx := (x + rng.randf_range(0.2, 0.8)) * OceanBasin.TILE
			var wz := (z + rng.randf_range(0.2, 0.8)) * OceanBasin.TILE
			var animal := AICreatureAgent.new()
			animal.name = tag
			animal.ocean_size = rng.randf_range(0.15, 0.38)
			animal.scale = Vector3.ONE * animal.ocean_size
			animal.cruise_speed *= animal.ocean_size
			animal.paddle_carrier = rng.randf() < 0.45
			animal.position = Vector3(wx, OceanWater.bed(wx, wz, seed_value) + 0.46, wz)
			animal.forage_site = animal.position
			animal.budding = rng.randf() < 0.30
			animal.restore_history(_animal_records.get(tag, {}))
			entities_root.add_child(animal)
			_wandering_animals[key] = animal
	for key in _wandering_animals.keys():
		if not keep.has(key):
			var animal = _wandering_animals[key]
			if is_instance_valid(animal) and not animal.is_queued_for_deletion():
				_remember_animal(animal)
				entities_root.remove_child(animal)
				animal.queue_free()
			_wandering_animals.erase(key)


func _add_vent(tag: String, site: Vector2, phase: float) -> HydrothermalGeyser:
	var vent := HydrothermalGeyser.new()
	vent.vent_id = tag
	vent.phase_offset = phase
	vent.position = Vector3(site.x, $DevonianTidalShore.basin.height_at(site.x, site.y) - 0.1, site.y)
	if WorldSaveManager.in_ocean():
		vent.launch_impulse *= 0.16
	entities_root.add_child(vent)
	vent.add_to_group("thermal_vents")
	return vent


func _stream_vents(center: Vector2i) -> void:
	# One offset chimney per three-by-three patch. The opening shelf already has three.
	var keep := {}
	var radius := OceanBasin.RADIUS
	for z in range(center.y - radius, center.y + radius + 1):
		for x in range(center.x - radius, center.x + radius + 1):
			var key := Vector2i(x, z)
			if posmod(x, 3) != 0 or posmod(z, 3) != 0 or key == Vector2i.ZERO:
				continue
			keep[key] = true
			if _outer_vents.has(key):
				continue
			var rng := RandomNumberGenerator.new()
			rng.seed = hash([int(WorldSaveManager.active_world_meta.seed), x, z, "vent"])
			var site := (Vector2(key) + Vector2(rng.randf_range(0.18, 0.82), rng.randf_range(0.18, 0.82))) * OceanBasin.TILE
			_outer_vents[key] = _add_vent("basin_%d_%d" % [x, z], site, rng.randf_range(0, 7))
	for key in _outer_vents.keys():
		if not keep.has(key):
			var vent: HydrothermalGeyser = _outer_vents[key]
			entities_root.remove_child(vent)
			vent.queue_free()
			_outer_vents.erase(key)
