extends RefCounted
## The nearby population shares a perception tick. Movement stays on physics frames.
## A meal funds reproduction. Danger interrupts courtship and disperses foragers.
const STEP := 0.4
const SIGHT := 8.0
var elapsed := 0.0
var offspring := {}


func update(delta: float, entities: Node3D, player: CreatureRig, records: Dictionary) -> void:
	elapsed += delta
	if elapsed < STEP:
		return
	var seconds := elapsed
	elapsed = 0.0
	var animals: Array[AICreatureAgent] = []
	for node in entities.get_children():
		if node is AICreatureAgent and not node.is_queued_for_deletion() and node.position.distance_squared_to(player.position) < 40.0 * 40.0:
			node.wild_target = null
			animals.append(node)
	var rules := WorldSaveManager.active_ruleset
	if rules and rules.allow_predatory_extraction and not rules.zero_punishment_sandbox:
		_find_prey(animals, player)
	var newborn_sites := PackedVector3Array()
	for animal in animals:
		if not animal.ready_to_breed():
			animal.end_courtship()
			continue
		var local_young := 0
		for other in animals:
			if other.offspring_dna and animal.position.distance_squared_to(other.position) < 18.0 * 18.0:
				local_young += 1
		for site in newborn_sites:
			if animal.position.distance_squared_to(site) < 18.0 * 18.0:
				local_young += 1
		if local_young >= 3:
			animal.end_courtship()
			continue
		if animal.budding:
			# A solitary lineage needs one more meal and no mate.
			if animal.meals >= 3:
				newborn_sites.append(_birth(animal, null, entities, records))
			continue
		if not is_instance_valid(animal.partner):
			for candidate in animals:
				if candidate != animal and not candidate.budding and candidate.ready_to_breed() and not is_instance_valid(candidate.partner):
					if animal.perceives(candidate.position + Vector3.UP * candidate.ocean_size, SIGHT, candidate):
						animal.partner = candidate
						candidate.partner = animal
						break
		var mate := animal.partner
		if not is_instance_valid(mate):
			continue
		if not mate.ready_to_breed() or animal.position.distance_to(mate.position) > SIGHT:
			animal.end_courtship()
		elif str(animal.name) < str(mate.name):
			if animal.position.distance_to(mate.position) <= 2.0:
				animal.courtship_time += seconds
			else:
				animal.courtship_time = 0
			if animal.courtship_time >= 3.0:
				newborn_sites.append(_birth(animal, mate, entities, records))


func _find_prey(animals: Array[AICreatureAgent], player: CreatureRig) -> void:
	for hunter in animals:
		if hunter.role != "predator" or hunter.hunt_rest > 0.0 or hunter.stun_timer > 0.0:
			continue
		var best := SIGHT
		var target: Node3D
		for prey in animals:
			if prey.role != "forager":
				continue
			var distance := hunter.position.distance_to(prey.position)
			if distance < best and hunter.perceives(prey.position + Vector3.UP * prey.ocean_size, SIGHT, prey):
				target = prey
				best = distance
		if hunter.position.distance_to(player.position) < best and hunter.perceives(player.position + Vector3.UP * player.body_size, SIGHT, player):
			target = player
		hunter.wild_target = target
		if target is AICreatureAgent and (not is_instance_valid(target.wild_target) or target.position.distance_to(hunter.position) < target.position.distance_to(target.wild_target.position)):
			target.wild_target = hunter


func _birth(parent: AICreatureAgent, mate: AICreatureAgent, entities: Node3D, records: Dictionary) -> Vector3:
	var baby := AICreatureAgent.new()
	parent.birth_count += 1
	baby.name = "%s_y%d" % [parent.name, parent.birth_count]
	baby.budding = parent.budding
	baby.ocean_size = 0.10
	baby.growth_meals = 0
	baby.scale = Vector3.ONE * baby.ocean_size
	baby.cruise_speed *= baby.ocean_size
	var first := parent._rig_visual.active_dna
	var dna := first.duplicate(true) as CreatureDNA
	dna.parent_hashes = PackedStringArray([first.genome_hash])
	if mate:
		var second := mate._rig_visual.active_dna
		dna.parent_hashes.append(second.genome_hash)
		dna.base_color_hex = "#" + Color(first.base_color_hex).lerp(Color(second.base_color_hex), 0.5).to_html(false)
		dna.highlight_color_hex = second.highlight_color_hex
		dna.spine_length_scale = (first.spine_length_scale + second.spine_length_scale) * 0.5
		if mate.carries_paddle():
			for part in dna.parts:
				if part.part_id == "fin":
					part.part_id = "paddle_fin"
		mate.meals -= 2
		mate.breed_rest = 35.0
	parent.meals -= 3 if parent.budding else 2
	parent.breed_rest = 35.0
	parent.end_courtship()
	dna.recompute_hash()
	baby.offspring_dna = dna
	baby.paddle_carrier = dna.parts.any(func(p: Dictionary): return p.part_id == "paddle_fin")
	baby.position = parent.position + Vector3(0.42, 0.05, 0.18)
	baby.forage_site = baby.position
	entities.add_child(baby)
	offspring[str(baby.name)] = baby
	records[str(baby.name)] = baby.history()
	return baby.position


func stream_young(center: Vector2i, entities: Node3D, records: Dictionary) -> void:
	for tag in offspring.keys():
		if not is_instance_valid(offspring[tag]) or offspring[tag].is_queued_for_deletion():
			offspring.erase(tag)
			continue
		var young: AICreatureAgent = offspring[tag]
		if _outside(center, young.position):
			records[tag] = young.history()
			entities.remove_child(young)
			young.queue_free()
			offspring.erase(tag)
	var consumed: Array = WorldSaveManager.active_world_meta.get("consumed_animals", [])
	for tag in records:
		var record: Dictionary = records[tag]
		if not record.has("offspring_dna") or offspring.has(tag) or tag in consumed:
			continue
		var p: Array = record.position
		if _outside(center, Vector3(p[0], p[1], p[2])):
			continue
		var young := AICreatureAgent.new()
		young.name = tag
		young.restore_history(record)
		young.scale = Vector3.ONE * young.ocean_size
		young.cruise_speed *= young.ocean_size
		entities.add_child(young)
		offspring[tag] = young


func _outside(center: Vector2i, point: Vector3) -> bool:
	var offset := (OceanBasin.cell(point) - center).abs()
	return maxi(offset.x, offset.y) > OceanBasin.RADIUS
