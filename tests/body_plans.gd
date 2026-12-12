extends Node3D
const LAB := preload("res://scenes/creator/creature_sculpting_lab.tscn")
const RIG := preload("res://scenes/creature/creature_rig.tscn")
const Examples := preload("res://resources/creature/creature_examples.gd")
var checks := TestSuiteBase.new()


func _ready() -> void:
	get_window().size = Vector2i(1024, 768)
	call_deferred("_run")


func _tap(button: Button) -> void:
	var point := get_viewport().get_final_transform() * button.get_global_rect().get_center()
	for pressed in [true, false]:
		var input := InputEventScreenTouch.new()
		input.position = point
		input.pressed = pressed
		Input.parse_input_event(input)
		Input.flush_buffered_events()
	await get_tree().process_frame
	await get_tree().process_frame


func _run() -> void:
	var lab := LAB.instantiate()
	add_child(lab)
	for i in range(5):
		await get_tree().process_frame
	var original: String = lab.working_dna.recompute_hash()
	var ids := {}
	for title in lab.palette.CATEGORIES:
		checks.assert_true(lab.palette.CATEGORIES[title].size() == 6, title + " has six choices")
		for id in lab.palette.CATEGORIES[title]:
			ids[id] = true
			var mesh: Node3D = lab.rig._build_sculpted_part({"part_id": id, "side": 1}, lab.rig.torso_mesh.get_active_material(0))
			checks.assert_true(mesh.get_child_count() > 0 and mesh.get_children().all(
				func(child): return child.mesh != null and child.get_aabb().size.is_finite() and child.get_aabb().size.length() > 0.0),
				"Real geometry for " + id)
			mesh.free()
	checks.assert_true(ids.size() == 42 and ids.size() == CreatureDNA.PART_CATALOG.size(), "All 42 catalog entries are reachable")
	for title in Examples.NAMES:
		await _tap(lab.examples.buttons[title])
		var dna: CreatureDNA = lab.working_dna
		checks.assert_true(dna.species_name == title, "Touch loads " + title)
		await _tap(lab.swim_button)
		checks.assert_true(lab.rig.preview_swim and lab.rig.gait_phase > 0.0, title + " plays in the Lab")
		await _tap(lab.swim_button)
		checks.assert_true(not lab.rig.preview_swim and lab.rig.skeleton.transform.is_equal_approx(Transform3D.IDENTITY), title + " returns to the rest pose")
		var restored := CreatureDNA.from_base64_code(dna.to_base64_code())
		checks.assert_true(restored != null and dna.recompute_hash() == restored.recompute_hash(), title + " DNA round trip")
		var rig := RIG.instantiate() as CreatureRig
		rig.active_dna = restored
		add_child(rig)
		rig.set_physics_process(false)
		rig.is_submerged = true
		rig.animate_motion(0.1, Vector3(0,0,2), false)
		var arms := rig._flexible.size()
		if title in ["Octopus", "Moon jelly"]:
			checks.assert_true(arms == (8 if title == "Octopus" else 10), title + " has flexible sockets")
			if arms > 0:
				var material: ShaderMaterial = rig._flexible[0].skin
				var prior: Vector3 = material.get_shader_parameter("flex_motion")
				rig.rotation.y = 0.25
				rig.animate_motion(0.1, Vector3(1,0,2), false)
				var next: Vector3 = material.get_shader_parameter("flex_motion")
				checks.assert_true(next.x != prior.x and next.y > 0.0 and absf(next.z) > 0.0, "Motion and turn change the " + title + " wave")
		if title == "Sea star":
			checks.assert_true(dna.arm_count == 5 and lab._star_controls.visible, "Starts with five arms")
			lab._arm_count.value = 7
			lab._arm_reach.value = 1.1
			var copy := CreatureDNA.from_base64_code(dna.to_base64_code())
			checks.assert_true(copy.arm_count == 7 and is_equal_approx(copy.arm_reach, 1.1), "Radial sliders survive portable DNA")
			for i in range(7):
				var tip: Vector3 = lab.rig.surface_point(0.5, -PI/2 + i * TAU/7)
				var gap: Vector3 = lab.rig.surface_point(0.5, -PI/2 + (i + 0.5) * TAU/7)
				checks.assert_true(tip.slide(Vector3.UP).length() - gap.slide(Vector3.UP).length() > 1.05, "Seven distinct tips")
		if dna.body_plan != "spine":
			var worst := 0.0
			for i in range(32):
				var pt: Vector3 = lab.rig.surface_point((i % 7 + 1) / 8.0, i * TAU / 32.0)
				var uv: Vector2 = lab.rig.surface_coordinates(pt)
				worst = maxf(worst, pt.distance_to(lab.rig.surface_point(uv.x, uv.y)))
			checks.assert_true(worst < 0.001, title + " surface anchors invert across the rim")
		rig.free()
		lab.get_node("StudioCamera").make_current()
	await _tap(lab.examples.restore)
	checks.assert_true(lab.working_dna.recompute_hash() == original, "Original draft restored without losses")
	await _tap(lab.examples.buttons["Sea star"])
	checks.assert_true(lab.working_dna.arm_count == 7, "Edited example retained on switching")
	await _tap(lab.examples.restore)
	await _tap(lab.palette.buttons["Tentacles"])
	checks.assert_true(lab.palette.buttons.has("octo_arm") and not lab.examples.visible, "Tentacle grid opens by touch")
	lab.palette.show_categories()
	for id in ["web_leg", "stilt_leg"]:
		var part := {"part_id": id, "knee_bend": -0.8}
		checks.assert_true(is_equal_approx(CreatureDNA.limb_knee_bend(part), -0.8), "Shaping handles support " + id)
	for shell in lab.palette.CATEGORIES["Shells"]:
		var dna := CreatureDNA.create_default()
		var base := dna.compute_derived_stats()
		dna.parts.append({"part_id": shell})
		var equipped := dna.compute_derived_stats()
		checks.assert_true(equipped.armor > base.armor and equipped.water_speed_mult < base.water_speed_mult, shell + " adds protection and drag")
	lab.queue_free()
	await get_tree().process_frame
	for failure in checks.failures:
		printerr(failure)
	print("=== BODY PLANS: %d passed, %d failed ===" % [checks.passed, checks.failed])
	get_tree().quit(int(checks.failed > 0))
