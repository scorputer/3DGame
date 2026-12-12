extends Node
const MENU := "res://scenes/main/main.tscn"
const WORLD := "res://scenes/world/biome_world.tscn"

func _ready() -> void:
	call_deferred("_run")

func _run() -> void:
	var tree := get_tree()
	tree.current_scene = null
	tree.change_scene_to_file(MENU)
	if not await _wait_for_scene(MENU):
		return
	var menu := tree.current_scene
	menu.world_name_input.text = "World props fixture %d" % Time.get_ticks_usec()
	seed(314159)
	menu.find_child("DiscoveryButton").pressed.emit()
	if not await _wait_for_scene(WORLD):
		return
	await tree.physics_frame
	await tree.physics_frame
	var world := tree.current_scene as Node3D
	var space := world.get_world_3d().direct_space_state
	var rig := world.get_node("Players/1") as CharacterBody3D
	var exclude: Array[RID] = [rig.get_rid()]
	for animal in tree.get_nodes_in_group("shore_animals"):
		exclude.append((animal as CharacterBody3D).get_rid())
	var checks := TestSuiteBase.new()
	var pods: Array[NutrientSpore] = []
	var intersections := 0
	for node in tree.get_nodes_in_group("nutrient_spores"):
		var pod := node as NutrientSpore
		if not pod.ocean_patch:
			continue
		pods.append(pod)
		if _overlaps_surface(space, pod, exclude):
			intersections += 1
	checks.assert_true(pods.size() >= 150, "Discovery streamed the full Early Ocean fixture")
	checks.assert_true(intersections == 0, "No initial food pod intersects a static world surface (%d intersections)" % intersections)
	# Run the normal bite relocation code on the same seed, including pods across tile edges.
	for pod in pods:
		pod._shift_patch(1)
	await tree.physics_frame
	await tree.physics_frame
	intersections = 0
	for pod in pods:
		if _overlaps_surface(space, pod, exclude):
			intersections += 1
	checks.assert_true(intersections == 0, "No relocated food pod intersects a static world surface (%d intersections)" % intersections)
	for failure in checks.failures:
		printerr(failure)
	print("=== WORLD PROP CLEARANCE: %d passed, %d failed ===" % [checks.passed, checks.failed])
	world.queue_free()
	await TestSuiteBase.drain_audio(tree)
	tree.quit(int(checks.failed > 0))


func _overlaps_surface(space: PhysicsDirectSpaceState3D, pod: NutrientSpore, exclude: Array[RID]) -> bool:
	var point := pod.global_position
	# Use the ordinary gameplay collision mask, independent of the fix's query layer.
	var query := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 2.5, point - Vector3.UP * 0.25, 1, exclude)
	var hit := space.intersect_ray(query)
	if not hit.is_empty() and (hit.position as Vector3).y > point.y - pod.scale.y * 0.47:
		print("Clipping: patch ", pod.patch_seed, " at ", point, " mesh surface: ", hit.position)
		return true
	return false


func _wait_for_scene(path: String) -> bool:
	for i in range(180):
		var current := get_tree().current_scene
		if current != null and current.scene_file_path == path:
			return true
		await get_tree().process_frame
	push_error("Could not enter " + path)
	get_tree().quit(1)
	return false
