extends Node3D
## Exercise actual physics, DNA swaps, and foot articulation in a controlled world.

func _ready() -> void:
	var floor_body := StaticBody3D.new()
	var floor_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(100, 1, 100)
	floor_shape.shape = box
	floor_body.position.y = -0.5
	floor_body.add_child(floor_shape)
	add_child(floor_body)
	var rig := preload("res://scenes/creature/creature_rig.tscn").instantiate() as CreatureRig
	rig.water_level_y = -10.0
	rig.active_dna = CreatureDNA.create_default()
	rig.active_dna.parts.append({"part_id": "limb", "surface_t": 0.42, "side": 1, "surface_angle": -0.7})
	rig.position.y = 1.0
	add_child(rig)
	await _ticks(90)
	var leg: Node3D = rig.moving_parts.back().node
	var toe := leg.get_child(5) as MeshInstance3D
	var checks := TestSuiteBase.new()
	checks.assert_true(rig.is_on_floor(), "Creature settles on the floor")
	checks.assert_true(absf(toe.global_position.y - 0.032) < 0.045, "Resting foot touches floor")
	var skin := toe.material_override as ShaderMaterial
	checks.assert_true(skin.shader == (rig.torso_mesh.get_surface_override_material(0) as ShaderMaterial).shader, "Toe inherits skin shader")
	Input.action_press("move_forward")
	var low := INF
	var high := -INF
	for tick in range(60):
		await _ticks(1)
		low = minf(low, toe.global_position.y)
		high = maxf(high, toe.global_position.y)
	Input.action_release("move_forward")
	checks.assert_gt(high - low, 0.08, "Feet lift on recovery and lower on landing")
	var changed_dna := rig.active_dna.duplicate(true) as CreatureDNA
	changed_dna.apply_skin_defaults("chitin")
	rig.apply_dna(changed_dna)
	var new_foot: MeshInstance3D = rig.moving_parts.back().node.get_child(5)
	var changed_skin := new_foot.material_override as ShaderMaterial
	checks.assert_eq(changed_skin.get_shader_parameter("skin_mode"), 2, "Skin swap reaches existing limb")
	rig.apply_dna(CreatureDNA.create_default())
	await _ticks(60)
	checks.assert_true(absf(rig.skeleton.position.y + rig.belly_clearance) < 0.04, "Legless belly rests on ground")
	rig.water_level_y = 4.0
	await _ticks(300)
	var depth := rig.water_level_y - rig.to_global(rig._sample_spine_center(0.5)).y
	checks.assert_true(absf(depth - 0.28) < 0.06, "Torso settles below the waterline")
	# Start with the same vertical impulse that a geyser applies to a player.
	var geyser := HydrothermalGeyser.new()
	rig.velocity += geyser.launch_impulse
	geyser.free()
	var peak := rig.position.y
	for tick in range(180):
		await _ticks(1)
		peak = maxf(peak, rig.position.y)
	checks.assert_gt(peak, rig.water_level_y, "Geyser launches the creature above water")
	checks.assert_true(rig.is_submerged, "Creature returns to swimming after launch")
	await _turn_checks(rig, checks)
	for failure in checks.failures:
		printerr(failure)
	print("=== MOTION SUMMARY: %d passed, %d failed ===" % [checks.passed, checks.failed])
	get_tree().quit(1 if checks.failed else 0)


func _ticks(count: int) -> void:
	for tick in range(count):
		await get_tree().physics_frame

func _turn_checks(rig: CreatureRig, checks: TestSuiteBase) -> void:
	rig.set_physics_process(false)
	rig.position = Vector3.ZERO
	rig.rotation = Vector3.ZERO
	rig.is_submerged = false
	var cadences: Array[float] = []
	for size in [0.6, 1.6]:
		var dna := CreatureDNA.create_default()
		for side in [-1, 1]:
			dna.parts.append({"part_id": "limb", "surface_t": 0.42, "scale": size,
				"side": side, "surface_angle": -0.6 if side == 1 else PI + 0.6})
		rig.apply_dna(dna)
		rig.gait_phase = 0.0
		rig.previous_yaw = rig.global_rotation.y
		rig.animate_motion(1.0 / 60.0, Vector3.BACK, true)
		cadences.append(rig.gait_phase)
		for direction in [-1, 1]:
			var inside_ticks := 0
			var outside_ticks := 0
			var maximum_slide := 0.0
			var furthest := 0.0
			for tick in range(420):
				rig.rotation.y += direction * 3.0 / 60.0
				rig.animate_motion(1.0 / 60.0, Vector3.ZERO, true)
				for part in rig.moving_parts:
					if part.kind != "limb":
						continue
					var toe: Node3D = part.node.get_child(5)
					if part.planted:
						if part.side == direction:
							inside_ticks += 1
						else:
							outside_ticks += 1
						if part.get("old_anchor", Vector3.INF) != part.anchor:
							part.first_toe = toe.global_position
						else:
							furthest = maxf(furthest, toe.global_position.distance_to(part.first_toe))
							maximum_slide = maxf(maximum_slide, toe.global_position.distance_to(part.old_toe))
						part.old_anchor = part.anchor
					else:
						part.old_anchor = Vector3.INF
					part.old_toe = toe.global_position
			print("Turn ", size, " ", direction, " peak per frame ", maximum_slide, " stance drift ", furthest)
			checks.assert_true(furthest < 0.005, "Toe holds within 5 mm across the entire stance")
			checks.assert_gt(float(inside_ticks - outside_ticks), 20.0, "Inside leg supports more of a turn at scale %s, direction %s" % [size, direction])
			checks.assert_true(maximum_slide < 0.005, "Planted toe frame drift stays below 5 mm (measured %.3f)" % maximum_slide)
	checks.assert_gt(cadences[0], cadences[1], "Short legs take quicker steps at the same travel speed")
	rig.is_submerged = true
	rig.animate_motion(1.0 / 60.0, Vector3.BACK, false)
	var stroke_start := rig.water_stroke
	for i in range(30):
		rig.animate_motion(1.0 / 60.0, Vector3.BACK, false)
	checks.assert_true(stroke_start < 0.1 and rig.water_stroke > 0.99, "Fin stroke ramps into swimming")
	rig.animate_motion(1.0 / 60.0, Vector3.BACK, true)
	checks.assert_true(rig.water_stroke > 0.8, "Fins finish their stroke across first ground contact")
