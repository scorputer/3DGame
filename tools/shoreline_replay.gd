extends Node3D
## Repeatable camera and input sequence for comparing articulation across builds.

var creature: CreatureRig
var frame := 0
var turned_on_shelf := false
var entered_water := false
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
	mesh.size = Vector3(5.6, 1.0, 4.8)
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
	# Send the same analog stick values through the normal movement path.
	match frame:
		24: creature.touch_navigation.movement = Vector2(0.0, 0.28)
		54: creature.touch_navigation.movement = Vector2(0.34, 0.0)
		100: creature.touch_navigation.movement = Vector2.ZERO
		125: creature.touch_navigation.movement = Vector2.RIGHT
		225: creature.touch_navigation.movement = Vector2.ZERO
		270:
			var passed := turned_on_shelf and entered_water
			print("=== SHORELINE REPLAY: ", "PASS" if passed else "FAIL", " ===")
			get_tree().quit(0 if passed else 1)
	if frame > 54 and frame < 100 and creature.is_on_floor() and creature.rotation.y > 1.35:
		turned_on_shelf = true
	if turned_on_shelf and creature.is_submerged and not creature.is_on_floor():
		entered_water = true
	_position_camera()


func _position_camera() -> void:
	var target := creature.global_position + Vector3.UP * 0.55
	camera.global_position = target + Vector3(2.4, 1.1, 3.3)
	camera.look_at(target)
