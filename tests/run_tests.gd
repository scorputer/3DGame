extends Node
## Headless Unit, Regression & Limits Smoke Test Suite for LUCA v1.0.15.

var _passed: int = 0
var _failed: int = 0


func _ready() -> void:
	call_deferred("_run_all")


func _assert_true(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
		print("[TEST PASS] %s" % label)
	else:
		_failed += 1
		printerr("[TEST FAIL] %s" % label)


func _run_all() -> void:
	print("=== LUCA v1.0.15 Headless Unit & Regression Suite ===")

	# 1. CreatureDNA defaults, 5 skin archetypes, Base64 round-trip
	var dna := CreatureDNA.create_default()
	_assert_true(dna != null and not dna.genome_hash.is_empty(), "CreatureDNA.create_default() populates genome_hash")
	_assert_true(CreatureDNA.SKIN_CATALOG.has("feathers"), "SKIN_CATALOG includes feathers archetype")
	for sk in ["mucous", "scales", "chitin", "biolum", "feathers"]:
		dna.apply_skin_defaults(sk)
		var st := dna.compute_derived_stats()
		_assert_true(st.has("ep_cost") and st.has("desiccation_resistance"), "Stats computed cleanly for skin=%s" % sk)

	var code := dna.to_base64_code()
	var decoded := CreatureDNA.from_base64_code(code)
	_assert_true(decoded != null and decoded.genome_hash == dna.genome_hash, "Base64 DNA encode/decode round-trip")

	# 2. CreatureRig instantiation, extreme 2.50x segment radius & procedural gait
	var rig_scene := load("res://scenes/creature/creature_rig.tscn") as PackedScene
	_assert_true(rig_scene != null, "creature_rig.tscn loads cleanly")
	if rig_scene:
		var rig := rig_scene.instantiate() as CreatureRig
		rig.preview_mode = true
		add_child(rig)
		dna.spine_segment_count = 12
		dna.segment_radii = [1.0, 2.5, 2.5, 1.5, 1.0, 0.8]
		dna.parts = [
			{"part_id": "eye", "bone": "spine_0", "side": 1, "offset": [0.1, 0.1, 0.0], "rot": [0, 0, 0], "scale": 1.0},
			{"part_id": "mandible", "bone": "spine_0", "side": 0, "offset": [0.0, 0.0, 0.0], "rot": [0, 0, 0], "scale": 1.0},
			{"part_id": "limb", "bone": "spine_2", "side": 1, "offset": [0.1, -0.1, 0.0], "rot": [0, 0, 0], "scale": 1.0},
			{"part_id": "limb", "bone": "spine_2", "side": -1, "offset": [-0.1, -0.1, 0.0], "rot": [0, 0, 0], "scale": 1.0},
			{"part_id": "fin", "bone": "spine_4", "side": 1, "offset": [0.1, 0.0, 0.0], "rot": [0, 0, 0], "scale": 1.0},
			{"part_id": "plate", "bone": "spine_5", "side": 0, "offset": [0.0, 0.1, 0.0], "rot": [0, 0, 0], "scale": 1.0},
		]
		rig.apply_dna(dna)
		_assert_true(rig.torso_mesh != null and rig.torso_mesh.mesh != null, "CreatureRig builds organic torso mesh")
		if rig.torso_mesh and rig.torso_mesh.mesh:
			var aabb := rig.torso_mesh.mesh.get_aabb()
			_assert_true(aabb.size.z > 0.5 and aabb.position.y >= -0.02, "Extreme 2.50x torso AABB stays above pedestal")

		# Step procedural gait in both aquatic & terrestrial modes
		rig.preview_mode = false
		rig.is_submerged = true
		rig._animate_procedural_gait(0.016, 4.5)
		rig.is_submerged = false
		rig._animate_procedural_gait(0.016, 4.5)
		_assert_true(is_finite(rig._gait_phase) and rig._gait_blend_land > 0.0, "Procedural gait blends aquatic -> terrestrial cleanly")
		rig.queue_free()


	# 3. Biome World, Main Lobby & Ecology Ruleset smoke test
	var eco_res: Resource = load("res://resources/ecology/sanctuary_diversity.tres")
	_assert_true(eco_res != null, "sanctuary_diversity.tres loads cleanly")
	var main_scene := load("res://scenes/main/main.tscn") as PackedScene
	_assert_true(main_scene != null, "main.tscn loads cleanly")
	var biome_scene := load("res://scenes/world/biome_world.tscn") as PackedScene
	_assert_true(biome_scene != null, "biome_world.tscn loads cleanly")
	if biome_scene:
		var biome := biome_scene.instantiate()
		_assert_true(biome.get_node_or_null("Terrain/Seafloor") != null, "BiomeWorld has Terrain/Seafloor")
		_assert_true(biome.get_node_or_null("Terrain/ShoreRamp") != null, "BiomeWorld has Terrain/ShoreRamp")
		_assert_true(biome.get_node_or_null("Terrain/WorldBounds") != null, "BiomeWorld has Terrain/WorldBounds")
		biome.free()
	var joy_script: Resource = load("res://scripts/world/virtual_joystick_overlay.gd")
	_assert_true(joy_script != null, "virtual_joystick_overlay.gd loads cleanly")

	# 4. LUCA-201 Progressive Disclosure HUD smoke test
	var lab_scene := load("res://scenes/creator/creature_sculpting_lab.tscn") as PackedScene
	_assert_true(lab_scene != null, "creature_sculpting_lab.tscn loads cleanly")
	if lab_scene:
		var lab_node := lab_scene.instantiate()
		add_child(lab_node)
		_assert_true(lab_node.get_node_or_null("CanvasLayer/RootLayout/TopDrawerBar") != null, "Sculpting Lab builds Tier 1 TopDrawerBar")
		lab_node.call("set_drawers_open", false, false)
		var lp := lab_node.get_node_or_null("CanvasLayer/RootLayout/LeftPanel") as Control
		_assert_true(lp != null and not lp.visible, "Sculpting Lab collapses LeftPanel drawer cleanly")
		lab_node.call("set_drawers_open", true, true)
		_assert_true(lp != null and lp.visible, "Sculpting Lab expands LeftPanel drawer cleanly")
		lab_node.queue_free()

	# 5. LUCA-202 DNAStorage .luca.json Save/List/Load round-trip
	var saved_path: String = DNAStorage.save_dna_json(dna)
	_assert_true(not saved_path.is_empty() and FileAccess.file_exists(saved_path), "DNAStorage.save_dna_json() writes .luca.json file")
	var gallery_list: Array[Dictionary] = DNAStorage.list_saved_creatures()
	_assert_true(gallery_list.size() >= 1, "DNAStorage.list_saved_creatures() finds saved species")
	var reloaded_dna: CreatureDNA = DNAStorage.load_dna_json(saved_path)
	_assert_true(reloaded_dna != null and reloaded_dna.genome_hash == dna.genome_hash, "DNAStorage.load_dna_json() round-trips genome_hash")
	if not saved_path.is_empty() and FileAccess.file_exists(saved_path):
		DirAccess.remove_absolute(saved_path)

	# 6. LUCA-301 Procedural Devonian AI Wildlife & Event Reactions
	var spawner := WildlifeSpawner.new()
	add_child(spawner)
	spawner.spawn_devonian_ecosystem()
	var agents: Array[NPCWildlifeAgent] = spawner.get_wildlife_agents()
	_assert_true(agents.size() == 5, "WildlifeSpawner spawns 5 Devonian NPC agents")
	if agents.size() >= 5:
		var grazer: NPCWildlifeAgent = agents[0]
		var predator: NPCWildlifeAgent = agents[4]
		GameEventBus.social_call_emitted.emit("Player", grazer.global_position, 15.0, 25.0)
		_assert_true(grazer.ai_state == NPCWildlifeAgent.AIState.FLOCK, "Grazer flocks on Social Call")
		GameEventBus.social_call_emitted.emit("Player", predator.global_position, 15.0, 25.0)
		_assert_true(predator.ai_state == NPCWildlifeAgent.AIState.STALK, "Predator stalks on Social Call")
		GameEventBus.bio_flash_triggered.emit("Player", grazer.global_position, 15.0)
		_assert_true(grazer.ai_state == NPCWildlifeAgent.AIState.DAZZLED, "Grazer is dazzled on Bio-Flash")
		GameEventBus.bio_flash_triggered.emit("Player", predator.global_position, 15.0)
		_assert_true(predator.ai_state == NPCWildlifeAgent.AIState.FLEE, "Predator flees on Bio-Flash")
	spawner.queue_free()

	print("=== HEADLESS TESTS SUMMARY: %d passed, %d failed ===" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)
