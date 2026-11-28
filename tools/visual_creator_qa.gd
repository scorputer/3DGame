extends Node
## Automated Visual QA & Control-Effect Verification Suite for the 3D Creature Sculpting Lab.
## Drives every UI control programmatically, captures rendered frames before & after,
## asserts measurable pixel differences (proving controls visibly affect the 3D render),
## and exports a variety matrix of textures & shapes (3..24 joints) to user://qa_screenshots/creator_matrix/.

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

	var base_img := await _capture()
	_save(base_img, "00_baseline_scales.png")

	# 1. Test Skin PBR Archetype Control (Scales -> Chitin -> Biolum)
	await _choose_chitin()
	var chitin_img := await _capture()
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
	_lab._on_add_part("limb")
	_lab._on_add_part("plate")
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
		_lab.working_dna.segment_radii = p.get("radii", [])
		_lab._on_joints_changed(float(p.get("segs", 6)))
		_lab._on_length_changed(float(p.get("len", 1.0)))
		_lab._on_arch_changed(float(p.get("arch", 0.0)))
		_lab._on_girth_changed(float(p.get("girth", 1.0)))
		var shot := await _capture()
		_save(shot, str(p["file"]))

	print("=== VISUAL CONTROLS QA SUMMARY: %d passed, %d failed ===" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)
