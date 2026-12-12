extends Node
## Exercise the skin menu, compare creature renders and export the preset matrix.

var output_dir: String

@onready var _lab: Node3D = $CreatureSculptingLab

var _passed: int = 0
var _failed: int = 0


func _ready() -> void:
	var root := OS.get_environment("LUCA_QA_OUTPUT")
	if root.is_empty():
		root = ProjectSettings.globalize_path("user://qa_screenshots")
	output_dir = root.path_join("creator_matrix")
	if DirAccess.make_dir_recursive_absolute(output_dir) != OK:
		printerr("[VisualQA FAIL] Cannot create ", output_dir)
		get_tree().quit(1)
		return
	call_deferred("_run_visual_controls_suite")


func _wait_frames(n: int = 3) -> void:
	for _i in range(n):
		await RenderingServer.frame_post_draw


func _capture() -> Image:
	# Exclude changing UI text and focus highlights from the render comparison.
	var overlay := _lab.get_node("CanvasLayer") as CanvasLayer
	overlay.hide()
	await _wait_frames(3)
	var image := get_viewport().get_texture().get_image()
	overlay.show()
	return image


func _save(image: Image, filename: String) -> void:
	if image == null or image.is_empty() or image.save_png(output_dir.path_join(filename)) != OK:
		_failed += 1
		printerr("[VisualQA FAIL] Missing capture: ", filename)


func _press_key(key: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.pressed = pressed
		get_viewport().push_input(event, true)


func _choose_chitin() -> void:
	# Exercise the same focused button and menu keyboard events as a player.
	var option := _lab.skin_option as OptionButton
	_lab.skin_option.get_parent().get_node("BodyControls").button_pressed = true
	await get_tree().process_frame
	option.grab_focus()
	_press_key(KEY_ENTER)
	await get_tree().process_frame
	var menu := option.get_popup()
	if menu.visible:
		# Route keys through the root viewport so the embedded popup gets window input.
		for _step in range(option.item_count):
			var focused := menu.get_focused_item()
			if focused >= 0 and option.get_item_metadata(focused) == "chitin":
				break
			_press_key(KEY_DOWN)
		_press_key(KEY_ENTER)
		await get_tree().process_frame
	if menu.visible or option.get_item_metadata(option.selected) != "chitin" or _lab.working_dna.skin_archetype != "chitin":
		_failed += 1
		printerr("[VisualQA FAIL] Selecting Chitin through the skin menu did not update DNA")
	else:
		_passed += 1
		print("[VisualQA PASS] Skin menu selection updated DNA to Chitin")


func _pixel_diff_ratio(a: Image, b: Image) -> float:
	if a == null or b == null or a.is_empty() or b.is_empty() or a.get_size() != b.get_size():
		return -1.0
	var w := a.get_width()
	var h := a.get_height()
	var changed := 0
	var sampled := 0
	for y in range(0, h, 4):
		for x in range(0, w, 4):
			sampled += 1
			var ca := a.get_pixel(x, y)
			var cb := b.get_pixel(x, y)
			var delta := absf(ca.r - cb.r) + absf(ca.g - cb.g) + absf(ca.b - cb.b)
			if delta > 0.04:
				changed += 1
	return float(changed) / maxf(1.0, float(sampled))


func _assert_visual_change(label: String, img_before: Image, img_after: Image, min_ratio: float = 0.002) -> void:
	var ratio := _pixel_diff_ratio(img_before, img_after)
	if ratio >= min_ratio:
		_passed += 1
		print("[VisualQA PASS] %s -> %.2f%% pixels changed" % [label, ratio * 100.0])
	else:
		_failed += 1
		printerr("[VisualQA FAIL] %s -> only %.4f%% pixels changed (min %.2f%%)" % [label, ratio * 100.0, min_ratio * 100.0])


func _run_visual_controls_suite() -> void:
	print("=== LUCA Visual Controls & Variety Matrix QA ===")
	await _wait_frames(6)

	if _lab == null or not ("working_dna" in _lab) or not ("skin_option" in _lab) or _lab.working_dna == null or _lab.skin_option == null:
		printerr("[VisualQA FATAL] CreatureSculptingLab did not initialize cleanly (lab=%s)" % str(_lab))
		get_tree().quit(1)
		return

	for kind in _lab.palette.portraits:
		var portrait: Image = _lab.palette.portraits[kind].get_image()
		if portrait == null or portrait.get_used_rect().get_area() < 250:
			_failed += 1
			printerr("[VisualQA FAIL] Empty portrait for ", kind)
		else:
			_passed += 1
	_save(get_viewport().get_texture().get_image(), "palette_categories.png")
	for species in _lab.examples.buttons:
		_lab.examples.choose(species)
		await _wait_frames(3)
		_save(get_viewport().get_texture().get_image(), "example_" + species.to_lower().replace(" ", "_") + ".png")
	_lab.examples.choose("")
	for category in _lab.palette.CATEGORIES:
		_lab.palette.open_category(category)
		await _wait_frames(3)
		_save(get_viewport().get_texture().get_image(), "parts_" + category.to_lower() + ".png")
	if "--parts-only" in OS.get_cmdline_user_args():
		print("=== PART PORTRAITS: %d passed, %d failed ===" % [_passed, _failed])
		get_tree().quit(int(_failed > 0))
		return
	_lab.palette.show_skins()
	await _wait_frames(4)
	_save(get_viewport().get_texture().get_image(), "skin_palette.png")
	_lab.palette.open_category("Movement")
	await _wait_frames(4)
	_save(get_viewport().get_texture().get_image(), "palette_options.png")
	_lab.palette.choose("paddle_fin")
	await _wait_frames()
	_save(get_viewport().get_texture().get_image(), "paddle_fin.png")
	_assert_visual_change("Paddle blade has a distinct portrait",
		_lab.palette.portraits["fin"].get_image(), _lab.palette.portraits["paddle_fin"].get_image(), 0.03)
	_lab.palette.show_categories()
	var base_img := await _capture()
	_save(base_img, "00_baseline_scales.png")

	# 1. Test Skin PBR Archetype Control (Scales -> Chitin -> Biolum)
	var scaled_limb: Image = _lab.palette.portraits["limb"].get_image()
	await _choose_chitin()
	var chitin_img := await _capture()
	var chitin_limb: Image = _lab.palette.portraits["limb"].get_image()
	_assert_visual_change("Limb tile inherits selected chitin", scaled_limb, chitin_limb, 0.01)
	_save(chitin_img, "chitin_after_input.png")
	_assert_visual_change("Control: Skin Archetype (Scales -> Chitin)", base_img, chitin_img, 0.005)

	_lab._on_skin_selected(3) # Biolum
	var biolum_img := await _capture()
	_assert_visual_change("Control: Skin Archetype (Chitin -> Biolum)", chitin_img, biolum_img, 0.005)

	# 2. Test Spine Length Control
	_lab._on_length_changed(2.0)
	var len_img := await _capture()
	_assert_visual_change("Control: Spine Length (1.0x -> 2.0x)", biolum_img, len_img, 0.003)

	# 3. Test Spine Arch Curvature Control
	_lab._on_arch_changed(0.35)
	var arch_img := await _capture()
	_assert_visual_change("Control: Spine Arch (0.0 -> +0.35)", len_img, arch_img, 0.002)

	# 4. Test Body Girth / Segment Size Control
	_lab._on_girth_changed(1.8)
	var girth_img := await _capture()
	_assert_visual_change("Control: Body Girth (1.0x -> 1.8x)", arch_img, girth_img, 0.004)

	# 5. Test Spine Joints Control (4 -> 16 joints) & Part Attachment
	_lab._on_joints_changed(16.0)
	_lab.place_surface("limb", _lab.rig.surface_point(0.42, -0.3))
	_lab.place_surface("plate", _lab.rig.surface_point(0.67, PI / 2))
	var parts_img := await _capture()
	_assert_visual_change("Control: 16 Joints + Limb & Dorsal Plate Attach", girth_img, parts_img, 0.003)

	# 6. Variety Matrix: Render 4 distinct archetypes & joint counts for visual inspection
	var presets := [
		{"file": "01_mucous_tadpole_3seg.png", "skin": 0, "segs": 3, "len": 0.7, "arch": 0.05, "girth": 1.35, "radii": [1.5, 0.9, 0.4]},
		{"file": "02_scales_swimmer_8seg.png", "skin": 1, "segs": 8, "len": 1.4, "arch": 0.12, "girth": 1.0, "radii": []},
		{"file": "03_chitin_armored_16seg.png", "skin": 2, "segs": 16, "len": 1.9, "arch": 0.22, "girth": 1.4, "radii": []},
		{"file": "04_biolum_serpent_24seg.png", "skin": 3, "segs": 24, "len": 2.4, "arch": -0.25, "girth": 0.75, "radii": []},
		{"file": "05_feathers_glider_10seg.png", "skin": 4, "segs": 10, "len": 1.5, "arch": 0.18, "girth": 1.1, "radii": []},
	]
	for p in presets:
		_lab._on_skin_selected(int(p.get("skin", 1)))
		_lab._on_joints_changed(float(p.get("segs", 6)))
		_lab.working_dna.segment_radii = p.get("radii", [])
		_lab._on_length_changed(float(p.get("len", 1.0)))
		_lab._on_arch_changed(float(p.get("arch", 0.0)))
		_lab._on_girth_changed(float(p.get("girth", 1.0)))
		var shot := await _capture()
		_save(shot, str(p["file"]))

	await _stress_surface_placements()
	print("=== VISUAL CONTROLS QA SUMMARY: %d passed, %d failed ===" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)


func _stress_surface_placements() -> void:
	var dna: CreatureDNA = _lab.working_dna
	dna.parts.clear()
	dna.spine_segment_count = 12
	dna.spine_length_scale = 1.4
	dna.spine_arch = 0.18
	dna.segment_radii = []
	# Three longitudinal stations per part class, on both sides of the body.
	var catalog := CreatureDNA.PART_CATALOG.keys()
	for station in range(18):
		var angle := -0.4 + 0.28 * (station % 6)
		for side in [1, -1]:
			dna.parts.append({
				"part_id": catalog[station % catalog.size()],
				"surface_t": 0.12 + station * 0.043,
				"surface_angle": angle if side == 1 else PI - angle,
				"placement": station + 1, "side": side,
				"scale": [0.45, 1.0, 1.8][station / 6],
			})
	var rig: CreatureRig = _lab.rig
	for skin in CreatureDNA.SKIN_CATALOG:
		dna.apply_skin_defaults(skin)
		for girth: float in [0.4, 1.0, 2.2]:
			dna.body_girth_scale = girth
			rig.apply_dna(dna)
			await get_tree().physics_frame
			await get_tree().physics_frame
			var origins: Array[Vector3] = []
			var valid := true
			for i in range(dna.parts.size()):
				var part: Dictionary = dna.parts[i]
				var socket := rig.skeleton.get_node("PartAttach_%d_%s" % [i, part.part_id]).get_child(0) as Node3D
				origins.append(rig.to_local(socket.global_position))
				var contact := rig.surface_point(part.surface_t, part.surface_angle)
				valid = valid and origins[i].distance_to(contact) < 0.002
				if part.part_id == "eye":
					# Cast against the actual triangle mesh. The pupil center must
					# sit in front of the skin at the same longitudinal position.
					var pupil := socket.get_child(1) as MeshInstance3D
					var eye := rig.to_local(pupil.global_position)
					var radial := eye - rig._sample_spine_center(rig.surface_coordinates(eye).x)
					radial.z = 0
					var ray := PhysicsRayQueryParameters3D.create(rig.to_global(eye + radial.normalized() * 3), rig.to_global(eye - radial.normalized() * 2), 32768)
					var hit := rig.get_world_3d().direct_space_state.intersect_ray(ray)
					valid = valid and not hit.is_empty()
					if not hit.is_empty():
						valid = valid and (eye - rig.to_local(hit.position)).dot(radial.normalized()) > 0
			var shot := await _capture()
			for i in range(dna.parts.size()):
				var socket := rig.skeleton.get_node("PartAttach_%d_%s" % [i, dna.parts[i].part_id]).get_child(0) as Node3D
				valid = valid and origins[i].distance_to(rig.to_local(socket.global_position)) < 0.002
			var filename := "stress_%s_%03d" % [skin, roundi(100 * girth)]
			_save(shot, filename + ".png")
			if valid:
				_passed += 1
			else:
				_failed += 1
				printerr("[VisualQA FAIL] Surface stability or eye clearance: ", filename)
