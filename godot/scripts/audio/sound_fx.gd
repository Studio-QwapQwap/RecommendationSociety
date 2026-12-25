extends Node
## Procedural SFX Synthesizer for Recommendation Society (Godot 4.7)
## Zero external audio dependencies; plays crisp tactile barcode beeps, register chimes, doorbells, and clicks.

var muted: bool = false
var _players: Array[AudioStreamPlayer] = [] # a few, so sounds may overlap
var _next := 0
var _waves := {} # rendered once: browsers play finished samples, but not a live generator stream
const SAMPLE_RATE := 22050


func _ready() -> void:
	for i in range(4):
		var p := AudioStreamPlayer.new()
		p.volume_db = -8.0
		add_child(p)
		_players.append(p)


func toggle_mute() -> bool:
	muted = not muted
	return muted


func _play_tones(notes: Array) -> void:
	if muted or DisplayServer.get_name() == "headless":
		return
	var key := str(notes)
	if not _waves.has(key):
		_waves[key] = _render(notes)
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = _waves[key]
	p.play()


func _render(notes: Array) -> AudioStreamWAV:
	var pcm := PackedByteArray()
	var phase := 0.0
	for n in notes:
		var frames := int(float(n[1]) * SAMPLE_RATE)
		for i in range(frames):
			var env := 1.0 - float(i) / maxf(1.0, float(frames))
			var at := pcm.size()
			pcm.resize(at + 2)
			var wave := randf_range(-1.0, 1.0) if float(n[0]) == 0.0 else sin(phase * TAU) # 0 Hz: hiss
			pcm.encode_s16(at, int(wave * float(n[2]) * env * 32767.0))
			phase = fmod(phase + float(n[0]) / SAMPLE_RATE, 1.0)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.data = pcm
	return wav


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


## Batter meeting hot oil.
func play_sizzle() -> void:
	_play_tones([[0.0, 0.7, 0.16]])


func play_snip() -> void:
	_play_tones([[0.0, 0.03, 0.18], [2200.0, 0.02, 0.10], [0.0, 0.09, 0.0], [0.0, 0.03, 0.18], [2200.0, 0.02, 0.10]])


func play_water() -> void:
	_play_tones([[0.0, 0.9, 0.10]])


func play_dryer() -> void:
	_play_tones([[0.0, 0.5, 0.07], [0.0, 0.5, 0.09]])


func play_ready() -> void:
	_play_tones([[1046.5, 0.07, 0.24], [1318.5, 0.07, 0.24], [1568.0, 0.12, 0.24]])


func play_too_long() -> void:
	_play_tones([[330.0, 0.10, 0.24], [262.0, 0.16, 0.24]])


func play_shelf_stock() -> void:
	_play_tones([[440.0, 0.05, 0.22], [587.3, 0.07, 0.25]])


func play_consult_chime() -> void:
	_play_tones([[523.2, 0.07, 0.22], [659.2, 0.07, 0.22], [783.9, 0.10, 0.24]])
