extends Node3D

const RIG = preload("res://scenes/creature/creature_rig.tscn")
var checks := TestSuiteBase.new()

func _ready() -> void:
	# The headless display defaults to 64x64 regardless of --resolution.
	# Use a letterboxed window to exercise the shipping canvas transform.
	if get_window().size.x < 100:
		get_window().size = Vector2i(1024, 768)
	call_deferred("_run")

func _run() -> void:
	if "--capture-pointer" in OS.get_cmdline_user_args():
		await _test_seabed(true)
		_finish()
		return
	var floor_body := StaticBody3D.new()
	var floor_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(100, 1, 100)
	floor_shape.shape = box
	floor_body.position.y = -0.5
	floor_body.add_child(floor_shape)
	add_child(floor_body)
	var rig := RIG.instantiate() as CreatureRig
	rig.active_dna = CreatureDNA.create_default()
	rig.water_level_y = -10.0
	rig.position.y = 1.0
	add_child(rig)
	await _ticks(45)
	var viewport := get_viewport()
	var center := viewport.get_visible_rect().get_center()
	var blocker := Button.new()
	blocker.position = center - Vector2(22, 22)
	blocker.size = Vector2(44, 44)
	blocker.add_to_group("touch_ui")
	add_child(blocker)
	_right_click(center)
	checks.assert_true(not rig.mouse_steering, "Right click over HUD does not capture movement")
	_left(center, true)
	_left(center, false)
	checks.assert_true(not rig.pointer.selected, "HUD click over the creature cannot select it")
	blocker.free()
	_right_click(center)
	await _ticks(2)
	checks.assert_true(rig.mouse_steering, "Right-click opts into mouse steering")
	checks.assert_true(rig.camera.global_position.z < rig.global_position.z,
		"Mouse steering uses a rear view")
	_motion(75)
	await _ticks(30)
	checks.assert_true(rig.rotation.y < -0.2, "Mouse right turns toward screen right while stationary")
	_motion(-150)
	await _ticks(36)
	checks.assert_true(rig.rotation.y > 0.2, "Mouse left turns straight back the other way")
	var relative := InputEventMouseMotion.new()
	relative.relative = Vector2(35, 0)
	viewport.push_input(relative, true)
	await _ticks(15)
	checks.assert_true(rig.rotation.y < 0.32, "Relative motion turns even without raw screen motion")
	var yaw := rig.rotation.y
	var forward := Vector3(sin(yaw), 0, cos(yaw))
	var right := forward.cross(Vector3.UP)
	var before_hold := rig.position
	_left(center, true)
	await _ticks(20)
	_left(center, false)
	checks.assert_true((rig.position - before_hold).dot(forward) > 0.5, "Hold left to travel without keys in rear view")
	await _ticks(34)
	checks.assert_true(rig.velocity.slide(Vector3.UP).length() < 0.1, "Releasing left ends thrust in rear view")
	Input.action_press("move_forward")
	Input.action_press("move_right")
	var start := rig.position
	await _ticks(26)
	Input.action_release("move_right")
	Input.action_release("move_forward")
	var displacement := rig.position - start
	checks.assert_true(displacement.dot(forward) > 0.2 and displacement.dot(right) > 0.2,
		"W and D combine in a diagonal relative to facing")
	await _ticks(30)
	start = rig.position
	Input.action_press("move_back")
	await _ticks(26)
	Input.action_release("move_back")
	checks.assert_true((rig.position - start).dot(forward) < -0.2 and is_equal_approx(rig.rotation.y, yaw),
		"S reverses without making the creature turn around")
	var fov := rig.camera.fov
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	wheel.factor = 1.0
	wheel.position = center
	viewport.push_input(wheel, true)
	checks.assert_true(rig.camera.fov < fov, "Wheel zoom still works in mouse mode")
	var cancel := InputEventAction.new()
	cancel.action = "ui_cancel"
	cancel.pressed = true
	viewport.push_input(cancel, true)
	checks.assert_true(not rig.mouse_steering, "Esc restores regular controls")
	var old_yaw := rig.rotation.y
	_motion(75)
	await _ticks(20)
	checks.assert_true(is_equal_approx(rig.rotation.y, old_yaw), "Mouse motion alone cannot steer outside mouse mode")
	_right_click(center, InputEvent.DEVICE_ID_EMULATION)
	checks.assert_true(not rig.mouse_steering, "Emulated touch mouse events cannot take control")
	_right_click(center)
	rig.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	checks.assert_true(not rig.mouse_steering, "Focus loss releases steering")
	_right_click(center)
	_right_click(center)
	checks.assert_true(not rig.mouse_steering, "Second right-click restores the regular camera")
	await _test_pointer(rig, center, cancel)
	# Exercise actual underwater thrust with the current separated from movement.
	rig.ocean_life = true
	rig.nutrition = CreatureRig.ADULT_NUTRITION
	rig.water_level_y = 0.25
	rig.swim_height = 2.3
	rig.position = Vector3(0, OceanWater.bed(0, 0, 0) + rig.swim_height, 0)
	rig.rotation.y = 0.0
	rig.velocity = Vector3.ZERO
	await _ticks(10)
	_right_click(center)
	Input.action_press("move_forward")
	await _ticks(26)
	Input.action_release("move_forward")
	checks.assert_true(rig.water_motion.z > 0.08, "W produces forward thrust against ocean drift")
	Input.action_press("move_back")
	await _ticks(45)
	Input.action_release("move_back")
	checks.assert_true(rig.water_motion.z < -0.08 and is_zero_approx(rig.rotation.y),
		"S reverses underwater while holding the heading")
	_right_click(center)
	rig.queue_free()
	floor_body.queue_free()
	await _ticks(3)
	await _test_seabed()
	_finish()

func _finish() -> void:
	for error in checks.failures:
		printerr(error)
	print("=== DESKTOP MOVEMENT: %d passed, %d failed ===" % [checks.passed, checks.failed])
	get_tree().quit(int(checks.failed > 0))

func _test_pointer(rig: CreatureRig, center: Vector2, cancel: InputEventAction) -> void:
	rig.rotation.y = 0
	rig.velocity = Vector3.ZERO
	rig.camera.fov = 60
	await _ticks(5)
	var pointer := rig.pointer
	var start := rig.position
	var arm := rig.get_node("SpringArm3D") as SpringArm3D
	var swimmer := CharacterBody3D.new()
	var body := CollisionShape3D.new()
	body.shape = SphereShape3D.new()
	swimmer.add_child(body)
	swimmer.position = arm.global_position + arm.global_basis.z * 1.6
	add_child(swimmer)
	await _ticks(5)
	checks.assert_true(arm.get_hit_length() > arm.spring_length - 0.05,
		"A passing swimmer cannot push the camera through the selected creature")
	var marked := rig.camera.unproject_position(rig.skeleton.to_global(rig._sample_spine_center(0.5)))
	_left(marked, true)
	_left(marked, false)
	checks.assert_true(pointer.selected and marked.distance_to(center) < 90,
		"The player stays centered and selectable with another animal in the way")
	get_viewport().push_input(cancel, true)
	swimmer.queue_free()
	await _ticks(2)
	_left(center, true)
	var drag := InputEventMouseMotion.new()
	drag.position = center + Vector2(100, 0)
	drag.button_mask = MOUSE_BUTTON_MASK_LEFT
	get_viewport().push_input(drag, true)
	await _ticks(20)
	_left(drag.position, false)
	checks.assert_true(rig.position.x > start.x + 0.5 and not pointer.selected, "Left-drag moves without selecting or using keys")
	await _ticks(40)
	checks.assert_true(rig.velocity.slide(Vector3.UP).length() < 0.1, "Drag release brakes")
	var torso := rig.camera.unproject_position(rig.skeleton.to_global(rig._sample_spine_center(0.5)))
	_left(torso, true)
	_left(torso + Vector2(1, 2), false)
	checks.assert_true(pointer.selected and pointer.visible, "Clicking a turned creature highlights it despite mouse jitter")
	var goal := rig.position + Vector3(0, 0, -2.7)
	goal.y = 0
	_right_click(rig.camera.unproject_position(goal))
	await _ticks(3)
	checks.assert_true(pointer.destination.distance_to(goal) < 0.02 and not rig.mouse_steering,
		"Selected right-click targets the clicked ground in world space without capturing the cursor")
	var hud := Button.new()
	hud.position = Vector2(10, 10)
	hud.size = Vector2(80, 80)
	hud.add_to_group("touch_ui")
	add_child(hud)
	_right_click(Vector2(30, 30))
	await _ticks(2)
	checks.assert_true(pointer.destination.distance_to(goal) < 0.02, "Right-click over HUD leaves current destination intact")
	hud.free()
	goal = rig.position + Vector3(-2.5, 0, 0)
	goal.y = 0
	_right_click(rig.camera.unproject_position(goal))
	await _ticks(3)
	checks.assert_true(pointer.destination.distance_to(goal) < 0.02, "A second right-click replaces the destination")
	await _ticks(105)
	checks.assert_true(not pointer.destination.is_finite() and pointer.selected and rig.position.distance_to(goal) < 0.22,
		"Creature slows and stops at the replacement point, remaining selected")
	_right_click(Vector2(center.x, 1))
	await _ticks(2)
	checks.assert_true(pointer.selected and not pointer.destination.is_finite() and not rig.mouse_steering,
		"Click beyond the floor never captures the cursor or invents a destination")
	_right_click(center + Vector2(100, 70))
	await _ticks(2)
	Input.action_press("move_back")
	await _ticks(2)
	Input.action_release("move_back")
	checks.assert_true(pointer.selected and not pointer.destination.is_finite(), "Manual input takes over without deselecting")
	_right_click(center + Vector2(100, 70))
	get_viewport().push_input(cancel, true)
	await _ticks(2)
	checks.assert_true(not pointer.selected and not pointer.destination.is_finite(), "Esc also clears a queued click before physics")
	_left(center, true)
	_left(center, false)
	_right_click(center + Vector2(110, 20))
	await _ticks(2)
	rig.notification(NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	checks.assert_true(not pointer.selected and not pointer.destination.is_finite() and not rig.mouse_steering,
		"Focus loss clears travel and capture")
	_left(center, true)
	_left(center, false)
	_right_click(center + Vector2(130, 30))
	await _ticks(2)
	_left(center + Vector2(340, 70), true)
	_left(center + Vector2(340, 70), false)
	checks.assert_true(not pointer.selected and not pointer.destination.is_finite(), "Clicking away deselects and stops travel")
	_left(center, true)
	_left(center, false)
	_right_click(center + Vector2(160, 70))
	await _ticks(2)
	var other_camera := Camera3D.new()
	add_child(other_camera)
	other_camera.make_current()
	await _ticks(2)
	_right_click(center)
	checks.assert_true(not pointer.destination.is_finite() and not rig.mouse_steering, "An encounter camera never receives a travel order")
	rig.camera.make_current()
	other_camera.queue_free()
	await _ticks(10)
	# A clear line of sight over a low barrier does not imply a clear route.
	rig.rotation.y = 0
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.15, 1.0, 6.0)
	shape.shape = box
	wall.position = rig.position + Vector3(1.5, 0.5, 0)
	wall.add_child(shape)
	add_child(wall)
	await _ticks(4)
	_left(center, true)
	_left(center, false)
	var beyond := rig.position + Vector3(3.5, 0, 0)
	beyond.y = 0
	_right_click(rig.camera.unproject_position(beyond))
	await _ticks(2)
	checks.assert_true(pointer.destination.distance_to(beyond) < 0.02, "The order is beyond the test barrier")
	checks.assert_true(pointer._detour.size() == 2, "Order anticipates both corners of the barrier")
	var excursion := 0.0
	for step in range(500):
		excursion = maxf(excursion, absf(rig.position.z - wall.position.z))
		if not pointer.destination.is_finite():
			break
		await _ticks(1)
	await _ticks(45)
	print("Detour clearance ", excursion, " end ", rig.position, " target ", beyond)
	checks.assert_true(not pointer.destination.is_finite() and pointer.selected and excursion > 3.0 and rig.position.distance_to(beyond) < 0.24,
		"Travel rounds the barrier and arrives at the original point")
	box.size.z = 50.0
	rig.rotation.y = 0.0
	await _ticks(4)
	var unreachable := beyond - Vector3(3.5, 0, 0)
	_right_click(rig.camera.unproject_position(unreachable))
	await _ticks(3)
	checks.assert_true(pointer.destination.distance_to(unreachable) < 0.04, "Order behind an impassable barrier is accepted")
	await _ticks(340)
	checks.assert_true(not pointer.destination.is_finite() and rig.position.x > wall.position.x and pointer.selected,
		"An impassable barrier stops the order and leaves the creature selected")
	get_viewport().push_input(cancel, true)
	wall.queue_free()

func _test_seabed(capture := false) -> void:
	WorldSaveManager.create_world("Mouse QA %d" % Time.get_ticks_usec(),
		"res://resources/ecology/sanctuary_diversity.tres", 9271, true, "ocean")
	var world := preload("res://scenes/world/biome_world.tscn").instantiate()
	add_child(world)
	var rig := world.get_node("Players/1") as CreatureRig
	await _ticks(4)
	var torso := rig.camera.unproject_position(rig.skeleton.to_global(rig._sample_spine_center(0.5)))
	_left(torso, true)
	_left(torso, false)
	checks.assert_true(rig.pointer.selected, "Tiny hatchling can be selected through the world HUD")
	var basin := world.get_node("DevonianTidalShore").basin as OceanBasin
	var goal := rig.position + Vector3(-0.6, 0, -0.35)
	goal.y = basin.height_at(goal.x, goal.z)
	_right_click(rig.camera.unproject_position(goal))
	await _ticks(2)
	checks.assert_true(rig.pointer.destination.distance_to(goal) < 0.1, "Order picks the live basin floor")
	if capture:
		await RenderingServer.frame_post_draw
		var shot := get_viewport().get_texture().get_image()
		var path := OS.get_environment("LUCA_QA_OUTPUT").path_join("selected-hatchling.png")
		checks.assert_true(shot.save_png(path) == OK, "Save the selected hatchling and travel marker")
		world.queue_free()
		await TestSuiteBase.drain_audio(get_tree())
		return
	var touch := InputEventScreenTouch.new()
	touch.position = torso
	touch.pressed = true
	get_viewport().push_input(touch, true)
	touch.pressed = false
	get_viewport().push_input(touch, true)
	checks.assert_true(not rig.pointer.selected and not rig.pointer.destination.is_finite(), "Touch takes over from mouse travel")
	_left(torso, true)
	_left(torso, false)
	_right_click(rig.camera.unproject_position(goal))
	await _ticks(2)
	var first_target := rig.pointer.destination
	for step in range(1200):
		if not rig.pointer.destination.is_finite():
			break
		await _ticks(1)
	var first_error := (rig.position - first_target).slide(Vector3.UP).length()
	print("Hatchling arrival error: ", first_error)
	checks.assert_true(not rig.pointer.destination.is_finite() and first_error < 0.06,
		"New hatchling reaches a nearby upstream point even before its first meal")
	var arrived := rig.position
	await _ticks(45)
	checks.assert_true((rig.position - arrived).slide(Vector3.UP).length() > 0.12, "Idle drift resumes after arrival")
	rig.consume_nutrients(72)
	await _ticks(215)
	rig.position = Vector3(42.4, basin.height_at(42.4, -32.7) + 0.8, -32.7)
	rig.swim_height = 0.6
	rig.rotation.y = 0
	await _ticks(8)
	torso = rig.camera.unproject_position(rig.skeleton.to_global(rig._sample_spine_center(0.5)))
	_left(torso, true)
	_left(torso, false)
	goal = rig.position + Vector3(-1.35, 0, -1.35)
	goal.y = basin.height_at(goal.x, goal.z)
	_right_click(rig.camera.unproject_position(goal))
	await _ticks(2)
	var picked := rig.pointer.destination
	checks.assert_true(picked.distance_to(goal) < 0.12, "Right-click on streamed seafloor resolves a fixed target")
	for step in range(480):
		if not rig.pointer.destination.is_finite():
			break
		await _ticks(1)
	var error := (rig.position - picked).slide(Vector3.UP).length()
	print("Seabed arrival error: ", error)
	checks.assert_true(not rig.pointer.destination.is_finite() and error < 0.1 and is_equal_approx(rig.swim_height, 0.6),
		"Adult turns upstream, arrives and retains depth")
	world.queue_free()
	await TestSuiteBase.drain_audio(get_tree())

func _left(point: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = get_viewport().get_final_transform() * point
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func _right_click(point: Vector2, device: int = 0) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_RIGHT
		event.device = device
		event.position = get_viewport().get_final_transform() * point
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()

func _motion(dx: float) -> void:
	var event := InputEventMouseMotion.new()
	event.screen_relative = Vector2(dx, 0)
	get_viewport().push_input(event, true)

func _ticks(count: int) -> void:
	for i in range(count):
		await get_tree().physics_frame
