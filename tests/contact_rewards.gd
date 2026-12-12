extends Node
## Follow a real reply, collect expressed DNA, then open the saved pigment in Free Play.
const WORLD := preload("res://scenes/world/biome_world.tscn")
var checks := TestSuiteBase.new()
var events := []
var world
var player: CreatureRig


func _ready() -> void:
	call_deferred("_run")


func _ticks(count: int) -> void:
	for i in range(count):
		await get_tree().physics_frame


func _open() -> void:
	world = WORLD.instantiate()
	add_child(world)
	player = world.get_node("Players/1")


func _run() -> void:
	var slot := WorldSaveManager.create_world("Contact QA %s" % Time.get_ticks_usec(), "res://resources/ecology/sanctuary_diversity.tres", 9271, false, "ocean")
	_open()
	GameEventBus.close_encounter.connect(func(_id, ep, sample): events.append([ep, sample]))
	await _ticks(4)
	var friend: AICreatureAgent = world.entities_root.get_node("animal_1")
	for a in get_tree().get_nodes_in_group("shore_animals"):
		a.global_position = player.global_position + Vector3(32, 1, -15)
	for food in get_tree().get_nodes_in_group("nutrient_spores"):
		food.global_position += Vector3(30, 0, 30)
	friend.global_position = player.global_position + Vector3(5, 0, -2)
	var donor := friend._rig_visual.active_dna
	var genes := [donor.base_color_hex, donor.highlight_color_hex, donor.biolum_color_hex]
	var initial := player.evolution_points
	var zoom := player.camera.fov
	world.get_node("CanvasLayer/HudPanel/GreetButton").pressed.emit()
	await _ticks(4)
	checks.assert_true(events.is_empty() and player.evolution_points == initial and player.camera.current, "A distant reply alone gives no EP or close-up")
	friend.global_position = player.global_position + Vector3(0.64, 0.04, -0.23)
	await _ticks(40)
	checks.assert_true(events.size() == 1 and player.evolution_points == initial + 6, "Meeting the respondent awards six real EP")
	var swatches := WorldSaveManager.shared_pigments(player.active_dna)
	checks.assert_true(swatches.size() == 1 and swatches[0] in genes, "The first exchange samples a pigment expressed by the donor")
	checks.assert_eq(friend._rig_visual.active_dna.highlight_color_hex, player.active_dna.highlight_color_hex, "The other swimmer expresses the player's markings")
	var lens: Camera3D = world._meeting_camera
	var mid := player.position.lerp(friend.position, 0.5)
	checks.assert_true(lens.current and lens.global_position.distance_to(mid) < player.camera.global_position.distance_to(mid), "The meeting camera genuinely closes the distance")
	var clear := get_viewport().get_visible_rect().grow_individual(-10, -115, -10, -60)
	for pos in [player.position + Vector3.UP * player.body_size, friend.position + Vector3.UP * friend.ocean_size]:
		checks.assert_true(not lens.is_position_behind(pos) and clear.has_point(lens.unproject_position(pos)), "Each participant is visible above the HUD in the close-up")
	world.get_node("CanvasLayer/HudPanel/GreetButton").pressed.emit()
	await _ticks(175)
	checks.assert_true(player.camera.current and player.camera.fov == zoom and events.size() == 1, "The original view returns and repeated calls do not farm EP")
	var music_button: CheckButton = world.get_node("CanvasLayer/HudPanel/MusicButton")
	var previous_music := OceanScore.enabled
	music_button.button_pressed = true
	await _ticks(4)
	checks.assert_true(OceanScore.playing and OceanScore.stream.get_length() >= 30, "The music control starts the original recorded score")
	checks.assert_true(world.get_node("BioAcousticSynth")._player.playing, "Encounter effects have independent playback")
	world.queue_free()
	await _ticks(4)
	WorldSaveManager.load_world(slot)
	_open()
	await _ticks(3)
	friend = world.entities_root.get_node("animal_1")
	checks.assert_eq(friend.received_markings, player.active_dna.highlight_color_hex, "Wild markings survive loading a saved world")
	checks.assert_eq(WorldSaveManager.shared_pigments(player.active_dna), swatches, "Unlocked samples survive loading")
	friend.position = player.position + Vector3(0.55, 0, -0.12)
	world.get_node("CanvasLayer/HudPanel/GreetButton").pressed.emit()
	await _ticks(4)
	checks.assert_true(events.size() == 2 and events.back()[0] == 0 and player.evolution_points == initial + 6, "Reloading a familiar individual cannot produce another first-meeting award")
	var pinch := InputEventMagnifyGesture.new()
	pinch.factor = 1.2
	pinch.position = get_viewport().get_visible_rect().size * 0.5
	get_viewport().push_input(pinch, true)
	checks.assert_true(player.camera.current and player.camera.fov < zoom, "Intentional magnification takes control back during an encounter")
	world.queue_free()
	await _ticks(3)
	var lab := preload("res://scenes/creator/creature_sculpting_lab.tscn").instantiate()
	add_child(lab)
	lab.palette.show_skins()
	var squares: Array = lab.palette._samples.find_children("*", "Button", true, false)
	if not squares.is_empty():
		squares[0].pressed.emit()
	checks.assert_true(squares.size() == 1 and lab.working_dna.base_color_hex in swatches, "A collected pigment can actually be applied in the Skin panel")
	var lab_music := lab.find_child("MusicButton", true, false) as CheckButton
	checks.assert_true(lab_music.button_pressed, "The Lab keeps the world's music preference")
	lab_music.button_pressed = false
	await _ticks(45)
	checks.assert_true(not OceanScore.playing, "Turning the score off fades to silence")
	OceanScore.set_music(previous_music)
	lab.queue_free()
	await TestSuiteBase.drain_audio(get_tree())
	for failure in checks.failures:
		printerr(failure)
	print("=== CONTACT REWARDS: %d passed, %d failed ===" % [checks.passed, checks.failed])
	get_tree().quit(int(checks.failed > 0))
