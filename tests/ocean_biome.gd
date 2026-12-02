extends Node
## Exercise the actual world, feeding Areas, rig, surface seams, and disk saves.
const RULES := "res://resources/ecology/sanctuary_diversity.tres"
const WORLD := preload("res://scenes/world/biome_world.tscn")
var checks := TestSuiteBase.new()
var world
var player: CreatureRig
var basin: OceanBasin
var seed_value := 9271


func _ready() -> void:
	call_deferred("_run")


func _ticks(count: int) -> void:
	for i in range(count):
		await get_tree().physics_frame


func _cast_down(x: float, z: float) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(Vector3(x, 5, z), Vector3(x, -30, z), 1, [player.get_rid()])
	return player.get_world_3d().direct_space_state.intersect_ray(query)


func _place(x: float, z: float, clearance: float) -> void:
	player.position = Vector3(x, basin.height_at(x, z) + clearance, z)
	player.velocity = Vector3.ZERO
	player.swim_height = clearance
	await _ticks(4)


func _travel(press: bool) -> Vector2:
	await _place(42.4, -32.7, 2.3)
	if press:
		Input.action_press("move_back")
	var start := player.position
	await _ticks(120)
	Input.action_release("move_back")
	return Vector2(player.position.x - start.x, player.position.z - start.z)


func _run() -> void:
	var title := "Basin QA %d" % Time.get_ticks_usec()
	var slot := WorldSaveManager.create_world(title, RULES, seed_value, true, "ocean")
	world = WORLD.instantiate()
	add_child(world)
	player = world.get_node("Players/1")
	basin = world.get_node("DevonianTidalShore").basin
	checks.assert_true(player.body_size < 0.10 and player.position.y < -4, "Hatchling starts tiny and underwater")
	checks.assert_true(basin.ocean and not world.get_node("DevonianTidalShore").has_node("ShorelineTerrainBody"), "Opening habitat uses the submerged bed")
	var start := player.position
	var original_scale := player.body_size
	await _ticks(220)
	checks.assert_true(start.distance_to(player.position) > 0.5, "Water carries an idle hatchling")
	checks.assert_true(player.nutrition > 0.0 and player.body_size > original_scale, "Current carries hatchling into real food and growth follows")
	checks.assert_true(not WorldSaveManager.part_available("paddle_fin", player.active_dna), "Drift does not count as powered swimming")
	player.nutrition = 0
	await _place(42.4, -32.7, 2.3)
	await _ticks(210)
	var baby_drift := await _travel(false)
	var baby_swim := await _travel(true)
	player.consume_nutrients(72)
	await _ticks(220)
	var adult_drift := await _travel(false)
	var adult_swim := await _travel(true)
	checks.assert_true(is_equal_approx(player.body_size, 0.48), "Adult size caps and matches the collider")
	checks.assert_true(is_equal_approx(player.get_node("CollisionShape3D").scale.x, player.body_size), "Collision geometry grows with the body")
	checks.assert_true(baby_drift.length() > adult_drift.length() * 2.0, "Current carries a hatchling farther than a grown swimmer")
	checks.assert_true(adult_swim.y - adult_drift.y > 5.0 * (baby_swim.y - baby_drift.y), "A grown swimmer covers more distance under its own power")
	print("Two-second travel | hatchling drift ", baby_drift.length(), ", stroke ", baby_swim.y - baby_drift.y, " | adult drift ", adult_drift.length(), ", stroke ", adult_swim.y - adult_drift.y)
	var initial_height := player.swim_height
	Input.action_press("swim_up")
	await _ticks(40)
	Input.action_release("swim_up")
	checks.assert_true(player.swim_height > initial_height + 0.5, "Ascend changes swimming depth")
	world._set_depth(-1.0)
	await _ticks(40)
	world._set_depth(0.0)
	checks.assert_true(absf(initial_height - player.swim_height) < 0.06, "Touch descent returns to the earlier depth")
	await _place(55, 2.1, 2.2)
	Input.action_press("move_right")
	# A newly tuned slow cruise takes longer to cover the same three world units.
	for step in range(20):
		await _ticks(30)
		if player.position.x > 58.0:
			break
	Input.action_release("move_right")
	checks.assert_true(player.position.x > 58.0 and not _cast_down(player.position.x, player.position.z).is_empty(), "Player swims through the old positive map edge with terrain beneath")
	for far in [Vector2(-84.001, 56.001), Vector2(140.001, -111.999), Vector2(-280.001,-280.001)]:
		await _place(far.x, far.y, 2.0)
		var collides := true
		for offset in [Vector2(-0.04, 0), Vector2(0.04, 0), Vector2(0, 0.04), Vector2(0, -0.04)]:
			var hit := _cast_down(far.x + offset.x, far.y + offset.y)
			collides = collides and not hit.is_empty() and hit.position.y < -2.0
		checks.assert_true(collides, "Continuous submerged collider across cell seams at %s" % far)
		checks.assert_eq(basin.tiles.size(), 25, "Only the five-by-five terrain neighborhood stays loaded")
	checks.assert_true(not world._wandering_animals.is_empty(), "Distant cells include living foragers")
	var key := OceanBasin.cell(player.position)
	var tile: Node3D = basin.tiles[key]
	var food: NutrientSpore = tile.get_child(tile.get_child_count() - 1)
	food._on_body_entered(player)
	var food_point := food.global_position
	var rock_pose: Transform3D = tile.get_child(2).multimesh.get_instance_transform(0)
	var p := player.position
	world._on_save_pressed()
	world.queue_free()
	await _ticks(4)
	WorldSaveManager.load_world(slot)
	world = WORLD.instantiate()
	add_child(world)
	player = world.get_node("Players/1")
	basin = world.get_node("DevonianTidalShore").basin
	await _ticks(3)
	tile = basin.tiles[key]
	food = tile.get_child(tile.get_child_count() - 1)
	checks.assert_true(player.position.distance_to(p) < 0.25 and is_equal_approx(player.body_size, 0.48), "Position and mature size survive reopening a distant world")
	checks.assert_true(food.global_position.distance_to(food_point) < 0.02, "Eaten patches resume at their new location")
	checks.assert_true(rock_pose.is_equal_approx(tile.get_child(2).multimesh.get_instance_transform(0)), "A revisited outcrop has identical geometry")
	world.queue_free()
	await _ticks(4)
	WorldSaveManager.create_world(title + " shore", RULES, seed_value)
	WorldSaveManager.active_world_meta.erase("habitat")
	world = WORLD.instantiate()
	add_child(world)
	player = world.get_node("Players/1")
	basin = world.get_node("DevonianTidalShore").basin
	await _place(61, 4.0, 0.5)
	checks.assert_true(not basin.ocean and not player.ocean_life and not _cast_down(61, 4).is_empty(), "Legacy shore keeps its habitat and has ground beyond the old limit")
	world.queue_free()
	await TestSuiteBase.drain_audio(get_tree())
	for failure in checks.failures:
		printerr(failure)
	print("=== OCEAN BIOME: %d passed, %d failed ===" % [checks.passed, checks.failed])
	get_tree().quit(int(checks.failed > 0))
