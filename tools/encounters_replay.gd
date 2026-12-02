extends Node3D
## Three repeatable shots from the new build. Position the subjects, then let
## the game drive steering, courtship and birth. The observing camera tracks them.
var world
var player: CreatureRig
var hunter: AICreatureAgent
var forager: AICreatureAgent
var mate: AICreatureAgent
var camera := Camera3D.new()
var title := Label.new()
var tick := 0
var saw_chase := false
var saw_court := false
var sensed_home := false


func _bed(x: float, z: float) -> Vector3:
	return Vector3(x, OceanWater.bed(x, z, 9271) + 0.53, z)


func _ready() -> void:
	seed(9271)
	WorldSaveManager.create_world("Encounter film %d" % Time.get_ticks_usec(),
		"res://resources/ecology/coevolutionary_web.tres", 9271, true, "ocean")
	DNAStorage.active_player_dna = CreatureDNA.create_default()
	DNAStorage.active_player_dna.parts.append({"part_id":"thermal_pit", "side":1, "surface_t":0.2, "surface_angle":0.25})
	world = preload("res://scenes/world/biome_world.tscn").instantiate()
	add_child(world)
	world.get_node("TutorialDirector").skip_tour()
	for path in ["CanvasLayer/HudPanel", "CanvasLayer/DiegeticHUD"]:
		world.get_node(path).hide()
	player = world.get_node("Players/1")
	player.nutrition = 42
	player._apply_ocean_size(player._growth_scale())
	player.position = _bed(-5, 5)
	player.rotation.y = 0.9
	player.camera.fov = 24
	hunter = world.get_node("WorldEntities/animal_0")
	forager = world.get_node("WorldEntities/animal_1")
	mate = world.get_node("WorldEntities/animal_4")
	for node in world.entities_root.get_children():
		if node is AICreatureAgent:
			node.position = _bed(-43, -28)
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.add_child(title)
	title.position = Vector2(24, 18)
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_constant_override("outline_size", 5)
	title.text = "Thermal pit   ·   Reading the vent field"
	add_child(camera)
	camera.fov = 38
	player.camera.make_current()


func _physics_process(_delta: float) -> void:
	tick += 1
	if tick < 160:
		sensed_home = sensed_home or world._sense.has_home
	if tick == 160:
		title.text = "Predator pursuit"
		player.position = _bed(26, 25)
		forager.position = _bed(19, 18)
		hunter.position = _bed(17.8, 18)
		camera.make_current()
		world.get_node("CanvasLayer").hide()
	if tick >= 160 and tick < 322:
		_track(hunter, forager)
		saw_chase = saw_chase or (hunter.wild_target == forager and forager.state == AICreatureAgent.AIState.FLEE)
	if tick == 322:
		title.text = "Courtship   ·   Two well-fed foragers"
		WorldSaveManager.active_ruleset = preload("res://resources/ecology/sanctuary_diversity.tres")
		hunter.position = _bed(-43, -28)
		forager.position = _bed(22, 20)
		mate.position = _bed(23.1, 20)
		forager.meals = 2
		mate.meals = 2
	if tick >= 322:
		var young := world.entities_root.get_node_or_null("animal_1_y1") as AICreatureAgent
		if young:
			title.text = "Their offspring"
			_track(young, mate)
		else:
			saw_court = saw_court or forager.partner == mate
			_track(forager, mate)
	if tick == 654:
		set_physics_process(false)
		var success: bool = sensed_home and saw_chase and saw_court and world.entities_root.has_node("animal_1_y1")
		world.queue_free()
		await TestSuiteBase.drain_audio(get_tree())
		print("=== ENCOUNTERS REPLAY: %s ===" % ("PASS" if success else "FAIL"))
		get_tree().quit(0 if success else 1)


func _track(a: Node3D, b: Node3D) -> void:
	var center := a.position.lerp(b.position, 0.5) + Vector3.UP * 0.12
	var distance := 1.25 + 0.86 * a.position.distance_to(b.position)
	camera.position = center + Vector3(0.15, 0.47, 0.88).normalized() * distance
	camera.look_at(center)
