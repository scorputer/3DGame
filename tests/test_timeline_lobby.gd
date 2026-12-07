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
	open_button.pressed.emit()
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
	step_button.pressed.emit()
	_expect(current_scene.current_snapshot()["tick"] == 1, "preview advances from the lobby path")
	back_button.pressed.emit()
	_expect(await _wait_for(LOBBY), "preview returns to lobby")
	_expect(manager.active_world_id == world_id and manager.active_world_meta == world_meta
		and str(root.get_node("DNAStorage").active_player_dna) == player_dna,
		"preview leaves active world and player DNA unchanged")
	_finish()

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
