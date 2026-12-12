class_name DiegeticHUD
extends Control
## Track 5 (UX & Onboarding): Event-driven HUD wired to TutorialDirector & Simplicity Modes.

@onready var quest_label: Label = $TopBar/QuestPanel/QuestHBox/QuestLabel
@onready var guide_button: Button = $TopBar/QuestPanel/QuestHBox/GuideButton
@onready var skip_button: Button = $TopBar/QuestPanel/QuestHBox/SkipButton
@onready var vitals_label: Label = $TopBar/VitalsPanel/VitalsLabel
@onready var toast_label: Label = $BottomBar/ToastLabel

var _outcome_until := 0
var tutorial_director: TutorialDirector = null


func _ready() -> void:
	GameEventBus.desiccation_tick.connect(_on_desiccation)
	GameEventBus.vitals_updated.connect(_on_vitals)
	GameEventBus.world_toast.connect(_on_toast)

	tutorial_director = get_parent().get_parent().get_node_or_null("TutorialDirector") as TutorialDirector
	if tutorial_director:
		tutorial_director.tutorial_step_changed.connect(_on_tutorial_step_changed)
		guide_button.pressed.connect(tutorial_director.restart_tour)
		skip_button.pressed.connect(tutorial_director.skip_tour)
		tutorial_director._emit_current_step()


func _on_tutorial_step_changed(title: String, instruction: String, progress_text: String) -> void:
	if quest_label:
		quest_label.text = "[%s] %s (%s)" % [title, instruction, progress_text]


func _on_desiccation(_actor_id: String, hydration: float, drain: float, on_land: bool) -> void:
	if on_land and drain > 2.5 and hydration < 55.0:
		_on_toast("Warning: Dry land desiccation! Return to water or evolve Scales/Chitin in Creature Lab.")


func _on_vitals(_actor_id: String, hp: float, hydration: float, atp: float, ep: int) -> void:
	if vitals_label:
		vitals_label.text = "HP: %d%% | Hydration: %d%% | ATP: %d%% | EP: %d" % [int(hp), int(hydration), int(atp), ep]
		var rig := get_parent().get_parent().get_node_or_null("Players/" + _actor_id) as CreatureRig
		if rig:
			if rig.active_dna and rig.active_dna.generation > 1:
				vitals_label.text += "  |  Gen %d" % rig.active_dna.generation
			if WorldSaveManager.in_ocean():
				vitals_label.text += "  |  Body growth %d%%" % roundi(100.0 * rig.nutrition / CreatureRig.ADULT_NUTRITION)


func _on_toast(msg: String) -> void:
	if toast_label and Time.get_ticks_msec() >= _outcome_until:
		toast_label.text = msg


func hold_outcome(message: String) -> void:
	toast_label.text = message
	_outcome_until = Time.get_ticks_msec() + 3200
