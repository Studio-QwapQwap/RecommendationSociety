extends Control
class_name Spotter
## Somebody wobbles and the shopkeeper counts with them: five rings close in on a circle, one after the other, and a press at
## the right moment lifts together. Three out of five are enough.

const COUNT := ["하나!", "둘!", "셋!", "넷!", "마지막 하나!"]
const NEAR := 0.2 # seconds before and after the beat that still count
const RING := 24.0

var team: Dictionary = {}
var beat := 0
var t := 0.0
var pressed := false # this beat has been answered already
var hits: Array = [] # true or false for every beat that is over
var done := 0.0 # seconds the last words stay
var frame: PanelContainer
var stage: Control
var words: Label
var btn: Button


func _ready() -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fit()


func fit() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.06, 0.09, 0.16, 0.35)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	frame = PanelContainer.new()
	frame.add_theme_stylebox_override("panel", UiStyle.make_panel(Color("#fff3d6"), Color("#3a2430"), 4, 4, 8 if UiStyle.compact else 14))
	center.add_child(frame)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	frame.add_child(v)
	words = Label.new()
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiStyle.set_font(words, 14)
	if UiStyle.compact:
		words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART # two lines rather than wider than an upright phone
	words.add_theme_color_override("font_color", Color("#3a2430"))
	v.add_child(words)
	stage = Control.new()
	stage.custom_minimum_size = Vector2(300, 150)
	stage.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	stage.draw.connect(_draw_stage)
	v.add_child(stage)
	btn = Button.new()
	btn.focus_mode = Control.FOCUS_NONE
	btn.custom_minimum_size.y = 48
	UiStyle.style_button(btn, Color("#d96b43"), Color.WHITE, Color("#8a5a3c"), 16, 6)
	btn.button_down.connect(press) # at once, not when the finger is lifted
	v.add_child(btn)
	_tell()


func open(who: Dictionary) -> void:
	team = who
	beat = 0
	t = 0.0
	pressed = false
	hits = []
	done = 0.0
	visible = true
	_tell()


func beat_at() -> float:
	return float(Gym.book["care"]["beat_seconds"]) * 0.8


func on_beat() -> bool:
	return visible and done <= 0.0 and not pressed and absf(t - beat_at()) <= NEAR


func press() -> void:
	if not visible or done > 0.0 or pressed or t < 0.35: # still the finger of the beat before
		return
	pressed = true
	hits.append(absf(t - beat_at()) <= NEAR)
	SoundFx.play_coin() if hits[-1] else SoundFx.play_click()


func close() -> void:
	visible = false


func _tell() -> void:
	if team.is_empty():
		return
	if done > 0.0:
		words.text = "\"마지막 하나, 덕분에 해냈어요!\"" if _good() else "\"휴, 오늘은 여기까지만 할게요.\""
		btn.text = "좋아요!" if _good() else "천천히 해요"
	else:
		words.text = "원이 겹칠 때 눌러서%s%s님과 박자를 맞추세요" % ["\n" if UiStyle.compact else " ", team["citizen_name"]]
		btn.text = COUNT[beat]


func _good() -> bool:
	return hits.count(true) >= int(Gym.book["care"]["need"])


func _process(delta: float) -> void:
	if not visible:
		return
	if not GameState.is_open:
		close()
		return
	stage.queue_redraw()
	if done > 0.0:
		done -= delta
		if done <= 0.0:
			visible = false
			Gym.steadied(team["id"], hits.count(true))
		return
	t += delta
	if t < float(Gym.book["care"]["beat_seconds"]):
		return
	if not pressed:
		hits.append(false)
	pressed = false
	t = 0.0
	beat += 1
	if beat >= COUNT.size():
		beat = COUNT.size() - 1
		done = 1.1
	_tell()


func _draw_stage() -> void:
	if team.is_empty():
		return
	var ink := Color("#3a2430")
	var lift := clampf(t / beat_at(), 0.0, 1.0) if done <= 0.0 else 1.0
	stage.draw_rect(Rect2(Vector2.ZERO, stage.size), Color("#7d839b"))
	stage.draw_rect(Rect2(0, 0, stage.size.x, 40), Color("#565b73"))
	stage.draw_rect(Rect2(0, 40, stage.size.x, 4), Color("#f5c542"))
	# The two of them, and the bar that goes up with every beat
	var who := PixelArt.get_character_frames(str(team["citizen_id"])).get_frame_texture("idle_down", 0)
	var shake := roundf(sin(t * 45.0)) * (0.0 if done > 0.0 or (pressed and hits[-1]) else 2.0)
	stage.draw_texture_rect(who, Rect2(56 + shake, 40, 72, 90), false)
	var y := roundf(100.0 - 82.0 * lift)
	stage.draw_texture_rect(PixelArt.tex("prop_gym_bar_blue"), Rect2(41 + shake, y, 102, 42), false)
	# The circle to meet
	var c := Vector2(stage.size.x - 80.0, 74.0)
	stage.draw_circle(c, RING + 2.0, ink)
	stage.draw_circle(c, RING, Color("#fff3d6") if not pressed else (Color("#8fd16a") if hits[-1] else Color("#d6cbb8")))
	if done <= 0.0 and not pressed:
		var r := RING + absf(1.0 - t / beat_at()) * 46.0
		stage.draw_arc(c, r, 0.0, TAU, 48, Color("#f5c542") if on_beat() else Color.WHITE, 4.0)
	for i in range(COUNT.size()):
		var at := Vector2(c.x - 40.0 + 20.0 * i, 134.0)
		stage.draw_circle(at, 7.0, ink)
		stage.draw_circle(at, 5.0, Color("#fff3d6") if i >= hits.size() else (Color("#5cae4b") if hits[i] else Color("#b8a890")))


func _unhandled_input(event: InputEvent) -> void:
	if not visible or not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode == KEY_ESCAPE:
		close()
	elif event.keycode in [KEY_ENTER, KEY_SPACE, KEY_E]:
		press()
	else:
		return
	get_viewport().set_input_as_handled()
