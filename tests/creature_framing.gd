extends Node
## Measure the actual triangles on screen after input, including edited attachments.
var checks := TestSuiteBase.new()


func _ready() -> void:
	call_deferred("_run")


func _settle() -> void:
	for frame in range(6):
		await get_tree().physics_frame


func _bounds(rig: CreatureRig, camera: Camera3D) -> Rect2:
	var first := true
	var rect := Rect2()
	for node in rig.skeleton.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		var vertices: PackedVector3Array = mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for vertex in vertices:
			var world_point := mesh.to_global(vertex)
			if camera.is_position_behind(world_point):
				return Rect2(-10000, -10000, 20000, 20000)
			var pixel := camera.unproject_position(world_point)
			rect = Rect2(pixel, Vector2.ZERO) if first else rect.expand(pixel)
			first = false
	return rect


func _check(rig: CreatureRig, camera: Camera3D, safe: Rect2, label: String) -> void:
	var rect := _bounds(rig, camera)
	checks.assert_true(safe.encloses(rect), label + " mouth, tail and fins inside the clear view: " + str(rect))
	var error := (rect.get_center() - safe.get_center()) / safe.size
	checks.assert_true(absf(error.x) < 0.10 and absf(error.y) < 0.10, label + " projected silhouette centered: " + str(error))


func _run() -> void:
	var dna := CreatureDNA.create_default()
	dna.spine_length_scale = 2.5
	dna.parts.append({"part_id": "mandible", "surface_t": 0.03, "surface_angle": 0.3,
		"scale": 2.2, "stretch": [1.0, 1.0, 2.2], "rot_deg": [12, 22, -6]})
	DNAStorage.active_player_dna = dna
	var lab := preload("res://scenes/creator/creature_sculpting_lab.tscn").instantiate()
	add_child(lab)
	var camera := lab.get_node("StudioCamera") as Camera3D
	var zoom := lab.find_child("CameraZoom", true, false) as HSlider
	zoom.value = zoom.max_value
	await _settle()
	var layout := lab.get_node("CanvasLayer/RootLayout")
	var left: float = layout.get_node("LeftPanel").get_global_rect().end.x
	var right: float = layout.get_node("RightPanel").get_global_rect().position.x
	var stage := Rect2(left + 5, 30, right - left - 10, get_viewport().get_visible_rect().size.y - 100)
	for angle in [0.0, 1.3, 2.8]:
		lab.turntable.rotation.y = angle
		await _settle()
		_check(lab.rig, camera, stage, "Lab orbit %.1f" % angle)
	lab.queue_free()
	await _settle()
	WorldSaveManager.create_world("Camera QA %d" % Time.get_ticks_usec(), "res://resources/ecology/sanctuary_diversity.tres", 9271, false, "ocean")
	var world := preload("res://scenes/world/biome_world.tscn").instantiate()
	add_child(world)
	var player := world.get_node("Players/1") as CreatureRig
	var gesture := InputEventMagnifyGesture.new()
	gesture.position = get_viewport().get_visible_rect().size * 0.5
	gesture.factor = 10.0
	get_viewport().push_input(gesture, true)
	for growth in [0.0, player.ADULT_NUTRITION]:
		player.nutrition = growth
		player._apply_ocean_size(player._growth_scale())
		player.position = Vector3(43, -4, 21)
		await _settle()
		checks.assert_true(is_equal_approx(player.camera.fov, 20.0), "World magnification reaches its limit")
		_check(player, player.camera, get_viewport().get_visible_rect().grow_individual(-12, -105, -12, -60), "Ocean size %.2f" % player.body_size)
	world.queue_free()
	await TestSuiteBase.drain_audio(get_tree())
	for failure in checks.failures:
		printerr(failure)
	print("=== FRAMING: %d passed, %d failed ===" % [checks.passed, checks.failed])
	get_tree().quit(int(checks.failed > 0))
