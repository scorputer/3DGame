extends SceneTree

const LOBBY := "res://scenes/main/main.tscn"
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
	var player_dna := str(root.get_node("DNAStorage").active_player_dna)
	var open_button := current_scene.find_child("TimelineButton") as Button
	_expect(open_button != null and current_scene.find_child("DiscoveryButton") != null
		and current_scene.find_child("SculptLabButton") != null, "lobby preserves both game entries")
	if open_button == null:
		_finish()
		return
	await _click(open_button)
	_expect(await _wait_for(TIMELINE), "preview opens only on request")
	if current_scene == null or current_scene.scene_file_path != TIMELINE:
		_finish()
		return
	var step_button := current_scene.find_child("StepButton", true, false) as Button
	var back_button := current_scene.find_child("LobbyButton", true, false) as Button
	if step_button == null or back_button == null:
		_expect(false, "preview controls are present")
		_finish()
		return
	await _click(step_button)
	_expect(current_scene.current_snapshot()["tick"] == 1, "preview advances from the lobby path")
	await _capture_if_rendered()
	await _click(back_button)
	_expect(await _wait_for(LOBBY), "preview returns to lobby")
	_expect(manager.active_world_id == world_id and manager.active_world_meta == world_meta
		and str(root.get_node("DNAStorage").active_player_dna) == player_dna,
		"preview leaves active world and player DNA unchanged")
	_finish()

func _click(button: Button) -> void:
	# Wait for the container to finish laying out before hitting the visual target.
	await process_frame
	await process_frame
	var target := button.get_global_rect().get_center()
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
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
	_expect(not image.is_empty() and image.save_png(output.path_join("timeline-preview.png")) == OK,
		"capture the rendered preview for QA")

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
		push_error("Timeline lobby: " + description)

func _finish() -> void:
	print("=== TIMELINE LOBBY: %d passed, %d failed ===" % [_checks - _failures, _failures])
	quit(0 if _failures == 0 else 1)
