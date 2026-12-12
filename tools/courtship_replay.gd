extends Node
## Record the ordinary Discovery buttons from a fresh hatch through a paid offspring.
var tree: SceneTree
var original_music := false


func _ready() -> void:
	tree = get_tree()
	call_deferred("_run")


func _frames(count: int) -> void:
	for frame in range(count):
		await tree.process_frame


func _tap(point: Vector2) -> void:
	for down in [true, false]:
		var touch := InputEventScreenTouch.new()
		touch.index = 1
		touch.position = point
		touch.pressed = down
		get_viewport().push_input(touch, true)
		await _frames(2)


func _press(button: Button) -> void:
	await _tap(button.get_global_rect().get_center())


func _finish(ok: bool) -> void:
	OceanScore.set_music(original_music)
	OceanScore.stop()
	tree.current_scene.queue_free()
	await TestSuiteBase.drain_audio(tree)
	print("=== COURTSHIP REPLAY: %s ===" % ("PASS" if ok else "FAIL"))
	tree.quit(0 if ok else 1)


func _run() -> void:
	seed(9271)
	original_music = OceanScore.enabled
	WorldSaveManager.create_world("Courtship film %d" % Time.get_ticks_usec(), "res://resources/ecology/sanctuary_diversity.tres", 9271, true, "ocean")
	tree.current_scene = null
	tree.change_scene_to_file("res://scenes/world/biome_world.tscn")
	await tree.scene_changed
	var world = tree.current_scene
	world.get_node("TutorialDirector").skip_tour()
	OceanScore.set_music(true)
	await _frames(18)
	await _press(world._greet)
	await _frames(84)
	await _press(world.lab_button)
	for i in range(150):
		if world.lab_button.text == "Mate":
			break
		await _frames(1)
	print("Answered: ", world.lab_button.text)
	if world.lab_button.text != "Mate":
		print("Courtship replay stopped at ", tree.current_scene.name)
		await _finish(false)
		return
	await _frames(24)
	await _press(world.lab_button)
	await _frames(55)
	print("Courtship result: ", world.lab_button.text)
	if world.lab_button.text != "Evolution Lab":
		print("Courtship replay stopped at ", tree.current_scene.name)
		await _finish(false)
		return
	await tree.scene_changed
	await _frames(5)
	var lab = tree.current_scene
	if not lab.has_method("place_surface") or lab._reveal == null:
		print("Courtship replay stopped at ", tree.current_scene.name)
		await _finish(false)
		return
	await _frames(90)
	await _press(lab.palette.buttons["Movement"])
	await _press(lab.palette.buttons["limb"])
	var site := lab.get_node("StudioCamera") as Camera3D
	var drop := Vector2.ZERO
	for t in [0.55, 0.43, 0.68, 0.75, 0.32]:
		for angle in [0.5, 0.9, 0.2, -0.1]:
			var point := site.unproject_position(lab.rig.to_global(lab.rig.surface_point(t, angle)))
			if lab._pick_part(point) < 0 and not lab._raycast_layer(point, 32768).is_empty():
				drop = point
				break
		if drop != Vector2.ZERO:
			break
	await _tap(drop)
	var hatch := lab.find_child("SpawnWorldBtn") as Button
	await _frames(35)
	print("Quote: ", hatch.text)
	if not hatch.text.begins_with("Hatch · 30 /") or hatch.disabled:
		print("Courtship replay stopped at ", tree.current_scene.name)
		await _finish(false)
		return
	var state := WorldSaveManager.load_player_state("peer_1")
	var balance := int(state.ep)
	await _press(hatch)
	await _frames(48)
	var player := tree.current_scene.get_node_or_null("Players/1") as CreatureRig
	await _finish(player != null and int(WorldSaveManager.load_player_state("peer_1").ep) == balance - 30 and player.active_dna.parent_hashes.size() == 2 and player.active_dna.parts.size() == 7)
