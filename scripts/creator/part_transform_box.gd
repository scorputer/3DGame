extends Control
## A screen-space outline around the actual projected meshes of one mounted part.
const HANDLES := [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1),
	Vector2(0, -1), Vector2(0, 1), Vector2(-1, 0), Vector2(1, 0)]

var bounds := Rect2()
var partner := Rect2()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func projected_bounds(part: Node3D, camera: Camera3D) -> Rect2:
	var result := Rect2()
	var first := true
	for mesh in part.get_children():
		if not mesh is MeshInstance3D:
			continue
		var box: AABB = mesh.get_aabb()
		for i in range(8):
			var point := camera.unproject_position(mesh.to_global(box.get_endpoint(i)))
			if first:
				result = Rect2(point, Vector2.ZERO)
				first = false
			else:
				result = result.expand(point)
	# Reserve a center target even on very small eyes or thin fins.
	var extent := (result.size + Vector2(12, 12)).max(Vector2(66, 66))
	return Rect2(result.get_center() - extent * 0.5, extent)


func handle_at(point: Vector2, radius: float) -> Vector2:
	var nearest := radius
	var hit := Vector2.ZERO
	for handle: Vector2 in HANDLES:
		var distance := point.distance_to(bounds.get_center() + handle * bounds.size * 0.5)
		if distance <= nearest:
			hit = handle
			nearest = distance
	if hit == Vector2.ZERO and bounds.grow(radius).has_point(point):
		for axis in range(2):
			for side in [-1, 1]:
				var edge: float = bounds.get_center()[axis] + side * bounds.size[axis] * 0.5
				if absf(point[axis] - edge) < nearest:
					nearest = absf(point[axis] - edge)
					hit = Vector2.ZERO
					hit[axis] = side
	return hit


func turn_handle() -> Vector2:
	return Vector2(bounds.get_center().x, bounds.position.y - 25.0)


func screen_axes(part: Node3D, camera: Camera3D) -> Vector2i:
	var directions: Array[Vector2] = []
	var center := camera.unproject_position(part.global_position)
	for axis in range(3):
		var end := part.global_position + part.global_basis[axis].normalized() * 0.3
		directions.append(camera.unproject_position(end) - center)
	var best := -1.0
	var axes := Vector2i(0, 1)
	for horizontal in range(3):
		for vertical in range(3):
			if horizontal == vertical:
				continue
			var score := absf(directions[horizontal].x * directions[vertical].y)
			if score > best:
				best = score
				axes = Vector2i(horizontal, vertical)
	return axes


func _draw() -> void:
	if bounds.size == Vector2.ZERO:
		return
	if partner.has_area():
		draw_rect(partner, Color("#8ce6d591"), false, 1.0, true)
	draw_rect(bounds.grow(1), Color("#153139"), false, 3.0, true)
	draw_rect(bounds, Color("#c5fff1"), false, 1.5, true)
	var turn := turn_handle()
	draw_line(turn + Vector2.DOWN * 6.0, Vector2(turn.x, bounds.position.y), Color("#c5fff1"), 1.5, true)
	draw_circle(turn, 6.0, Color("#153139"))
	draw_arc(turn, 6.0, 0.0, TAU, 28, Color("#c5fff1"), 2.0, true)
	for handle: Vector2 in HANDLES:
		var center := bounds.get_center() + handle * bounds.size * 0.5
		draw_rect(Rect2(center - Vector2(4, 4), Vector2(8, 8)), Color("#e5fff6"))
		draw_rect(Rect2(center - Vector2(4, 4), Vector2(8, 8)), Color("#315757"), false, 1)
