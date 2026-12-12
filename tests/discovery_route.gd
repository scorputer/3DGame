extends Node
## Exercise the actual lobby buttons, world entry, Lab, applying edited DNA, and resuming.
const MENU := "res://scenes/main/main.tscn"
const WORLD := "res://scenes/world/biome_world.tscn"
const LAB := "res://scenes/creator/creature_sculpting_lab.tscn"
const SCENE_WAIT_FRAMES := 180

var checks := TestSuiteBase.new()


func _ready() -> void:
	call_deferred("run")


func _ticks(count: int) -> void:
	for i in range(count):
		await get_tree().physics_frame


func _expect_scene(step: String, path: String) -> bool:
	print("Discovery route: ", step)
	var tree := get_tree()
	for i in range(SCENE_WAIT_FRAMES):
		var scene := tree.current_scene
		if scene != null and scene.scene_file_path == path:
			return true
		await tree.process_frame
	var scene := tree.current_scene
	var actual := scene.scene_file_path if scene != null else "<none>"
	checks.assert_true(false, "%s: expected %s, got %s (world seed %s)" % [
		step, path, actual, WorldSaveManager.active_world_meta.get("seed", "<none>")
	])
	await _finish()
	return false


func run() -> void:
	var slot := "Discovery route %d" % Time.get_ticks_usec()
	var tree := get_tree()
	# Keep the driver alive while switching real game scenes.
	tree.current_scene = null
	tree.change_scene_to_file(MENU)
	if not await _expect_scene("initial lobby", MENU):
		return
	var menu := tree.current_scene
	menu.world_name_input.text = slot
	# Keep the default seed reproducible, with an override for additional coverage.
	var fixture_seed := 314159
	var requested_seed := OS.get_environment("LUCA_DISCOVERY_TEST_SEED")
	if requested_seed.is_valid_int():
		fixture_seed = requested_seed.to_int()
	print("Discovery route fixture seed: %d" % fixture_seed)
	seed(fixture_seed)
	menu.find_child("DiscoveryButton").pressed.emit()
	if not await _expect_scene("start Discovery", WORLD):
		return
	print("Discovery route world seed: %s" % WorldSaveManager.active_world_meta.get("seed", "<none>"))
	var world := tree.current_scene
	checks.assert_true(WorldSaveManager.in_discovery(), "Lobby selects Discovery")
	var rig: CreatureRig = world.get_node("Players/1")
	# Swim in open water above the rocks of this freshly seeded ocean.
	var depth: float = world.get_node("DevonianTidalShore").basin.height_at(-17.0, 12.0)
	rig.swim_height = 2.3
	rig.global_position = Vector3(-17, depth + rig.swim_height, 12)
	print("Discovery route: open-water swim")
	Input.action_press("move_forward")
	await _ticks(16 * 60)
	Input.action_release("move_forward")
	# A real adult contact, then sustained courtship, through the HUD controls.
	var neighbor: AICreatureAgent = world.entities_root.get_node("animal_1")
	for animal in get_tree().get_nodes_in_group("shore_animals"):
		animal.global_position = rig.global_position + Vector3(25, 0, 23)
	neighbor.global_position = rig.global_position + Vector3(0.55, 0, -0.3)
	WorldSaveManager.active_ruleset = preload("res://resources/ecology/sanctuary_diversity.tres")
	world.lab_button.pressed.emit()
	var mate: AICreatureAgent = world._approaching
	if not is_instance_valid(mate):
		checks.assert_true(false, "A real relative answers")
		await _finish()
		return
	checks.assert_true(mate != neighbor and mate._rig_visual.active_dna.lineage_id == rig.active_dna.lineage_id, "A stranger is never selected just for being closer")
	for tick in range(210):
		if world.lab_button.text == "Mate":
			break
		await _ticks(1)
	checks.assert_true(tree.current_scene == world and world.lab_button.text == "Mate", "A call earns contact but cannot open the Discovery Lab")
	var balance := rig.evolution_points
	var parent_hash := rig.active_dna.recompute_hash()
	var mate_hash := mate._rig_visual.active_dna.recompute_hash()
	world.lab_button.pressed.emit()
	await _ticks(4)
	mate.global_position += Vector3(8, 0, 0)
	await _ticks(3)
	checks.assert_true(world._visit.is_empty() and world.lab_button.text == "Call mate", "Separating interrupts courtship without a visit")
	mate.global_position = rig.global_position + Vector3(0.45, 0, -0.2)
	world.lab_button.pressed.emit()
	await _ticks(4)
	world.lab_button.pressed.emit()
	await _ticks(108)
	checks.assert_true(world.lab_button.text == "Evolution Lab" and not world._visit.is_empty(), "Completed courtship opens one saved evolution visit")
	checks.assert_true(world._banner.visible and world._banner.title.text == "An offspring has arrived!", "Birth is announced before the scene changes")
	if not await _expect_scene("automatic Evolution Lab", LAB):
		return
	var lab := tree.current_scene
	await _ticks(53)
	checks.assert_true(lab._reveal != null and lab._reveal.progress > 0 and lab._reveal.progress < 1 and lab.rig.skeleton.visible, "The inherited body grows into view")
	lab._on_spawn_world_pressed()
	checks.assert_true(tree.current_scene == lab, "Cannot spend a visit while the embryo grows")
	await _ticks(125)
	checks.assert_true(lab._reveal == null and not lab.rig.preview_swim and lab.rig.skeleton.visible, "Growth ends in an editable, still offspring")
	var draft := lab.working_dna as CreatureDNA
	var original_mix := draft.to_dict()
	checks.assert_true(lab.family and lab.family.visible and lab.family.buttons.has("base_color_hex"), "Paired offspring display selectable family traits")
	checks.assert_true(draft.generation == 2 and draft.biolum_color_hex == WorldSaveManager.load_player_state("peer_1").evolution_visit.mate_dna.biolum_color_hex, "Preview uses the actual saved mate")
	lab.family.buttons.base_color_hex[1].pressed.emit()
	checks.assert_true(draft.base_color_hex != original_mix.base_color_hex and draft.upgrade_quote(lab._parent_dna).cost == 0, "Switching an inherited color is free")
	var hatch := lab.find_child("SpawnWorldBtn") as Button
	for i in range(10):
		draft.parts.append({"part_id": "plate"})
	lab._apply_and_refresh("test budget")
	checks.assert_true(hatch.disabled and hatch.text.contains("140 /"), "Over-budget upgrades display their full cost and block hatching")
	lab._on_spawn_world_pressed()
	checks.assert_true(tree.current_scene == lab and WorldSaveManager.load_player_state("peer_1").ep == balance, "Rejected commit preserves balance and parent")
	lab._on_back_menu_pressed()
	if not await _expect_scene("abandon draft", WORLD):
		return
	world = tree.current_scene
	checks.assert_true(world.lab_button.text == "Evolution Lab" and world.get_node("Players/1").active_dna.genome_hash == parent_hash, "Abandoning a draft preserves this visit and the parent")
	world.lab_button.pressed.emit()
	if not await _expect_scene("reopen Evolution Lab", LAB):
		return
	lab = tree.current_scene
	checks.assert_true(lab.working_dna.to_dict() == original_mix, "Reopening restores the exact birth roll without discarded edits")
	for down in [true, false]:
		var touch := InputEventScreenTouch.new()
		touch.position = Vector2(620, 345)
		touch.pressed = down
		get_viewport().push_input(touch, true)
		await _ticks(2)
	checks.assert_true(lab._reveal == null and lab.rig.skeleton.visible and not lab.rig.preview_swim, "One touch skips the sequence without losing the offspring")
	lab.palette.buttons["Movement"].pressed.emit()
	checks.assert_true(lab.palette.buttons.has("paddle_fin"), "Earned fin shown after in-world Lab button")
	lab.palette.buttons["paddle_fin"].pressed.emit()
	lab.place_surface("paddle_fin", lab.rig.surface_point(0.6, 0.35))
	lab._on_spawn_world_pressed()
	if not await _expect_scene("apply DNA and hatch", WORLD):
		return
	world = tree.current_scene
	rig = world.get_node("Players/1")
	checks.assert_eq(rig.active_dna.parts.size(), 7, "Applied fins spawn in world")
	checks.assert_eq(rig.moving_parts.filter(func(p): return p.kind == "fin").size(), 4, "Both new paddles animate with both old fins")
	checks.assert_true(rig.evolution_points == balance - 36 and world._visit.is_empty(), "Mirrored paddles charge exactly 36 EP and consume the visit")
	checks.assert_true(rig.active_dna.parent_hashes == PackedStringArray([parent_hash, mate_hash]), "Offspring carry both actual parental hashes")
	world.get_node("CanvasLayer/HudPanel/LobbyButton").pressed.emit()
	if not await _expect_scene("return to lobby", MENU):
		return
	menu = tree.current_scene
	menu.world_name_input.text = slot
	menu.find_child("DiscoveryButton").pressed.emit()
	if not await _expect_scene("resume Discovery", WORLD):
		return
	world = tree.current_scene
	rig = world.get_node("Players/1")
	checks.assert_true(WorldSaveManager.part_available("paddle_fin", rig.active_dna) and rig.active_dna.parts.size() == 7, "Resume restores anatomy and discovery")
	checks.assert_true(world.lab_button.text == "Call mate" and rig.evolution_points == balance - 36, "Reload cannot spend the same visit twice")
	world.get_node("CanvasLayer/HudPanel/LobbyButton").pressed.emit()
	if not await _expect_scene("return to lobby for Free Play", MENU):
		return
	tree.current_scene.find_child("SculptLabButton").pressed.emit()
	if not await _expect_scene("open Free Play Lab", LAB):
		return
	lab = tree.current_scene
	lab.palette.buttons["Movement"].pressed.emit()
	checks.assert_true(not WorldSaveManager.in_discovery() and lab.palette.buttons.has("paddle_fin"), "Regular lobby Lab opens Free Play")
	await _finish()


func _finish() -> void:
	var tree := get_tree()
	for err in checks.failures:
		printerr(err)
	print("=== DISCOVERY ROUTE: %d passed, %d failed ===" % [checks.passed, checks.failed])
	if tree.current_scene != null:
		tree.current_scene.queue_free()
	await TestSuiteBase.drain_audio(tree)
	tree.quit(int(checks.failed > 0))
