class_name DevonianTidalShore
extends Node3D
## Track 2 (Biome Creator): Living 3D Devonian Tidal Shoreline with real NoiseTexture2D PBR maps,
## dichotomous Cooksonia flora, terraced Stromatolite reefs, and stratified shale outcrops.

@export var profile: BiomeProfile = preload("res://resources/biomes/devonian_tidal_shore.tres")
@export var world_size: float = 112.0
@export var grid_resolution: int = 72

var basin: OceanBasin
var water_plane: MeshInstance3D = null


func _ready() -> void:
	var ocean := WorldSaveManager.in_ocean()
	basin = OceanBasin.new()
	basin.ocean = ocean
	if not ocean:
		_build_sloped_terrain()
		basin.floor_material = $ShorelineTerrainBody.get_child(0).material_override
		_build_cooksonia_multimesh()
		_build_stromatolite_domes()
		_build_coastal_shale_outcrops()
	add_child(basin)
	_build_tidal_water()
	basin.follow([Vector3.ZERO])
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
	plane.size = Vector2(420, 420)
	plane.subdivide_width = 64
	plane.subdivide_depth = 64
	water_plane.mesh = plane
	var sh := load("res://modules/biomes/shaders/tidal_water.gdshader") as Shader
	var sm := ShaderMaterial.new()
	sm.shader = sh
	var wl := profile.water_level_y if profile else 0.25
	sm.set_shader_parameter("water_level_y", wl)
	sm.set_shader_parameter("open_ocean", basin.ocean)
	water_plane.material_override = sm
	water_plane.position.y = wl
	add_child(water_plane)


func _append_organic_branch(st: SurfaceTool, pts: Array[Vector3], radii: Array[float], colors: Array[Color], radial: int = 7) -> void:
	var n := pts.size()
	var rings: Array = []
	var prev_up := Vector3.RIGHT
	for i in range(n):
		var tang := (pts[1] - pts[0]).normalized() if i == 0 else ((pts[n - 1] - pts[n - 2]).normalized() if i == n - 1 else (pts[i + 1] - pts[i - 1]).normalized())
		if tang.length_squared() < 0.00001:
			tang = Vector3.UP
		var right := tang.cross(prev_up)
		if right.length_squared() < 0.0001:
			right = tang.cross(Vector3.FORWARD)
		right = right.normalized()
		var up := right.cross(tang).normalized()
		prev_up = up
		var r := radii[i]
		var ring: Array[Vector3] = []
		for s in range(radial + 1):
			var ang := float(s) / float(radial) * TAU
			ring.append(pts[i] + (right * cos(ang) + up * sin(ang)) * r)
		rings.append(ring)

	for i in range(n - 1):
		var c0 := colors[i]
		var c1 := colors[i + 1]
		for s in range(radial):
			var u0 := float(s) / float(radial)
			var u1 := float(s + 1) / float(radial)
			st.set_color(c0); st.set_uv(Vector2(u0, float(i) / float(n - 1))); st.add_vertex(rings[i][s])
			st.set_color(c0); st.set_uv(Vector2(u1, float(i) / float(n - 1))); st.add_vertex(rings[i][s + 1])
			st.set_color(c1); st.set_uv(Vector2(u1, float(i + 1) / float(n - 1))); st.add_vertex(rings[i + 1][s + 1])

			st.set_color(c0); st.set_uv(Vector2(u0, float(i) / float(n - 1))); st.add_vertex(rings[i][s])
			st.set_color(c1); st.set_uv(Vector2(u1, float(i + 1) / float(n - 1))); st.add_vertex(rings[i + 1][s + 1])
			st.set_color(c1); st.set_uv(Vector2(u0, float(i + 1) / float(n - 1))); st.add_vertex(rings[i + 1][s])

	var tip_dir := (pts[n - 1] - pts[n - 2]).normalized()
	var tip_apex := pts[n - 1] + tip_dir * (radii[n - 1] * 0.7)
	for s in range(radial):
		st.set_color(colors[n - 1]); st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(rings[n - 1][s])
		st.set_color(colors[n - 1]); st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(rings[n - 1][s + 1])
		st.set_color(colors[n - 1]); st.set_uv(Vector2(0.5, 1.0)); st.add_vertex(tip_apex)


func _build_cooksonia_mesh() -> ArrayMesh:
	## Sculpts a real Devonian Cooksonia tuft with dichotomous Y-branches and golden sporangia tips.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var col_base := Color("#3d5c1e")
	var col_stem := Color("#5f8d2d")
	var col_tip := Color("#d9a326")

	# Build a cluster of 3 variably angled Y-forked Cooksonia stalks per tuft
	var stalks := [
		{"off": Vector3(0.0, 0.0, 0.0), "h": 1.0, "ang": 0.0},
		{"off": Vector3(0.14, 0.0, 0.09), "h": 0.78, "ang": 2.1},
		{"off": Vector3(-0.12, 0.0, 0.11), "h": 0.65, "ang": 4.2},
	]
	for sk in stalks:
		var o: Vector3 = sk["off"]
		var h: float = sk["h"]
		var rot := Basis(Vector3.UP, float(sk["ang"]))
		var fork_pt := o + rot * Vector3(0.03, 0.48 * h, 0.0)
		# Main lower stalk
		_append_organic_branch(
			st,
			[o + Vector3(0.0, -0.08, 0.0), o + rot * Vector3(0.015, 0.24 * h, 0.01), fork_pt],
			[0.055 * h, 0.038 * h, 0.030 * h],
			[col_base, col_stem, col_stem],
			7
		)
		# Left & right Y-forked branches swelling into bulbous sporangia cups
		for side in [-1.0, 1.0]:
			var b1 := fork_pt + rot * Vector3(0.12 * side * h, 0.26 * h, 0.04 * side * h)
			var b2 := fork_pt + rot * Vector3(0.22 * side * h, 0.46 * h, 0.07 * side * h)
			var cup := fork_pt + rot * Vector3(0.24 * side * h, 0.54 * h, 0.08 * side * h)
			_append_organic_branch(
				st,
				[fork_pt, b1, b2, cup],
				[0.026 * h, 0.020 * h, 0.055 * h, 0.036 * h],
				[col_stem, col_stem, col_tip, col_tip],
				7
			)

	st.generate_normals()
	st.generate_tangents()
	return st.commit()


func _build_cooksonia_multimesh() -> void:
	var count := profile.cooksonia_flora_count if profile else 120
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = count
	mm.mesh = _build_cooksonia_mesh()

	var rng := RandomNumberGenerator.new()
	rng.seed = 385000
	for i in range(count):
		var px := rng.randf_range(2.2, 34.0)
		var pz := rng.randf_range(-34.0, 34.0)
		var py := get_terrain_height(px, pz)
		if py < (profile.water_level_y if profile else 0.25) + 0.1:
			px += 3.5
			py = get_terrain_height(px, pz)
		var scl := rng.randf_range(0.75, 1.45)
		var basis := Basis.IDENTITY.rotated(Vector3.UP, rng.randf_range(0.0, TAU))
		basis = basis.rotated(Vector3.RIGHT, rng.randf_range(-0.12, 0.12))
		basis = basis.rotated(Vector3.FORWARD, rng.randf_range(-0.12, 0.12))
		basis = basis.scaled(Vector3(scl, scl * rng.randf_range(0.85, 1.25), scl))
		mm.set_instance_transform(i, Transform3D(basis, Vector3(px, py - 0.03, pz)))

	var mmi := MultiMeshInstance3D.new()
	mmi.name = "CooksoniaFlora"
	mmi.multimesh = mm
	var mat := PBRTextureFactory.make_pbr_standard_material(
		"cooksonia", Color("#8aa86e"), Color("#ffffff"), 0.09, 0.50, 0.82, 5.0
	)
	mat.vertex_color_use_as_albedo = true
	mmi.material_override = mat
	add_child(mmi)


func _build_stromatolite_mesh() -> ArrayMesh:
	## Sculpts a terraced, fluted calcified stromatolite reef mound with layered microbial ledges.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var rings := 10
	var radial := 18
	var grid: Array = []

	for r in range(rings):
		var v := float(r) / float(rings - 1)
		var profile_r := sin(clampf(0.15 + v * 0.85, 0.0, 1.0) * PI * 0.5)
		var dome_r := (1.0 - pow(v, 1.75)) * 1.12 + 0.08 * sin(v * PI * 5.0)
		var y := pow(v, 0.82) * 0.92 - 0.18
		var ring: Array[Vector3] = []
		for s in range(radial + 1):
			var u := float(s) / float(radial)
			var ang := u * TAU
			var lobe := 1.0 + 0.18 * sin(ang * 3.0 + 0.6) + 0.10 * cos(ang * 5.0 - v * 2.5)
			var rad := maxf(0.05, dome_r * profile_r * lobe)
			ring.append(Vector3(cos(ang) * rad, y, sin(ang) * rad))
		grid.append(ring)

	for r in range(rings - 1):
		var v0 := float(r) / float(rings - 1)
		var v1 := float(r + 1) / float(rings - 1)
		for s in range(radial):
			var u0 := float(s) / float(radial)
			var u1 := float(s + 1) / float(radial)
			st.set_uv(Vector2(u0, v0)); st.add_vertex(grid[r][s])
			st.set_uv(Vector2(u1, v0)); st.add_vertex(grid[r][s + 1])
			st.set_uv(Vector2(u1, v1)); st.add_vertex(grid[r + 1][s + 1])

			st.set_uv(Vector2(u0, v0)); st.add_vertex(grid[r][s])
			st.set_uv(Vector2(u1, v1)); st.add_vertex(grid[r + 1][s + 1])
			st.set_uv(Vector2(u0, v1)); st.add_vertex(grid[r + 1][s])

	var top_apex := Vector3(0.0, 0.78, 0.0)
	for s in range(radial):
		st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(grid[rings - 1][s])
		st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(grid[rings - 1][s + 1])
		st.set_uv(Vector2(0.5, 1.0)); st.add_vertex(top_apex)

	st.generate_normals()
	st.generate_tangents()
	return st.commit()


func _build_stromatolite_domes() -> void:
	var count := profile.stromatolite_dome_count if profile else 24
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = count
	mm.mesh = _build_stromatolite_mesh()

	var rng := RandomNumberGenerator.new()
	rng.seed = 420000
	for i in range(count):
		var px := rng.randf_range(-28.0, -2.5)
		var pz := rng.randf_range(-28.0, 28.0)
		var py := get_terrain_height(px, pz)
		var s := rng.randf_range(0.75, 1.65)
		var basis := Basis.IDENTITY.rotated(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(s, s * rng.randf_range(0.65, 1.15), s))
		mm.set_instance_transform(i, Transform3D(basis, Vector3(px, py - 0.05, pz)))

	var mmi := MultiMeshInstance3D.new()
	mmi.name = "StromatoliteReefs"
	mmi.multimesh = mm
	mmi.material_override = PBRTextureFactory.make_pbr_standard_material(
		"stromatolite", Color("#22341c"), Color("#5d7840"), 0.06, 0.58, 0.90, 10.0, FastNoiseLite.TYPE_CELLULAR
	)
	add_child(mmi)
	_add_rock_collision(mm)


func _build_shale_rock_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := 6
	var radial := 10
	var grid: Array = []
	for r in range(rings):
		var v := float(r) / float(rings - 1)
		var y := v * 0.65 - 0.15
		var taper := 1.0 - pow(v, 1.9) * 0.72
		var ring: Array[Vector3] = []
		for s in range(radial + 1):
			var ang := float(s) / float(radial) * TAU
			var crag := 1.0 + 0.25 * sin(ang * 2.0 + 0.4) + 0.16 * cos(ang * 3.0 + v * 2.0)
			var rx := 0.85 * taper * crag
			var rz := 0.58 * taper * crag
			ring.append(Vector3(cos(ang) * rx, y, sin(ang) * rz))
		grid.append(ring)

	for r in range(rings - 1):
		for s in range(radial):
			st.set_uv(Vector2(0, 0)); st.add_vertex(grid[r][s])
			st.set_uv(Vector2(1, 0)); st.add_vertex(grid[r][s + 1])
			st.set_uv(Vector2(1, 1)); st.add_vertex(grid[r + 1][s + 1])
			st.set_uv(Vector2(0, 0)); st.add_vertex(grid[r][s])
			st.set_uv(Vector2(1, 1)); st.add_vertex(grid[r + 1][s + 1])
			st.set_uv(Vector2(0, 1)); st.add_vertex(grid[r + 1][s])

	var cap := Vector3(0.05, 0.52, -0.04)
	for s in range(radial):
		st.set_uv(Vector2(0, 1)); st.add_vertex(grid[rings - 1][s])
		st.set_uv(Vector2(1, 1)); st.add_vertex(grid[rings - 1][s + 1])
		st.set_uv(Vector2(0.5, 1)); st.add_vertex(cap)

	st.generate_normals()
	st.generate_tangents()
	return st.commit()


func _build_coastal_shale_outcrops() -> void:
	var count := 32
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = count
	mm.mesh = _build_shale_rock_mesh()

	var rng := RandomNumberGenerator.new()
	rng.seed = 490000
	for i in range(count):
		var px := rng.randf_range(-2.0, 28.0)
		var pz := rng.randf_range(-30.0, 30.0)
		var py := get_terrain_height(px, pz)
		var sx := rng.randf_range(0.65, 1.75)
		var sy := rng.randf_range(0.45, 1.15)
		var sz := rng.randf_range(0.65, 1.65)
		var basis := Basis.IDENTITY.rotated(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(sx, sy, sz))
		mm.set_instance_transform(i, Transform3D(basis, Vector3(px, py - 0.08, pz)))

	var mmi := MultiMeshInstance3D.new()
	mmi.name = "DevonianShaleOutcrops"
	mmi.multimesh = mm
	mmi.material_override = PBRTextureFactory.make_pbr_standard_material(
		"shale_rock", Color("#2a2622"), Color("#564c42"), 0.055, 0.62, 0.92, 11.0, FastNoiseLite.TYPE_CELLULAR
	)
	add_child(mmi)
	_add_rock_collision(mm)

## Bake the instance transforms into one static collider so slopes and rock tops
## agree with the rendered mesh, including nonuniformly scaled outcrops.
func _add_rock_collision(instances: MultiMesh) -> void:
	var source_faces := instances.mesh.get_faces()
	var faces := PackedVector3Array()
	for index in range(instances.instance_count):
		faces.append_array(instances.get_instance_transform(index) * source_faces)
	if faces.is_empty():
		return
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	var collider := CollisionShape3D.new()
	collider.shape = shape
	var body := StaticBody3D.new()
	body.add_child(collider)
	add_child(body)


func _physics_process(_delta: float) -> void:
	var points: Array[Vector3] = []
	var local_player: CreatureRig
	for rig: CreatureRig in get_tree().get_nodes_in_group("player_creatures"):
		points.append(rig.global_position)
		if rig.is_multiplayer_authority():
			local_player = rig
	if points.is_empty():
		return
	basin.follow(points)
	if local_player:
		var p := local_player.global_position
		water_plane.position.x = floorf(p.x / OceanBasin.TILE) * OceanBasin.TILE
		water_plane.position.z = floorf(p.z / OceanBasin.TILE) * OceanBasin.TILE
