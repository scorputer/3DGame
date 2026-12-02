extends Node
## Exercise the actual lobby buttons, world entry, Lab, applying edited DNA, and resuming.
var checks := TestSuiteBase.new()


func _ready() -> void:
	call_deferred("run")


func _ticks(count: int) -> void:
	for i in range(count):
		await get_tree().physics_frame


func run() -> void:
	var slot := "Discovery route %d" % Time.get_ticks_usec()
	var tree := get_tree()
	# Keep the driver alive while switching real game scenes.
	tree.current_scene = null
	tree.change_scene_to_file("res://scenes/main/main.tscn")
	await tree.scene_changed
	var menu := tree.current_scene
	menu.world_name_input.text = slot
	menu.find_child("DiscoveryButton").pressed.emit()
	await tree.scene_changed
	var world := tree.current_scene
	checks.assert_true(WorldSaveManager.in_discovery(), "Lobby selects Discovery")
	var rig: CreatureRig = world.get_node("Players/1")
	# Swim in open water above the rocks of this freshly seeded ocean.
	var depth: float = world.get_node("DevonianTidalShore").basin.height_at(-17.0, 12.0)
	rig.swim_height = 2.3
	rig.global_position = Vector3(-17, depth + rig.swim_height, 12)
	Input.action_press("move_forward")
	await _ticks(16 * 60)
	Input.action_release("move_forward")
	# A real adult contact, then sustained courtship, through the HUD controls.
	var mate: AICreatureAgent = world.entities_root.get_node("animal_1")
	for animal in get_tree().get_nodes_in_group("shore_animals"):
		animal.global_position = rig.global_position + Vector3(25, 0, 23)
	mate.global_position = rig.global_position + Vector3(0.55, 0, -0.3)
	mate.end_courtship()
	mate.breed_rest = 0.0
	WorldSaveManager.active_ruleset = preload("res://resources/ecology/sanctuary_diversity.tres")
	world.lab_button.pressed.emit()
	await _ticks(5)
	checks.assert_true(tree.current_scene == world and world.lab_button.text == "Mate", "A call earns contact but cannot open the Discovery Lab")
	var balance := rig.evolution_points
	var parent_hash := rig.active_dna.recompute_hash()
	var mate_hash := mate._rig_visual.active_dna.recompute_hash()
	world.lab_button.pressed.emit()
	await _ticks(4)
	mate.global_position += Vector3(8, 0, 0)
	await _ticks(3)
	checks.assert_true(world._visit.is_empty() and world.lab_button.text == "Find mate", "Separating interrupts courtship without a visit")
	mate.global_position = rig.global_position + Vector3(0.45, 0, -0.2)
	world.lab_button.pressed.emit()
	await _ticks(4)
	world.lab_button.pressed.emit()
	await _ticks(108)
	checks.assert_true(world.lab_button.text == "Evolution Lab" and not world._visit.is_empty(), "Completed courtship opens one saved evolution visit")
	world.lab_button.pressed.emit()
	await tree.scene_changed
	var lab := tree.current_scene
	var draft := lab.working_dna as CreatureDNA
	var hatch := lab.find_child("SpawnWorldBtn") as Button
	for i in range(10):
		draft.parts.append({"part_id": "plate"})
	lab._apply_and_refresh("test budget")
	checks.assert_true(hatch.disabled and hatch.text.contains("140 /"), "Over-budget upgrades display their full cost and block hatching")
	lab._on_spawn_world_pressed()
	checks.assert_true(tree.current_scene == lab and WorldSaveManager.load_player_state("peer_1").ep == balance, "Rejected commit preserves balance and parent")
	lab._on_back_menu_pressed()
	await tree.scene_changed
	world = tree.current_scene
	checks.assert_true(world.lab_button.text == "Evolution Lab" and world.get_node("Players/1").active_dna.genome_hash == parent_hash, "Abandoning a draft preserves this visit and the parent")
	world.lab_button.pressed.emit()
	await tree.scene_changed
	lab = tree.current_scene
	lab.palette.buttons["Movement"].pressed.emit()
	checks.assert_true(lab.palette.buttons.has("paddle_fin"), "Earned fin shown after in-world Lab button")
	lab.palette.buttons["paddle_fin"].pressed.emit()
	lab.place_surface("paddle_fin", lab.rig.surface_point(0.6, 0.35))
	lab._on_spawn_world_pressed()
	await tree.scene_changed
	world = tree.current_scene
	rig = world.get_node("Players/1")
	checks.assert_eq(rig.active_dna.parts.size(), 7, "Applied fins spawn in world")
	checks.assert_eq(rig.moving_parts.filter(func(p): return p.kind == "fin").size(), 4, "Both new paddles animate with both old fins")
	checks.assert_true(rig.evolution_points == balance - 36 and world._visit.is_empty(), "Mirrored paddles charge exactly 36 EP and consume the visit")
	checks.assert_true(rig.active_dna.parent_hashes == PackedStringArray([parent_hash, mate_hash]), "Offspring carry both actual parental hashes")
	world.get_node("CanvasLayer/HudPanel/LobbyButton").pressed.emit()
	await tree.scene_changed
	menu = tree.current_scene
	menu.world_name_input.text = slot
	menu.find_child("DiscoveryButton").pressed.emit()
	await tree.scene_changed
	world = tree.current_scene
	rig = world.get_node("Players/1")
	checks.assert_true(WorldSaveManager.part_available("paddle_fin", rig.active_dna) and rig.active_dna.parts.size() == 7, "Resume restores anatomy and discovery")
	checks.assert_true(world.lab_button.text == "Find mate" and rig.evolution_points == balance - 36, "Reload cannot spend the same visit twice")
	world.get_node("CanvasLayer/HudPanel/LobbyButton").pressed.emit()
	await tree.scene_changed
	tree.current_scene.find_child("SculptLabButton").pressed.emit()
	await tree.scene_changed
	lab = tree.current_scene
	lab.palette.buttons["Movement"].pressed.emit()
	checks.assert_true(not WorldSaveManager.in_discovery() and lab.palette.buttons.has("paddle_fin"), "Regular lobby Lab opens Free Play")
	for err in checks.failures:
		printerr(err)
	print("=== DISCOVERY ROUTE: %d passed, %d failed ===" % [checks.passed, checks.failed])
	tree.current_scene.queue_free()
	await TestSuiteBase.drain_audio(tree)
	tree.quit(int(checks.failed > 0))
