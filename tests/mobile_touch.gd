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
	print("=== MOBILE TOUCH SUMMARY: %d failed ===" % failures)
	get_tree().quit(1 if failures else 0)
