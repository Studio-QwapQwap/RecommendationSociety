extends Control
class_name StudioIntro
## The studio's opening: the same husky and the same logo in every game, who does what the game is about in between.
## Here a shop opens: the shutter goes up, the husky jumps up behind the till and presses the big key, and the receipt
## that comes out turns into the studio's name. Any key or click skips it. art_src/studio_intro.py makes the pictures,
## art_src/studio_intro_sound.py the sound.

signal finished

const PIECES := { # where each picture sits on the logo, whose own size is 1254 x 1254
	"head": Rect2(190, 70, 850, 700), "head_wink": Rect2(190, 70, 850, 700), "head_squint": Rect2(190, 70, 850, 700),
	"words": Rect2(195, 715, 860, 495), "paw": Rect2(510, 540, 220, 180), "paw_up": Rect2(510, 540, 220, 180), "chest": Rect2(275, 590, 690, 570), "receipt": Rect2(335, 790, 570, 610),
	"register": Rect2(225, 505, 790, 400), "register_on": Rect2(225, 505, 790, 400),
}
const CREAM := Color("#f5efdb")
const FUR := Color("#fdfef6")
const INK := Color("#140f0b")
const SLAT := Color("#6f8f93")
const WOOD := Color("#c98d52")
const MIDDLE := Vector2(625, 640) # of the logo
const CHIN := Vector2(625, 745) # the head is squashed towards this point
const LAST := 6.5 # seconds until the doors open
const DOORS := 0.55
const PATIENCE := 3.0 # seconds a browser that wants a click first is given

# What is heard when, in seconds from the start of the sound
const ROLL := 0.1
const ROLLED := 1.0 # how long the shutter takes; a doorbell at the end
const JUMP := 1.1
const LAND := 1.72
const LIFT := 1.95
const PRESS := 2.25
const PRINT := 2.6
const PRINTED := 1.05
const WORDS := 4.3 # the till goes, the receipt turns over
const BANG := 4.72
const WINK := 5.35

const UP := -215.0 # the head above its place in the logo while it is behind the till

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
	if event is InputEventMouseButton and event.button_index not in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
		return # a turn of the wheel counts as a button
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
	var night := 0.62 * (1.0 - smoothstep(0.0, 1.0, _part(ROLL, 0.8))) if t >= 0.0 else 0.62
	on.draw_rect(Rect2(Vector2.ZERO, size), Color(0.07, 0.06, 0.14, night))


func _shutter(on: Control, top: float) -> void:
	var up := ease(_part(ROLL, ROLLED), -1.7)
	if up >= 1.0:
		return
	var bottom := size.y + 6.0 - (size.y + 6.0 - top * 0.8) * up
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
	var tuck := smoothstep(0.0, 0.25, _part(WORDS, BANG - WORDS)) # the rest of the husky goes up behind the head
	var away := ease(_part(WORDS, 0.4), 2.2) * (size.y / s) # the till and the counter sink out of the picture
	var hit := _shake(PRESS, 0.3, 2.0)
	var till := all * Transform2D(0.0, Vector2(0, away + 12.0 * maxf(0.0, hit) + 14.0 * maxf(0.0, _shake(LAND, 0.25, 2.0))))
	# Up from behind the till, over its edge, and at the end a hop to the place in the logo
	var air := _part(JUMP, LAND - JUMP)
	var home := _part(WORDS, BANG - WORDS)
	var lift := UP * (1.0 - smoothstep(0.0, 1.0, home)) - 50.0 * sin(PI * home)
	if air < 1.0:
		lift = UP + (1.0 - air) * 900.0 - sin(PI * air) * 430.0 # only a little higher than where it stays, or the chest looks stretched
	var flat := 0.07 * maxf(0.0, _shake(LAND, 0.4, 2.0)) + 0.04 * maxf(0.0, hit) + 0.08 * maxf(0.0, _shake(BANG, 0.4, 2.0)) # flatter for a moment, never longer
	var tilt := -0.05 * smoothstep(0.0, 1.0, _part(LIFT, 0.2)) * (1.0 - _part(PRESS + 0.2, 0.25))
	var body := all * Transform2D(tilt, CHIN + Vector2(0, lift)) * Transform2D(0.0, Vector2(1.0 + flat * 0.7, 1.0 - flat), 0.0, Vector2.ZERO) * Transform2D(0.0, -CHIN)
	var over := air > 0.55 # from here on the chin is in front of the till
	if tuck < 1.0:
		var neck := Vector2(625, 640)
		on.draw_set_transform_matrix(body * Transform2D(0.0, neck) * Transform2D(0.0, Vector2.ONE * (1.0 - tuck), 0.0, Vector2.ZERO) * Transform2D(0.0, -neck))
		_put(on, "chest")
	if not over:
		_face(on, body)
	var out := _part(LAND - 0.2, 0.36) # the paws come up behind the till, then over its edge
	if out > 0.0 and out < 0.5:
		_paws(on, all, out, 0.0, 0.0)
	_counter(on, all, s, away)
	on.draw_set_transform_matrix(till)
	_put(on, "register_on" if t > PRESS else "register")
	if out >= 0.5 and tuck < 1.0:
		_paws(on, all, out, lift - UP, tuck)
	if over:
		_receipt(on, all, away)
		_burst(on, all)
		_face(on, body)
	# The sale
	on.draw_set_transform_matrix(all)
	for k in [0, 1, 5, 6]: # not over the face
		var way := Vector2.from_angle(-PI * (k + 0.5) / 7.0)
		_star(on, Vector2(620, 640) + way * Vector2(560, 430) * (0.75 + 0.35 * _part(PRESS + 0.12, 0.5)), 84.0 * maxf(0.0, _shake(PRESS + 0.12 + 0.03 * k, 0.6)), 0.25 * k)
	for k in range(9):
		var at := Vector2(625, 400) + Vector2.from_angle(PI + PI * (k + 0.5) / 9.0) * Vector2(600, 420) * (1.0 + 0.12 * (k % 3))
		_star(on, at, 76.0 * maxf(0.0, _shake(WINK + 0.07 * (k * 4 % 9), 0.9)), 0.2 * k)


func _face(on: Control, body: Transform2D) -> void:
	on.draw_set_transform_matrix(body)
	var squint := (t > LAND and t < LAND + 0.2) or (t > PRESS and t < PRESS + 0.3) or (t > BANG and t < BANG + 0.3)
	_put(on, "head_squint" if squint else "head_wink" if t > WINK and t < WINK + 0.75 else "head")


func _counter(on: Control, all: Transform2D, s: float, away: float) -> void:
	on.draw_set_transform_matrix(Transform2D.IDENTITY)
	var y := (all * Vector2(0, 846.0 + away)).y
	if y > size.y:
		return
	on.draw_rect(Rect2(0, y, size.x, size.y - y), SLAT)
	on.draw_rect(Rect2(0, y, size.x, 74.0 * s), WOOD)
	on.draw_rect(Rect2(0, y, size.x, 16.0 * s), WOOD.lightened(0.3))
	on.draw_rect(Rect2(0, y - 15.0 * s, size.x, 15.0 * s), INK)
	on.draw_rect(Rect2(0, y + 74.0 * s, size.x, 13.0 * s), INK)
	var board := 230.0 * s
	var x := fposmod(size.x / 2.0 + board / 2.0, board)
	while x < size.x:
		on.draw_rect(Rect2(x, y + 87.0 * s, 9.0 * s, size.y - y), SLAT.darkened(0.22))
		x += board


## Both come over the edge of the till from behind. One stays there, the other (left, from here) presses the big key.
func _paws(on: Control, all: Transform2D, out: float, lift: float, tuck: float) -> void:
	var up := smoothstep(0.0, 1.0, _part(LIFT, PRESS - LIFT - 0.1))
	var down := ease(_part(PRESS - 0.1, 0.1), 2.0)
	var back := smoothstep(0.0, 1.0, _part(PRESS + 0.35, 0.3))
	for side in [-1.0, 1.0]:
		var edge := Vector2(620.0 + 190.0 * side, 548.0)
		var at := edge + Vector2(0, 150.0 - 250.0 * smoothstep(0.0, 1.0, out * 2.0))
		if out >= 0.5:
			at = edge + Vector2(0, -100.0 * (1.0 - ease(out * 2.0 - 1.0, 2.0)))
		var pads := out < 0.75
		var flat := 0.14 * _shake(LAND + 0.16, 0.3, 2.0)
		if side < 0.0:
			var key := Vector2(425.0, 668.0)
			at = at.lerp(edge + Vector2(-8.0, -62.0), up).lerp(key, down).lerp(edge, back)
			pads = pads or (up > 0.45 and down < 0.5)
			flat += 0.1 * down * (1.0 - _part(PRESS + 0.1, 0.25))
		var root := Vector2(620.0 + 150.0 * side, 480.0) # in the chest, behind the cheek
		at = at.lerp(root, tuck) + Vector2(0, lift)
		root.y += lift
		on.draw_set_transform_matrix(all)
		if out >= 0.5:
			for coat in [[INK, 158.0], [FUR, 126.0]]:
				on.draw_line(root, at, coat[0], coat[1], true)
		else:
			for coat in [[INK, 158.0], [FUR, 126.0]]:
				on.draw_line(at, Vector2(at.x, 760.0), coat[0], coat[1], true)
		on.draw_set_transform_matrix(all * Transform2D(0.0, at) * Transform2D(0.0, Vector2(1.0 + flat, 1.0 - flat), 0.0, Vector2.ZERO) * Transform2D(0.0, -PIECES["paw"].get_center()))
		_put(on, "paw_up" if pads else "paw")
		if out >= 0.5 and not pads: # one leg, without a line where the paw begins
			on.draw_set_transform_matrix(all)
			on.draw_line(root, at, FUR, 124.0, true)


## It is pushed out line by line, then jumps off, turns over and has the studio's name on its other side.
func _receipt(on: Control, all: Transform2D, away: float) -> void:
	var out := _part(PRINT, PRINTED)
	if out <= 0.0:
		return
	var r: Rect2 = PIECES["receipt"]
	var turn := _part(WORDS, BANG - WORDS)
	if turn < 0.5:
		out = (floorf(out * 9.0) + smoothstep(0.0, 0.75, fmod(out * 9.0, 1.0))) / 9.0 if out < 1.0 else 1.0
		var tex: Texture2D = art["receipt"]
		var c := Vector2(r.get_center().x, 1100.0)
		on.draw_set_transform_matrix(all * Transform2D(0.0, c + Vector2(0, -140.0 * turn)) * Transform2D(0.0, Vector2(cos(PI * turn), 1.0), 0.0, Vector2.ZERO) * Transform2D(0.0, -c))
		var full := tex.get_size()
		var cut := 0.02 * (1.0 - turn) # its top edge stays in the slot
		var part := maxf(0.0, out - cut)
		on.draw_texture_rect_region(tex, Rect2(r.position.x, 812.0, r.size.x, r.size.y * part), Rect2(0, full.y * (1.0 - part), full.x, full.y * part))
	else:
		var w: Vector2 = PIECES["words"].get_center()
		var wide := -cos(PI * turn)
		on.draw_set_transform_matrix(all * Transform2D(0.0, w - Vector2(0, 60.0 * sin(PI * turn))) * Transform2D(0.0, Vector2(wide, 1.0 + 0.2 * (1.0 - wide)), 0.0, Vector2.ZERO) * Transform2D(0.0, -w))
		_put(on, "words")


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
