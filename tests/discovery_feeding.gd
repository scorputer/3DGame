extends Node3D
## Use real food, donor anatomy and player rewards to check each acquisition route.
const BALANCED := "res://resources/ecology/coevolutionary_web.tres"
var checks := TestSuiteBase.new()
var world
var player: CreatureRig
var donor: AICreatureAgent
var spore: NutrientSpore


func _ready() -> void:
	call_deferred("_run")


func _ticks(count: int) -> void:
	for i in range(count):
		await get_tree().physics_frame


func _founder(label: String, mouth: String) -> CreatureDNA:
	var dna := CreatureDNA.create_default()
	dna.species_name = label
	dna.parts.append({"part_id": mouth, "side": 0})
	WorldSaveManager.register_lineage(dna)
	player.apply_dna(dna)
	return dna


func _run() -> void:
	# With this seed animal_3 used to cross the paddler’s lane mid-lesson.
	seed(182)
	var slot := "Diet %d" % Time.get_ticks_usec()
	var id := WorldSaveManager.create_world(slot, BALANCED, 71, true)
	world = preload("res://scenes/world/biome_world.tscn").instantiate()
	add_child(world)
	player = world.get_node("Players/1")
	donor = world.get_node("WorldEntities/animal_4")
	var second: AICreatureAgent = world.get_node("WorldEntities/animal_5")
	checks.assert_true(donor.carries_paddle() and second.carries_paddle(), "Multiple wild individuals carry the actual specialized anatomy")
	spore = get_tree().get_first_node_in_group("nutrient_spores")
	player.global_position = Vector3(-19, -0.8, 11)
	donor.global_position = player.global_position + Vector3(0, 0, 1.5)
	second.global_position = Vector3(-10, -0.9, -11)
	var dna := _founder("Filter feeder", "filter_mouth")
	var before := player.evolution_points
	spore._on_body_entered(player)
	checks.assert_eq(player.evolution_points - before, 8, "Filter mouth extracts 100 percent of a spore")
	checks.assert_true(not WorldSaveManager.part_available("paddle_fin", dna), "Eating without seeing a model does not imitate diet")
	spore._on_body_entered(donor)
	spore._on_body_entered(player)
	checks.assert_eq(WorldSaveManager.active_world_meta.get("fin_discoveries", {}).get(dna.lineage_id), "Matching a paddler's meal", "A witnessed then repeated meal reveals its fin")
	dna = _founder("Serrated eater", "mandible")
	before = player.evolution_points
	spore._on_body_entered(player)
	checks.assert_eq(player.evolution_points - before, 4, "Serrated mouth extracts 50 percent of a spore")
	WorldSaveManager.active_ruleset = preload("res://resources/ecology/sanctuary_diversity.tres")
	world._feed_on_animal()
	checks.assert_true(not donor.is_queued_for_deletion(), "Sanctuary protects live prey")
	WorldSaveManager.active_ruleset = load(BALANCED)
	before = player.evolution_points
	world.get_node("CanvasLayer/HudPanel/FeedButton").pressed.emit()
	checks.assert_eq(player.evolution_points - before, 17, "Serrated mouth collects 95 percent of tissue")
	checks.assert_eq(WorldSaveManager.active_world_meta.get("fin_discoveries", {}).get(dna.lineage_id), "Dietary DNA", "Eating a carrier shares its specialization")
	checks.assert_true(donor.is_queued_for_deletion() and not second.is_queued_for_deletion(), "Only the eaten donor is consumed")
	WorldSaveManager.load_world(id)
	checks.assert_true("animal_4" in WorldSaveManager.active_world_meta.get("consumed_animals", []), "Consumed animal remains absent in its world")
	checks.assert_true(WorldSaveManager.part_available("paddle_fin", dna), "Transferred specialization survives load")
	dna = _founder("Following swimmer", "filter_mouth")
	world.observation_left = 0.0
	player.move_speed = 1.0
	player.global_position = Vector3(-20, -0.85, -2)
	second.global_position = Vector3(-18, -0.85, 1)
	# This measures three seconds of parallel swimming, so keep unrelated
	# roamers outside the lane. The chase replay checks physical contact.
	for other in get_tree().get_nodes_in_group("shore_animals"):
		if other != second and not other.is_queued_for_deletion():
			other.global_position = Vector3(8.0, 1.0, -16.0 + other.get_index())
	# Give the shoal one continuous feeding run in deep water.
	for food: Node3D in get_tree().get_nodes_in_group("nutrient_spores"):
		food.global_position = Vector3(-18, -0.35, 28)
	Input.action_press("move_back")
	await _ticks(245)
	Input.action_release("move_back")
	checks.assert_eq(WorldSaveManager.active_world_meta.get("fin_discoveries", {}).get(dna.lineage_id), "Swimming alongside a paddler", "Matching a visible swimmer reveals the paddle before the solo threshold")
	world.queue_free()
	await TestSuiteBase.drain_audio(get_tree())
	for failure in checks.failures:
		printerr(failure)
	print("=== FEEDING SUMMARY: %d passed, %d failed ===" % [checks.passed, checks.failed])
	get_tree().quit(int(checks.failed > 0))
