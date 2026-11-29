extends Node3D
## Observe two shelf foragers in the ordinary biome across three vent cycles.
var tick := 0
var launches := {}
var world: Node3D
var subject: AICreatureAgent
var witness: AICreatureAgent
var vent: HydrothermalGeyser


func _ready() -> void:
	seed(49)
	WorldSaveManager.active_world_id = ""
	world = preload("res://scenes/world/biome_world.tscn").instantiate()
	add_child(world)
	world.get_node("CanvasLayer").visible = false
	world.get_node("TutorialDirector").skip_tour()
	world.get_node("Players/1").position = Vector3(18, 4, 22)
	subject = world.get_node("WorldEntities/animal_1")
	witness = world.get_node("WorldEntities/animal_2")
	for child in world.get_node("WorldEntities").get_children():
		if child is HydrothermalGeyser and child.vent_id == "shelf_1":
			vent = child
	vent.animal_launched.connect(func(animal: AICreatureAgent):
		launches[animal.name] = int(launches.get(animal.name, 0)) + 1
		print("Launch ", tick, " ", animal.name, " position ", animal.position)
	)
	var camera := Camera3D.new()
	add_child(camera)
	camera.global_position = vent.global_position + Vector3(4, 4.4, 6.5)
	camera.look_at(vent.global_position + Vector3(1.0, 1.4, 0.0))
	camera.fov = 54
	camera.current = true


func _physics_process(_delta: float) -> void:
	tick += 1
	if tick % 240 == 0:
		print("Shelf tick ", tick, " model ", subject.vent_memory, " witness ", witness.vent_memory)
	if tick == 1200:
		var success: bool = subject.vent_memory.get("shelf_1") == "experienced" and witness.vent_memory.get("shelf_1") == "observed"
		success = success and launches.get(subject.name, 0) == 1 and launches.get(witness.name, 0) == 0
		print("Firsthand launches ", launches.get(subject.name, 0), ", observer launches ", launches.get(witness.name, 0))
		print("=== SHELF REPLAY: ", "PASS" if success else "FAIL", " ===")
		set_physics_process(false)
		world.queue_free()
		for i in range(4):
			await get_tree().physics_frame
		await TestSuiteBase.drain_audio(get_tree())
		get_tree().quit(0 if success else 1)
