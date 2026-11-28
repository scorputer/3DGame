extends TestSuiteBase
## Module Test: CreatureDNA schema, deterministic SHA-256 hashing, Base64 round-trip, & derived stats.


func run_all() -> void:
	_test_default_dna_and_hash()
	_test_base64_roundtrip()
	_test_anti_cheat_derived_stats()
	_test_terrestrial_viability_gate()


func _test_default_dna_and_hash() -> void:
	var a := CreatureDNA.create_default()
	var b := CreatureDNA.create_default()
	assert_eq(a.genome_hash.length(), 64, "SHA-256 genome_hash should be 64 hex chars")
	assert_eq(a.genome_hash, b.genome_hash, "Identical genomes must produce identical SHA-256 hashes")


func _test_base64_roundtrip() -> void:
	var orig := CreatureDNA.create_default()
	orig.species_name = "Devonian Crawler"
	orig.apply_skin_defaults("chitin")
	var code := orig.to_base64_code()
	assert_true(code.begins_with("LUCA1:"), "Base64 share code must start with LUCA1: prefix")
	var decoded := CreatureDNA.from_base64_code(code)
	assert_true(decoded != null, "Decoded CreatureDNA should not be null")
	if decoded:
		assert_eq(decoded.species_name, "Devonian Crawler", "Species name preserved across Base64")
		assert_eq(decoded.skin_archetype, "chitin", "Skin archetype preserved across Base64")
		assert_eq(decoded.genome_hash, orig.genome_hash, "Genome hash preserved across Base64")


func _test_anti_cheat_derived_stats() -> void:
	var d := CreatureDNA.create_default().to_dict()
	d["armor"] = 9999 # Tampered field that must be ignored
	var loaded := CreatureDNA.from_dict(d)
	var stats := loaded.compute_derived_stats()
	assert_true(float(stats["armor"]) <= 88.0, "Tampered armor must be ignored; derived stats clamped <= 88")


func _test_terrestrial_viability_gate() -> void:
	var aquatic := CreatureDNA.create_default()
	aquatic.apply_skin_defaults("mucous")
	assert_true(not bool(aquatic.compute_derived_stats()["terrestrial_viable"]), "Mucous finned creature must not be terrestrial viable")

	var land := CreatureDNA.create_default()
	land.apply_skin_defaults("chitin")
	land.parts.append({"part_id": "limb", "bone_name": "spine_1", "offset": [0.4, -0.1, 0.0], "rot_deg": [0, 0, 0], "scale": 1.0, "side": 1})
	assert_true(bool(land.compute_derived_stats()["terrestrial_viable"]), "Chitin + Ossified Limb creature must be terrestrial viable")
