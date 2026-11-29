extends TestSuiteBase
## Module Test: Portable .luca.json persistence & Spore-style PNG tEXt chunk CRC32 round-trip.


func run_all() -> void:
	var storage_script: Resource = load("res://scripts/persistence/dna_storage.gd")
	var storage: Node = storage_script.new()
	storage._ready()

	var dna := CreatureDNA.create_default()
	dna.species_name = "CI Test Organism"
	dna.apply_skin_defaults("biolum")

	# 1. Portable .luca.json round-trip
	var json_path: String = storage.save_dna_json(dna)
	assert_true(not json_path.is_empty(), "save_dna_json should return a valid path")
	var loaded_json: CreatureDNA = storage.load_dna_json(json_path)
	assert_true(loaded_json != null, "load_dna_json should reconstruct CreatureDNA")
	if loaded_json:
		assert_eq(loaded_json.genome_hash, dna.genome_hash, "JSON round-trip preserves genome_hash")

	# 2. Spore-style PNG Creature Card tEXt chunk round-trip
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.1, 0.4, 0.5, 1.0))
	var png_path: String = storage.export_png_creature_card(dna, img)
	assert_true(not png_path.is_empty(), "export_png_creature_card should write a PNG file")
	var loaded_png: CreatureDNA = storage.import_png_creature_card(png_path)
	assert_true(loaded_png != null, "import_png_creature_card should extract embedded LUCA_DNA chunk")
	if loaded_png:
		assert_eq(loaded_png.genome_hash, dna.genome_hash, "PNG Card round-trip preserves genome_hash")

	storage.free()
