extends Node
## Record real viewport gestures. The small circular marker shows the simulated finger.
var lab
var cursor := Panel.new()


func _ready() -> void:
	lab = preload("res://scenes/creator/creature_sculpting_lab.tscn").instantiate()
	add_child(lab)
	lab.set_joint_handles_visible(false)
	var overlay := CanvasLayer.new()
	add_child(overlay)
	overlay.layer = 9
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#9ef4d535")
	style.border_color = Color("#e2fff0")
	style.set_border_width_all(2)
	style.set_corner_radius_all(12)
	cursor.add_theme_stylebox_override("panel", style)
	cursor.size = Vector2(24, 24)
	cursor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(cursor)
	cursor.hide()
	call_deferred("_run")


func _frames(count: int) -> void:
	for i in range(count):
		await get_tree().process_frame


func _touch(point: Vector2, pressed: bool) -> void:
	cursor.visible = pressed
	cursor.position = point - cursor.size * 0.5
	var event := InputEventScreenTouch.new()
	event.index = 2
	event.position = point
	event.pressed = pressed
	get_viewport().push_input(event, true)


func _tap(point: Vector2) -> void:
	_touch(point, true)
	await _frames(4)
	_touch(point, false)
	await _frames(4)


func _drag(start: Vector2, end: Vector2) -> void:
	_touch(start, true)
	var previous := start
	for i in range(1, 13):
		var point := start.lerp(end, i / 12.0)
		var event := InputEventScreenDrag.new()
		event.index = 2
		event.relative = point - previous
		event.position = point
		cursor.position = point - cursor.size * 0.5
		get_viewport().push_input(event, true)
		previous = point
		await _frames(1)
	_touch(end, false)
	await _frames(8)


func _run() -> void:
	await _frames(12)
	var camera := lab.get_node("StudioCamera") as Camera3D
	camera.fov = 32
	await _tap(lab.palette.buttons["Movement"].get_global_rect().get_center())
	var start: Vector2 = lab.palette.buttons["limb"].get_global_rect().get_center()
	var target := camera.unproject_position(lab.rig.to_global(lab.rig.surface_point(0.32, 0.38)))
	var index: int = lab.working_dna.parts.size()
	await _drag(start, target)
	if lab.working_dna.parts.size() != index + 2:
		printerr("Editor replay did not place a mirrored pair")
		get_tree().quit(1)
		return
	lab.palette.show_categories()
	await _frames(4)
	var mount: Node3D = lab._part_mount(index)
	var click := camera.unproject_position(mount.global_position)
	for child in mount.get_children():
		if child is MeshInstance3D:
			var point := camera.unproject_position(child.global_position)
			if lab._pick_part(point) == index:
				click = point
	_touch(click, true)
	await _frames(20)
	_touch(click, false)
	await _frames(5)
	if not lab._box.visible:
		printerr("Editor replay did not select a part")
		get_tree().quit(1)
		return
	var arrow: Vector2 = lab._box.arrow_position(Vector2.RIGHT)
	await _frames(18)
	await _drag(arrow, arrow + Vector2(33, 0))
	var knob: Vector2 = lab._box.turn_handle()
	var center: Vector2 = lab._box.bounds.get_center()
	await _drag(knob, center + (knob - center).rotated(-0.50))
	var output := OS.get_environment("LUCA_QA_OUTPUT")
	if not output.is_empty():
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(output.path_join("part-box.png"))
	var part: Dictionary = lab.working_dna.parts[index]
	var passed := not CreatureDNA.part_stretch(part).is_equal_approx(Vector3.ONE) and part.has("rot_deg")
	await _frames(20)
	var scroll: ScrollContainer = lab._torso_button.get_parent().get_parent()
	scroll.ensure_control_visible(lab._torso_button)
	await _frames(3)
	await _tap(lab._torso_button.get_global_rect().get_center())
	if not lab._spine.visible:
		printerr("Torso controls did not open")
		get_tree().quit(1)
		return
	var side: Button = lab._segment_panel.find_child("SideView", true, false)
	await _tap(side.get_global_rect().get_center())
	await _frames(12)
	var middle: Vector2 = lab._spine.points[1]
	await _drag(middle, middle + Vector2(0, -38))
	var next: Vector2 = lab._spine.points[2]
	await _drag(next, next + Vector2(0, 22))
	var thickness: Vector2 = lab._spine.radius_handle
	await _drag(thickness, thickness + lab._spine.radius_direction * 23)
	var dna: CreatureDNA = lab.working_dna
	passed = passed and dna.segment_offset(1).y > 0 and dna.segment_offset(2).y < 0
	passed = passed and dna.get_segment_radius_mult(2.0 / 3.0) > 1.05
	if not output.is_empty():
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(output.path_join("torso-sculpt.png"))
	await _frames(30)
	lab.queue_free()
	await TestSuiteBase.drain_audio(get_tree())
	print("=== EDITOR REPLAY: %s ===" % ("PASS" if passed else "FAIL"))
	get_tree().quit(0 if passed else 1)
