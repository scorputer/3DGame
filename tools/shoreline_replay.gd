extends Node3D
## Repeatable camera and input sequence for comparing articulation across builds.

var creature: CreatureRig
var frame := 0
var camera := Camera3D.new()


func _ready() -> void:
	seed(725)
	var biome := DevonianTidalShore.new()
	add_child(biome)
	var sky := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#839fa8")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color.WHITE
	environment.ambient_light_energy = 0.8
	sky.environment = environment
	add_child(sky)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -32, 0)
	sun.shadow_enabled = true
	add_child(sun)
	# Place a broad shelf above deep water so the same turn ends in a swim.
	var rock := StaticBody3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(4.6, 1.0, 3.4)
	var visible_rock := MeshInstance3D.new()
	visible_rock.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("#655e52")
	visible_rock.material_override = material
	rock.add_child(visible_rock)
	var shape := CollisionShape3D.new()
	shape.shape = mesh.create_trimesh_shape()
	rock.add_child(shape)
	rock.position = Vector3(-15, 0.1, 9)
	add_child(rock)
	var dna := CreatureDNA.create_default()
	for t in [0.32, 0.67]:
		for side in [-1, 1]:
			dna.parts.append({"part_id": "limb", "surface_t": t, "side": side,
				"surface_angle": -0.55 if side == 1 else PI + 0.55})
	creature = preload("res://scenes/creature/creature_rig.tscn").instantiate()
	creature.active_dna = dna
	creature.move_speed = 1.5
	creature.position = rock.position + Vector3(-1.2, 0.65, -0.7)
	add_child(creature)
	add_child(camera)
	camera.current = true
	camera.fov = 36
	_position_camera()


func _physics_process(_delta: float) -> void:
	frame += 1
	match frame:
		24: Input.action_press("move_back", 0.55)
		54:
			Input.action_release("move_back")
			Input.action_press("move_right", 0.65)
		100: Input.action_release("move_right")
		125: Input.action_press("move_right")
		225: Input.action_release("move_right")
		270: get_tree().quit()
	_position_camera()


func _position_camera() -> void:
	var target := creature.global_position + Vector3.UP * 0.55
	camera.global_position = target + Vector3(2.4, 1.1, 3.3)
	camera.look_at(target)
