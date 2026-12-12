extends RefCounted
## Fit authored anatomy in camera space. Rest-pose samples keep breathing and strokes
## from pumping the zoom. Recalculate only after an edit, orbit, resize or zoom.
var samples := PackedVector3Array()
var _last_basis := Basis()
var _last_slopes := Vector2.ZERO
var _last_distance := -1.0
var _result := Vector3.ZERO


func rebuild(rig: CreatureRig) -> void:
	samples.clear()
	_last_distance = -1.0
	var sectors := rig.active_dna.arm_count * 4 if rig.active_dna.body_plan == "star" else 8
	for ring in range(17):
		for sector in range(sectors):
			samples.append(rig.surface_point(ring / 16.0, TAU * sector / sectors))
	for socket in rig.skeleton.get_children():
		if not socket is BoneAttachment3D and not socket.has_meta("surface_part"):
			continue
		var attachment: Transform3D = socket.transform
		if socket is BoneAttachment3D:
			attachment = rig.skeleton.get_bone_global_rest(rig.skeleton.find_bone(socket.bone_name))
		var mount := socket.get_child(0) as Node3D
		for mesh in mount.get_children():
			if mesh is MeshInstance3D:
				var pose: Transform3D = attachment * mount.transform * mesh.transform
				var bounds: AABB = mesh.get_aabb()
				for corner in range(8):
					samples.append(pose * bounds.get_endpoint(corner))


func camera_position(view_basis: Basis, slopes: Vector2, distance: float) -> Vector3:
	if _last_basis.is_equal_approx(view_basis) and _last_slopes.is_equal_approx(slopes) and is_equal_approx(distance, _last_distance):
		return _result
	_last_basis = view_basis
	_last_slopes = slopes
	_last_distance = distance
	# A point nearer the lens needs more room. Solve for the intersection of
	# all horizontal and vertical view cones before choosing the optical center.
	var lower := Vector2(-INF, -INF)
	var upper := Vector2(INF, INF)
	var points := Transform3D(view_basis.inverse(), Vector3.ZERO) * samples
	for point in points:
		var xy := Vector2(point.x, point.y)
		lower = lower.max(xy + slopes * point.z)
		upper = upper.min(xy - slopes * point.z)
	var required := (lower - upper) / (2.0 * slopes)
	var depth := maxf(distance, maxf(required.x, required.y))
	var aim := (lower + upper) * 0.5
	# Center the projected silhouette even when the subject lies obliquely to the lens.
	for iteration in range(3):
		var lo := Vector2(INF, INF)
		var hi := Vector2(-INF, -INF)
		var near_depth := INF
		for point in points:
			var eye_depth := maxf(0.001, depth - point.z)
			near_depth = minf(near_depth, eye_depth)
			var projected := (Vector2(point.x, point.y) - aim) / eye_depth
			lo = lo.min(projected)
			hi = hi.max(projected)
		aim += (lo + hi) * 0.5 * near_depth
	_result = view_basis * Vector3(aim.x, aim.y, depth)
	return _result


static func slopes_for(camera: Camera3D, safe_fraction: Vector2) -> Vector2:
	var size := camera.get_viewport().get_visible_rect().size
	var tangent := tan(deg_to_rad(camera.fov * 0.5))
	return safe_fraction * tangent * Vector2(size.x / maxf(size.y, 1.0), 1.0)
