class_name BioAcousticSynth
extends Node
## Track 6 (Audio Lead): Zero-asset procedural bio-acoustic synthesizer.
## Subscribes to GameEventBus signals to play organic chirps, feeding chimes, and geyser rumbles.

var _player: AudioStreamPlayer = null
var _playback: AudioStreamGeneratorPlayback = null
var _active_notes: Array[Dictionary] = []
var _sample_rate: float = 22050.0


func _ready() -> void:
	_player = AudioStreamPlayer.new()
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = _sample_rate
	gen.buffer_length = 0.12
	_player.stream = gen
	_player.volume_db = -8.0
	add_child(_player)
	_player.play()
	_playback = _player.get_stream_playback() as AudioStreamGeneratorPlayback

	GameEventBus.creature_fed.connect(func(_a, _ep, _p): _enqueue_tone(540.0, 920.0, 0.14))
	GameEventBus.social_call_emitted.connect(func(_a, _p, _r, _s):
		_enqueue_tone(380.0, 580.0, 0.18)
		_enqueue_tone(520.0, 740.0, 0.22)
	)
	GameEventBus.species_encountered.connect(func(_actor, _species, attitude):
		if attitude == "symbiotic_bond":
			_enqueue_tone(730.0, 475.0, 0.32, 0.24))
	GameEventBus.offspring_arrived.connect(func():
		var chord := [392.0, 493.88, 587.33, 783.99, 987.77]
		for i in range(chord.size()):
			_enqueue_tone(chord[i],chord[i],0.56,i*0.125))
	GameEventBus.predator_bumped.connect(func(): _enqueue_tone(190.0, 94.0, 0.20))
	GameEventBus.close_encounter.connect(func(_actor, ep, pigment):
		_enqueue_tone(329.63, 329.63, 0.32)
		if ep > 0:
			_enqueue_tone(493.88, 493.88, 0.45, 0.14)
		if not pigment.is_empty():
			_enqueue_tone(659.25, 659.25, 0.58, 0.32))
	GameEventBus.bio_flash_triggered.connect(func(_a, _p, _r): _enqueue_tone(1020.0, 220.0, 0.28))
	GameEventBus.geyser_launched.connect(func(_a, _p, _i): _enqueue_tone(95.0, 340.0, 0.35))


func _enqueue_tone(f_start: float, f_end: float, dur: float, delay := 0.0) -> void:
	if _active_notes.size() >= 16:
		_active_notes.pop_front()
	_active_notes.append({"f0": f_start, "f1": f_end, "t": -delay, "dur": dur, "phase": 0.0})


func _process(_delta: float) -> void:
	if _playback == null:
		return
	var frames := _playback.get_frames_available()
	for _i in range(frames):
		var sample := 0.0
		for n_idx in range(_active_notes.size() - 1, -1, -1):
			var n: Dictionary = _active_notes[n_idx]
			if n.t < 0.0:
				n.t += 1.0 / _sample_rate
				continue
			var frac := float(n["t"]) / maxf(0.001, float(n["dur"]))
			if frac >= 1.0:
				_active_notes.remove_at(n_idx)
				continue
			var freq := lerpf(float(n["f0"]), float(n["f1"]), frac)
			n["phase"] = float(n["phase"]) + TAU * freq / _sample_rate
			var env := minf(float(n.t) / 0.012, 1.0) * (1.0 - frac) * 0.25
			sample += sin(float(n["phase"])) * env
			n["t"] = float(n["t"]) + (1.0 / _sample_rate)
		_playback.push_frame(Vector2(sample, sample))


func _exit_tree() -> void:
	if _player:
		_player.stop()
		_player.stream = null
	_playback = null
