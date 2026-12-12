extends RefCounted
## A bounded local detour for the direct-travel controller. Sweep a body-sized
## probe at swimming height. Search both flanks of the obstruction, keeping the
## original destination and depth. Only run on a new order or a stalled route.
var _query := PhysicsShapeQueryParameters3D.new()
var _space: PhysicsDirectSpaceState3D


func _clearance(a: Vector3, b: Vector3) -> float:
	if a.is_equal_approx(b):
		return 1.0
	_query.transform = Transform3D(Basis.IDENTITY, a)
	_query.motion = b - a
	return _space.cast_motion(_query)[0]


func plan(rig: CreatureRig, ground: Vector3) -> Array[Vector3]:
	var scale := rig.body_size
	var start := rig.global_position + Vector3.UP * (0.57 * scale)
	var goal := ground + Vector3.UP * (0.57 * scale)
	if rig.ocean_life:
		var seed_value := int(WorldSaveManager.active_world_meta.get("seed", 0))
		goal.y = start.y + OceanWater.bed(goal.x, goal.z, seed_value) - OceanWater.bed(start.x, start.z, seed_value)
	elif rig.is_submerged:
		goal.y = maxf(goal.y, start.y)
	var distance := (goal - start).slide(Vector3.UP).length()
	if distance < 0.25 * scale:
		return []
	var sphere := SphereShape3D.new()
	sphere.radius = scale * 0.51
	_query.shape = sphere
	_query.collision_mask = 1
	var skip: Array[RID] = [rig.get_rid()]
	for animal in rig.get_tree().get_nodes_in_group("shore_animals") + rig.get_tree().get_nodes_in_group("player_creatures"):
		if animal != rig:
			skip.append(animal.get_rid())
	_query.exclude = skip
	_space = rig.get_world_3d().direct_space_state
	var near := _clearance(start, goal)
	if near >= 0.999:
		return []
	var far := 1.0 - _clearance(goal, start)
	# Stand off from corners far enough to accommodate turning inertia.
	var pad := 0.84 * scale / distance
	var first := start.lerp(goal, maxf(0.0, near - pad))
	var last := start.lerp(goal, minf(1.0, maxf(far, near) + pad))
	var lateral := (goal - start).cross(Vector3.UP).normalized()
	for step in range(1, 13):
		for sign_dir in [1.0, -1.0]:
			var side := lateral * (0.52 * step * scale * float(sign_dir))
			var a := first + side
			var b := last + side
			if _clearance(start, a) < 0.999 or _clearance(a, b) < 0.999 or _clearance(b, goal) < 0.999:
				continue
			# Verify a little more clearance along the flank. The live body
			# turns as it travels and can be longer than the probe is wide.
			var margin := lateral * (0.32 * scale * float(sign_dir))
			if _clearance(a - margin, b - margin) < 0.999:
				continue
			return [a, b]
	return []
