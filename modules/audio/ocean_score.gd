extends AudioStreamPlayer
## Shared between the world and the Lab so a scene change keeps the same phrase.
const SETTINGS := "user://audio_preferences.cfg"
const SCORE_PATH := "res://modules/audio/first_waters.ogg"
var enabled := false
var _fade: Tween


func _ready() -> void:
	var prefs := ConfigFile.new()
	if prefs.load(SETTINGS) == OK:
		enabled = bool(prefs.get_value("audio", "music", false))
	var music := load(SCORE_PATH) as AudioStreamOggVorbis
	music.loop = true
	stream = music
	volume_db = -18.0
	if enabled:
		play()


func make_button() -> Button:
	var button := CheckButton.new()
	button.name = "MusicButton"
	button.text = "Music"
	button.accessibility_name = "Relaxing music"
	button.tooltip_text = "Play the First Waters score"
	button.focus_mode = Control.FOCUS_NONE
	button.set_pressed_no_signal(enabled)
	button.toggled.connect(set_music)
	return button


func set_music(on: bool) -> void:
	enabled = on
	var prefs := ConfigFile.new()
	prefs.load(SETTINGS)
	prefs.set_value("audio", "music", on)
	prefs.save(SETTINGS)
	if _fade:
		_fade.kill()
	if on and not playing:
		volume_db = -52.0
		play()
	_fade = create_tween()
	_fade.tween_property(self, "volume_db", -18.0 if on else -52.0, 0.45)
	if not on:
		_fade.tween_callback(stop)


func _exit_tree() -> void:
	if _fade:
		_fade.kill()
	stop()
	stream = null
