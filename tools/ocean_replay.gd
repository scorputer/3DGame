extends Node
## Record an ordinary ocean start, passive feeding, and the first deliberate swim.
var world
var player: CreatureRig
var frame := 0
var answered := false
var start := Vector3.ZERO


func _ready() -> void:
	seed(9271)
	WorldSaveManager.create_world("Ocean film %d" % Time.get_ticks_usec(), "res://resources/ecology/sanctuary_diversity.tres", 9271, true, "ocean")
	world = preload("res://scenes/world/biome_world.tscn").instantiate()
	add_child(world)
	player = world.get_node("Players/1")
	start = player.position


func _physics_process(_delta: float) -> void:
	frame += 1
	if frame == 70:
		world.get_node("CanvasLayer/HudPanel/CallButton").pressed.emit()
		answered = is_instance_valid(world._echo.respondent)
	if frame == 232:
		player.touch_navigation.movement = Vector2(0.48, -0.32)
	if frame == 325:
		player.touch_navigation.movement = Vector2.ZERO
	if frame == 432:
		set_physics_process(false)
		var ok := answered and player.nutrition > 0 and player.body_size > 0.08 and player.position.distance_to(start) > 1.0
		var output := OS.get_environment("LUCA_QA_OUTPUT")
		if output != "" and DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(output.path_join("early-ocean.png"))
		world.queue_free()
		await TestSuiteBase.drain_audio(get_tree())
		print("=== OCEAN REPLAY: %s ===" % ("PASS" if ok else "FAIL"))
		get_tree().quit(0 if ok else 1)
