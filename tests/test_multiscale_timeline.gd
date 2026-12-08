extends SceneTree

const VIEW = preload("res://scenes/simulation/multiscale_timeline.tscn")
var _checks := 0
var _failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var narrow := SubViewport.new()
	narrow.size = Vector2i(320, 560)
	root.add_child(narrow)
	var timeline = VIEW.instantiate()
	narrow.add_child(timeline)
	await process_frame
	await process_frame
	var picker := timeline.find_child("ScenarioPicker", true, false) as OptionButton
	var step := timeline.find_child("StepButton", true, false) as Button
	var run := timeline.find_child("RunButton", true, false) as Button
	var reset := timeline.find_child("ResetButton", true, false) as Button
	var back := timeline.find_child("LobbyButton", true, false) as Button
	var scroll := timeline.find_child("TimelineScroll", true, false) as ScrollContainer
	var next := timeline.find_child("NextMilestone", true, false) as Label
	_expect(picker != null and step != null and run != null and reset != null
		and back != null and scroll != null and next != null, "viewer supplies scenario, touch targets and lobby exit")
	if _failures:
		_finish()
		return
	_expect(timeline.size.x == 320.0, "narrow logical viewport is actually exercised")
	for control in [picker, step, run, reset, back]:
		_expect(control.size.y >= 48, "48-pixel touch target: %s" % control.name)
		_expect(control.get_global_rect().end.x <= timeline.get_global_rect().end.x + 1.0,
			"control fits the viewport: %s" % control.name)
	_expect(timeline.current_snapshot()["seed"] == 42, "default seed allows exploration")
	_expect(timeline.current_snapshot()["tick"] == 0 and timeline.first_activations().is_empty(),
		"viewer does not auto-tick")
	_expect(next.text.contains("Cosmology") and next.text.contains("Ready"), "initial hint explains the first step")
	_expect(picker.get_item_text(0) == "Seed 42", "seed labels do not reveal the outcomes")
	step.pressed.emit()
	_expect(timeline.current_snapshot()["tick"] == 1
		and timeline.first_activations() == [{"tick": 1, "scale": "cosmology"}], "Step records just the first activation")
	run.pressed.emit()
	var first_run: Dictionary = timeline.current_snapshot()
	var history: Array = timeline.first_activations()
	_expect(first_run["tick"] == 25 and history.size() > 1, "batch retains intermediate activations")
	var seen := {}
	for entry in history:
		seen[entry["scale"]] = true
	_expect(seen.size() == history.size(), "history contains only first appearances")
	reset.pressed.emit()
	_expect(timeline.current_snapshot()["tick"] == 0 and timeline.first_activations().is_empty(),
		"Reset clears history and tick")
	step.pressed.emit()
	run.pressed.emit()
	_expect(first_run == timeline.current_snapshot() and history == timeline.first_activations(),
		"same seed and controls replay identically")
	run.pressed.emit()
	_expect(timeline.first_activations().size() == 10, "favorable history displays all ten scales")
	_expect(next.text == "All ten scales reached.", "completion clears the next gate")
	_select(picker, 0)
	_expect(timeline.current_snapshot()["tick"] == 0 and timeline.current_snapshot()["seed"] == 0
		and timeline.first_activations().is_empty(), "seed change starts a fresh world")
	for _i in range(3):
		run.pressed.emit()
	var barren: Dictionary = timeline.current_snapshot()["signals"]
	_expect(int(barren["planets"]) > 0 and barren["chemistry"] == 0 and barren["biology"] == 0,
		"barren scenario reaches planets but not chemistry")
	_expect(next.text.contains("Chemistry") and next.text.contains("18 / 28") and next.text.contains("maximum: 18"),
		"seed-zero status names the chemistry gate and world ceiling")
	_select(picker, 1)
	for _i in range(3):
		run.pressed.emit()
	var grounded: Dictionary = timeline.current_snapshot()["signals"]
	_expect(int(grounded["civilizations"]) > 0 and grounded["cosmic_exploration"] == 0,
		"grounded scenario reaches civilizations but not exploration")
	_expect(next.text.contains("Cosmic Exploration") and next.text.contains("73 / 78") and next.text.contains("maximum: 73"),
		"seed-one status names the exploration gate and world ceiling")
	_finish()

func _select(picker: OptionButton, seed: int) -> void:
	for i in range(picker.item_count):
		if picker.get_item_id(i) == seed:
			picker.select(i)
			picker.item_selected.emit(i)
			return

func _expect(condition: bool, label: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		push_error("Timeline test: " + label)

func _finish() -> void:
	print("=== MULTISCALE TIMELINE: %d passed, %d failed ===" % [_checks - _failures, _failures])
	quit(0 if _failures == 0 else 1)
