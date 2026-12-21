extends Node
## Procedural SFX Synthesizer for Recommendation Society (Godot 4.7)
## Zero external audio dependencies; plays crisp tactile barcode beeps, register chimes, doorbells, and clicks.

var muted: bool = false
var _player: AudioStreamPlayer
var _gen: AudioStreamGenerator
var _sample_rate: float = 22050.0


func _ready() -> void:
	_player = AudioStreamPlayer.new()
	_gen = AudioStreamGenerator.new()
	_gen.mix_rate = _sample_rate
	_gen.buffer_length = 0.25
	_player.stream = _gen
	_player.volume_db = -8.0
	add_child(_player)


func toggle_mute() -> bool:
	muted = not muted
	return muted


func _play_tones(notes: Array) -> void:
	if muted or DisplayServer.get_name() == "headless":
		return
	if not _player.playing:
		_player.play()
	var pb := _player.get_stream_playback() as AudioStreamGeneratorPlayback
	if pb == null:
		return
	var phase := 0.0
	for n in notes:
		var freq: float = n[0]
		var dur: float = n[1]
		var amp: float = n[2]
		var frames := int(dur * _sample_rate)
		var inc := freq / _sample_rate
		for i in range(frames):
			if pb.get_frames_available() <= 0:
				return
			var env := 1.0 - (float(i) / maxf(1.0, float(frames)))
			var v := sin(phase * TAU) * amp * env
			pb.push_frame(Vector2(v, v))
			phase = fmod(phase + inc, 1.0)


func play_click() -> void:
	_play_tones([[620.0, 0.04, 0.22]])


func play_barcode_beep() -> void:
	_play_tones([[1680.0, 0.075, 0.30]])


func play_coin() -> void:
	_play_tones([[987.7, 0.06, 0.28], [1318.5, 0.12, 0.28]])


func play_doorbell() -> void:
	_play_tones([[659.2, 0.08, 0.22], [523.2, 0.12, 0.20]])


func play_box_pickup() -> void:
	_play_tones([[240.0, 0.06, 0.25], [340.0, 0.05, 0.22]])


func play_shelf_stock() -> void:
	_play_tones([[440.0, 0.05, 0.22], [587.3, 0.07, 0.25]])


func play_consult_chime() -> void:
	_play_tones([[523.2, 0.07, 0.22], [659.2, 0.07, 0.22], [783.9, 0.10, 0.24]])
