extends Node
## Exercise detection, individual recognition, pursuit and both birth routes in a saved ocean.
const WORLD := preload("res://scenes/world/biome_world.tscn")
const SANCTUARY := "res://resources/ecology/sanctuary_diversity.tres"
var checks := TestSuiteBase.new()
var world
var player: CreatureRig
var parents: Array[AICreatureAgent] = []
var slot := ""


func _ready() -> void:
	call_deferred("_run")


func _ticks(n: int) -> void:
	for frame in range(n):
		await get_tree().physics_frame


func _bed(x: float, z: float) -> Vector3:
	return Vector3(x, OceanWater.bed(x, z, 9271) + 0.52, z)


func _spawn() -> void:
	world = WORLD.instantiate()
	add_child(world)
	player = world.get_node("Players/1")


func _sense() -> void:
	await _ticks(4)
	var sense: Control = world._sense
	checks.assert_true(not sense.visible, "A creature with no thermal pits gets no directional cue")
	var dna := player.active_dna.duplicate(true) as CreatureDNA
	dna.parts.append({"part_id": "thermal_pit", "surface_t": 0.2, "surface_angle": 0.05, "side": 1})
	player.apply_dna(dna)
	var eye: Node3D = player.skeleton.get_node("PartAttach_%d_thermal_pit" % (dna.parts.size() - 1))
	checks.assert_true(eye.get_child(0).get_child_count() == 6, "Placed sense organ builds all three skin-lined cups")
	var stats := dna.compute_derived_stats()
	var plain := CreatureDNA.create_default().compute_derived_stats()
	checks.assert_eq(stats.ep_cost - plain.ep_cost, 8, "Single thermal pit costs eight EP")
	await _ticks(3)
	checks.assert_true(sense.visible and sense.has_home and sense.warmth > 0, "First vent sighting forms a familiar bearing")
	var memory := player.remembered_vents.duplicate(true)
	var seed_site := Vector3.ZERO
	for point in [Vector2(94, 15), Vector2(262, -154), Vector2(94, 15)]:
		player.position = _bed(point.x, point.y)
		await _ticks(4)
		checks.assert_true(world._outer_vents.size() > 0 and world._outer_vents.size() <= 4, "Distant terrain streams a bounded vent population")
		if point.x < 100:
			var vent: HydrothermalGeyser = world._outer_vents[Vector2i(3, 0)]
			if seed_site == Vector3.ZERO:
				seed_site = vent.position
			checks.assert_true(vent.position == seed_site, "A revisited vent has the same ID and coordinates")
			player.position = vent.position + Vector3(0, 0.6, 1)
			await _ticks(3)
			checks.assert_true(sense.warmth > 0.85 and player.remembered_vents == memory, "A new hot vent does not overwrite the familiar one")
	player.position = _bed(50, 44)
	await _ticks(4)
	checks.assert_true(sense.warmth == 0.0 and sense.home_direction.length() > 0.9, "In cold water only the remembered bearing remains")
	player.remembered_vents.clear()
	await _ticks(2)
	checks.assert_true(player.remembered_vents == memory, "An older save fitting the organ in distant cold water finds its natal shelf")
	var direction: Vector2 = sense.home_direction
	player.rotation.y += PI
	await _ticks(2)
	checks.assert_true(direction.dot(sense.home_direction) < -0.95, "Turning around reverses the screen-relative bearing")
	world._on_save_pressed()
	world.queue_free()
	await _ticks(5)
	WorldSaveManager.load_world(slot)
	_spawn()
	await _ticks(3)
	checks.assert_true(player.remembered_vents.size() == 1 and world._sense.has_home, "Reloading far from the hot field restores the origin")


func _ecology() -> void:
	player.position = _bed(22, 22)
	var entities: Node = world.entities_root
	for animal in entities.get_children():
		if animal is AICreatureAgent:
			animal.position = _bed(-32, -30)
	for id in [1, 4, 2]:
		parents.append(entities.get_node("animal_%d" % id))
	var hunter := entities.get_node("animal_0") as AICreatureAgent
	var friend := parents[0]
	var mate := parents[1]
	var bud := parents[2]
	friend.position = _bed(18, 19)
	mate.position = _bed(58, 57)
	bud.position = _bed(36, 33)
	hunter.position = _bed(16, 19)
	await _ticks(28)
	checks.assert_true(not is_instance_valid(hunter.wild_target), "Sanctuary leaves foragers free of pursuit")
	WorldSaveManager.active_ruleset = preload("res://resources/ecology/coevolutionary_web.tres")
	await _ticks(28)
	checks.assert_true(hunter.wild_target == friend and hunter.state == AICreatureAgent.AIState.STALK_PREDATE, "Predator selects visible wild prey ahead of the more distant player")
	checks.assert_true(friend.state == AICreatureAgent.AIState.FLEE and friend.velocity.dot(friend.position - hunter.position) > 0, "Forager visibly swims away from a hunter")
	var before := friend.acquaintances.size()
	GameEventBus.social_call_emitted.emit(player.name, friend.position, 4, 20)
	checks.assert_eq(friend.acquaintances.size(), before, "A fleeing forager declines a greeting")
	WorldSaveManager.active_ruleset = load(SANCTUARY)
	hunter.position = _bed(-32, -30)
	player.position = friend.position + Vector3(2.2, 0, 0)
	await _ticks(28)
	world.get_node("CanvasLayer/HudPanel/GreetButton").pressed.emit()
	world.get_node("CanvasLayer/HudPanel/GreetButton").pressed.emit()
	checks.assert_eq(int(friend.acquaintances.get("1", 0)), 1, "Repeated taps during the same greeting count once")
	friend.social_bond_timer = 0
	world.get_node("CanvasLayer/HudPanel/GreetButton").pressed.emit()
	friend.social_bond_timer = 0
	await _ticks(2)
	checks.assert_eq(friend.state, AICreatureAgent.AIState.GREET, "After two encounters the individual approaches a familiar player unprompted")
	checks.assert_eq(mate.acquaintances.size(), 0, "An animal outside call range remains unfamiliar")
	player.position = _bed(26, 22)
	friend.position = _bed(22, 21)
	mate.position = _bed(23, 21)
	bud.position = _bed(32, 23)
	# Deliver real food through the same Area3D overlap handler as ordinary grazing.
	var food := world.get_tree().get_first_node_in_group("nutrient_spores") as NutrientSpore
	for animal in [friend, mate, bud]:
		for bite in range(3 if animal == bud else 2):
			food._next_bite = 0
			animal.feeding_pause = 0
			food._on_body_entered(animal)
	await _ticks(32)
	checks.assert_true(friend.partner == mate and mate.partner == friend, "Fed compatible animals choose each other")
	var clone := entities.get_node_or_null("animal_2_y1") as AICreatureAgent
	checks.assert_true(clone != null and clone.offspring_dna.parent_hashes.size() == 1, "A fed budding animal produces a one-parent offspring")
	await _ticks(230)
	var child := entities.get_node_or_null("animal_1_y1") as AICreatureAgent
	checks.assert_true(child != null and child.offspring_dna.parent_hashes.size() == 2, "Sustained courtship produces one young with both parental hashes")
	if not child or not clone:
		return
	checks.assert_true(child.carries_paddle() and child.ocean_size < friend.ocean_size and not child.ready_to_breed(), "Juvenile inherits its mate parent's fins and starts small and immature")
	checks.assert_true(friend.breed_rest > 20 and bud.breed_rest > 20 and world._encounters.offspring.size() == 2, "Birth spends energy and starts a recovery period")
	var genome := child.offspring_dna.genome_hash
	var familiar_before := friend.acquaintances.duplicate()
	var young_position := child.position
	player.position = _bed(270, -174)
	await _ticks(6)
	checks.assert_true(not entities.has_node("animal_1_y1"), "Distant young leave the active scene")
	player.position = young_position
	await _ticks(6)
	child = entities.get_node_or_null("animal_1_y1")
	checks.assert_true(child != null and child.offspring_dna.genome_hash == genome, "Revisiting restores the same offspring")
	world._on_save_pressed()
	world.queue_free()
	await _ticks(5)
	WorldSaveManager.load_world(slot)
	_spawn()
	await _ticks(4)
	child = world.entities_root.get_node_or_null("animal_1_y1")
	friend = world.entities_root.get_node("animal_1")
	checks.assert_true(child != null, "Disk reload restores the juvenile instance")
	if child:
		checks.assert_eq(child.offspring_dna.genome_hash, genome, "Disk reload restores the juvenile DNA")
	checks.assert_eq(int(friend.acquaintances.get("1", -1)), int(familiar_before.get("1", -2)), "Disk reload restores the resident's recognition")


func _observe_opening() -> void:
	# Start a second ocean through its ordinary spawn path. Nobody places the
	# actors, gives them food, or steers them into a pairing in this observation.
	seed(9271)
	WorldSaveManager.create_world("Wild families %d" % Time.get_ticks_usec(), SANCTUARY, 9271, true, "ocean")
	DNAStorage.active_player_dna = null
	_spawn()
	var arrivals := {}
	for step in range(180):
		await _ticks(30)
		for young in world._encounters.offspring.values():
			if is_instance_valid(young):
				var count: int = young.offspring_dna.parent_hashes.size()
				if not arrivals.has(count):
					arrivals[count] = (step + 1) * 0.5
		if arrivals.has(1) and arrivals.has(2):
			break
	print("Unassisted birth observations (parent count: seconds) ", arrivals)
	checks.assert_true(arrivals.has(2), "An ordinary Sanctuary hatch sees a wild pair reproduce without input")
	checks.assert_true(arrivals.has(1), "An ordinary Sanctuary hatch sees a wild forager bud without input")


func _run() -> void:
	seed(9271)
	slot = WorldSaveManager.create_world("Encounters %d" % Time.get_ticks_usec(), SANCTUARY, 9271, true, "ocean")
	DNAStorage.active_player_dna = null
	_spawn()
	await _sense()
	await _ecology()
	world.queue_free()
	await _ticks(6)
	await _observe_opening()
	world.queue_free()
	await TestSuiteBase.drain_audio(get_tree())
	for failure in checks.failures:
		printerr(failure)
	print("=== OCEAN ENCOUNTERS: %d passed, %d failed ===" % [checks.passed, checks.failed])
	get_tree().quit(int(checks.failed > 0))
