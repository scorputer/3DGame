extends Node3D
## Compare individuals exposed to different evidence in the same physics world.
var checks := TestSuiteBase.new()
var vent := HydrothermalGeyser.new()


func _ready() -> void:
	seed(7041)
	_block(Vector3(0, -0.5, 0), Vector3(100, 1, 100))
	var rider := preload("res://scenes/creature/creature_rig.tscn").instantiate() as CreatureRig
	rider.active_dna = CreatureDNA.create_default()
	rider.active_dna.parts.append({"part_id": "limb", "bone_name": "spine_1", "side": 1})
	rider.position = Vector3(0, 0.04, -0.65)
	add_child(rider)
	var model := _animal("Model", Vector3(0.6, 0.05, 0))
	var observer := _animal("Witness", Vector3(3.8, 0.05, 1.5))
	var hidden := _animal("Hidden", Vector3(3.8, 0.05, -2.8))
	var missed_eruption := _animal("LostSight", Vector3(2.8, 0.05, 2.8))
	var distant := _animal("Distant", Vector3(15, 0.05, 2))
	var late := _animal("Late", Vector3(-15, 0.05, 2))
	_block(Vector3(3.8, 1.6, -1.8), Vector3(6.0, 3.2, 0.3))
	vent.vent_id = "test_shelf"
	vent.telegraph_sec = 1.4
	vent.erupt_sec = 0.32
	vent.cooldown_sec = 1.5
	add_child(vent)
	await _ticks(12)
	var width := vent._plume_mesh.scale.x
	checks.assert_true(vent._plume_mesh.visible, "Silent visual cue is visible before eruption")
	checks.assert_true(vent._warning_sound.stream.get_length() > 1.3, "Spatial cue spans the warning")
	await _ticks(62)
	checks.assert_true(vent._plume_mesh.scale.x < width, "Warning column tightens before launch")
	checks.assert_true(model.vent_memory.is_empty(), "Warning alone confers no memory")
	# A creature arriving only after the warning still experiences a real launch.
	await _ticks(12)
	late.position = Vector3(-0.8, 0.1, 0.4)
	await _ticks(8)
	checks.assert_eq(model.vent_memory.get(vent.vent_id), "experienced", "Actual overlap launches and teaches the exposed animal")
	checks.assert_true(rider.braced and rider.is_on_floor(), "Stationary planted legs withstand the active surge")
	Input.action_press("move_left")
	await _ticks(4)
	Input.action_release("move_left")
	checks.assert_gt(rider.velocity.y, 1.0, "Moving into the same eruption launches the rider")
	rider.queue_free()
	checks.assert_gt(model.velocity.y, 1.0, "NPC carries an upward launch impulse")
	checks.assert_true(late.velocity.y > 1.0 and late.vent_memory.is_empty(), "Launch without warning does not teach the association")
	checks.assert_true(observer.vent_memory.is_empty(), "Observing an eruption alone is insufficient")
	await _ticks(65)
	model.position = Vector3(1.0, 0.02, 0)
	model.velocity = Vector3.ZERO
	model.cruise_speed = 2.5
	late.position = Vector3(-14, 0.02, 3)
	late.velocity = Vector3.ZERO
	await _ticks(67)
	checks.assert_eq(model.state, AICreatureAgent.AIState.AVOID_VENT, "Experienced individual turns away during next cue")
	checks.assert_gt(model.velocity.x, 0.5, "Retreat visibly moves away from the plume")
	checks.assert_true(model._rig_visual.moving_parts.size() >= 6, "Forager has animated fins and legs")
	checks.assert_true(observer.vent_memory.is_empty(), "Watching retreat alone is insufficient")
	missed_eruption.position = Vector3(3.8, 0.05, -3.3)
	await _ticks(64)
	checks.assert_eq(observer.vent_memory.get(vent.vent_id), "observed", "A nearby observer pairs a visible retreat with eruption")
	checks.assert_true(hidden.vent_memory.is_empty(), "Opaque rock blocks transmission")
	checks.assert_true(distant.vent_memory.is_empty(), "Out-of-range individual stays naive")
	checks.assert_true(not observer.vent_memory.has("other_vent"), "Memory is specific to a vent")
	checks.assert_true(missed_eruption.vent_memory.is_empty(), "Seeing a retreat but missing the eruption does not teach")
	observer.position = Vector3(3.0, 0.05, 1.3)
	observer.cruise_speed = 1.6
	await _ticks(118)
	checks.assert_eq(observer.state, AICreatureAgent.AIState.AVOID_VENT, "Observer acts on memory during a later cue")
	await _save_round_trip()
	for child in get_children():
		child.queue_free()
	await _ticks(4)
	await TestSuiteBase.drain_audio(get_tree())
	for failure in checks.failures:
		printerr(failure)
	print("=== VENT SUMMARY: %d passed, %d failed ===" % [checks.passed, checks.failed])
	get_tree().quit(1 if checks.failed else 0)


func _animal(label: String, at: Vector3) -> AICreatureAgent:
	var animal := AICreatureAgent.new()
	animal.name = label
	animal.position = at
	animal.cruise_speed = 0.0
	add_child(animal)
	return animal


func _block(at: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	collider.shape = box
	body.add_child(collider)
	body.position = at
	add_child(body)


func _save_round_trip() -> void:
	var scene := preload("res://scenes/world/biome_world.tscn")
	var profile := "res://resources/ecology/sanctuary_diversity.tres"
	var world_a := WorldSaveManager.create_world("QA vent A %d" % Time.get_ticks_usec(), profile, 8)
	WorldSaveManager.save_shore_animals({})
	var first := scene.instantiate()
	add_child(first)
	var animal: AICreatureAgent = first.entities_root.get_node("animal_1")
	animal.vent_memory["shelf_1"] = "experienced"
	var position_before := animal.position
	first._on_save_pressed()
	first.free()
	WorldSaveManager.create_world("QA vent B %d" % Time.get_ticks_usec(), profile, 9)
	checks.assert_true(WorldSaveManager.load_shore_animals().is_empty(), "A different world has no shared memory")
	WorldSaveManager.load_world(world_a)
	var restored := scene.instantiate()
	add_child(restored)
	var same: AICreatureAgent = restored.entities_root.get_node("animal_1")
	checks.assert_eq(same.vent_memory.get("shelf_1"), "experienced", "Save World restores memory to the same individual")
	checks.assert_true(same.position.distance_to(position_before) < 0.001, "Save World restores the animal position")
	checks.assert_true(restored.entities_root.get_node("animal_2").vent_memory.is_empty(), "A neighbor of the same species remains naive")
	restored.queue_free()
	await _ticks(2)


func _ticks(count: int) -> void:
	for i in range(count):
		await get_tree().physics_frame
