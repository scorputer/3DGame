class_name OceanBasin
extends Node3D
## Stream a square neighborhood. Boundary vertices come from the same world-space samples.
const TILE := 28.0
const STEPS := 18
const RADIUS := 2
var ocean := true
var world_seed := 0
var tiles := {}
var _centers: Array[Vector2i] = []
var floor_material: Material
var rock_material: Material
var rock_mesh := SphereMesh.new()


static func cell(point: Vector3) -> Vector2i:
	return Vector2i(floori(point.x / TILE), floori(point.z / TILE))


func _ready() -> void:
	world_seed = int(WorldSaveManager.active_world_meta.get("seed", 0))
	if ocean:
		var material := ShaderMaterial.new()
		material.shader = preload("res://modules/biomes/shaders/basin_floor.gdshader")
		floor_material = material
	rock_material = PBRTextureFactory.make_pbr_standard_material("pillow_basalt", Color("#263840"), Color("#67777a"), 0.07, 0.83, 0.55, 6.0)
	rock_mesh.radial_segments = 12
	rock_mesh.rings = 5


func follow(points: Array[Vector3]) -> void:
	var centers: Array[Vector2i] = []
	for point in points:
		var key := cell(point)
		if key not in centers:
			centers.append(key)
	if centers == _centers:
		return
	_centers = centers
	var wanted := {}
	for center in centers:
		for z in range(center.y - RADIUS, center.y + RADIUS + 1):
			for x in range(center.x - RADIUS, center.x + RADIUS + 1):
				var key := Vector2i(x, z)
				# The original shoreline mesh spans [-56, 56] and stays in place.
				if not ocean and x >= -2 and x < 2 and z >= -2 and z < 2:
					continue
				wanted[key] = true
				if not tiles.has(key):
					tiles[key] = _make_tile(key)
	for key in tiles.keys():
		if not wanted.has(key):
			# Remove immediately so a rapid return cannot create overlapping colliders.
			var old: Node3D = tiles[key]
			remove_child(old)
			old.queue_free()
			tiles.erase(key)


func height_at(x: float, z: float) -> float:
	return OceanWater.bed(x, z, world_seed) if ocean else DevonianTidalShore.get_terrain_height(x, z)


func _make_tile(key: Vector2i) -> Node3D:
	var tile := Node3D.new()
	tile.position = Vector3(key.x * TILE, 0, key.y * TILE)
	add_child(tile)
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	for z in range(STEPS + 1):
		for x in range(STEPS + 1):
			var p := Vector3(x * TILE / STEPS, 0, z * TILE / STEPS)
			var wx := tile.position.x + p.x
			var wz := tile.position.z + p.z
			p.y = height_at(wx, wz)
			vertices.append(p)
			normals.append(Vector3(height_at(wx - 0.1, wz) - height_at(wx + 0.1, wz), 0.2, height_at(wx, wz - 0.1) - height_at(wx, wz + 0.1)).normalized())
			if z < STEPS and x < STEPS:
				var i := z * (STEPS + 1) + x
				indices.append_array(PackedInt32Array([i, i + 1, i + STEPS + 2, i, i + STEPS + 2, i + STEPS + 1]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var surface := MeshInstance3D.new()
	surface.mesh = mesh
	surface.material_override = floor_material
	tile.add_child(surface)
	var shape := CollisionShape3D.new()
	shape.shape = mesh.create_trimesh_shape()
	var ground := StaticBody3D.new()
	if ocean:
		ground.collision_layer |= NutrientSpore.OCEAN_SURFACE_LAYER
	ground.add_child(shape)
	tile.add_child(ground)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([world_seed, key.x, key.y])
	_add_outcrops(tile, rng)
	if ocean:
		_add_food(tile, rng, key)
	return tile


func _add_outcrops(tile: Node3D, rng: RandomNumberGenerator) -> void:
	var stones := MultiMesh.new()
	stones.transform_format = MultiMesh.TRANSFORM_3D
	stones.mesh = rock_mesh
	stones.instance_count = 40
	var faces := PackedVector3Array()
	var source := rock_mesh.get_faces()
	var patch := Vector2.ZERO
	for i in range(stones.instance_count):
		if i % 5 == 0:
			patch = Vector2(rng.randf_range(3, TILE-3), rng.randf_range(3, TILE-3))
		var p := patch + Vector2(rng.randf_range(-1.8, 1.8), rng.randf_range(-1.8, 1.8))
		var world_x := tile.position.x + p.x
		var world_z := tile.position.z + p.y
		var broad := rng.randf_range(0.55, 2.5)
		# Leave an open silty channel at the starting feeding patch.
		if ocean and Vector2(world_x, world_z).distance_to(OceanWater.START) < 4.0:
			broad *= 0.16
		var scale_axes := Vector3(broad, broad * rng.randf_range(0.38, 0.70), broad * rng.randf_range(0.62, 1.2))
		var pose := Transform3D(Basis(Vector3.UP, rng.randf_range(-PI, PI)).scaled_local(scale_axes), Vector3(p.x, height_at(world_x, world_z), p.y))
		stones.set_instance_transform(i, pose)
		faces.append_array(pose * source)
	var rocks := MultiMeshInstance3D.new()
	rocks.multimesh = stones
	rocks.material_override = rock_material
	tile.add_child(rocks)
	var collision := ConcavePolygonShape3D.new()
	collision.set_faces(faces)
	var shape := CollisionShape3D.new()
	shape.shape = collision
	var body := StaticBody3D.new()
	if ocean:
		body.collision_layer |= NutrientSpore.OCEAN_SURFACE_LAYER
	body.add_child(shape)
	tile.add_child(body)


func _add_food(tile: Node3D, rng: RandomNumberGenerator, key: Vector2i) -> void:
	for i in range(6):
		var x := rng.randf_range(1.0, TILE - 1.0)
		var z := rng.randf_range(1.0, TILE - 1.0)
		var p := Vector2(tile.position.x + x, tile.position.z + z)
		var spore := NutrientSpore.new()
		spore.ocean_patch = true
		spore.patch_seed = hash([world_seed, key.x, key.y, i])
		spore.scale = Vector3.ONE * 0.16
		spore.position = Vector3(x, OceanWater.bed(p.x, p.y, world_seed) + 0.43, z)
		tile.add_child(spore)
