extends Node3D
## Active 3D Biome World integrating Track 2 (DevonianTidalShore), Track 3 (Geysers, Spores, AI),
## Track 5 (DiegeticHUD), and Track 6 (BioAcousticSynth) via GameEventBus.

const CREATURE_SCENE := preload("res://scenes/creature/creature_rig.tscn")
var observed_food := ""
var observer_lineage := ""
var observation_left := 0.0
var matched_swim := 0.0

@onready var players_root: Node3D = $Players
@onready var entities_root: Node3D = $WorldEntities
@onready var hud_label: Label = $CanvasLayer/HudPanel/StatusLabel
@onready var save_button: Button = $CanvasLayer/HudPanel/SaveButton
@onready var lab_button: Button = $CanvasLayer/HudPanel/LabButton


func _ready() -> void:
	save_button.pressed.connect(_on_save_pressed)
	lab_button.pressed.connect(_on_open_lab_pressed)
	var feed := $CanvasLayer/HudPanel/FeedButton as Button
	feed.visible = WorldSaveManager.in_discovery() and WorldSaveManager.active_ruleset.allow_predatory_extraction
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


func _populate_vertical_slice_entities() -> void:
	# Spawn 3 Hydrothermal Geysers in the submerged coastal shelf (X < -3)
	var geyser_coords := [Vector2(-10.0, -7.0), Vector2(-8.0, 5.0), Vector2(-13.0, 0.0)]
	for idx in range(geyser_coords.size()):
		var pt: Vector2 = geyser_coords[idx]
		var g := HydrothermalGeyser.new()
		g.vent_id = "shelf_%d" % idx
		g.phase_offset = 0.0 if idx == 1 else (idx + 1) * 2.1
		g.position = Vector3(pt.x, DevonianTidalShore.get_terrain_height(pt.x, pt.y) - 0.1, pt.y)
		entities_root.add_child(g)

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
		entities_root.add_child(sp)

	# Spawn 6 Emergent AI Creatures (4 Foragers, 2 Predators)
	var records := WorldSaveManager.load_shore_animals()
	for i in range(6):
		if WorldSaveManager.in_discovery() and ("animal_%d" % i) in WorldSaveManager.active_world_meta.get("consumed_animals", []):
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
		var record = records.get(str(ai.name), {})
		if record is Dictionary:
			if record.get("memory") is Dictionary:
				ai.vent_memory = record.memory.duplicate()
			var pos = record.get("position", [])
			if pos is Array and pos.size() == 3:
				ai.position = Vector3(float(pos[0]), float(pos[1]), float(pos[2]))
		entities_root.add_child(ai)


func _spawn_peer_creature(peer_id: int) -> void:
	if not multiplayer.is_server() and multiplayer.multiplayer_peer != null:
		return
	if players_root.has_node(str(peer_id)):
		return
	var rig := CREATURE_SCENE.instantiate() as CreatureRig
	rig.name = str(peer_id)
	var saved := WorldSaveManager.load_player_state("peer_%d" % peer_id)
	if saved.has("pos"):
		var p: Array = saved["pos"]
		rig.position = Vector3(p[0], p[1], p[2])
	else:
		rig.position = Vector3(-6.0 + randf_range(-2.0, 2.0), 0.6, randf_range(-3.0, 3.0))

	if peer_id == 1 and DNAStorage.active_player_dna:
		rig.active_dna = DNAStorage.active_player_dna
	elif NetworkManager.peer_dna_registry.has(peer_id):
		rig.active_dna = CreatureDNA.from_dict(NetworkManager.peer_dna_registry[peer_id])
	elif saved.has("dna"):
		rig.active_dna = CreatureDNA.from_dict(saved["dna"])

	players_root.add_child(rig, true)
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


func _on_open_lab_pressed() -> void:
	if WorldSaveManager.in_discovery():
		_on_save_pressed()
		var player := players_root.get_node_or_null("1") as CreatureRig
		if player:
			DNAStorage.active_player_dna = player.active_dna.duplicate(true)
	get_tree().change_scene_to_file("res://scenes/creator/creature_sculpting_lab.tscn")


func _on_save_pressed() -> void:
	var records := {}
	for animal in entities_root.get_children():
		if animal is AICreatureAgent:
			var p: Vector3 = animal.position
			records[str(animal.name)] = {"position": [p.x, p.y, p.z], "memory": animal.vent_memory}
	WorldSaveManager.save_shore_animals(records)
	for child in players_root.get_children():
		if child is CreatureRig:
			WorldSaveManager.save_player_state("peer_" + child.name, {
				"pos": [child.global_position.x, child.global_position.y, child.global_position.z],
				"ep": child.evolution_points,
				"hydration": child.hydration,
				"dna": child.active_dna.to_dict() if child.active_dna else {},
			})
	_refresh_hud("World & DNA Saved!")


func _refresh_hud(extra: String = "") -> void:
	var w_name: String = WorldSaveManager.active_world_meta.get("world_name", "Devonian World")
	var eco_name: String = WorldSaveManager.active_ruleset.display_name if WorldSaveManager.active_ruleset else "Balanced"
	var peer_cnt := maxi(1, NetworkManager.connected_peers.size())
	if WorldSaveManager.in_discovery():
		eco_name = "Discovery · " + eco_name
	hud_label.text = "World: %s | Mode: %s | Peers: %d %s" % [w_name, eco_name, peer_cnt, extra]


func _physics_process(delta: float) -> void:
	observation_left = maxf(0.0, observation_left - delta)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("feed"):
		_feed_on_animal()


func _can_see(player: CreatureRig, animal: AICreatureAgent, radius: float) -> bool:
	if animal.is_queued_for_deletion() or player.global_position.distance_squared_to(animal.global_position) > radius * radius:
		return false
	var eyes := Vector3.UP * 0.75
	var ray := PhysicsRayQueryParameters3D.create(player.global_position + eyes, animal.global_position + eyes, 1, [player.get_rid(), animal.get_rid()])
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
	if not WorldSaveManager.in_discovery() or not WorldSaveManager.active_ruleset.allow_predatory_extraction:
		return
	var player := players_root.get_node_or_null("1") as CreatureRig
	if not player:
		return
	var prey: AICreatureAgent = null
	for animal: AICreatureAgent in get_tree().get_nodes_in_group("shore_animals"):
		if _can_see(player, animal, 2.0) and (not prey or player.position.distance_squared_to(animal.position) < player.position.distance_squared_to(prey.position)):
			prey = animal
	if not prey:
		GameEventBus.world_toast.emit("Move within biting distance to feed.")
		return
	var tissue_gain := roundi(18.0 * player.active_dna.food_efficiency("tissue"))
	player.evolution_points += tissue_gain
	var consumed: Array = WorldSaveManager.active_world_meta.get("consumed_animals", [])
	consumed.append(str(prey.name))
	WorldSaveManager.active_world_meta["consumed_animals"] = consumed
	var carried := prey.carries_paddle()
	prey.queue_free()
	GameEventBus.creature_fed.emit(player.name, tissue_gain, player.global_position)
	GameEventBus.food_eaten.emit(player, "tissue")
	_on_save_pressed()
	GameEventBus.world_toast.emit("Animal tissue · +%d EP" % tissue_gain)
	if carried and not WorldSaveManager.part_available("paddle_fin", player.active_dna):
		WorldSaveManager.unlock_paddle(player.active_dna, "Dietary DNA")
