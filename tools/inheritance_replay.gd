extends Node
## This repeatable ocean naturally rolls an amber throwback and a swimming
## mutation. The recording uses ordinary touch events from call through hatch.
const Genes := preload("res://resources/creature/inheritance.gd")
const Examples := preload("res://resources/creature/creature_examples.gd")
const WORLD_SEED := 1014
var tree: SceneTree
var music: bool


func _ready() -> void:
	tree = get_tree()
	call_deferred("_run")


func _frames(count: int) -> void:
	for i in range(count):
		await tree.process_frame


func _tap(button: Button) -> void:
	var center := button.get_global_rect().get_center()
	for down in [true, false]:
		var touch := InputEventScreenTouch.new()
		touch.index = 1
		touch.pressed = down
		touch.position = center
		get_viewport().push_input(touch, true)
		await _frames(2)


func _finish(ok: bool) -> void:
	OceanScore.set_music(music)
	OceanScore.stop()
	if tree.current_scene:
		tree.current_scene.queue_free()
	await TestSuiteBase.drain_audio(tree)
	print("=== INHERITANCE REPLAY: %s ===" % ("PASS" if ok else "FAIL"))
	tree.quit(0 if ok else 1)


func _scene(ending: String) -> bool:
	for i in range(165):
		if tree.current_scene and tree.current_scene.scene_file_path.ends_with(ending):
			return true
		await _frames(1)
	print("Missing scene ", ending)
	await _finish(false)
	return false


func _run() -> void:
	seed(WORLD_SEED)
	music = OceanScore.enabled
	WorldSaveManager.create_world("Family %d" % Time.get_ticks_usec(),
		"res://resources/ecology/sanctuary_diversity.tres", WORLD_SEED, true, "ocean")
	var amber := Examples.make("Tide snail")
	WorldSaveManager.register_lineage(amber)
	var lagoon := amber.duplicate(true) as CreatureDNA
	lagoon.shell_pattern = 1
	lagoon.highlight_color_hex = "#a6d1ff"
	lagoon.base_color_hex = "#4169a1"
	var parent := Genes.conceive(amber, lagoon, 9271)
	DNAStorage.active_player_dna = parent
	tree.current_scene = null
	tree.change_scene_to_file("res://scenes/world/biome_world.tscn")
	if not await _scene("biome_world.tscn"):
		return
	var world = tree.current_scene
	world.get_node("TutorialDirector").skip_tour()
	OceanScore.set_music(true)
	await _frames(15)
	await _tap(world._reproduce)
	for i in range(140):
		if world._reproduce.text == "Mate":
			break
		await _frames(1)
	if world._reproduce.text != "Mate":
		print("No mate arrived")
		await _finish(false)
		return
	var donor: CreatureDNA = world._mate._rig_visual.active_dna
	await _frames(21)
	await _tap(world._reproduce)
	if not await _scene("creature_sculpting_lab.tscn"):
		return
	var lab = tree.current_scene
	await _frames(95)
	var panel = lab.family
	var dna: CreatureDNA = lab.working_dna
	print("Parents ", parent.shell_pattern, " and ", donor.shell_pattern, " child ", dna.shell_pattern, " mutation ", dna.adaptation)
	if not panel or panel.choices.get("shell_pattern", []).size() != 3 or not panel.mutation or dna.shell_pattern != 0 or dna.adaptation != "streamlined":
		await _finish(false)
		return
	var shells: Array = panel.buttons.shell_pattern
	var okay: bool = shells[2].button_pressed and panel.visible
	print("Panel ", panel.get_global_rect(), " last button ",panel.mutation.get_global_rect())
	for i in [0,1,2]:
		await _frames(20)
		await _tap(shells[i])
		print("Tapped shell ", i," now ",dna.shell_pattern)
		okay = okay and dna.shell_pattern == [1,2,0][i] and shells[i].button_pressed
	await _frames(15)
	await _tap(panel.buttons.base_color_hex[1])
	okay = okay and dna.base_color_hex == donor.base_color_hex
	var enhanced: float = lab.rig.derived_stats.water_speed_mult
	await _frames(15)
	await _tap(panel.mutation)
	okay = okay and dna.adaptation.is_empty() and is_equal_approx(enhanced, 1.1 * float(lab.rig.derived_stats.water_speed_mult))
	await _frames(15)
	await _tap(panel.mutation)
	okay = okay and dna.adaptation == "streamlined"
	await _frames(22)
	var hatch := lab.find_child("SpawnWorldBtn") as Button
	print("Final hatch ", hatch.text, " choices valid ",okay)
	okay = okay and not hatch.disabled and hatch.text.begins_with("Hatch · 0 /")
	var balance := int(WorldSaveManager.load_player_state("peer_1").ep)
	await _tap(hatch)
	if not await _scene("biome_world.tscn"):
		return
	var child: CreatureDNA = tree.current_scene.get_node("Players/1").active_dna
	okay = okay and child.generation == 3 and child.shell_pattern == 0 and child.adaptation == "streamlined"
	okay = okay and child.parent_hashes == PackedStringArray([parent.genome_hash, donor.genome_hash])
	okay = okay and int(WorldSaveManager.load_player_state("peer_1").ep) == balance
	await _frames(30)
	await _finish(okay)
