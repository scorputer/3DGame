extends Node
## Automated Visual QA, 3D Geometry Integrity & Control-Effect Verification Suite
## for the 3D Creature Sculpting Lab.
## Saves rendered frames directly to ./qa_screenshots/creator_matrix/ in the project repo
## and FAILS automatically if any creature collapses, clips into the pedestal, or fails to respond to UI controls.

const OUT_SUBDIR := "qa_screenshots/creator_matrix"

@onready var _lab: Node3D = $CreatureSculptingLab

var _out_dir: String = ""
var _passed: int = 0
var _failed: int = 0


func _ready() -> void:
	_out_dir = ProjectSettings.globalize_path("res://project.godot").get_base_dir().path_join(OUT_SUBDIR)
	DirAccess.make_dir_recursive_absolute(_out_dir)
	call_deferred("_run_visual_controls_suite")


func _wait_frames(n: int = 3) -> void:
	for _i in range(n):
		await RenderingServer.frame_post_draw


func _capture() -> Image:
	await _wait_frames(3)
	return get_viewport().get_texture().get_image()


func _pixel_diff_ratio(a: Image, b: Image) -> float:
	if a == null or b == null or a.get_size() != b.get_size():
		return 1.0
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


func _assert_geometry_integrity(label: String) -> void:
	if _lab == null or not ("rig" in _lab) or _lab.rig == null or _lab.rig.torso_mesh == null or _lab.rig.torso_mesh.mesh == null:
		_failed += 1
		printerr("[GeoQA FAIL] %s -> torso_mesh is null" % label)
		return
	var aabb: AABB = _lab.rig.torso_mesh.mesh.get_aabb()
	var ok := true
	if aabb.size.z < 0.45:
		ok = false
		printerr("[GeoQA FAIL] %s -> spine collapsed (AABB size.z=%.3f < 0.45)" % [label, aabb.size.z])
	if aabb.size.x < 0.10 or aabb.size.y < 0.10:
		ok = false
		printerr("[GeoQA FAIL] %s -> degenerate torso (size=%s)" % [label, str(aabb.size)])
	if aabb.position.y < -0.02:
		ok = false
		printerr("[GeoQA FAIL] %s -> torso clips below pedestal (min_y=%.3f < -0.02)" % [label, aabb.position.y])
	if ok:
		_passed += 1
		print("[GeoQA PASS] %s -> AABB pos=%s size=%s" % [label, str(aabb.position.snapped(Vector3(0.01, 0.01, 0.01))), str(aabb.size.snapped(Vector3(0.01, 0.01, 0.01)))])


func _run_visual_controls_suite() -> void:
	print("=== LUCA Visual Controls, 3D Geometry & Variety Matrix QA ===")
	await _wait_frames(6)

	if _lab == null or not ("working_dna" in _lab) or not ("skin_option" in _lab) or _lab.working_dna == null or _lab.skin_option == null:
		printerr("[VisualQA FATAL] CreatureSculptingLab did not initialize cleanly (lab=%s)" % str(_lab))
		get_tree().quit(1)
		return

	# Set clean 3/4 profile framing so silhouette, limbs, mandibles, and dorsal plates are all visible
	if "turntable" in _lab and _lab.turntable != null:
		_lab.turntable.rotation_degrees = Vector3(6.0, -52.0, 0.0)

	_assert_geometry_integrity("Baseline Scales")
	var base_img := await _capture()
	base_img.save_png(_out_dir + "/00_baseline_scales.png")

	# 1. Test Skin PBR Archetype Control (Scales -> Chitin -> Biolum -> Feathers)
	_lab._on_skin_selected(2) # Chitin
	var chitin_img := await _capture()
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

	# 6. Variety Matrix: Render 5 distinct archetypes & joint counts + verify 3D AABB clearance on every single one
	var presets := [
		{"file": "01_mucous_tadpole_3seg.png", "name": "Tadpole Larva", "skin": 0, "segs": 3, "len": 0.75, "arch": 0.05, "girth": 1.25, "radii": [1.4, 0.9, 0.4], "parts": ["eye", "fin"]},
		{"file": "02_scales_swimmer_8seg.png", "name": "Devonian Swimmer", "skin": 1, "segs": 8, "len": 1.4, "arch": 0.12, "girth": 1.0, "radii": [], "parts": ["eye", "fin", "plate"]},
		{"file": "03_chitin_armored_16seg.png", "name": "Armored Walker", "skin": 2, "segs": 16, "len": 1.75, "arch": 0.18, "girth": 1.25, "radii": [], "parts": ["eye", "mandible", "limb", "limb", "plate"]},
		{"file": "04_biolum_serpent_24seg.png", "name": "Abyssal Serpent", "skin": 3, "segs": 24, "len": 2.2, "arch": -0.18, "girth": 0.85, "radii": [], "parts": ["eye", "siphon", "fin", "plate"]},
		{"file": "05_feathers_glider_10seg.png", "name": "Plumed Glider", "skin": 4, "segs": 10, "len": 1.5, "arch": 0.16, "girth": 1.1, "radii": [], "parts": ["eye", "fin", "limb", "plate"]},
	]
	for p in presets:
		_lab.working_dna = CreatureDNA.create_default()
		_lab.working_dna.species_name = str(p.get("name", "Specimen"))
		_lab.working_dna.parts.clear()
		if "species_input" in _lab and _lab.species_input:
			_lab.species_input.text = _lab.working_dna.species_name
		var skin_idx := int(p.get("skin", 1))
		if _lab.skin_option and skin_idx < _lab.skin_option.item_count:
			_lab.skin_option.select(skin_idx)
		_lab._on_skin_selected(skin_idx)
		_lab.working_dna.segment_radii = p.get("radii", [])
		_lab._on_joints_changed(float(p.get("segs", 6)))
		_lab._on_length_changed(float(p.get("len", 1.0)))
		_lab._on_arch_changed(float(p.get("arch", 0.0)))
		_lab._on_girth_changed(float(p.get("girth", 1.0)))
		var part_list: Array = p.get("parts", [])
		var limb_seen := 0
		for pid in part_list:
			var segs_i := int(p.get("segs", 8))
			var target_idx := 0
			if pid == "eye" or pid == "mandible" or pid == "siphon":
				target_idx = 0
			elif pid == "limb":
				var b_i := maxi(1, int(segs_i * (0.25 if limb_seen == 0 else 0.65)))
				limb_seen += 1
				target_idx = mini(b_i, segs_i - 1)
			else:
				target_idx = mini(maxi(1, segs_i / 2), segs_i - 1)
			if _lab.bone_option and target_idx < _lab.bone_option.item_count:
				_lab.bone_option.select(target_idx)
			_lab._on_add_part(str(pid))

		var fname := str(p.get("file", "frame.png"))
		_assert_geometry_integrity(fname)
		var shot := await _capture()
		shot.save_png("%s/%s" % [_out_dir, fname])
		print("[VisualQA] Saved variety matrix frame to repo: qa_screenshots/creator_matrix/%s" % fname)

	print("=== VISUAL & GEOMETRY QA SUMMARY: %d passed, %d failed ===" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)
