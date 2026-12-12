extends Node3D
## Stage two encounters in the same Free Play ocean. Only the starting positions
## and rest timer are reset between takes. All pursuit and movement are live.
var world
var player: CreatureRig
var hunter: AICreatureAgent
var camera := Camera3D.new()
var caption := Label.new()
var tick := 0
var chased := false
var pursued_again := false
var safe := true
var separated := false
var balance := 0
var hp := 0.0


func _ready() -> void:
	seed(9271)
	WorldSaveManager.create_world("Chase film %d" % Time.get_ticks_usec(),
		"res://resources/ecology/sanctuary_diversity.tres", 9271, false, "ocean")
	DNAStorage.active_player_dna = CreatureDNA.create_default()
	world = preload("res://scenes/world/biome_world.tscn").instantiate()
	add_child(world)
	world.get_node("TutorialDirector").skip_tour()
	world.get_node("CanvasLayer").hide()
	player = world.get_node("Players/1")
	player.swim_height = 0.54
	player.position = Vector3(4, OceanWater.bed(4, 4, 9271) + player.swim_height, 4)
	hp = player.integrity_hp
	balance = player.evolution_points
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.add_child(caption)
	caption.position = Vector2(32, 25)
	caption.add_theme_font_size_override("font_size", 29)
	caption.add_theme_constant_override("outline_size", 7)
	caption.text = "A hatchling meets an Ember dart"
	add_child(camera)
	camera.fov = 35
	camera.make_current()


func _stage(gap: float) -> void:
	hunter.position = player.position - Vector3(0, 0, gap)
	hunter.rotation.y = 0
	hunter.velocity = Vector3.ZERO
	hunter.hunt_rest = 0
	hunter.peel_away = 0
	world._chase.rest = 0


func _physics_process(_delta: float) -> void:
	tick += 1
	if tick < 3:
		return
	if tick == 3:
		hunter = world.entities_root.get_node("visitor_nest_2")
		for other in world.entities_root.get_children():
			if other is AICreatureAgent and other != hunter:
				other.position = Vector3(-10, -5, -10)
		_stage(1.12)
	var chase = world._chase
	if tick < 38:
		safe = safe and chase.active == null and chase.bumps == 0
	elif tick == 38:
		world.get_node("CanvasLayer/HudPanel/ChaseButton").button_pressed = true
		caption.text = "The chase begins"
	elif tick < 252:
		chased = chased or chase.active == hunter
		if chase.bumps == 1:
			caption.text = "One gentle bump, then it turns away"
			separated = separated or (chase.rest > 6 and hunter.peel_away > 0 and chase.active == null)
	elif tick == 252:
		print("First chase: ", chased, " bumps: ", chase.bumps, " rest: ", chase.rest)
		_stage(1.35)
		caption.text = "Another approach"
	elif tick < 296:
		pursued_again = pursued_again or chase.active == hunter
	elif tick == 296:
		Input.action_press("move_back")
		caption.text = "Swim away at normal speed"
	elif tick == 348:
		Input.action_release("move_back")
		caption.text = "Back to exploring"
	var center := player.position.lerp(hunter.position, 0.44) + Vector3.UP * 0.08
	var distance := 0.86 + 1.07 * player.position.distance_to(hunter.position)
	camera.position = center + Vector3(0.94, 0.43, 0.1).normalized() * distance
	camera.look_at(center)
	if tick == 422:
		set_physics_process(false)
		var escaped: bool = pursued_again and chase.active == null and chase.rest > 7 and chase.escaping >= 0.58
		var unharmed := player.integrity_hp == hp and player.evolution_points >= balance
		var ok: bool = safe and chased and separated and chase.bumps == 1 and escaped and unharmed
		print("Sanctuary: ", safe, " backoff: ", separated, " second chase: ", pursued_again, " escaped: ", escaped, " unharmed: ", unharmed)
		print("Bumps: ",chase.bumps," escape time: ",chase.escaping," rest: ",chase.rest)
		world.queue_free()
		await TestSuiteBase.drain_audio(get_tree())
		print("=== CHASE REPLAY: %s ===" % ("PASS" if ok else "FAIL"))
		get_tree().quit(0 if ok else 1)
