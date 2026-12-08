extends Node3D

const RIG = preload("res://scenes/creature/creature_rig.tscn")
var checks := TestSuiteBase.new()

func _ready() -> void:
	call_deferred("_run")

func _run() -> void:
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
	var yaw := rig.rotation.y
	var forward := Vector3(sin(yaw), 0, cos(yaw))
	var right := forward.cross(Vector3.UP)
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
	for error in checks.failures:
		printerr(error)
	print("=== DESKTOP MOVEMENT: %d passed, %d failed ===" % [checks.passed, checks.failed])
	get_tree().quit(int(checks.failed > 0))

func _right_click(point: Vector2, device: int = 0) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_RIGHT
		event.device = device
		event.position = point
		event.pressed = pressed
		get_viewport().push_input(event, true)

func _motion(dx: float) -> void:
	var event := InputEventMouseMotion.new()
	event.screen_relative = Vector2(dx, 0)
	get_viewport().push_input(event, true)

func _ticks(count: int) -> void:
	for i in range(count):
		await get_tree().physics_frame
