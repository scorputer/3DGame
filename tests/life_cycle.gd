extends Node
## Exercise the Free Play route in an isolated save with a non-spinal parent.
const WORLD := "res://scenes/world/biome_world.tscn"
const LAB := "res://scenes/creator/creature_sculpting_lab.tscn"
const SAFE := "res://resources/ecology/sanctuary_diversity.tres"
const Examples := preload("res://resources/creature/creature_examples.gd")
var checks := TestSuiteBase.new()
var tree: SceneTree


func _ready() -> void:
	tree = get_tree()
	call_deferred("_run")


func _ticks(count: int) -> void:
	for frame in range(count):
		await tree.physics_frame


func _enter(path: String) -> bool:
	for i in range(215):
		await tree.process_frame
		if tree.current_scene and tree.current_scene.scene_file_path == path:
			return true
	checks.assert_true(false, "Failed to enter " + path)
	await _finish()
	return false


func _run() -> void:
	seed(9271)
	WorldSaveManager.create_world("Budding test %d" % Time.get_ticks_usec(), SAFE, 9271, false, "ocean")
	var parent := Examples.make("Moon jelly")
	var original := parent.recompute_hash()
	checks.assert_true(not parent.to_dict().has("budding"), "Existing sexual genomes retain their hashes")
	parent.budding = true
	var copy := CreatureDNA.from_dict(parent.to_dict())
	checks.assert_true(copy.budding and original != copy.recompute_hash(), "Budding is portable and changes the genome")
	DNAStorage.active_player_dna = copy
	tree.current_scene = null
	tree.change_scene_to_file(WORLD)
	if not await _enter(WORLD):
		return
	var world := tree.current_scene
	world.get_node("TutorialDirector").skip_tour()
	await _ticks(4)
	var player: CreatureRig = world.get_node("Players/1")
	checks.assert_true(world._reproduce.text == "Bud" and not world.lab_button.disabled, "Free Play provides both budding and ordinary edits")
	checks.assert_true(world._wildlife.residents.size() >= 10, "Early ocean includes adjacent populations")
	var kinds := {}
	for resident in world._wildlife.residents.values():
		kinds[resident.visitor_style] = true
	checks.assert_true(kinds.size() >= 3 and kinds.has(4), "The spawn neighborhood contains varied body plans and a predator")
	var original_hash := player.active_dna.recompute_hash()
	var friend: AICreatureAgent = world.entities_root.get_node("visitor_nest_0")
	friend.position = player.position + Vector3(0.28, 0, 0)
	var previous := player.evolution_points
	world._greet.pressed.emit()
	await _ticks(12)
	checks.assert_true(player.evolution_points == previous + 6 and world._banner.title.text == "New friend", "A budder can earn a friendly contact in one tap")
	checks.assert_true(not WorldSaveManager.shared_pigments(player.active_dna).is_empty() and world._banner.detail.text.contains("DNA pigment"), "Cross-species pigment is saved and announced")
	checks.assert_true(friend.acquaintances.get("1", 0) >= 2 and world._mate == null, "A friendship is distinct from a mate")
	var balance := player.evolution_points
	world._reproduce.pressed.emit()
	await _ticks(43)
	var saved := WorldSaveManager.load_player_state("peer_1")
	checks.assert_true(world._banner.visible and world._banner.title.text == "An offspring has arrived!", "A bud earns the birth celebration")
	checks.assert_true(saved.get("evolution_visit", {}).get("budding", false) and not saved.evolution_visit.has("mate"), "Solo visit is durable before loading the Creator")
	if not await _enter(LAB):
		return
	var lab := tree.current_scene
	await _ticks(38)
	checks.assert_true(lab._reveal != null and lab._reveal._cells.size() == 4 and lab._reveal._sphere.visible, "The embryo splits inside its membrane")
	var small: float = lab.rig.skeleton.scale.length()
	await _ticks(75)
	checks.assert_true(lab.rig.skeleton.transform.is_finite() and lab.rig.skeleton.scale.length() > small * 2.0, "A bell body grows with stable transforms")
	await _ticks(65)
	var expected := copy.duplicate(true) as CreatureDNA
	expected.parent_hashes = PackedStringArray([original_hash])
	expected.adaptation = saved.evolution_visit.child.get("adaptation", "")
	checks.assert_true(lab._reveal == null and lab.working_dna.body_plan == "bell" and lab.working_dna.recompute_hash() == expected.recompute_hash(), "Budding preserves all anatomy and adds only ancestry and the saved mutation")
	checks.assert_true(lab.family != null and lab.family.buttons.is_empty() and lab.working_dna.generation == 2, "Budding never displays a second parent's traits")
	var hatch := lab.find_child("SpawnWorldBtn") as Button
	checks.assert_true(not hatch.disabled and hatch.text == "Hatch offspring", "Free Play lets the offspring hatch at no cost")
	lab.working_dna.base_color_hex = "#bb5da0"
	lab._apply_and_refresh("new pigment")
	hatch.pressed.emit()
	if not await _enter(WORLD):
		return
	world = tree.current_scene
	player = world.get_node("Players/1")
	checks.assert_true(player.active_dna.parent_hashes == PackedStringArray([original_hash]) and player.active_dna.budding, "A bud has exactly one parent and retains its reproduction mode")
	checks.assert_true(player.active_dna.base_color_hex == "#bb5da0" and player.body_size < 0.1, "Play resumes as the edited, miniature offspring")
	checks.assert_true(world._visit.is_empty() and player.evolution_points == balance and world._reproduce.text == "Bud", "The new generation spends no EP and inherits no open visit")
	checks.assert_true(not WorldSaveManager.shared_pigments(player.active_dna).is_empty(), "A lineage retains its acquired pigments")
	world.lab_button.pressed.emit()
	if not await _enter(LAB):
		return
	checks.assert_true(tree.current_scene._reveal == null and tree.current_scene.examples != null, "A regular Lab visit goes straight to the editor")
	await _finish()


func _finish() -> void:
	for err in checks.failures:
		printerr(err)
	print("=== LIFE CYCLE: %d passed, %d failed ===" % [checks.passed, checks.failed])
	if tree.current_scene:
		tree.current_scene.queue_free()
	await TestSuiteBase.drain_audio(tree)
	tree.quit(int(checks.failed > 0))
