extends Node
## Touches beginning on GUI controls belong to the GUI. Track accepted fingers
## through release even if they later slide over a panel.
signal zoom_changed(fov: float)

var fingers: Dictionary[int, Vector2] = {}
var movement := Vector2.ZERO
var pinched := false
var origin := Vector2.ZERO
var heading := 0.0
var walking := false


func _input(event: InputEvent) -> void:
	if walking and event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		if not _over_ui(event.position):
			var camera := get_parent() as Camera3D
			var direction := -1.0 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0
			camera.fov = clampf(camera.fov + direction * 5.0 * event.factor, 20.0, 90.0)
			zoom_changed.emit(camera.fov)
		return
	if event is InputEventMagnifyGesture:
		if not pinched and event.factor > 0.0 and not _over_ui(event.position):
			var camera := get_parent() as Camera3D
			camera.fov = clampf(camera.fov / event.factor, 20.0, 90.0)
			zoom_changed.emit(camera.fov)
		return
	if event is InputEventScreenTouch and event.pressed and not event.canceled:
		# Accept a second finger crossing a panel once a viewport gesture has begun.
		if fingers.is_empty() and _over_ui(event.position):
			return
		if fingers.is_empty():
			origin = event.position
			heading = get_parent().global_rotation.y
		fingers[event.index] = event.position
		if fingers.size() >= 2:
			pinched = true
			movement = Vector2.ZERO

	elif event is InputEventScreenTouch and (not event.pressed or event.canceled):
		fingers.erase(event.index)
		if fingers.is_empty():
			pinched = false
			movement = Vector2.ZERO
	elif event is InputEventScreenDrag and fingers.has(event.index):
		var previous := fingers[event.index]
		fingers[event.index] = event.position
		if fingers.size() == 2:
			var indices := fingers.keys()
			var other_index: int = indices[0] if indices[1] == event.index else indices[1]
			var other := fingers[other_index]
			var old_span := previous.distance_to(other)
			var new_span: float = event.position.distance_to(other)
			var camera := get_parent() as Camera3D
			if minf(old_span, new_span) > 4.0:
				camera.fov = clampf(camera.fov * old_span / new_span, 20.0, 90.0)
				zoom_changed.emit(camera.fov)
		elif walking and not pinched:
			var radius := get_viewport().get_visible_rect().size.y * 0.10
			movement = ((event.position - origin) / maxf(radius, 1.0)).limit_length().rotated(-heading)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		fingers.clear()
		pinched = false
		movement = Vector2.ZERO

func _over_ui(point: Vector2) -> bool:
	for control: Control in get_tree().get_nodes_in_group("touch_ui"):
		if control.is_visible_in_tree() and control.get_global_rect().has_point(point):
			return true
	return false
