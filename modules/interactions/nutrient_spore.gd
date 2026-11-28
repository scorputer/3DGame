class_name NutrientSpore
extends Area3D
## Track 3 (Game Interactions): Collectible glowing nutrient spore orb.

@export var ep_value: int = 8
@export var respawn_bounds: float = 24.0

var _mesh: MeshInstance3D = null
var _base_y: float = 1.0
var _t: float = 0.0


func _ready() -> void:
	_base_y = global_position.y
	_mesh = MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.34
	sph.height = 0.68
	_mesh.mesh = sph
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.29, 0.92, 0.52)
	mat.emission_enabled = true
	mat.emission = Color(0.16, 0.85, 0.42)
	mat.emission_energy_multiplier = 1.2
	_mesh.material_override = mat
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
		body.evolution_points += ep_value
		body.hydration = minf(100.0, body.hydration + 8.0)
		GameEventBus.creature_fed.emit(body.name, ep_value, global_position)
		# Respawn in a new ecological spot
		var nx := randf_range(-respawn_bounds, respawn_bounds)
		var nz := randf_range(-respawn_bounds, respawn_bounds)
		var ny := DevonianTidalShore.get_terrain_height(nx, nz) + 0.85
		global_position = Vector3(nx, ny, nz)
		_base_y = ny
