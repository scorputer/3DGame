extends Node
## Use the player's ordinary camera and input. A simulated animal only counts
## as an encounter when its body is legible through the unobstructed viewport.
const WORLD := preload("res://scenes/world/biome_world.tscn")
const SAFE := "res://resources/ecology/sanctuary_diversity.tres"
const BALANCED := "res://resources/ecology/coevolutionary_web.tres"
var checks := TestSuiteBase.new()
var world
var player: CreatureRig


func _ready() -> void:
	call_deferred("_run")


func _ticks(count: int) -> void:
	for i in range(count):
		await get_tree().physics_frame


func _visible_size(animal: AICreatureAgent) -> float:
	var camera := player.camera
	var model := animal._rig_visual
	var center := model.skeleton.to_global(model.surface_point(0.45, 1.57))
	if camera.is_position_behind(center):
		return 0
	var safe := get_viewport().get_visible_rect().grow_individual(-12, -132, -12, -56)
	var pixel := camera.unproject_position(center)
	if not safe.has_point(pixel):
		return 0
	var ray := PhysicsRayQueryParameters3D.create(camera.global_position, center, 1, [player.get_rid(), animal.get_rid()])
	if not player.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
		return 0
	var bounds := Rect2(pixel, Vector2.ZERO)
	for t in [0.0, 0.35, 0.65, 1.0]:
		for angle in [0.0, PI / 2, PI, -PI / 2]:
			var point := camera.unproject_position(model.skeleton.to_global(model.surface_point(t, angle)))
			bounds = bounds.expand(point)
	return bounds.size.length() if safe.encloses(bounds) else 0.0


func _opening(seed_value: int, rules: String, discovery: bool) -> void:
	seed(seed_value)
	WorldSaveManager.create_world("First swim %s %d" % [seed_value, Time.get_ticks_usec()], rules, seed_value, discovery, "ocean")
	world = WORLD.instantiate()
	add_child(world)
	player = world.get_node("Players/1")
	var legible := 0
	var peak := 0.0
	for sample in range(12):
		await _ticks(10)
		var best := 0.0
		for animal in get_tree().get_nodes_in_group("shore_animals"):
			if animal.role == "forager" and animal.position.distance_to(player.position) < 5.0:
				best = maxf(best, _visible_size(animal))
		peak = maxf(peak, best)
		if best >= 24:
			legible += 1
	print("Opening ", seed_value, " legible samples ", legible, "/12, peak body pixels ", snappedf(peak, 0.1))
	checks.assert_true(legible >= 7, "A nearby wild forager is visibly on screen at hatch with no player input, seed %d" % seed_value)


func _resume_contact() -> void:
	var id := WorldSaveManager.active_world_id
	var seed_value := int(WorldSaveManager.active_world_meta.seed)
	player.position = Vector3(112.3, OceanWater.bed(112.3, 84.2, seed_value) + 0.46, 84.2)
	await _ticks(5)
	world._on_save_pressed()
	world.queue_free()
	await _ticks(4)
	WorldSaveManager.load_world(id)
	world = WORLD.instantiate()
	add_child(world)
	player = world.get_node("Players/1")
	await _ticks(6)
	var call_button := world.get_node("CanvasLayer/HudPanel/GreetButton") as Button
	call_button.pressed.emit()
	var echo: Control = world._echo
	checks.assert_true(echo.visible and is_instance_valid(echo.respondent), "A distant resumed ocean has a real animal in earshot")
	if not is_instance_valid(echo.respondent):
		return
	var animal: AICreatureAgent = echo.respondent
	var initial := animal.position.distance_to(player.position)
	var visible_after := -1.0
	for sample in range(180):
		await _ticks(30)
		if _visible_size(animal) >= 24 and animal.position.distance_to(player.position) <= 4:
			visible_after = (sample + 1) * 0.5
			break
	print("Distant answer from ", animal.name, " at ", snappedf(initial, 0.1), " units, in view after ", visible_after, " seconds")
	checks.assert_true(visible_after >= 0, "The actual respondent swims into the idle player's view after resuming away from home")
	var count := 0
	for other in get_tree().get_nodes_in_group("shore_animals"):
		if int(other.acquaintances.get(str(player.name), 0)) > 0:
			count += 1
	checks.assert_eq(count, 1, "One call identifies a single responding individual")
	# Remove the responder to exercise stale targets (streaming and consumption).
	animal.queue_free()
	await _ticks(3)
	checks.assert_true(not echo.visible, "A departed respondent's ripple disappears")
	GameEventBus.social_call_emitted.emit(player.name, player.position, 0.001, 0.0)
	checks.assert_true(not echo.visible and echo.respondent == null, "An unanswered call leaves no fictitious contact")


func _pace() -> void:
	player.nutrition = player.ADULT_NUTRITION
	player._apply_ocean_size(player._growth_scale())
	player.swim_height = 3
	player.position = Vector3(12, OceanWater.bed(12, -37, int(WorldSaveManager.active_world_meta.seed)) + 3.2, -37)
	player.rotation.y = 0
	Input.action_press("move_back")
	await _ticks(140)
	var body_length := 1.85 * player.active_dna.spine_length_scale * player.body_size
	var cruise := Vector2(player.water_motion.x, player.water_motion.z).length() / body_length
	var start_yaw := player.rotation.y
	Input.action_release("move_back")
	Input.action_press("move_forward")
	await _ticks(15)
	var turn := absf(rad_to_deg(angle_difference(start_yaw, player.rotation.y)))
	print("Adult cruise ", snappedf(cruise, 0.01), " torso lengths/s, reversal in 0.25 s ", snappedf(turn, 0.1), " degrees")
	checks.assert_true(cruise > 0.55 and cruise <= 1.15, "Unboosted adult stays near one body length per second relative to water")
	checks.assert_true(turn > 5 and turn < 40 and player.water_motion.z > 0, "A reversal starts with a visible arc, with no immediate backward thrust")
	await _ticks(155)
	Input.action_press("sprint")
	await _ticks(60)
	var burst := Vector2(player.water_motion.x, player.water_motion.z).length() / body_length
	checks.assert_gt(burst, cruise * 1.35, "Deliberate sprint is visibly faster than the measured cruise")
	Input.action_release("sprint")
	Input.action_release("move_forward")


func _run() -> void:
	for i in range(3):
		await _opening([9271, 34, 557][i], SAFE if i == 0 else BALANCED, i != 2)
		if i == 0:
			await _resume_contact()
		if i == 2:
			await _pace()
		world.queue_free()
		await _ticks(4)
	await TestSuiteBase.drain_audio(get_tree())
	for failure in checks.failures:
		printerr(failure)
	print("=== FIRST SWIM: %d passed, %d failed ===" % [checks.passed, checks.failed])
	get_tree().quit(int(checks.failed > 0))
