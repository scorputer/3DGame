extends Node3D
## Exercise the route from player controls in the live biome to a pictured, placeable part.
const RULES := "res://resources/ecology/sanctuary_diversity.tres"
const LAB := preload("res://scenes/creator/creature_sculpting_lab.tscn")
var checks := TestSuiteBase.new()
var notices := 0


func _ready() -> void:
	call_deferred("_run")


func _ticks(count: int) -> void:
	for i in range(count):
		await get_tree().physics_frame


func _run() -> void:
	var slot := "Fin test %d" % Time.get_ticks_usec()
	var original_id := WorldSaveManager.create_world(slot, RULES, 29, true)
	var world := preload("res://scenes/world/biome_world.tscn").instantiate()
	add_child(world)
	var player := world.get_node("Players/1") as CreatureRig
	var dna := player.active_dna
	var lab := LAB.instantiate()
	add_child(lab)
	lab.palette.open_category("Movement")
	checks.assert_true(not lab.palette.buttons.has("paddle_fin"), "New Discovery lineage sees the basic movement options")
	var original_count: int = lab.working_dna.parts.size()
	lab.place_surface("paddle_fin", lab.rig.surface_point(0.6, 0.3))
	checks.assert_eq(lab.working_dna.parts.size(), original_count, "Undiscovered fin cannot be placed")
	GameEventBus.world_toast.connect(func(message: String):
		if message.contains("paddle fin"):
			notices += 1
	)
	player.global_position = Vector3(15, 0.8, 12)
	Input.action_press("move_back")
	await _ticks(40)
	Input.action_release("move_back")
	player.global_position = Vector3(-17, -0.8, 12)
	player.velocity = Vector3(0, 0, 3)
	await _ticks(45)
	checks.assert_true(WorldSaveManager.active_world_meta.get("swim_seconds", {}).is_empty(), "Land movement and passive drift do not count")
	for crossing in range(15):
		var direction := "move_forward" if crossing % 2 == 0 else "move_back"
		Input.action_press(direction)
		await _ticks(60)
		Input.action_release(direction)
	checks.assert_true(WorldSaveManager.part_available("paddle_fin", dna), "Player swimming unlocks the paddle")
	checks.assert_eq(notices, 1, "One discovery notification per lineage")
	lab.palette.open_category("Movement")
	checks.assert_true(lab.palette.buttons.has("paddle_fin"), "Discovered portrait appears in Movement")
	lab.place_surface("paddle_fin", lab.rig.surface_point(0.6, 0.3))
	checks.assert_eq(lab.working_dna.parts.size(), original_count + 2, "Discovered paddle fins can be placed as a pair")
	var edited := CreatureDNA.from_base64_code(lab.working_dna.to_base64_code())
	edited.species_name += " descendant"
	edited.apply_skin_defaults("chitin")
	edited.recompute_hash()
	checks.assert_true(WorldSaveManager.part_available("paddle_fin", edited), "An edited and reimported lineage keeps discovery")
	var stranger := CreatureDNA.create_default()
	stranger.species_name = "Different founder"
	WorldSaveManager.register_lineage(stranger)
	checks.assert_true(not WorldSaveManager.part_available("paddle_fin", stranger), "An unrelated lineage has its own discoveries")
	WorldSaveManager.create_world(slot + " B", RULES, 30, true)
	checks.assert_true(not WorldSaveManager.part_available("paddle_fin", edited), "Worlds keep separate discovery records")
	checks.assert_eq(WorldSaveManager.create_world(slot, RULES, 31, true), original_id, "The lobby can resume a named Discovery world")
	checks.assert_true(WorldSaveManager.part_available("paddle_fin", edited), "Unlock survives a disk reload")
	WorldSaveManager.create_world(slot, RULES, 32)
	checks.assert_true(WorldSaveManager.part_available("paddle_fin", stranger), "Free Play offers the specialization immediately")
	lab.queue_free()
	world.queue_free()
	await TestSuiteBase.drain_audio(get_tree())
	for failure in checks.failures:
		printerr(failure)
	print("=== DISCOVERY SUMMARY: %d passed, %d failed ===" % [checks.passed, checks.failed])
	get_tree().quit(int(checks.failed > 0))
