class_name HydrothermalGeyser
extends Area3D
## Track 3 (Game Interactions): Slingshot Hydrothermal Geyser Toy.
## Cycles DORMANT -> TELEGRAPHING -> ERUPTING -> COOLDOWN, launching creatures
## upward & forward toward the shoreline while recharging ATP stamina.

enum Phase { DORMANT, TELEGRAPHING, ERUPTING, COOLDOWN }

@export var telegraph_sec: float = 2.0
@export var erupt_sec: float = 3.2
@export var cooldown_sec: float = 3.5
@export var launch_impulse: Vector3 = Vector3(11.0, 13.5, 0.0)
@export var phase_offset: float = 0.0

var _timer: float = 0.0
var _plume_mesh: MeshInstance3D = null
var _plume_mat: StandardMaterial3D = null
var _launch_cooldowns: Dictionary = {}


func _ready() -> void:
	_timer = phase_offset
	_build_visuals_and_collider()


func _build_visuals_and_collider() -> void:
	var chimney := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.45
	cone.bottom_radius = 1.15
	cone.height = 1.6
	chimney.mesh = cone
	chimney.position.y = 0.8
	var cmat := StandardMaterial3D.new()
	cmat.albedo_color = Color(0.18, 0.16, 0.15)
	cmat.emission_enabled = true
	cmat.emission = Color(0.85, 0.28, 0.04)
	cmat.emission_energy_multiplier = 0.7
	chimney.material_override = cmat
	add_child(chimney)

	_plume_mesh = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.35
	cyl.bottom_radius = 1.05
	cyl.height = 7.0
	_plume_mesh.mesh = cyl
	_plume_mesh.position.y = 4.6
	_plume_mat = StandardMaterial3D.new()
	_plume_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_plume_mat.albedo_color = Color(1.0, 0.52, 0.14, 0.32)
	_plume_mat.emission_enabled = true
	_plume_mat.emission = Color(1.0, 0.45, 0.1)
	_plume_mesh.material_override = _plume_mat
	add_child(_plume_mesh)

	var col := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 1.75
	shape.height = 7.5
	col.shape = shape
	col.position.y = 4.0
	add_child(col)


func current_phase() -> Phase:
	var total := telegraph_sec + erupt_sec + cooldown_sec
	var t := fmod(_timer, total)
	if t < telegraph_sec:
		return Phase.TELEGRAPHING
	elif t < telegraph_sec + erupt_sec:
		return Phase.ERUPTING
	return Phase.COOLDOWN


func _physics_process(delta: float) -> void:
	_timer += delta
	for k in _launch_cooldowns.keys():
		_launch_cooldowns[k] = maxf(0.0, float(_launch_cooldowns[k]) - delta)

	var p := current_phase()
	if _plume_mesh:
		if p == Phase.TELEGRAPHING:
			_plume_mesh.visible = true
			_plume_mesh.scale = Vector3(0.55, 0.35 + sin(_timer * 18.0) * 0.08, 0.55)
			_plume_mat.albedo_color = Color(0.2, 0.9, 0.85, 0.22)
		elif p == Phase.ERUPTING:
			_plume_mesh.visible = true
			_plume_mesh.scale = Vector3(1.0, 1.0 + sin(_timer * 24.0) * 0.1, 1.0)
			_plume_mat.albedo_color = Color(1.0, 0.52, 0.14, 0.42)
		else:
			_plume_mesh.visible = false

	if p != Phase.ERUPTING:
		return

	for body in get_overlapping_bodies():
		if body is CreatureRig:
			var bid := body.name
			if float(_launch_cooldowns.get(bid, 0.0)) <= 0.0:
				_launch_cooldowns[bid] = 1.2
				body.velocity += launch_impulse
				body.atp_stamina = minf(100.0, body.atp_stamina + 35.0)
				GameEventBus.geyser_launched.emit(bid, global_position, launch_impulse)
				GameEventBus.world_toast.emit("Hydrothermal Slingshot! +35 ATP boost toward the shoreline!")
