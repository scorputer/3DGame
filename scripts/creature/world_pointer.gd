extends Node2D
## A local player's free cursor. Draw in viewport coordinates below the HUD.
## Capture a ray at click time, then query Jolt only during the physics step.

const DRAG_THRESHOLD := 6.0
const INK := Color("#08232e")
const MINT := Color("#91ffe3")
const GOLD := Color("#ffda85")
const HELP := "Left-drag to move · Click your creature, then right-click a destination · Right-click unselected to steer"
const SELECTED_HINT := "Selected · Right-click a destination · Esc to deselect"

var selected := false
var destination := Vector3.INF
var drag := Vector3.ZERO
var _press := Vector2.INF
var _dragging := false
var _yaw := 0.0
var _ray: PhysicsRayQueryParameters3D
var _best_distance := INF
var _stalled := 0.0
var _detour: Array[Vector3] = []
var _replanned := false
const TerrainRoute := preload("res://scripts/creature/terrain_route.gd")
@onready var rig := get_parent() as CreatureRig


func _ready() -> void:
	hide()


func cancel_trip() -> void:
	_detour.clear()
	_ray = null
	destination = Vector3.INF


func take_over() -> void:
	if _ray or destination.is_finite():
		cancel_trip()
		GameEventBus.world_toast.emit(SELECTED_HINT)


func reset() -> void:
	_release()
	cancel_trip()
	selected = false
	hide()


func _release() -> void:
	_press = Vector2.INF
	_dragging = false
	drag = Vector3.ZERO


func has_press() -> bool:
	return _press.is_finite()


func _silhouette() -> PackedVector2Array:
	var points := PackedVector2Array()
	for point in rig.skeleton.global_transform * rig.framing.samples:
		if not rig.camera.is_position_behind(point):
			points.append(rig.camera.unproject_position(point))
	return points


func _hits_creature(pixel: Vector2) -> bool:
	var hull := Geometry2D.convex_hull(_silhouette())
	if hull.size() < 3:
		return false
	if Geometry2D.is_point_in_polygon(pixel, hull):
		return true
	# Give a tiny hatchling a little forgiveness at wide zoom.
	for i in range(1, hull.size()):
		if pixel.distance_to(Geometry2D.get_closest_point_to_segment(pixel, hull[i - 1], hull[i])) <= 7.0:
			return true
	return false


func handle_mouse(event: InputEventMouse) -> bool:
	if event is InputEventMouseMotion:
		if not has_press():
			return false
		var offset := event.position - _press
		if _dragging or offset.length() >= DRAG_THRESHOLD:
			_dragging = true
			take_over()
			var radius := maxf(1.0, get_viewport_rect().size.y * 0.10)
			var stick := (offset / radius).limit_length().rotated(-_yaw)
			drag = Vector3(stick.x, 0, stick.y)
		return true
	if event is not InputEventMouseButton:
		return false
	if event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_press = event.position
			_yaw = rig.camera.global_rotation.y
		elif has_press():
			if not _dragging and not event.canceled and event.position.distance_to(_press) < DRAG_THRESHOLD:
				if _hits_creature(event.position):
					selected = true
					show()
					GameEventBus.world_toast.emit(SELECTED_HINT)
				elif selected:
					reset()
					GameEventBus.world_toast.emit(HELP)
			_release()
		else:
			return false
		return true
	if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed and selected:
		_release()
		var origin := rig.camera.project_ray_origin(event.position)
		var ray := rig.camera.project_ray_normal(event.position)
		_ray = PhysicsRayQueryParameters3D.create(origin, origin + ray * rig.camera.far, 1, [rig.get_rid()])
		return true
	return false


func _pick_ground() -> void:
	var space := rig.get_world_3d().direct_space_state
	var hit := space.intersect_ray(_ray)
	# The destination is fixed terrain under the pointer, even through another swimmer.
	while not hit.is_empty() and hit.collider is CharacterBody3D:
		var skip := _ray.exclude
		skip.append(hit.rid)
		_ray.exclude = skip
		hit = space.intersect_ray(_ray)
	_ray = null
	if hit.is_empty() or hit.collider is not StaticBody3D:
		GameEventBus.world_toast.emit("Choose a point on the shore or seabed.")
		return
	destination = hit.position
	_detour = TerrainRoute.new().plan(rig, destination)
	_replanned = false
	_best_distance = INF
	_stalled = 0.0
	GameEventBus.world_toast.emit("Moving · Right-click to redirect · WASD or left-drag to take over · Esc to cancel")


func course(delta: float, speed: float, flow: Vector3) -> Vector3:
	if _ray:
		_pick_ground()
	if not destination.is_finite():
		return Vector3.ZERO
	while not _detour.is_empty() and (_detour[0] - rig.global_position).slide(Vector3.UP).length() < 0.27 * rig.body_size:
		_detour.pop_front()
		_best_distance = INF
		_stalled = 0.0
	var waypoint := destination if _detour.is_empty() else _detour[0]
	var offset := (waypoint - rig.global_position).slide(Vector3.UP)
	var distance := offset.length()
	if distance <= maxf(0.035, 0.14 * rig.body_size):
		cancel_trip()
		GameEventBus.world_toast.emit("Arrived · Right-click another destination · Esc to deselect")
		return Vector3.ZERO
	if distance < _best_distance - 0.01:
		_best_distance = distance
		_stalled = 0.0
	else:
		_stalled += delta
		if _stalled > 1.4 and not _replanned:
			_replanned = true
			var alternative := TerrainRoute.new().plan(rig, destination)
			if not alternative.is_empty():
				_detour = alternative
				_best_distance = INF
				_stalled = 0.0
		if _stalled > 4.0:
			cancel_trip()
			GameEventBus.world_toast.emit("Path blocked · Right-click a closer point or steer around the obstacle.")
			return Vector3.ZERO
	# Brake before arrival and aim into the current. The rig still turns,
	# accelerates, collides and swims at its usual depth.
	var approach := 2.2 if rig.ocean_life else 4.0
	var desired := (offset * approach).limit_length(speed) - flow
	return (desired / maxf(speed, 0.001)).limit_length()


func _process(_delta: float) -> void:
	if selected:
		queue_redraw()


func _draw() -> void:
	if not selected or not rig.camera.current:
		return
	var points := _silhouette()
	if points.is_empty():
		return
	var bounds := Rect2(points[0], Vector2.ZERO)
	for pixel in points:
		bounds = bounds.expand(pixel)
	bounds = bounds.grow(8)
	var arm := clampf(minf(bounds.size.x, bounds.size.y) * 0.22, 7, 17)
	for side in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var corner: Vector2 = bounds.get_center() + bounds.size * side * 0.5
		var bracket := PackedVector2Array([corner - Vector2(side.x * arm, 0), corner, corner - Vector2(0, side.y * arm)])
		draw_polyline(bracket, INK, 4.5, true)
		draw_polyline(bracket, MINT, 2.2, true)
	if not destination.is_finite():
		return
	for waypoint in _detour:
		if not rig.camera.is_position_behind(waypoint):
			var pixel := rig.camera.unproject_position(waypoint)
			draw_circle(pixel, 5, INK, true, -1, true)
			draw_circle(pixel, 3, GOLD, true, -1, true)
	var safe := get_viewport_rect().grow(-24).grow_individual(0, -124, 0, -48)
	if not safe.has_area():
		return
	var behind := rig.camera.is_position_behind(destination)
	var target := safe.get_center() if behind else rig.camera.unproject_position(destination)
	if behind or not safe.has_point(target):
		var local := rig.camera.to_local(destination)
		var bearing := Vector2(local.x, maxf(0.1, local.z)) if behind else target - safe.get_center()
		var edge := safe.size * 0.5
		target = safe.get_center() + bearing / maxf(absf(bearing.x) / edge.x, absf(bearing.y) / edge.y)
		draw_line(target, target + bearing.normalized() * 17.0, GOLD, 3.0, true)
	draw_arc(target, 11, 0, TAU, 32, INK, 5, true)
	draw_arc(target, 11, 0, TAU, 32, GOLD, 2.5, true)
	draw_circle(target, 4.0, INK, true, -1, true)
	draw_circle(target, 2.5, GOLD, true, -1, true)
