extends Node
## Send indexed touchscreen events through the viewport, including its GUI.
const CREATOR := preload("res://scenes/creator/creature_sculpting_lab.tscn")
const WORLD := preload("res://scenes/world/biome_world.tscn")
var failures := 0


func touch(index: int, point: Vector2, pressed: bool, canceled := false) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = get_viewport().get_final_transform() * point
	event.pressed = pressed
	event.canceled = canceled
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func drag(index: int, point: Vector2, delta: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = get_viewport().get_final_transform() * point
	event.relative = get_viewport().get_final_transform().basis_xform(delta)
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
	print("[TouchQA %s] %s" % ["PASS" if ok else "FAIL", label])


func pinch(label: String) -> void:
	var camera := get_viewport().get_camera_3d()
	# Measure where a fixed point projects on screen, independent of camera implementation.
	var target := camera.to_global(Vector3(1, 0, -5))
	var initial := camera.unproject_position(target).x
	var center := get_viewport().get_visible_rect().size * 0.5
	var offset := Vector2(48, 0)
	touch(3, center - offset, true)
	touch(8, center + offset, true)
	drag(8, center + 2 * offset, offset)
	check(camera.unproject_position(target).x > initial + 1, label + " spread magnifies active camera")
	var magnified := camera.unproject_position(target).x
	drag(8, center + offset, -offset)
	check(camera.unproject_position(target).x < magnified - 1, label + " pinch widens active camera")
	touch(8, center + offset, false)
	touch(3, center - offset, false)


func ticks(count: int) -> void:
	for i in range(count):
		await get_tree().physics_frame


func _ready() -> void:
	call_deferred("run")


func run() -> void:
	var lab := CREATOR.instantiate()
	add_child(lab)
	await ticks(2)
	pinch("Creator")
	var cam := get_viewport().get_camera_3d()
	var magnitude := InputEventMagnifyGesture.new()
	magnitude.position = get_viewport().get_visible_rect().size * 0.5
	magnitude.factor = 1.3
	var old_fov := cam.fov
	get_viewport().push_input(magnitude, true)
	check(cam.fov < old_fov, "Native magnification reaches the studio camera")
	var eye_button: Button = lab.parts_container.get_child(4)
	var source := eye_button.get_global_rect().get_center()
	var fov_before_edge := cam.fov
	var stage_center := get_viewport().get_visible_rect().size * 0.5
	var edge := Vector2(950, stage_center.y)
	touch(2, stage_center, true)
	touch(7, edge, true)
	drag(7, edge + Vector2(60, 0), Vector2(60, 0))
	check(cam.fov < fov_before_edge, "Pinch continues when the second finger starts over a panel")
	touch(7, edge + Vector2(60, 0), false)
	touch(2, stage_center, false)
	var target := cam.unproject_position(lab.rig.to_global(lab.rig.surface_point(0.315, 0.5)))
	var before: int = lab.working_dna.parts.size()
	touch(4, source, true)
	drag(4, target, target - source)
	touch(4, target, false)
	check(lab.working_dna.parts.size() == before + 2, "Palette touch drag creates a mirrored pair")
	if lab.working_dna.parts.size() == before + 2:
		var a: Dictionary = lab.working_dna.parts[before]
		var b: Dictionary = lab.working_dna.parts[before + 1]
		check(a.part_id == "eye" and a.side == -b.side and is_equal_approx(a.surface_t, b.surface_t), "Eyes share a mirrored surface location")
		lab._part_scale_slider.value = 1.55
		check(is_equal_approx(a.scale, 1.55) and is_equal_approx(b.scale, 1.55), "Resizing updates both eyes")
		await ticks(3)
		var existing: Node3D = lab.rig.skeleton.get_node("PartAttach_%d_eye" % before).get_child(0)
		var grab := cam.unproject_position(existing.global_position)
		var destination := cam.unproject_position(lab.rig.to_global(lab.rig.surface_point(0.69, 0.35)))
		var old_t: float = a.surface_t
		touch(4, grab, true)
		drag(4, destination, destination - grab)
		touch(4, destination, false)
		check(lab.working_dna.parts.size() == before + 2 and absf(a.surface_t - old_t) > 0.1 and is_equal_approx(a.surface_t, b.surface_t), "Redrag moves both existing eyes between joints")
		var decoded := CreatureDNA.from_base64_code(lab.working_dna.to_base64_code())
		check(absf(decoded.parts[before].surface_t - a.surface_t) < 0.0001 and decoded.parts[before].placement == a.placement, "Portable DNA retains continuous placement")
		lab._on_undo_part_pressed()
		check(lab.working_dna.parts.size() == before, "Undo removes the complete pair")
	lab.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	seed(812)
	var world := WORLD.instantiate()
	add_child(world)
	await ticks(3)
	var player := world.get_node("Players/1") as CharacterBody3D
	pinch("World")
	var point := get_viewport().get_visible_rect().size * Vector2(0.33, 0.65)
	var delta := Vector2(90, 0)
	var start := player.position
	# A gesture beginning on a HUD button must never steer the creature.
	var guide := world.find_child("GuideButton") as Button
	var ui_point := guide.get_global_rect().get_center()
	touch(5, ui_point, true)
	drag(5, point, point - ui_point)
	await ticks(12)
	check(Vector2(player.velocity.x, player.velocity.z).length() < 0.1, "HUD drag does not steer")
	touch(5, point, false)
	touch(5, point, true)
	drag(5, point + delta, delta)
	await ticks(20)
	check(player.position.x > start.x + 0.2, "World drag moves the player horizontally")
	touch(9, point + delta * 2, true)
	await ticks(45)
	check(Vector2(player.velocity.x, player.velocity.z).length() < 0.1, "Second finger suspends steering")
	touch(9, point + delta * 2, false)
	touch(5, point + delta, false)
	touch(5, point, true)
	drag(5, point + delta, delta)
	await ticks(12)
	check(Vector2(player.velocity.x, player.velocity.z).length() > 0.2, "Fresh drag resumes steering")
	touch(5, point + delta, false, true)
	await ticks(45)
	check(Vector2(player.velocity.x, player.velocity.z).length() < 0.1, "Canceled drag stops movement")
	world.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	await TestSuiteBase.drain_audio(get_tree())
	print("=== MOBILE TOUCH SUMMARY: %d failed ===" % failures)
	get_tree().quit(1 if failures else 0)
