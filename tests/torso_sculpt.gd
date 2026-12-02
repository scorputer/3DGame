extends Node
## Exercise real viewport gestures, then spawn and reload the exact sculpted DNA.
const LAB := preload("res://scenes/creator/creature_sculpting_lab.tscn")
var checks := TestSuiteBase.new()
var lab
var camera: Camera3D
var _designed := {}


func _ready() -> void:
	call_deferred("_run")


func _frames(n := 3) -> void:
	for i in range(n):
		await get_tree().physics_frame


func _press(point: Vector2, down: bool, touch := true, cancel := false, finger := 2) -> void:
	if touch:
		var event := InputEventScreenTouch.new()
		event.index = finger
		event.position = point
		event.pressed = down
		event.canceled = cancel
		get_viewport().push_input(event, true)
	else:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = point
		event.pressed = down
		get_viewport().push_input(event, true)


func _move(start: Vector2, end: Vector2, touch: bool) -> void:
	if touch:
		var event := InputEventScreenDrag.new()
		event.index = 2
		event.position = end
		event.relative = end - start
		get_viewport().push_input(event, true)
	else:
		var event := InputEventMouseMotion.new()
		event.button_mask = MOUSE_BUTTON_MASK_LEFT
		event.position = end
		event.relative = end - start
		get_viewport().push_input(event, true)


func _drag(start: Vector2, delta: Vector2, touch := true, canceled := false) -> void:
	_press(start, true, touch)
	_move(start, start + delta, touch)
	await _frames()
	_press(start + delta, false, touch, canceled)
	await _frames()


func _bare_skin() -> Vector2:
	for t in [0.57, 0.42, 0.72, 0.26, 0.85]:
		for angle in [0.55, 0.95, 1.3, -0.12]:
			var pt := camera.unproject_position(lab.rig.to_global(lab.rig.surface_point(t, angle)))
			if lab._pick_part(pt) < 0 and not lab._raycast_layer(pt, 32768).is_empty():
				return pt
	return Vector2.ZERO


func _body_edits() -> void:
	var dna: CreatureDNA = lab.working_dna
	var hit := _bare_skin()
	checks.assert_true(not lab._spine.visible and hit != Vector2.ZERO, "Fresh Lab shows unadorned skin")
	_press(hit, true, false)
	_press(hit, false, false)
	await _frames()
	checks.assert_true(lab._spine.visible and lab._spine.points.size() == dna.spine_segment_count, "Clicking skin exposes every segment")
	var center: Vector2 = lab._spine.points[1]
	var t := 1.0 / (dna.spine_segment_count - 1)
	var initial: Vector3 = lab.rig._sample_spine_center(t)
	var delta := Vector2(18, -32)
	_press(center, true)
	_move(center, center + delta, true)
	await _frames()
	var projected := camera.unproject_position(lab.rig.to_global(lab.rig._sample_spine_center(t)))
	checks.assert_true(projected.distance_to(center + delta) < 1.0, "Selected dot stays under the finger while the segment bends")
	_press(center + delta, false)
	await _frames()
	checks.assert_true(initial.distance_to(lab.rig._sample_spine_center(t)) > 0.1, "Lifting the finger commits the bend")
	checks.assert_true(dna.segment_offset(0).is_zero_approx() and dna.segment_offset(2).is_zero_approx(), "Adjacent control points keep their authored positions")
	var thickness: Vector2 = lab._spine.radius_handle
	var axis: Vector2 = lab._spine.radius_direction
	var before := dna.get_segment_radius_mult(t)
	await _drag(thickness, axis * 25, false)
	var wider := dna.get_segment_radius_mult(t)
	checks.assert_true(wider > before + 0.1 and dna.get_segment_radius_mult(0.0) == 1.0, "Mouse arrow expands just the selected station")
	await _drag(lab._spine.radius_handle, -lab._spine.radius_direction * 12)
	checks.assert_true(dna.get_segment_radius_mult(t) < wider, "Inward touch shrinks the same station")
	var saved_hash := dna.recompute_hash()
	await _drag(lab._spine.points[1], Vector2(-21, 22), true, true)
	checks.assert_eq(dna.recompute_hash(), saved_hash, "A canceled bend restores the entire prior spine")
	var start: Vector2 = lab._spine.radius_handle
	_press(start, true)
	_move(start, start + lab._spine.radius_direction * 17, true)
	await _frames()
	var pending_radius := dna.get_segment_radius_mult(t)
	_press(start + Vector2(48, 5), true, true, false, 7)
	_press(start + Vector2(48, 5), false, true, false, 7)
	checks.assert_true(lab._gesture == "thickness" and is_equal_approx(dna.get_segment_radius_mult(t), pending_radius), "An extra finger leaves the active thickness gesture intact")
	_press(start, false, true, true)
	await _frames()
	checks.assert_eq(dna.recompute_hash(), saved_hash, "Canceling the owning touch restores the pre-drag radius")
	var other_start: Vector2 = lab._spine.points[2]
	await _drag(other_start, Vector2(-22, 19), false)
	checks.assert_eq(lab._selected_joint_idx, 2, "Dragging another dot selects it without a preliminary click")
	checks.assert_true(dna.segment_offset(2).y < 0.0 and dna.segment_offset(1).y > 0.0, "Two independently dragged segments form an S bend")
	var mount: Node3D = lab._part_mount(dna.parts.size() - 1)
	var socket: Vector3 = lab.rig.surface_point(t, 0.42)
	checks.assert_true(mount.position.distance_to(socket) < 0.001, "Surface-mounted fin follows both the curved center and new radius")
	checks.assert_true(lab.rig.surface_coordinates(socket).distance_to(Vector2(t, 0.42)) < 0.035, "Picking finds the same station on a longitudinally moved ring")
	_designed = dna.to_dict()
	var old_radius := dna.get_segment_radius_mult(t)
	var extent := dna.spine_offset(t)
	lab.joints_slider.value = 7
	await _frames()
	checks.assert_true(dna.spine_offset(t).distance_to(extent) < 0.001 and absf(dna.get_segment_radius_mult(t) - old_radius) < 0.001, "Changing the count resamples the existing silhouette")
	lab.joints_slider.value = 24
	await _frames()
	var visited := {}
	for i in range(24):
		lab._step_joint(1)
		visited[lab._spine.selected] = true
	checks.assert_true(visited.size() == 24 and lab._spine.points.size() == 24, "All 24 stations can be selected in the inspector")
	lab.joints_slider.value = 2
	await _frames()
	checks.assert_eq(lab._spine.points.size(), 2, "The two-station torso remains editable")
	# Restore the authored four-station example through the ordinary DNA import.
	var imported: CreatureDNA = CreatureDNA.from_dict(_designed)
	lab.dna_code_input.text = imported.to_base64_code()
	lab._on_import_code_pressed()
	await _frames()
	checks.assert_true(not lab._spine.visible and lab.joints_slider.value == 4, "Import resets selection and shows the correct station count")



func _persist() -> void:
	var dna: CreatureDNA = lab.working_dna
	var slot := WorldSaveManager.create_world("Sculpt %d" % Time.get_ticks_usec(), "res://resources/ecology/sanctuary_diversity.tres", 9271, false, "ocean")
	var path := DNAStorage.save_dna_json(dna)
	var disk := DNAStorage.load_dna_json(path)
	checks.assert_eq(disk.genome_hash, dna.genome_hash, "Portable JSON round trip keeps the bent genome hash")
	var sample: Vector3 = lab.rig.surface_point(1.0 / 3.0, 0.42)
	get_tree().current_scene = lab
	lab._on_spawn_world_pressed()
	await get_tree().scene_changed
	var world := get_tree().current_scene
	var player := world.get_node("Players/1") as CreatureRig
	checks.assert_true(player.surface_point(1.0 / 3.0, 0.42).distance_to(sample) < 0.001, "Apply and spawn builds the sculpted torso in the ocean")
	world._on_save_pressed()
	WorldSaveManager.load_world(slot)
	var saved := CreatureDNA.from_dict(WorldSaveManager.load_player_state("peer_1").dna)
	checks.assert_eq(saved.genome_hash, disk.genome_hash, "World save preserves the same edits")
	world.queue_free()
	await _frames()


func _run() -> void:
	# A clean 1.0.9 genome has no offsets field; its hash must remain stable.
	var old := CreatureDNA.create_default()
	old.parts.append({"part_id":"thermal_pit","surface_t":0.3,"surface_angle":0.2})
	checks.assert_eq(old.recompute_hash(), "c1bd13a7203f0c0987d21e36439edbd27c14d0ce7591a04948faa5ed7edbaf2d", "Neutral spines retain the shipped DNA hash")
	var malformed := CreatureDNA.from_dict({"segment_offsets": [[1, {}, 0], [0.1, -0.1, 100], [0, 0, -100]]})
	checks.assert_eq(malformed.segment_offset(0), Vector3.ZERO, "A malformed coordinate imports as a neutral segment")
	var ordered := true
	for i in range(1, malformed.spine_segment_count):
		ordered = ordered and 1.0 / (malformed.spine_segment_count - 1) > malformed.segment_offset(i).z - malformed.segment_offset(i - 1).z
	checks.assert_true(ordered, "Extreme longitudinal imports keep the spine in order")
	var dna := CreatureDNA.create_default()
	dna.parts.append({"part_id":"fin", "surface_t":1.0/3.0, "surface_angle":0.42, "side":1})
	DNAStorage.active_player_dna = dna
	lab = LAB.instantiate()
	get_tree().root.add_child(lab)
	await _frames(5)
	camera = lab.get_node("StudioCamera")
	await _body_edits()
	await _persist()
	await TestSuiteBase.drain_audio(get_tree())
	for error in checks.failures:
		printerr(error)
	print("=== TORSO SCULPT: %d passed, %d failed ===" % [checks.passed, checks.failed])
	get_tree().quit(int(checks.failed > 0))
