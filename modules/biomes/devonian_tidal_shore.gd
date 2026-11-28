class_name DevonianTidalShore
extends Node3D
## Track 2 (Biome Creator): Living 3D Devonian Tidal Shoreline with real NoiseTexture2D PBR maps.

@export var profile: BiomeProfile = preload("res://resources/biomes/devonian_tidal_shore.tres")
@export var world_size: float = 72.0
@export var grid_resolution: int = 52

var water_plane: MeshInstance3D = null


func _ready() -> void:
	_build_sloped_terrain()
	_build_tidal_water()
	_build_cooksonia_multimesh()
	_build_stromatolite_domes()
	GameEventBus.biome_loaded.emit(profile)


static func get_terrain_height(x: float, z: float) -> float:
	var coastal_slope := clampf((x + 1.5) * 0.16, -2.6, 2.8)
	var ripples := sin(x * 0.18) * 0.32 + cos(z * 0.22) * 0.38
	var tidal_channel := -0.45 * exp(-pow(z * 0.18, 2.0)) * clampf(1.0 - absf(x) * 0.06, 0.0, 1.0)
	return coastal_slope + ripples + tidal_channel


func _build_sloped_terrain() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var half := world_size * 0.5
	var step := world_size / float(grid_resolution)

	for gz in range(grid_resolution):
		for gx in range(grid_resolution):
			var x0 := -half + gx * step
			var x1 := x0 + step
			var z0 := -half + gz * step
			var z1 := z0 + step

			var p00 := Vector3(x0, get_terrain_height(x0, z0), z0)
			var p10 := Vector3(x1, get_terrain_height(x1, z0), z0)
			var p01 := Vector3(x0, get_terrain_height(x0, z1), z1)
			var p11 := Vector3(x1, get_terrain_height(x1, z1), z1)

			_add_tri(st, p00, p10, p11, half)
			_add_tri(st, p00, p11, p01, half)

	st.generate_normals()
	st.generate_tangents()
	var terrain_mesh := st.commit()

	var body := StaticBody3D.new()
	body.name = "ShorelineTerrainBody"
	var mi := MeshInstance3D.new()
	mi.mesh = terrain_mesh

	var sh := load("res://modules/biomes/shaders/devonian_terrain_pbr.gdshader") as Shader
	var sm := ShaderMaterial.new()
	sm.shader = sh
	sm.set_shader_parameter("water_level_y", profile.water_level_y if profile else 0.25)
	sm.set_shader_parameter("reef_albedo", PBRTextureFactory.get_noise_albedo_map("reef", FastNoiseLite.TYPE_CELLULAR, 0.035, Color("#0a1926"), Color("#1b3a4b")))
	sm.set_shader_parameter("reef_normal", PBRTextureFactory.get_noise_normal_map("reef", FastNoiseLite.TYPE_CELLULAR, 0.035, 8.0))
	sm.set_shader_parameter("silt_albedo", PBRTextureFactory.get_noise_albedo_map("silt", FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.045, Color("#241e18"), Color("#4a3d2e")))
	sm.set_shader_parameter("silt_normal", PBRTextureFactory.get_noise_normal_map("silt", FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.045, 5.0))
	sm.set_shader_parameter("land_albedo", PBRTextureFactory.get_noise_albedo_map("land", FastNoiseLite.TYPE_PERLIN, 0.04, Color("#3f3524"), Color("#395224")))
	sm.set_shader_parameter("land_normal", PBRTextureFactory.get_noise_normal_map("land", FastNoiseLite.TYPE_PERLIN, 0.04, 7.0))
	mi.material_override = sm
	body.add_child(mi)

	var col := CollisionShape3D.new()
	col.shape = terrain_mesh.create_trimesh_shape()
	body.add_child(col)
	add_child(body)


func _add_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, half: float) -> void:
	for p in [a, b, c]:
		st.set_uv(Vector2((p.x + half) / (half * 2.0), (p.z + half) / (half * 2.0)))
		st.add_vertex(p)


func _build_tidal_water() -> void:
	water_plane = MeshInstance3D.new()
	water_plane.name = "TidalWaterSurface"
	var plane := PlaneMesh.new()
	plane.size = Vector2(world_size, world_size)
	plane.subdivide_width = 48
	plane.subdivide_depth = 48
	water_plane.mesh = plane
	var sh := load("res://modules/biomes/shaders/tidal_water.gdshader") as Shader
	var sm := ShaderMaterial.new()
	sm.shader = sh
	water_plane.material_override = sm
	water_plane.position.y = profile.water_level_y if profile else 0.25
	add_child(water_plane)


func _build_cooksonia_multimesh() -> void:
	var count := profile.cooksonia_flora_count if profile else 120
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = count

	var stem_mesh := CylinderMesh.new()
	stem_mesh.top_radius = 0.04
	stem_mesh.bottom_radius = 0.08
	stem_mesh.height = 1.45
	mm.mesh = stem_mesh

	var rng := RandomNumberGenerator.new()
	rng.seed = 385000
	for i in range(count):
		var px := rng.randf_range(3.0, world_size * 0.42)
		var pz := rng.randf_range(-world_size * 0.42, world_size * 0.42)
		var py := get_terrain_height(px, pz)
		var scale_y := rng.randf_range(0.7, 1.55)
		var basis := Basis.IDENTITY.rotated(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(1.0, scale_y, 1.0))
		mm.set_instance_transform(i, Transform3D(basis, Vector3(px, py + 0.65 * scale_y, pz)))

	var mmi := MultiMeshInstance3D.new()
	mmi.name = "CooksoniaFlora"
	mmi.multimesh = mm
	mmi.material_override = PBRTextureFactory.make_pbr_standard_material(
		"cooksonia", Color("#2d4f16"), Color("#659b2a"), 0.08, 0.55, 0.85, 5.0
	)
	add_child(mmi)


func _build_stromatolite_domes() -> void:
	var count := profile.stromatolite_dome_count if profile else 24
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = count

	var dome_mesh := SphereMesh.new()
	dome_mesh.radius = 0.95
	dome_mesh.height = 1.1
	mm.mesh = dome_mesh

	var rng := RandomNumberGenerator.new()
	rng.seed = 420000
	for i in range(count):
		var px := rng.randf_range(-world_size * 0.42, -3.5)
		var pz := rng.randf_range(-world_size * 0.42, world_size * 0.42)
		var py := get_terrain_height(px, pz)
		var s := rng.randf_range(0.65, 1.45)
		var basis := Basis.IDENTITY.scaled(Vector3(s, s * 0.65, s))
		mm.set_instance_transform(i, Transform3D(basis, Vector3(px, py, pz)))

	var mmi := MultiMeshInstance3D.new()
	mmi.name = "StromatoliteReefs"
	mmi.multimesh = mm
	mmi.material_override = PBRTextureFactory.make_pbr_standard_material(
		"stromatolite", Color("#25361a"), Color("#547032"), 0.05, 0.65, 0.92, 9.0, FastNoiseLite.TYPE_CELLULAR
	)
	add_child(mmi)
