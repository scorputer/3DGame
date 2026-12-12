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
	_tail_checks(rig, checks)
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


func _tail_checks(rig: CreatureRig, checks: TestSuiteBase) -> void:
	var dna := CreatureDNA.create_default()
	dna.parts.append({"part_id": "limb", "surface_t": 0.35, "surface_angle": -0.7})
	var legacy_index := dna.parts.size()
	dna.parts.append({"part_id": "limb", "bone_name": "spine_1", "offset": [0.1, -0.1, -0.15]})
	dna.parts.append({"part_id": "limb", "surface_t": 0.72, "surface_angle": -0.7})
	var rear_index := dna.parts.size()
	dna.parts.append({"part_id": "fin", "surface_t": 0.96, "surface_angle": 0.8})
	var before := dna.recompute_hash()
	var collider := rig.get_node("CollisionShape3D") as CollisionShape3D
	var old_shape := collider.shape
	var movement_speed := rig.move_speed
	rig.apply_dna(dna)
	checks.assert_true(is_equal_approx(rig._tail_start, 0.72), "Tail starts at the rearmost actual leg, not the fin")
	var rear := rig.skeleton.get_node("PartAttach_%d_fin" % rear_index).get_child(0) as Node3D
	var rest := rear.position
	var amplitude := 0.0
	var swing := 0.0
	for tick in range(45):
		rig.animate_motion(1.0 / 60.0, Vector3.BACK * 2.0, false)
		amplitude = maxf(amplitude, rig._tail_amplitude)
		swing = maxf(swing, absf(rear.position.x - rest.x))
	var skin := rig.torso_mesh.get_surface_override_material(0) as ShaderMaterial
	checks.assert_true(amplitude > 0.02 and amplitude <= CreatureRig.TAIL_MAX_SWAY and swing > 0.01,
			"Live gait drives a bounded wave and carries the rear fin")
	checks.assert_true(is_equal_approx(float(skin.get_shader_parameter("tail_start")), 0.72)
			and is_equal_approx(float(skin.get_shader_parameter("tail_amplitude")), rig._tail_amplitude),
			"Torso shader receives the same anchor and effort as rear attachments")
	checks.assert_true(rig._tail_offset(0.4, PI / 2.0, amplitude) == 0.0
			and absf(rig._tail_offset(0.73, PI / 2.0, amplitude)) < amplitude * 0.01,
			"Wave is zero in front and grows smoothly behind the anchor")
	for tick in range(45):
		rig.animate_motion(1.0 / 60.0, Vector3.ZERO, false)
	checks.assert_true(rear.position.is_equal_approx(rest) and rig._tail_amplitude == 0.0, "Tail eases back to rest")
	checks.assert_true(dna.recompute_hash() == before and collider.shape == old_shape and rig.move_speed == movement_speed,
			"Tail gait leaves DNA, collider and movement speed unchanged")
	dna.parts[legacy_index].bone_name = "spine_%d" % (dna.spine_segment_count - 1)
	rig.apply_dna(dna)
	var legacy_bone := rig.get_spine_joint_local_pos(dna.spine_segment_count - 1)
	var legacy_t := rig.surface_coordinates(legacy_bone + Vector3(0.0, 0.0, -0.15)).x
	checks.assert_true(is_equal_approx(rig._tail_start, legacy_t), "Legacy leg includes its longitudinal mount offset")
	rig.apply_dna(CreatureDNA.create_default())
	checks.assert_true(is_equal_approx(rig._tail_start, CreatureRig.LEGLESS_TAIL_START), "Legless rig uses the rear torso taper")
	var preview := preload("res://scenes/creature/creature_rig.tscn").instantiate() as CreatureRig
	preview.preview_mode = true
	preview.active_dna = dna.duplicate(true)
	add_child(preview)
	preview.animate_motion(1.0 / 60.0, Vector3.BACK * 2.0, false)
	checks.assert_true(preview._tail_amplitude == 0.0 and preview._tail_start == 1.0
			and preview.torso_mesh.has_node("SculptRaycastBody"), "Editor stays undeformed and retains picking")
	preview.queue_free()
