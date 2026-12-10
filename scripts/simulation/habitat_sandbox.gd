extends Control
## A static fixture comparison, never part of a timeline run or player save.

const Competition = preload("res://scripts/simulation/habitat_competition.gd")
const LOBBY := "res://scenes/main/main.tscn"
const FIXTURE_SEED := 42
const OPEN := "open_water"
const REEF := "sheltered_reef"

var _results: Dictionary
var _habitat := OPEN
var _heading: Label
var _reason: Label
var _ranking: Label
var _first: Label
var _second: Label
var _food: Label
var _switch: Button
var _inset: MarginContainer
var _scroll: ScrollContainer

func _ready() -> void:
	_results = Competition.compare(FIXTURE_SEED)
	_build_view()
	_refresh()

func _build_view() -> void:
	var background := ColorRect.new()
	background.color = Color("101b2d")
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_scroll = ScrollContainer.new()
	_scroll.name = "HabitatScroll"
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_scroll)
	_scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_inset = MarginContainer.new()
	_inset.name = "HabitatInset"
	_inset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_inset)
	_scroll.resized.connect(_update_insets)
	_update_insets()

	var column := VBoxContainer.new()
	column.name = "HabitatColumn"
	column.add_theme_constant_override("separation", 12)
	_inset.add_child(column)

	column.add_child(_label("SIMULATION LAB / EXPERIMENT", 14, Color("9acfc8")))
	column.add_child(_label("Habitat Sandbox", 29))
	var notice := _label("A fictional comparison, not timeline history. These body plans start equally in both habitats. No player world or save is changed.", 17, Color("c6d8e8"))
	notice.name = "FixtureNotice"
	column.add_child(notice)

	_switch = _button(column, "SwitchHabitatButton", "", _switch_habitat)
	column.add_child(HSeparator.new())

	_heading = _label("", 23)
	_heading.name = "HabitatHeading"
	column.add_child(_heading)
	_reason = _label("", 17, Color("c6d8e8"))
	column.add_child(_reason)
	column.add_child(_label("Ranking after %d model steps" % Competition.SAMPLE_TICKS, 15, Color("9acfc8")))
	_ranking = _label("", 20)
	_ranking.name = "RankingSummary"
	column.add_child(_ranking)
	_first = _label("", 17)
	column.add_child(_first)
	_second = _label("", 17)
	column.add_child(_second)
	_food = _label("", 15, Color("c6d8e8"))
	column.add_child(_food)

	var starts: Dictionary = Competition.compare(FIXTURE_SEED, 0)[OPEN]
	column.add_child(HSeparator.new())
	column.add_child(_label("Equal starting scores: %d each. Both use the same food stock. Scores are game abstractions, not animal counts." % int(starts["streamlined"]), 15, Color("c6d8e8")))
	_button(column, "LobbyButton", "Back to lobby", _back_to_lobby)

func _update_insets() -> void:
	var side := maxi(14, floori((_scroll.size.x - 690.0) * 0.5))
	_inset.add_theme_constant_override("margin_left", side)
	_inset.add_theme_constant_override("margin_right", side)
	_inset.add_theme_constant_override("margin_top", 16)
	_inset.add_theme_constant_override("margin_bottom", 16)

func _label(caption: String, font_size: int, color: Color = Color("f4f8fc")) -> Label:
	var label := Label.new()
	label.text = caption
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label

func _button(parent: Container, node_name: String, caption: String, pressed: Callable) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = caption
	button.custom_minimum_size.y = 48
	button.add_theme_font_size_override("font_size", 17)
	parent.add_child(button)
	button.pressed.connect(pressed)
	return button

func _switch_habitat() -> void:
	_habitat = REEF if _habitat == OPEN else OPEN
	_refresh()

func _refresh() -> void:
	var open_water := _habitat == OPEN
	_heading.text = "Open water" if open_water else "Sheltered reef"
	_switch.text = "Switch to sheltered reef" if open_water else "Switch to open water"
	_reason.text = "Speed helps when there is little shelter." if open_water else "Protection pays off here despite its upkeep."
	var values: Dictionary = _results[_habitat]
	var streamlined: int = values["streamlined"]
	var armored: int = values["armored"]
	if streamlined == armored:
		_ranking.text = "Tie"
		_first.text = "Streamlined: %d / 100" % streamlined
		_second.text = "Armored: %d / 100" % armored
	elif streamlined > armored:
		_ranking.text = "Streamlined leads"
		_first.text = "1. Streamlined: %d / 100" % streamlined
		_second.text = "2. Armored: %d / 100" % armored
	else:
		_ranking.text = "Armored leads"
		_first.text = "1. Armored: %d / 100" % armored
		_second.text = "2. Streamlined: %d / 100" % streamlined
	_food.text = "Food remaining: %d / 100" % int(values["food"])

func _back_to_lobby() -> void:
	var result := get_tree().change_scene_to_file(LOBBY)
	if result != OK:
		_reason.text = "Could not open the lobby. Your saves are unchanged."
