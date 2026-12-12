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


func _touch(point: Vector2, pressed: bool, canceled := false, finger := 3) -> void:
	var event := InputEventScreenTouch.new()
	event.index = finger
	event.position = point
	event.pressed = pressed
	event.canceled = canceled
	get_viewport().push_input(event, true)


func _drag(start: Vector2, end: Vector2, finger := 3) -> void:
	var event := InputEventScreenDrag.new()
	event.index = finger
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


func _competing_touch(index: int, twist: bool) -> void:
	lab._update_box()
	var center: Vector2 = lab._box.bounds.get_center()
	var start: Vector2 = lab._box.turn_handle() if twist else lab._box.arrow_position(Vector2.RIGHT)
	var end := center + (start - center).rotated(-0.34) if twist else start + Vector2(16, 0)
	var pose: Transform3D = lab.turntable.global_transform
	var view := camera.global_transform
	var zoom := camera.fov
	var fingerprint: String = lab.working_dna.recompute_hash()
	var other := start + Vector2(-33, 30)
	_touch(start, true)
	_drag(start, end)
	_touch(other, true, false, 7)
	_drag(other, other + Vector2(-70, 10), 7)
	var native := InputEventMagnifyGesture.new()
	native.position = center
	native.factor = 1.4
	get_viewport().push_input(native, true)
	var fake := InputEventMouseMotion.new()
	fake.device = InputEvent.DEVICE_ID_EMULATION
	fake.button_mask = MOUSE_BUTTON_MASK_LEFT
	fake.position = end
	fake.relative = Vector2(50, 20)
	get_viewport().push_input(fake, true)
	await _ticks(4)
	var action := "twist" if twist else "resize"
	checks.assert_eq(lab._gesture, "rotate" if twist else "resize", action + " keeps its owning finger")
	checks.assert_true(lab.working_dna.recompute_hash() != fingerprint, action + " changes the actual part")
	checks.assert_true(camera.fov == zoom and camera.global_transform.is_equal_approx(view) and lab.turntable.global_transform.is_equal_approx(pose), action + " holds the creature and lens still during a competing pinch")
	if twist:
		_touch(other + Vector2(-70, 10), false, false, 7)
		_touch(end, false)
	else:
		_touch(end, false)
		_drag(other, other + Vector2(80, -40), 7)
		_touch(other + Vector2(80, -40), false, false, 7)
	await _ticks(5)
	checks.assert_true(lab._box.visible and lab._selection[0] == index and camera.global_transform.is_equal_approx(view) and camera.fov == zoom and lab.turntable.global_transform.is_equal_approx(pose), action + " preserves the selected part and framing after either lift order")


func _pinch_while_selected() -> void:
	var point := get_viewport().get_visible_rect().size * Vector2(0.44, 0.17)
	var other := point + Vector2(62, 0)
	var zoom := camera.fov
	var before: String = lab.working_dna.recompute_hash()
	var pose: Basis = lab.turntable.basis
	_touch(point, true)
	_touch(other, true, false, 7)
	_drag(other, other + Vector2(45, 0), 7)
	checks.assert_true(camera.fov < zoom, "Pinching open stage with a part selected changes magnification")
	_drag(other + Vector2(45, 0), other, 7)
	_touch(point, false)
	_drag(other, other + Vector2(34, 30), 7)
	_touch(other + Vector2(34, 30), false, false, 7)
	await _ticks(3)
	checks.assert_true(is_equal_approx(camera.fov, zoom) and lab._box.visible and lab.turntable.basis.is_equal_approx(pose) and lab.working_dna.recompute_hash() == before, "A free pinch preserves DNA, selection, and heading until both fingers lift")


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
	await _competing_touch(index, false)
	await _competing_touch(index, true)
	await _pinch_while_selected()
	lab._reset_part_transform()
	await _ticks(3)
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
	await _ticks(3)
	var original_hash: String = lab.working_dna.recompute_hash()
	var original_mount: Node3D = lab._part_mount(index)
	var knee_before: float = original_mount.get_child(2).position.z
	var foot_before: Vector3 = original_mount.get_child(5).position
	checks.assert_true(lab._transform_heading.is_visible_in_tree() and lab._transform_heading.text == "Shape limb & rotate", "Selected limb exposes shape controls")
	var heading_point: Vector2 = lab._transform_heading.get_global_rect().get_center()
	_mouse(heading_point, true)
	_mouse(heading_point, false)
	await _ticks(3)
	checks.assert_true(lab._knee_slider.is_visible_in_tree(), "Inspector exposes the knee bend slider")
	var slider_bounds: Rect2 = lab._knee_slider.get_global_rect()
	var slider_point := slider_bounds.position + slider_bounds.size * Vector2(0.85, 0.50)
	_mouse(slider_point, true)
	_mouse(slider_point, false)
	await _ticks(3)
	var bend := CreatureDNA.limb_knee_bend(lab.working_dna.parts[index])
	checks.assert_true(bend > 0.1, "Pointer input bends the limb")
	checks.assert_eq(CreatureDNA.limb_knee_bend(lab.working_dna.parts[index + 1]), bend, "Paired limbs receive the same bend")
	var bent_mount: Node3D = lab._part_mount(index)
	var bent_knee: float = bent_mount.get_child(2).position.z
	checks.assert_true(bent_knee > knee_before + 0.015 and bent_mount.get_child(5).position.is_equal_approx(foot_before), "Knee shifts while the rest foot stays put")
	var shaped := CreatureDNA.from_base64_code(lab.working_dna.to_base64_code())
	checks.assert_true(shaped != null and is_equal_approx(CreatureDNA.limb_knee_bend(shaped.parts[index]), bend), "Shape survives portable DNA round-trip")
	if shaped:
		player.apply_dna(shaped)
		spawned = player.skeleton.get_node("PartAttach_%d_limb" % index).get_child(0)
		checks.assert_true(is_equal_approx(spawned.get_child(2).position.z, bent_knee), "Spawned rig uses the new shape")
	lab._reset_part_transform()
	checks.assert_true(not lab.working_dna.to_dict().parts[index].has("knee_bend") and lab.working_dna.recompute_hash() == original_hash, "Reset restores neutral genome")
	player.queue_free()
	lab.queue_free()
	await TestSuiteBase.drain_audio(get_tree())
	for failure in checks.failures:
		printerr(failure)
	print("=== EDITOR GESTURES: %d passed, %d failed ===" % [checks.passed, checks.failed])
	get_tree().quit(int(checks.failed > 0))
