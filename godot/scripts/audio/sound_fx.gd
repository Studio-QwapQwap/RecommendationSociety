extends Node
## Procedural SFX Synthesizer for Recommendation Society (Godot 4.7)
## Zero external audio dependencies; plays crisp tactile barcode beeps, register chimes, doorbells, and clicks.

const SAVE := "user://sound.cfg" # not part of a shop: a new shop keeps it
const STEPS := 4 # how many bars loud can be
const TUNE := "res://assets/music/shop.ogg"
var muted: bool = false
var effects := 3 # bars
var music := 2
var _tune: AudioStreamPlayer
var _players: Array[AudioStreamPlayer] = [] # a few, so sounds may overlap
var _next := 0
var _waves := {} # rendered once: browsers play finished samples, but not a live generator stream
const SAMPLE_RATE := 22050


func _ready() -> void:
	for i in range(4):
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	var kept := ConfigFile.new()
	if kept.load(SAVE) == OK:
		muted = bool(kept.get_value("sound", "muted", false))
		effects = clampi(int(kept.get_value("sound", "effects", effects)), 0, STEPS)
		music = clampi(int(kept.get_value("sound", "music", music)), 0, STEPS)
	_apply()


func toggle_mute() -> bool:
	muted = not muted
	_keep()
	return muted


func set_level(what: String, bars: int) -> void:
	set(what, clampi(bars, 0, STEPS))
	muted = false
	_keep()


func has_tune() -> bool:
	return ResourceLoader.exists(TUNE)


## Called once the studio's logo is over.
func start_tune() -> void:
	if _tune != null or not has_tune() or DisplayServer.get_name() == "headless":
		return
	_tune = AudioStreamPlayer.new()
	_tune.stream = load(TUNE)
	_tune.stream.loop = true
	add_child(_tune)
	_apply()
	_tune.play()


func _keep() -> void:
	_apply()
	var kept := ConfigFile.new()
	kept.set_value("sound", "muted", muted)
	kept.set_value("sound", "effects", effects)
	kept.set_value("sound", "music", music)
	kept.save(SAVE)


func _apply() -> void:
	for p in _players:
		p.volume_db = -8.0 + (effects - 3) * 5.0
	if _tune != null:
		_tune.volume_db = -11.0 + (music - 2) * 5.0
		_tune.stream_paused = muted or music == 0


## `loose`: a noise made again and again is never quite the same twice.
func _play_tones(notes: Array, loose := false) -> void:
	if muted or effects == 0 or DisplayServer.get_name() == "headless":
		return
	var key := str(notes)
	if not _waves.has(key):
		_waves[key] = _render(notes)
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = _waves[key]
	p.pitch_scale = randf_range(0.95, 1.05) if loose else 1.0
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
	_play_tones([[620.0, 0.04, 0.17]])


func play_barcode_beep() -> void:
	_play_tones([[1680.0, 0.075, 0.23]])


func play_coin() -> void:
	_play_tones([[987.7, 0.06, 0.28], [1318.5, 0.12, 0.28]])


func play_doorbell() -> void:
	_play_tones([[659.2, 0.08, 0.22], [523.2, 0.12, 0.20]])


func play_box_pickup() -> void:
	_play_tones([[240.0, 0.06, 0.25], [340.0, 0.05, 0.22]], true)


## Batter meeting hot oil.
func play_sizzle() -> void:
	_play_tones([[0.0, 0.7, 0.19]], true)


func play_snip() -> void:
	_play_tones([[0.0, 0.03, 0.27], [2200.0, 0.02, 0.15], [0.0, 0.09, 0.0], [0.0, 0.03, 0.27], [2200.0, 0.02, 0.15]], true)


func play_water() -> void:
	_play_tones([[0.0, 0.9, 0.15]], true)


func play_dryer() -> void:
	_play_tones([[0.0, 0.5, 0.12], [0.0, 0.5, 0.15]], true)


func play_ready() -> void:
	_play_tones([[1046.5, 0.07, 0.24], [1318.5, 0.07, 0.24], [1568.0, 0.12, 0.24]])


func play_too_long() -> void:
	_play_tones([[330.0, 0.10, 0.24], [262.0, 0.16, 0.24]])


func play_shelf_stock() -> void:
	_play_tones([[440.0, 0.05, 0.22], [587.3, 0.07, 0.25]], true)


func play_consult_chime() -> void:
	_play_tones([[523.2, 0.07, 0.22], [659.2, 0.07, 0.22], [783.9, 0.10, 0.24]])
