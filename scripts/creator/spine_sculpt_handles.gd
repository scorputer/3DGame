extends Control
## Project the actual torso sections over the skin so even the far side can be edited.
const MINT := Color("#99f2db")
const GOLD := Color("#ffcc80")
const INK := Color("#18373e")
var points := PackedVector2Array()
var sections: Array[PackedVector2Array] = []
var selected := 0
var radius_handle := Vector2.ZERO
var radius_direction := Vector2.UP
var _pose := Transform3D()
var _camera_pose := Transform3D()
var _viewport_size := Vector2.ZERO
var _fov := 0.0
var dirty := true


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func update_handles(rig: CreatureRig, camera: Camera3D, index: int) -> void:
	var viewport_size := camera.get_viewport().get_visible_rect().size
	if not dirty and selected == index and _pose.is_equal_approx(rig.global_transform) and _camera_pose.is_equal_approx(camera.global_transform) and _viewport_size == viewport_size and is_equal_approx(_fov, camera.fov):
		return
	dirty = false
	selected = index
	_pose = rig.global_transform
	_camera_pose = camera.global_transform
	_viewport_size = viewport_size
	_fov = camera.fov
	points.clear()
	sections.clear()
	var count := rig.active_dna.spine_segment_count
	for i in range(count):
		var t := float(i) / (count - 1)
		points.append(camera.unproject_position(rig.to_global(rig._sample_spine_center(t))))
		var ring := PackedVector2Array()
		# The first and last rings sit just inside the closed tips of the body.
		var section_t := clampf(t, 0.25 / (count - 1), 1.0 - 0.25 / (count - 1))
		for j in range(33):
			var p := rig.surface_point(section_t, TAU * j / 32.0)
			ring.append(camera.unproject_position(rig.to_global(p)))
		sections.append(ring)
	var axis := points[mini(index + 1, count - 1)] - points[maxi(0, index - 1)]
	radius_direction = axis.orthogonal().normalized() if axis.length_squared() > 1.0 else Vector2.UP
	if radius_direction.y > 0.0:
		radius_direction = -radius_direction
	var extent := 12.0
	for point in sections[index]:
		extent = maxf(extent, (point - points[index]).dot(radius_direction))
	radius_handle = points[index] + radius_direction * (extent + 25.0)
	queue_redraw()


func joint_at(point: Vector2, radius: float) -> int:
	var best := radius
	var result := -1
	for i in range(points.size()):
		var distance := point.distance_to(points[i])
		if distance < best:
			best = distance
			result = i
	return result


static func draw_arrow(canvas: CanvasItem, point: Vector2, direction: Vector2, tint: Color) -> void:
	var axis := direction.normalized()
	var crossbar := axis.orthogonal()
	canvas.draw_circle(point, 14.0, INK, true, -1, true)
	canvas.draw_arc(point, 14, 0, TAU, 32, tint, 1.6, true)
	canvas.draw_line(point - axis * 8, point + axis * 8, tint, 2.5, true)
	for side in [-1.0, 1.0]:
		var tip: Vector2 = point + axis * 8 * side
		var base: Vector2 = tip - axis * 4.5 * side
		canvas.draw_polyline(PackedVector2Array([base + crossbar * 4, tip, base - crossbar * 4]), tint, 2.0, true)


func _draw() -> void:
	if points.size() < 2 or selected >= points.size():
		return
	for i in range(sections.size()):
		var color := GOLD if i == selected else Color("#acffe080")
		draw_polyline(sections[i], color, 2.0 if i == selected else 1.0, true)
	draw_polyline(points, INK, 4, true)
	draw_polyline(points, MINT, 1.8, true)
	for i in range(points.size()):
		draw_circle(points[i], 5.5, INK, true, -1, true)
		draw_circle(points[i], 3.3, MINT, true, -1, true)
	var p := points[selected]
	draw_line(p, radius_handle, INK, 3.5, true)
	draw_line(p, radius_handle, GOLD, 1.5, true)
	draw_circle(p, 8.0, INK, true, -1, true)
	draw_circle(p, 5.5, GOLD, true, -1, true)
	draw_arrow(self, radius_handle, radius_direction, GOLD)
