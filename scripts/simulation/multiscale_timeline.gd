extends Control
## Optional simulation laboratory; deliberately never reads or writes player saves.

const Simulation = preload("res://scripts/simulation/multiscale_simulation.gd")
const LOBBY_SCENE := "res://scenes/main/main.tscn"
const RUN_TICKS := 24
const SCENARIOS := [42, 1, 0]

var _simulation: Simulation
var _seen: Dictionary = {}
var _activations: Array[Dictionary] = []
var _seeds: OptionButton
var _status: Label
var _next_status: Label
var _history: VBoxContainer
var _scroll: ScrollContainer

func _ready() -> void:
	_build_view()
	_reset()

func current_snapshot() -> Dictionary:
	return _simulation.snapshot()

func first_activations() -> Array[Dictionary]:
	return _activations.duplicate(true)

func _build_view() -> void:
	var background := ColorRect.new()
	background.color = Color("101b2d")
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_scroll = ScrollContainer.new()
	_scroll.name = "TimelineScroll"
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_scroll)
	_scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var inset := MarginContainer.new()
	inset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right", "top", "bottom"]:
		inset.add_theme_constant_override("margin_" + side, 14)
	_scroll.add_child(inset)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	inset.add_child(column)
	column.add_child(_label("SIMULATION LAB", 15, Color("9acfc8")))
	column.add_child(_label("Genesis timeline", 27))
	column.add_child(_label("Choose a seed and advance. Watch when each scale first appears. This prototype does not change your game or saves.", 17))

	_seeds = OptionButton.new()
	_seeds.name = "ScenarioPicker"
	_seeds.custom_minimum_size.y = 48
	_seeds.add_theme_font_size_override("font_size", 17)
	for seed in SCENARIOS:
		_seeds.add_item("Seed %d" % seed, seed)
	_seeds.select(0)
	column.add_child(_seeds)
	_seeds.item_selected.connect(func(_index: int): _reset())

	var controls := HFlowContainer.new()
	controls.add_theme_constant_override("h_separation", 8)
	controls.add_theme_constant_override("v_separation", 8)
	column.add_child(controls)
	_add_button(controls, "StepButton", "Step", func(): _advance(1))
	_add_button(controls, "RunButton", "Run +24", func(): _advance(RUN_TICKS))
	_add_button(controls, "ResetButton", "Reset", _reset)
	_add_button(controls, "LobbyButton", "Back to lobby", _back_to_lobby)

	_status = _label("", 17, Color("a0decf"))
	_status.name = "TimelineStatus"
	column.add_child(_status)
	_next_status = _label("", 16, Color("b7c5d6"))
	_next_status.name = "NextMilestone"
	column.add_child(_next_status)
	column.add_child(HSeparator.new())
	column.add_child(_label("First appearances", 20))
	column.add_child(_label("Ticks are model steps, not years. Some seeds may never reach a scale.", 15, Color("b7c5d6")))
	_history = VBoxContainer.new()
	_history.name = "ActivationHistory"
	_history.add_theme_constant_override("separation", 5)
	column.add_child(_history)

func _add_button(parent: Container, node_name: String, caption: String, callback: Callable) -> void:
	var button := Button.new()
	button.name = node_name
	button.text = caption
	button.custom_minimum_size = Vector2(70, 48)
	button.add_theme_font_size_override("font_size", 17)
	parent.add_child(button)
	button.pressed.connect(callback)

func _label(value: String, font_size: int, color: Color = Color("f4f8fc")) -> Label:
	var label := Label.new()
	label.text = value
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label

func _reset() -> void:
	_simulation = Simulation.new(_seeds.get_selected_id())
	_seen.clear()
	_activations.clear()
	_refresh()
	_scroll.scroll_vertical = 0

func _advance(count: int) -> void:
	for _index in range(count):
		_simulation.step()
		var snapshot := current_snapshot()
		var signals: Dictionary = snapshot["signals"]
		for scale in Simulation.SCALES:
			if int(signals[scale]) > 0 and not _seen.has(scale):
				_seen[scale] = true
				_activations.append({"tick": snapshot["tick"], "scale": scale})
	_refresh()

func _refresh() -> void:
	var snapshot := current_snapshot()
	var signals: Dictionary = snapshot["signals"]
	_status.text = "Tick %d  ·  %d of %d scales reached" % [snapshot["tick"], _activations.size(), signals.size()]
	_next_status.text = _milestone_text(_simulation.next_milestone())
	for child in _history.get_children():
		_history.remove_child(child)
		child.queue_free()
	if _activations.is_empty():
		_history.add_child(_label("Nothing has appeared yet. Tap Step or Run +24.", 16, Color("b7c5d6")))
		return
	for entry in _activations:
		var caption := "Tick %d  ·  %s" % [entry["tick"], str(entry["scale"]).capitalize()]
		_history.add_child(_label(caption, 17))

func _milestone_text(milestone: Dictionary) -> String:
	if milestone.is_empty():
		return "All ten scales reached."
	var stage := str(milestone["scale"]).capitalize()
	if milestone["forced_block"]:
		return "%s: disabled in this run." % stage
	var unmet: Array = milestone["unmet"]
	if unmet.is_empty():
		return "Next: %s. Ready to begin on the next step." % stage
	var details := PackedStringArray()
	for entry in unmet:
		var name_of_score := "Planet suitability" if entry["scale"] == "planets" else str(entry["scale"]).capitalize()
		var item := "%s %d / %d needed" % [name_of_score, entry["current"], entry["needed"]]
		if entry.has("seed_limit"):
			item += " (this world's maximum: %d)" % entry["seed_limit"]
		details.append(item)
	return "Waiting for %s: %s." % [stage, "; ".join(details)]

func _back_to_lobby() -> void:
	var result := get_tree().change_scene_to_file(LOBBY_SCENE)
	if result != OK:
		_status.text = "Could not open the lobby. Your saves are unchanged."
