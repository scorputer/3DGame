class_name NutrientSpore
extends Area3D
## Track 3 (Game Interactions): Collectible glowing organic nutrient spore pod.

@export var ep_value: int = 8
@export var respawn_bounds: float = 24.0

var _mesh: Node3D = null
var _base_y: float = 1.0
var _t: float = 0.0


func _ready() -> void:
	add_to_group("nutrient_spores")
	_base_y = global_position.y
	_mesh = Node3D.new()

	# Inner glowing nucleus
	var core := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.20
	sph.height = 0.40
	core.mesh = sph
	var cmat := StandardMaterial3D.new()
	cmat.albedo_color = Color(0.08, 0.48, 0.24)
	cmat.emission_enabled = true
	cmat.emission = Color(0.16, 0.82, 0.42)
	cmat.emission_energy_multiplier = 0.55
	cmat.roughness = 0.22
	core.material_override = cmat
	_mesh.add_child(core)

	# Outer organic ribbed spore petals / cilia ring
	var rib_mat := StandardMaterial3D.new()
	rib_mat.albedo_color = Color(0.32, 0.88, 0.48, 0.78)
	rib_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rib_mat.emission_enabled = true
	rib_mat.emission = Color(0.18, 0.72, 0.36)
	rib_mat.emission_energy_multiplier = 0.35
	rib_mat.roughness = 0.18
	for i in range(4):
		var lobe := MeshInstance3D.new()
		var cap := CapsuleMesh.new()
		cap.radius = 0.075
		cap.height = 0.58
		lobe.mesh = cap
		lobe.rotation_degrees = Vector3(52.0, float(i) * 45.0, 0.0)
		lobe.material_override = rib_mat
		_mesh.add_child(lobe)

	add_child(_mesh)

	var col := CollisionShape3D.new()
	var s := SphereShape3D.new()
	s.radius = 0.85
	col.shape = s
	add_child(col)
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	_t += delta
	if _mesh:
		_mesh.position.y = sin(_t * 2.8) * 0.18
		_mesh.rotate_y(delta * 1.4)


func _on_body_entered(body: Node3D) -> void:
	if body is CreatureRig:
		if body.driven_by_agent or body.preview_mode:
			return
		var gain := roundi(ep_value * body.active_dna.food_efficiency("spores"))
		body.evolution_points += gain
		body.hydration = minf(100.0, body.hydration + 8.0)
		GameEventBus.creature_fed.emit(body.name, gain, global_position)
	elif body is AICreatureAgent and body.paddle_carrier and body.feeding_pause <= 0.0:
		body.feeding_pause = 1.0
	else:
		return
	GameEventBus.food_eaten.emit(body, "spores")
	var nx := randf_range(-respawn_bounds, respawn_bounds)
	var nz := randf_range(-respawn_bounds, respawn_bounds)
	var ny := DevonianTidalShore.get_terrain_height(nx, nz) + 0.85
	if WorldSaveManager.in_discovery():
		ny = maxf(-0.32, ny)
	global_position = Vector3(nx, ny, nz)
	_base_y = ny
