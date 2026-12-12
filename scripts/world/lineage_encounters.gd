extends RefCounted
## One local adult per lineage and region. Persist its identity, memories and
## resting time. A call never converts a different species into a mate.
static func related(player: CreatureRig, animal: AICreatureAgent) -> bool:
	var dna := player.active_dna
	var other := animal._rig_visual.active_dna
	return not dna.lineage_id.is_empty() and other.lineage_id == dna.lineage_id and other.body_plan == dna.body_plan


static func compatible(player: CreatureRig, animal: AICreatureAgent) -> bool:
	return not player.active_dna.budding and related(player, animal) and not animal._rig_visual.active_dna.budding and animal.can_mate_player()


static func find_site(player: CreatureRig) -> Vector3:
	var radius := (1.48 + player.body_size * 2.0) if player.ocean_life else 3.35
	var forward := -player.camera.global_basis.z.slide(Vector3.UP).normalized()
	var space := player.get_world_3d().direct_space_state
	var query := PhysicsShapeQueryParameters3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.16 + player.body_size * 0.31
	query.shape = sphere
	query.exclude = [player.get_rid()]
	query.collision_mask = 1
	for i in range(12):
		var pos := player.global_position + forward.rotated(Vector3.UP, (0.5 + i) * TAU/12) * radius
		if player.ocean_life:
			pos.y = maxf(pos.y, OceanWater.bed(pos.x, pos.z, int(WorldSaveManager.active_world_meta.seed)) + 0.44)
		else:
			pos.y = maxf(pos.y, DevonianTidalShore.get_terrain_height(pos.x, pos.z) + 0.08)
		var offset := Vector3.UP * maxf(0.16, player.body_size * 0.74)
		query.transform = Transform3D(Basis.IDENTITY, pos + offset)
		query.motion = Vector3.ZERO
		if not space.intersect_shape(query, 1).is_empty():
			continue
		query.motion = player.global_position - pos
		if space.cast_motion(query)[0] > 0.999:
			return pos
	return Vector3.INF


static func invite(player: CreatureRig, entities: Node3D, records: Dictionary) -> AICreatureAgent:
	var parent := player.active_dna
	var cell := OceanBasin.cell(player.position)
	var key := "kin_%s_%s_%d_%d" % [parent.lineage_id.sha256_text().left(16), parent.body_plan, cell.x, cell.y]
	if key in WorldSaveManager.active_world_meta.get("consumed_animals", []):
		return null
	var existing := entities.get_node_or_null(key) as AICreatureAgent
	if existing:
		return existing if compatible(player, existing) else null
	var site := find_site(player)
	if not site.is_finite():
		return null
	var kin := AICreatureAgent.new()
	kin.name = key
	kin.position = site
	kin.forage_site = site
	kin.kin_dna = parent.duplicate(true) as CreatureDNA
	# Individual variation keeps the two silhouettes familiar and distinguishable.
	var accent := Color("#ffb079") if hash(key) % 2 == 0 else Color("#b7fbff")
	kin.kin_dna.base_color_hex = "#" + Color(parent.base_color_hex).lerp(accent, 0.24).to_html(false)
	kin.kin_dna.biolum_color_hex = "#" + accent.to_html(false)
	kin.kin_dna.recompute_hash()
	if player.ocean_life:
		kin.ocean_size = clampf(player.body_size * 1.08, 0.20, 0.49)
		kin.scale = Vector3.ONE * kin.ocean_size
		kin.cruise_speed *= kin.ocean_size
	kin.restore_history(records.get(key, {}))
	kin.forage_site = kin.position
	entities.add_child(kin)
	return kin if compatible(player, kin) else null
