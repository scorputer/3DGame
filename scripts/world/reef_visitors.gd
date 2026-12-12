extends RefCounted
## A bounded population around the current patch. Each swimmer's appearance,
## habits and starting place come from its own world seed, independent of order.
const Examples := preload("res://resources/creature/creature_examples.gd")
const WIDTH := 10.0
const NAMES := ["Glow drifter", "Copper grazer", "Ribbon scout", "Tide skater", "Ember dart"]
const PALETTE := ["#5ecfcb", "#be628d", "#da853e", "#874abb", "#368ed0", "#91bf52"]
var residents := {}
var previous := Vector2i(900000, 900000)


func stream(player: CreatureRig, entities: Node3D, records: Dictionary) -> void:
	var center := Vector2i(floori(player.position.x / WIDTH + 0.5), floori(player.position.z / WIDTH + 0.5))
	if not player.ocean_life:
		center = Vector2i.ZERO
	if center == previous:
		return
	previous = center
	var keep := {}
	var seed_value := int(WorldSaveManager.active_world_meta.get("seed", 0))
	var consumed: Array = WorldSaveManager.active_world_meta.get("consumed_animals", [])
	# The first patch has a small group in front of the normal hatch camera.
	if center.length_squared() <= 2:
		for i in range(3):
			var key := "visitor_nest_%d" % i
			keep[key] = true
			if key in consumed or residents.has(key):
				continue
			var rng := _random(seed_value, key)
			var site: Vector2 = OceanWater.START + [Vector2(1.62,-1.74), Vector2(-1.4,-2.26), Vector2(2.15,-1.15)][i] * rng.randf_range(0.92,1.15)
			if not player.ocean_life:
				site = Vector2(-6.0, 0) + (site - OceanWater.START) * 2.65
			var style := 4 if i == 2 else ((posmod(seed_value, 4) + 1 + 2*i) % 4)
			_add(key, style, site, rng, player.ocean_life, entities, records)
	if player.ocean_life:
		for x in range(center.x-1, center.x+2):
			for z in range(center.y-1, center.y+2):
				if x == 0 and z == 0:
					continue
				var key := "visitor_%d_%d" % [x,z]
				keep[key] = true
				if key in consumed or residents.has(key):
					continue
				var rng := _random(seed_value, key)
				var site := Vector2(x,z)*WIDTH + Vector2(rng.randf_range(-2.8,2.8), rng.randf_range(-2.8,2.8))
				var style := 4 if posmod(x + 2*z + seed_value, 4) == 0 else rng.randi_range(0,3)
				_add(key, style, site, rng, true, entities, records)
	for key in residents.keys():
		var animal: AICreatureAgent = residents[key] if is_instance_valid(residents[key]) else null
		if not animal or animal.is_queued_for_deletion():
			residents.erase(key)
		elif not keep.has(key) and animal.position.distance_to(player.position) > 8.0:
			records[key] = animal.history()
			entities.remove_child(animal)
			animal.queue_free()
			residents.erase(key)


func _random(world_seed: int, key: String) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([world_seed, key])
	return rng


func _add(key: String, style: int, site: Vector2, rng: RandomNumberGenerator, ocean: bool, entities: Node3D, records: Dictionary) -> void:
	var animal := AICreatureAgent.new()
	animal.name = key
	animal.role = "predator" if style == 4 else "forager"
	animal.visitor_style = style
	animal.budding = style in [0,1]
	var dna := Examples.make(["Moon jelly", "Tide snail", "Octopus", "Sea star"][style]) if style < 4 else CreatureDNA.create_default()
	if style == 4:
		dna.apply_skin_defaults("chitin")
		dna.spine_length_scale = 1.15
		dna.body_girth_scale = 0.87
		Examples._add(dna, "fork_tail", 0.935, PI/2, 0.58)
		Examples._add(dna, "beak", 0.09, -PI/2, 0.64)
		Examples._add(dna, "quills", 0.52, PI/2, 0.72)
	elif style == 2:
		Examples._pair(dna, "paddle_fin", 0.45, 0.35, 0.62)
		animal.paddle_carrier = true
	elif style == 3:
		dna.arm_count = rng.randi_range(4,7)
		dna.arm_reach = rng.randf_range(0.5,0.89)
	dna.budding = animal.budding
	dna.species_name = NAMES[style]
	dna.base_color_hex = "#de4023" if style == 4 else PALETTE[rng.randi_range(0,PALETTE.size()-1)]
	dna.highlight_color_hex = "#ffba43" if style == 4 else "#" + Color.from_hsv(rng.randf(), 0.48, 0.98).to_html(false)
	dna.recompute_hash()
	animal.visitor_dna = dna
	animal.patrol_time = rng.randf_range(0.0,TAU)
	animal.ocean_size = rng.randf_range(0.18,0.29) if ocean else 1.0
	animal.scale = Vector3.ONE * animal.ocean_size
	animal.cruise_speed *= animal.ocean_size * [0.46,0.63,1.05,0.55,1.12][style]
	var y := OceanWater.bed(site.x,site.y,int(WorldSaveManager.active_world_meta.get("seed", 0))) + 0.51 if ocean else DevonianTidalShore.get_terrain_height(site.x,site.y) + 0.55
	animal.position = Vector3(site.x, y, site.y)
	animal.forage_site = animal.position
	animal.restore_history(records.get(key, {}))
	entities.add_child(animal)
	residents[key] = animal
