extends SceneTree

const LOBBY := "res://scenes/main/main.tscn"
const SANDBOX := "res://scenes/simulation/habitat_sandbox.tscn"
const TIMELINE := "res://scenes/simulation/multiscale_timeline.tscn"
var _checks := 0
var _failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	_expect(change_scene_to_file(LOBBY) == OK and await _wait_for(LOBBY), "default lobby loads")
	if current_scene == null:
		_finish()
		return
	var manager := root.get_node("WorldSaveManager")
	var world_id: String = manager.active_world_id
	var world_meta: Dictionary = manager.active_world_meta.duplicate(true)
	var dna := str(root.get_node("DNAStorage").active_player_dna)
	var shipping_size := root.size
	for window_size in [Vector2i(640, 360), Vector2i(852, 393)]:
		if not await _exercise_shipping_touch(window_size):
			_finish()
			return
	root.size = shipping_size
	var open := current_scene.find_child("HabitatSandboxButton") as Button
	_expect(open != null and current_scene.find_child("TimelineButton") != null,
			"sandbox and timeline have separate lobby entries")
	if open == null:
		_finish()
		return
	await _click(open)
	_expect(await _wait_for(SANDBOX), "lobby click opens Sandbox")
	if current_scene == null or current_scene.scene_file_path != SANDBOX:
		_finish()
		return
	var name_label := current_scene.find_child("HabitatHeading", true, false) as Label
	var notice := current_scene.find_child("FixtureNotice", true, false) as Label
	var ranking := current_scene.find_child("RankingSummary", true, false) as Label
	var toggle := current_scene.find_child("SwitchHabitatButton", true, false) as Button
	var back := current_scene.find_child("LobbyButton", true, false) as Button
	var scroll := current_scene.find_child("HabitatScroll", true, false) as ScrollContainer
	var column := current_scene.find_child("HabitatColumn", true, false) as VBoxContainer
	var view_ready := name_label != null and notice != null and ranking != null and toggle != null \
			and back != null and scroll != null and column != null
	_expect(view_ready, "experiment controls and labels exist")
	if not view_ready:
		_finish()
		return
	_expect(notice.text.contains("not timeline history"), "experiment is explicitly not timeline history")
	_expect(name_label.text == "Open water" and ranking.text == "Streamlined leads", "open water exposes its winner in text")

	var original_size := root.size
	var original_content_size := root.content_scale_size
	var original_scale := root.content_scale_mode
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(320, 568)
	await process_frame
	await process_frame
	_expect(current_scene.get_viewport_rect().size.x <= 321, "portrait viewport reached")
	_expect(column.get_global_rect().end.x <= scroll.get_global_rect().end.x and toggle.size.y >= 44,
			"portrait content fits and switch is finger-sized")
	await _click(toggle)
	_expect(name_label.text == "Sheltered reef" and ranking.text == "Armored leads", "one portrait click reverses the winner")
	await _capture_if_rendered()
	await _click(toggle)
	_expect(name_label.text == "Open water" and ranking.text == "Streamlined leads", "switch back replays linked result")
	root.content_scale_mode = original_scale
	root.content_scale_size = original_content_size
	root.size = original_size
	await _click(back)
	_expect(await _wait_for(LOBBY), "sandbox returns to lobby")
	if current_scene == null or current_scene.scene_file_path != LOBBY:
		_finish()
		return
	var timeline := current_scene.find_child("TimelineButton") as Button
	if timeline == null:
		_expect(false, "timeline remains independently accessible")
		_finish()
		return
	await _click(timeline)
	_expect(await _wait_for(TIMELINE), "separate timeline still opens")
	if current_scene == null or current_scene.scene_file_path != TIMELINE:
		_finish()
		return
	var seeds := current_scene.find_child("ScenarioPicker", true, false) as OptionButton
	var run := current_scene.find_child("RunButton", true, false) as Button
	if seeds == null or run == null:
		_expect(false, "timeline scenario controls remain present")
		_finish()
		return
	var barren_index := seeds.get_item_index(0)
	_expect(barren_index >= 0, "timeline still offers barren seed")
	if barren_index >= 0:
		seeds.select(barren_index)
		seeds.item_selected.emit(barren_index)
		await _click(run)
		var snapshot: Dictionary = current_scene.call("current_snapshot")
		var signals: Dictionary = snapshot["signals"]
		_expect(snapshot["seed"] == 0 and signals["biology"] == 0 and signals["ecology"] == 0,
				"seed zero does not inherit sandbox creatures")
	_expect(manager.active_world_id == world_id and manager.active_world_meta == world_meta
			and str(root.get_node("DNAStorage").active_player_dna) == dna, "screens leave active world and DNA unchanged")
	_finish()

## Run at two landscape window sizes with the production canvas stretch and
## default Godot touch-to-mouse bridge still in effect.
func _exercise_shipping_touch(window_size: Vector2i) -> bool:
	root.size = window_size
	await process_frame
	await process_frame
	var scenario := "%dx%d" % [window_size.x, window_size.y]
	var canvas_size := root.get_visible_rect().size
	_expect(root.size == window_size and canvas_size.x > float(window_size.x),
			scenario + " exercises scaled canvas, not an unscaled viewport")
	var open := current_scene.find_child("HabitatSandboxButton") as Button
	if open == null:
		_expect(false, scenario + " shipping lobby sandbox button present")
		return false
	await _tap(open)
	var opened := await _wait_for(SANDBOX)
	_expect(opened, scenario + " touch opens sandbox")
	if not opened:
		return false
	var ranking := current_scene.find_child("RankingSummary", true, false) as Label
	var toggle := current_scene.find_child("SwitchHabitatButton", true, false) as Button
	var back := current_scene.find_child("LobbyButton", true, false) as Button
	if ranking == null or toggle == null or back == null:
		_expect(false, scenario + " shipping sandbox controls present")
		return false
	await _tap(toggle)
	_expect(ranking.text == "Armored leads", scenario + " touch selects reef and reverses ranking")
	await _tap(toggle)
	_expect(ranking.text == "Streamlined leads", scenario + " second touch returns to open water")
	await _tap(back)
	var returned := await _wait_for(LOBBY)
	_expect(returned, scenario + " touch exits to lobby")
	return returned

func _tap(button: Button) -> void:
	await process_frame
	await process_frame
	# Input.parse_input_event exercises the real touch emulation path.
	# Input coordinates are in window space, including any letterbox offset.
	var target := root.get_final_transform() * button.get_global_rect().get_center()
	for held in [true, false]:
		var event := InputEventScreenTouch.new()
		event.index = 0
		event.position = target
		event.pressed = held
		Input.parse_input_event(event)
		await process_frame

func _click(button: Button) -> void:
	await process_frame
	await process_frame
	var target := button.get_global_rect().get_center()
	for held in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = held
		event.position = target
		event.global_position = target
		root.push_input(event, true)
		await process_frame

func _capture_if_rendered() -> void:
	var output := OS.get_environment("LUCA_QA_OUTPUT")
	if DisplayServer.get_name() == "headless" or output.is_empty():
		return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	_expect(not image.is_empty() and image.save_png(output.path_join("habitat-sandbox-portrait.png")) == OK,
			"capture the rendered portrait experiment")

func _wait_for(path: String) -> bool:
	for _frame in range(90):
		if current_scene != null and current_scene.scene_file_path == path:
			return true
		await process_frame
	return false

func _expect(ok: bool, description: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		push_error("Habitat Sandbox lobby: " + description)

func _finish() -> void:
	print("=== HABITAT SANDBOX LOBBY: %d passed, %d failed ===" % [_checks - _failures, _failures])
	quit(0 if _failures == 0 else 1)
