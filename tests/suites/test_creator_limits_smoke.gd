extends TestSuiteBase
## Smoke & Limits Test: Verifies CreatureDNA + CreatureRig across extreme joint counts (2..24),
## variable segment sizes, 48+ attached parts, and out-of-bounds clamping.


func run_all() -> void:
	_test_min_joints_minimal_creature()
	_test_max_joints_24_segments_48_parts()
	_test_extreme_clamping_and_sanitization()


func _test_min_joints_minimal_creature() -> void:
	var dna := CreatureDNA.new()
	dna.species_name = "Micro Tadpole"
	dna.spine_segment_count = 2
	dna.spine_length_scale = 0.5
	dna.body_girth_scale = 0.4
	dna.segment_radii = [1.4, 0.4]
	dna.parts = []
	dna.recompute_hash()

	var rig_scene := load("res://scenes/creature/creature_rig.tscn") as PackedScene
	var rig := rig_scene.instantiate() as CreatureRig
	rig.preview_mode = true
	rig.skeleton = rig.get_node("Skeleton3D")
	rig.torso_mesh = rig.get_node("Skeleton3D/TorsoMesh")
	rig.apply_dna(dna)

	assert_eq(rig.skeleton.get_bone_count(), 2, "2-joint creature must build exactly 2 Skeleton3D bones")
	assert_true(rig.torso_mesh.mesh != null and rig.torso_mesh.mesh.get_surface_count() > 0, "2-joint lofted mesh must have geometry")
	rig.free()


func _test_max_joints_24_segments_48_parts() -> void:
	var dna := CreatureDNA.new()
	dna.species_name = "Abyssal Leviathan 24"
	dna.apply_skin_defaults("chitin")
	dna.spine_segment_count = 24
	dna.spine_length_scale = 2.4
	dna.spine_arch = 0.35
	dna.body_girth_scale = 1.85
	var radii: Array = []
	for i in range(24):
		radii.append(0.65 + 0.9 * sin(float(i) / 23.0 * PI))
	dna.segment_radii = radii

	# Attach 48 bilateral parts across all 24 spine joints
	var part_types := ["limb", "fin", "plate", "mandible", "eye", "siphon"]
	for i in range(24):
		var pid: String = part_types[i % part_types.size()]
		dna.parts.append({"part_id": pid, "bone_name": "spine_%d" % i, "offset": [0.45, 0.0, 0.0], "rot_deg": [0, 0, 0], "scale": 1.1, "side": 1})
		dna.parts.append({"part_id": pid, "bone_name": "spine_%d" % i, "offset": [-0.45, 0.0, 0.0], "rot_deg": [0, 0, 0], "scale": 1.1, "side": -1})
	dna.recompute_hash()

	# Round-trip through Base64 to verify deterministic hash at max complexity
	var decoded := CreatureDNA.from_base64_code(dna.to_base64_code())
	assert_true(decoded != null, "24-joint / 48-part DNA must decode cleanly from Base64")
	if decoded:
		assert_eq(decoded.spine_segment_count, 24, "24 joints preserved across Base64")
		assert_eq(decoded.parts.size(), 48, "48 parts preserved across Base64")
		assert_eq(decoded.genome_hash, dna.genome_hash, "SHA-256 hash deterministic at 24 joints + 48 parts")

	var rig_scene := load("res://scenes/creature/creature_rig.tscn") as PackedScene
	var rig := rig_scene.instantiate() as CreatureRig
	rig.preview_mode = true
	rig.skeleton = rig.get_node("Skeleton3D")
	rig.torso_mesh = rig.get_node("Skeleton3D/TorsoMesh")
	rig.apply_dna(dna)

	assert_eq(rig.skeleton.get_bone_count(), 24, "24-joint creature must build 24 Skeleton3D bones")
	var attach_count := 0
	for c in rig.skeleton.get_children():
		if c is BoneAttachment3D:
			attach_count += 1
	assert_eq(attach_count, 48, "All 48 parts must bind as BoneAttachment3D nodes")
	rig.free()


func _test_extreme_clamping_and_sanitization() -> void:
	var dirty := {
		"species_name": "Glitch Beast",
		"spine_segment_count": 999,
		"spine_length_scale": 50.0,
		"spine_arch": -99.0,
		"body_girth_scale": -5.0,
		"segment_radii": [-10.0, 999.0],
		"skin_archetype": "nonexistent_skin",
		"parts": [],
	}
	var clean := CreatureDNA.from_dict(dirty)
	assert_eq(clean.spine_segment_count, CreatureDNA.MAX_SPINE_SEGMENTS, "Segment count clamped to MAX_SPINE_SEGMENTS (24)")
	assert_eq(clean.spine_length_scale, 2.5, "Spine length clamped to 2.5")
	assert_eq(clean.body_girth_scale, 0.4, "Body girth clamped to 0.4")
	assert_eq(clean.skin_archetype, "scales", "Invalid skin falls back safely to scales")
