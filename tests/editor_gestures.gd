extends Node
## Send pointer events through the viewport and compare the resulting DNA and rendered mounts.
var checks := TestSuiteBase.new()
var lab
var camera: Camera3D


func _ready() -> void:
	call_deferred("_run")


func _ticks(count: int) -> void:
	for i in range(count):
		await get_tree().physics_frame


func _touch(point: Vector2, pressed: bool, canceled := false) -> void:
	var event := InputEventScreenTouch.new()
	event.index = 3
	event.position = point
	event.pressed = pressed
	event.canceled = canceled
	get_viewport().push_input(event, true)


func _drag(start: Vector2, end: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = 3
	event.position = end
	event.relative = end - start
	get_viewport().push_input(event, true)


func _mouse(point: Vector2, pressed: bool, twice := false) -> void:
	var event := InputEventMouseButton.new()
	event.position = point
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.double_click = twice
	get_viewport().push_input(event, true)


func _run() -> void:
	lab = preload("res://scenes/creator/creature_sculpting_lab.tscn").instantiate()
	add_child(lab)
	await _ticks(4)
	camera = lab.get_node("StudioCamera")
	lab.palette.open_category("Movement")
	lab.palette.choose("limb")
	var index: int = lab.working_dna.parts.size()
	lab.place_surface("limb", lab.rig.surface_point(0.32, 0.38))
	await _ticks(4)
	var mount: Node3D = lab._part_mount(index)
	var root_point := camera.unproject_position(mount.global_position)
	var click := root_point
	# Find a visible point on the shaft rather than assuming a body pose or a particular resolution.
	for child in mount.get_children():
		if child is MeshInstance3D:
			var tip := camera.unproject_position(child.global_position)
			if lab._pick_part(tip) == index:
				click = tip
	lab.palette.show_categories()
	_touch(click, true)
	await _ticks(6)
	_touch(click, false)
	checks.assert_true(not lab._box.visible, "Short tap alone does not select")
	_touch(click, true)
	_touch(click, false)
	await _ticks(2)
	checks.assert_true(lab._box.visible, "A second tap on the same part shows its outline")
	lab.palette.show_categories()
	_mouse(click, true, true)
	_mouse(click, false)
	await _ticks(2)
	checks.assert_true(lab._box.visible and lab._selection[0] == index, "Double-click selects the mesh and shows its outline")
	lab.palette.show_categories()
	_touch(click, true)
	await _ticks(36)
	checks.assert_true(lab._box.visible, "Stationary touch selects before the finger lifts")
	_touch(click, false)
	var bounds: Rect2 = lab._box.bounds
	var start := bounds.end
	var end := start + Vector2(17, 12)
	_touch(start, true)
	_drag(start, end)
	_touch(end, false)
	var stretch := CreatureDNA.part_stretch(lab.working_dna.parts[index])
	var axes := 0
	for axis in range(3):
		if stretch[axis] > 1.05:
			axes += 1
	checks.assert_eq(axes, 2, "Corner stretches two axes")
	checks.assert_eq(stretch, CreatureDNA.part_stretch(lab.working_dna.parts[index + 1]), "Mirrored partner follows corner")
	lab._update_box()
	var arrow: Vector2 = lab._box.arrow_position(Vector2.RIGHT) + Vector2(10, 0)
	var previous := stretch
	_touch(arrow, true)
	_drag(arrow, arrow + Vector2(24, 0))
	_touch(arrow + Vector2(24, 0), false)
	stretch = CreatureDNA.part_stretch(lab.working_dna.parts[index])
	axes = 0
	for axis in range(3):
		if stretch[axis] > previous[axis] + 0.02:
			axes += 1
	checks.assert_eq(axes, 1, "Grabbing outside the arrow badge stretches exactly one axis")
	checks.assert_eq(stretch, CreatureDNA.part_stretch(lab.working_dna.parts[index + 1]), "Partner follows the resize arrow")
	lab._update_box()
	arrow = lab._box.arrow_position(Vector2.DOWN)
	_touch(arrow, true)
	_drag(arrow, arrow - Vector2(0, 20))
	_drag(arrow - Vector2(0, 20), arrow)
	_touch(arrow, false)
	checks.assert_eq(CreatureDNA.part_stretch(lab.working_dna.parts[index]), stretch, "Returning to the original pointer position restores the original dimensions")
	lab._update_box()
	var handle: Vector2 = lab._box.turn_handle()
	var center: Vector2 = lab._box.bounds.get_center()
	end = center + (handle - center).rotated(0.52)
	_touch(handle, true)
	_drag(handle, end)
	_touch(end, false)
	var part: Dictionary = lab.working_dna.parts[index]
	var reflected: Dictionary = lab.working_dna.parts[index + 1]
	var angles: Array = part.get("rot_deg", [0, 0, 0])
	checks.assert_true(angles.any(func(a): return absf(a) > 10), "Dragging circle rotates the part")
	var mirror: Array = reflected.get("rot_deg", [0, 0, 0])
	checks.assert_true(angles[0] == mirror[0] and angles[1] == -mirror[1] and angles[2] == -mirror[2], "Pair rotation reflects across the body")
	lab._update_box()
	var edge: Vector2 = lab._box.bounds.get_center() + Vector2(lab._box.bounds.size.x / 2, 0)
	_touch(edge, true)
	_drag(edge, edge + Vector2(25, 0))
	_touch(edge + Vector2(25, 0), false, true)
	checks.assert_eq(CreatureDNA.part_stretch(lab.working_dna.parts[index]), stretch, "Canceled resize restores the original shape")
	lab._update_box()
	center = lab._box.bounds.get_center()
	var target := camera.unproject_position(lab.rig.to_global(lab.rig.surface_point(0.62, 0.4)))
	var destination := center + target - root_point
	_touch(center, true)
	_drag(center, destination)
	_touch(destination, false)
	checks.assert_true(absf(lab.working_dna.parts[index].surface_t - 0.32) > 0.06, "Dragging inside the box moves its socket")
	var roundtrip := CreatureDNA.from_base64_code(lab.working_dna.to_base64_code())
	var player := preload("res://scenes/creature/creature_rig.tscn").instantiate() as CreatureRig
	player.active_dna = roundtrip
	add_child(player)
	var spawned: Node3D = player.skeleton.get_node("PartAttach_%d_limb" % index).get_child(0)
	checks.assert_true(spawned.scale.is_equal_approx(stretch), "Spawned DNA keeps nonuniform stretch")
	checks.assert_true(spawned.rotation_degrees.is_equal_approx(Vector3(angles[0], angles[1], angles[2])), "Spawned DNA keeps part rotation")
	lab._reset_part_transform()
	checks.assert_eq(CreatureDNA.part_stretch(lab.working_dna.parts[index]), Vector3.ONE, "Reset restores original proportions")
	player.queue_free()
	lab.queue_free()
	await TestSuiteBase.drain_audio(get_tree())
	for failure in checks.failures:
		printerr(failure)
	print("=== EDITOR GESTURES: %d passed, %d failed ===" % [checks.passed, checks.failed])
	get_tree().quit(int(checks.failed > 0))
