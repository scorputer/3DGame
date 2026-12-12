class_name NutrientSpore
extends Area3D
## Track 3 (Game Interactions): Collectible glowing organic nutrient spore pod.

@export var ep_value: int = 8
@export var respawn_bounds: float = 24.0

# Extra query bit on ocean terrain and outcrops; their normal gameplay bit stays enabled.
const OCEAN_SURFACE_LAYER := 1 << 8
const MESH_RADIUS := 0.29
const MESH_BOB := 0.18

var ocean_patch := false
var _needs_clearance := false
var patch_seed := 0
var _home := Vector3.ZERO
var _next_bite := 0.0
# Instances share the same low-detail geometry and materials across streamed patches.
static var _ocean_core: Mesh
static var _ocean_petal: Mesh
var _mesh: Node3D = null
var _base_y: float = 1.0
var _t: float = 0.0


func _ready() -> void:
	add_to_group("nutrient_spores")
	_home = position
	if ocean_patch:
		_needs_clearance = true
		var bites: Dictionary = WorldSaveManager.active_world_meta.get("ocean_food", {})
		if bites.has(str(patch_seed)):
			_shift_patch(int(bites[str(patch_seed)]))
	_base_y = global_position.y
	_mesh = Node3D.new()

	# Inner glowing nucleus
	var core := MeshInstance3D.new()
	if ocean_patch and _ocean_core:
		core.mesh = _ocean_core
	else:
		var sph := SphereMesh.new()
		if ocean_patch:
			sph.radial_segments = 10
			sph.rings = 4
		sph.radius = 0.20
		sph.height = 0.40
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.08, 0.48, 0.24)
		mat.emission_enabled = true
		mat.emission = Color(0.16, 0.82, 0.42)
		mat.emission_energy_multiplier = 0.55
		mat.roughness = 0.22
		sph.material = mat
		core.mesh = sph
		if ocean_patch:
			_ocean_core = sph
	if ocean_patch:
		core.visibility_range_end = 18.0
	_mesh.add_child(core)

	# Outer organic ribbed spore petals / cilia ring
	var petal := _ocean_petal if ocean_patch else null
	if not petal:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.32, 0.88, 0.48, 0.78)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.emission_enabled = true
		mat.emission = Color(0.18, 0.72, 0.36)
		mat.emission_energy_multiplier = 0.35
		mat.roughness = 0.18
		var cap := CapsuleMesh.new()
		if ocean_patch:
			cap.radial_segments = 8
			cap.rings = 2
		cap.radius = 0.075
		cap.height = 0.58
		cap.material = mat
		petal = cap
		if ocean_patch:
			_ocean_petal = petal
	for i in range(4):
		var lobe := MeshInstance3D.new()
		lobe.mesh = petal
		lobe.rotation_degrees = Vector3(52.0, float(i) * 45.0, 0.0)
		if ocean_patch:
			lobe.visibility_range_end = 18.0
		_mesh.add_child(lobe)

	add_child(_mesh)

	var col := CollisionShape3D.new()
	var s := SphereShape3D.new()
	s.radius = 0.85
	col.shape = s
	add_child(col)
	body_entered.connect(_on_body_entered)
	set_physics_process(ocean_patch)


func _process(delta: float) -> void:
	_t += delta
	_next_bite = maxf(0.0, _next_bite - delta)
	if _mesh:
		_mesh.position.y = sin(_t * 2.8) * MESH_BOB
		_mesh.rotate_y(delta * 1.4)


func _physics_process(_delta: float) -> void:
	if not _needs_clearance:
		set_physics_process(false)
		return
	_needs_clearance = false
	set_physics_process(false)
	# The tiles and their static shapes are registered by the first physics update.
	# Clearance only moves overlapped patches, keeping their deterministic X/Z and bite identity.
	var point := global_position
	var radius := MESH_RADIUS * scale.x
	var clearance := (MESH_RADIUS + MESH_BOB) * scale.y + 0.01
	var y := point.y
	var space := get_world_3d().direct_space_state
	for offset: Vector3 in [Vector3.ZERO, Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
		var sample := point + offset * radius
		var query := PhysicsRayQueryParameters3D.create(sample + Vector3.UP * 2.5, sample - Vector3.UP * clearance, OCEAN_SURFACE_LAYER)
		var hit := space.intersect_ray(query)
		if not hit.is_empty():
			y = maxf(y, (hit.position as Vector3).y + clearance)
	global_position.y = y


func _on_body_entered(body: Node3D) -> void:
	if _next_bite > 0.0 or is_queued_for_deletion():
		return
	if body is CreatureRig:
		if body.driven_by_agent or body.preview_mode:
			return
		var gain := roundi(ep_value * body.active_dna.food_efficiency("spores"))
		body.consume_nutrients(gain)
		body.hydration = minf(100.0, body.hydration + 8.0)
		GameEventBus.creature_fed.emit(body.name, gain, global_position)
	elif body is AICreatureAgent and (body.paddle_carrier or (ocean_patch and body.role == "forager")) and body.feeding_pause <= 0.0:
		body.eat_spore()
	else:
		return
	GameEventBus.food_eaten.emit(body, "spores")
	if ocean_patch:
		_next_bite = 0.45
		var bites: Dictionary = WorldSaveManager.active_world_meta.get("ocean_food", {})
		var count := int(bites.get(str(patch_seed), 0)) + 1
		bites[str(patch_seed)] = count
		WorldSaveManager.active_world_meta["ocean_food"] = bites
		_shift_patch(count)
		return
	var nx := randf_range(-respawn_bounds, respawn_bounds)
	var nz := randf_range(-respawn_bounds, respawn_bounds)
	var ny := DevonianTidalShore.get_terrain_height(nx, nz) + 0.85
	if WorldSaveManager.in_discovery():
		ny = maxf(-0.32, ny)
	global_position = Vector3(nx, ny, nz)
	_base_y = ny

func _shift_patch(count: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([patch_seed, count])
	var p := _home + Vector3(rng.randf_range(-1.8, 1.8), 0, rng.randf_range(-1.8, 1.8))
	position = p
	global_position.y = OceanWater.bed(global_position.x, global_position.z, int(WorldSaveManager.active_world_meta.seed)) + 0.43
	_needs_clearance = true
	set_physics_process(true)
