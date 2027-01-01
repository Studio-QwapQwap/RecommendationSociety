extends Control
class_name StudioIntro
## The studio's opening: the same sound and the same logo in every game, with a story of the game in between.
## Here a shop opens: the shutter goes up, the husky jumps in, puts on the clerk's cap and gets the badge that says "recommended".
## Any key or click skips it. art_src/studio_intro.py makes the pictures.

signal finished

const PIECES := { # where each picture sits on the logo, whose own size is 1254 x 1254
	"head": Rect2(190, 70, 850, 700), "head_wink": Rect2(190, 70, 850, 700), "head_squint": Rect2(190, 70, 850, 700),
	"words": Rect2(195, 715, 860, 495), "cap": Rect2(280, -150, 705, 470), "badge": Rect2(434, -34, 390, 260),
}
const CREAM := Color("#f5efdb")
const INK := Color("#140f0b")
const SLAT := Color("#6f8f93")
const MIDDLE := Vector2(625, 560) # of the logo with its cap on
const CHIN := Vector2(625, 745) # the head is squashed towards this point
const LAST := 8.0 # seconds until the doors open
const DOORS := 0.55
const PATIENCE := 3.0 # seconds a browser that wants a click first is given

# What is heard when, in seconds from the start of the sound
const KICK := 0.15
const ROLL := 0.35
const JUMP := 0.9
const LAND := 1.65
const WINK := 2.2
const WORDS := 2.9
const BANG := 3.68
const CAP := 5.55
const SHINE := 6.45

var t := -1.0 # seconds into the opening, below 0 while waiting
var waiting := 0.0
var leaving := -1.0
var art := {}
var voice: AudioStreamPlayer
var panes: Array[Control] = []
var ask: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for id in PIECES:
		art[id] = load("res://assets/intro/%s.png" % id)
	voice = AudioStreamPlayer.new()
	voice.stream = load("res://assets/intro/studio_intro.ogg")
	voice.volume_db = -3.0
	add_child(voice)
	for side in range(2): # two halves of one picture, which slide apart at the end
		var pane := Control.new()
		pane.clip_contents = true
		pane.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sheet := Control.new()
		sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sheet.draw.connect(_paint.bind(sheet))
		pane.add_child(sheet)
		add_child(pane)
		panes.append(pane)
	ask = Label.new()
	ask.text = "눌러서 셔터 올리기"
	ask.visible = false
	ask.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ask.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	ask.offset_top = -74
	ask.offset_bottom = -40
	ask.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	UiStyle.set_font(ask, 16)
	ask.add_theme_color_override("font_color", CREAM)
	ask.add_theme_color_override("font_outline_color", INK)
	ask.add_theme_constant_override("outline_size", 8)
	add_child(ask)
	_probe()


func _process(delta: float) -> void:
	if t < 0.0:
		waiting += delta
		var locked := not _may_sound()
		ask.visible = locked and waiting > 0.3
		ask.modulate.a = 0.65 + 0.35 * sin(waiting * 4.0)
		if (not locked and waiting > 0.2) or waiting > PATIENCE:
			_begin()
	else:
		t += delta
		if t >= LAST and leaving < 0.0:
			leaving = 0.0
	if leaving >= 0.0:
		leaving += delta
		if leaving >= DOORS:
			finished.emit()
			queue_free()
			return
	_lay_out()


func _begin() -> void:
	t = 0.0
	ask.visible = false
	voice.play()


func _input(event: InputEvent) -> void:
	var pressed: bool = (event is InputEventKey or event is InputEventMouseButton or event is InputEventScreenTouch) and event.is_pressed() and not event.is_echo()
	if not pressed:
		return
	get_viewport().set_input_as_handled()
	if t < 0.0:
		_begin()
	elif t > 0.25 and leaving < 0.0:
		leaving = 0.0
		create_tween().tween_property(voice, "volume_db", -50.0, DOORS * 0.8)


## Browsers stay silent until the page has been touched.
func _probe() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.introEar = new (window.AudioContext || window.webkitAudioContext)()", true)


func _may_sound() -> bool:
	return not OS.has_feature("web") or str(JavaScriptBridge.eval("window.introEar ? window.introEar.state : 'running'", true)) == "running"


func _exit_tree() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.introEar && window.introEar.close(); window.introEar = null", true)


# === DRAWING ===
func _lay_out() -> void:
	var half := ceilf(size.x / 2.0)
	var gap := half * ease(clampf(leaving / DOORS, 0.0, 1.0), -2.2)
	for side in range(2):
		panes[side].position = Vector2(-gap if side == 0 else half + gap, 0)
		panes[side].size = Vector2(half, size.y)
		var sheet: Control = panes[side].get_child(0)
		sheet.position = Vector2(-half * side, 0)
		sheet.size = size
		sheet.queue_redraw()


func _part(from: float, long: float) -> float:
	return clampf((t - from) / long, 0.0, 1.0)


## 0 -> 1 -> 0 over the given time, flatter and flatter afterwards.
func _shake(from: float, long: float, times: float = 1.0) -> float:
	var p := _part(from, long)
	return sin(PI * p * times) * (1.0 - p) if p > 0.0 else 0.0


func _paint(on: Control) -> void:
	var s := minf(size.y * 0.72 / 1360.0, size.x * 0.84 / 860.0)
	var top := clampf(size.y * 0.1, 44.0, 90.0) # the awning
	var mid := Vector2(size.x / 2.0, top + (size.y - top) * 0.5)
	on.draw_rect(Rect2(Vector2.ZERO, size), CREAM)
	if t > 0.0:
		_husky(on, s, mid)
	on.draw_set_transform_matrix(Transform2D.IDENTITY)
	_shutter(on, top)
	_awning(on, top)
	var night := 0.62 * (1.0 - smoothstep(0.0, 1.0, _part(ROLL, 0.9))) if t >= 0.0 else 0.62
	on.draw_rect(Rect2(Vector2.ZERO, size), Color(0.07, 0.06, 0.14, night))


func _shutter(on: Control, top: float) -> void:
	var up := ease(_part(ROLL, 1.15), -1.7)
	if up >= 1.0:
		return
	var jolt := 9.0 * absf(_shake(KICK, 0.3, 3.0)) # somebody kicks it from the inside
	var bottom := size.y + 6.0 - (size.y + 6.0 - top * 0.8) * up - jolt
	var high := 34.0
	var y := bottom
	on.draw_rect(Rect2(0, 0, size.x, bottom), SLAT)
	while y > 0.0:
		on.draw_rect(Rect2(0, y - high, size.x, 7), SLAT.lightened(0.28))
		on.draw_rect(Rect2(0, y - 9, size.x, 5), SLAT.darkened(0.2))
		on.draw_rect(Rect2(0, y - 4, size.x, 4), INK)
		y -= high
	# The rail at the bottom with its handle
	on.draw_rect(Rect2(0, bottom - 26, size.x, 26), SLAT.darkened(0.35))
	on.draw_rect(Rect2(0, bottom - 30, size.x, 5), INK)
	on.draw_rect(Rect2(0, bottom - 5, size.x, 5), INK)
	on.draw_rect(Rect2(size.x / 2.0 - 52, bottom - 20, 104, 10), INK)
	# The studio's paw on the slats
	var paw := Vector2(size.x / 2.0, bottom - size.y * 0.47)
	var r := minf(size.x, size.y) * 0.1
	for toe in [[0.0, 0.0, 1.0], [-1.25, -0.75, 0.42], [-0.48, -1.4, 0.45], [0.48, -1.4, 0.45], [1.25, -0.75, 0.42]]:
		on.draw_circle(paw + Vector2(toe[0], toe[1]) * r, r * toe[2], Color(CREAM, 0.85), true, -1.0, true)


func _awning(on: Control, top: float) -> void:
	var wide := clampf(size.x / 16.0, 44.0, 90.0)
	var n := ceili(size.x / wide)
	n += 1 - n % 2
	wide = size.x / n
	for ink in [true, false]:
		for i in range(n):
			var grow := 5.0 if ink else 0.0
			var col := INK if ink else (Color("#de4c30") if i % 2 == 0 else Color("#fffaf0"))
			on.draw_rect(Rect2(i * wide, 0, wide, top * 0.62), col)
			on.draw_set_transform(Vector2((i + 0.5) * wide, top * 0.62), 0.0, Vector2(1.0, top * 0.38 / (wide / 2.0)))
			on.draw_circle(Vector2.ZERO, wide / 2.0 + grow, col, true, -1.0, true)
			on.draw_set_transform_matrix(Transform2D.IDENTITY)
	on.draw_rect(Rect2(0, 0, size.x, 7), INK)


func _husky(on: Control, s: float, mid: Vector2) -> void:
	var bang := _shake(BANG, 0.45)
	var all := Transform2D(0.0, Vector2.ONE * s * (1.0 + 0.1 * bang), 0.0, mid) * Transform2D(0.0, -MIDDLE)
	if t > BANG and t < BANG + 0.9:
		all.origin += Vector2(sin(t * 90.0), cos(t * 77.0)) * 7.0 * (1.0 - _part(BANG, 0.5))
	# In from below with a somersault, and down onto the ground
	var air := _part(JUMP, LAND - JUMP)
	if air <= 0.0:
		return
	var fall := Vector2(0, (1.0 - air) * 900.0 / s * 0.5 - sin(PI * air) * 520.0)
	var turn := TAU * smoothstep(0.1, 0.95, air)
	var flat := 0.2 * _shake(LAND, 0.5, 3.0) + 0.1 * _shake(WORDS + 0.15, 0.35, 2.0) + 0.24 * _shake(CAP, 0.6, 3.0)
	var body := all * Transform2D(0.0, CHIN + fall) * Transform2D(0.0, Vector2(1.0 + flat * 0.7, 1.0 - flat), 0.0, Vector2.ZERO)
	body = body * Transform2D(0.0, Vector2(0, -330)) * Transform2D(turn, Vector2.ZERO) * Transform2D(0.0, -CHIN + Vector2(0, 330))
	_dust(on, all, LAND, CHIN + Vector2(0, 10), 430.0)
	# The name comes up under the chin
	var up := _part(WORDS, 0.3)
	if up > 0.0:
		var late := 1.0 - ease(up, 0.35)
		on.draw_set_transform_matrix(all * Transform2D(0.0, Vector2(0, late * 1100.0 - 26.0 * _shake(WORDS + 0.3, 0.3))))
		_put(on, "words")
	_burst(on, all)
	var squint := (t > LAND and t < LAND + 0.25) or (t > CAP and t < CAP + 0.45)
	on.draw_set_transform_matrix(body)
	_put(on, "head_squint" if squint else "head_wink" if t > WINK and t < WINK + 0.75 else "head")
	if t > WINK and t < WINK + 0.4:
		for side in [-1, 1]:
			for k in range(3):
				var a: float = -PI / 2.0 + side * (0.75 + k * 0.2)
				var from: Vector2 = Vector2(615, 420) + Vector2.from_angle(a) * (470.0 + 60.0 * _part(WINK, 0.4))
				on.draw_line(from, from + Vector2.from_angle(a) * 66.0, INK, 18.0 * (1.0 - _part(WINK, 0.4)) + 2.0, true)
	# The cap drops onto the head
	var drop := _part(CAP - 0.3, 0.3)
	if drop > 0.0:
		on.draw_set_transform_matrix(body * Transform2D(0.25 * (1.0 - drop), Vector2(0, -1000.0 * (1.0 - drop * drop) - 40.0 * absf(_shake(CAP + 0.1, 0.4)))))
		_put(on, "cap")
		_dust(on, all, CAP, Vector2(625, 420), 470.0)
	# The badge
	var shine := _part(SHINE, 0.3)
	if shine > 0.0:
		var c: Vector2 = PIECES["badge"].get_center()
		var big := 1.0 + 0.9 * (1.0 - ease(shine, 0.3))
		on.draw_set_transform_matrix(body * Transform2D(0.0, c) * Transform2D(-0.6 * (1.0 - shine), Vector2.ONE * big, 0.0, Vector2.ZERO) * Transform2D(0.0, -c))
		_put(on, "badge", shine)
		on.draw_set_transform_matrix(body)
		_star(on, c + Vector2(138, -72), 210.0 * _shake(SHINE, 0.75) * 1.5, 0.0)
		for k in range(9):
			var far := 300.0 + 90.0 * (k % 3)
			var at := c + Vector2.from_angle(PI + PI * (k + 0.5) / 9.0) * far * Vector2(1.25, 0.8)
			_star(on, at, 62.0 * maxf(0.0, _shake(SHINE + 0.12 + 0.09 * (k * 4 % 9), 0.9)), 0.2 * k)


func _put(on: Control, id: String, alpha: float = 1.0) -> void:
	on.draw_texture_rect(art[id], PIECES[id], false, Color(1, 1, 1, alpha))


func _star(on: Control, at: Vector2, r: float, lean: float) -> void:
	if r < 2.0:
		return
	for layer in [[1.25, Color("#fcc42c")], [0.85, Color("#fffbe6")]]:
		var pts := PackedVector2Array()
		for i in range(8):
			pts.append(at + Vector2.from_angle(lean + i * PI / 4.0) * r * layer[0] * (1.0 if i % 2 == 0 else 0.24))
		on.draw_colored_polygon(pts, layer[1])


## The bang: splinters fly off behind the name.
func _burst(on: Control, all: Transform2D) -> void:
	var p := _part(BANG, 0.75)
	if p <= 0.0 or p >= 1.0:
		return
	on.draw_set_transform_matrix(all)
	for i in range(26):
		var a := TAU * (i + 0.35 * sin(i * 7.0)) / 26.0
		var way := Vector2.from_angle(a)
		var from := Vector2(625, 640) + way * Vector2(1.15, 0.95) * (560.0 + 620.0 * ease(p, 0.35) + 60.0 * (i % 3))
		var long := (170.0 if i % 2 == 0 else 80.0) * (1.0 - p)
		var side := way.orthogonal() * (20.0 if i % 2 == 0 else 13.0) * (1.0 - p)
		if long > 3.0:
			on.draw_colored_polygon(PackedVector2Array([from, from + way * long + side, from + way * long - side]), INK)


## Two little clouds that roll away to the sides.
func _dust(on: Control, all: Transform2D, from: float, at: Vector2, wide: float) -> void:
	var p := _part(from, 0.6)
	if p <= 0.0 or p >= 1.0:
		return
	on.draw_set_transform_matrix(all)
	for ink in [true, false]:
		for side in [-1, 1]:
			for puff in [[0.0, 0.0, 52.0], [58.0, -26.0, 40.0], [70.0, 22.0, 34.0]]:
				var r: float = puff[2] * (1.0 - p * p)
				var c: Vector2 = at + Vector2(side * (wide + puff[0] + 130.0 * ease(p, 0.4)), puff[1] - 30.0 * p)
				on.draw_circle(c, maxf(0.0, r + (9.0 if ink else 0.0)) * (1.0 if r > 2.0 else 0.0), INK if ink else Color("#fffdf4"), true, -1.0, true)
