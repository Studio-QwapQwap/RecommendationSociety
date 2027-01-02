extends PanelContainer
class_name SoundBox
## A small box under the speaker button: how loud, and off. The shop goes on meanwhile.

signal changed

var rows := {} # "effects" / "music" -> its bars
var off: Button
var from: Control # the speaker button


func _ready() -> void:
	visible = false
	add_theme_stylebox_override("panel", UiStyle.make_panel(Color("#fff3d6"), Color("#3a2430"), 4, 2, 10))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	add_child(v)
	for r in [["effects", "효과음"]] + ([["music", "배경 음악"]] if SoundFx.has_tune() else []):
		_row(v, r[0], r[1])
	off = _button("", 0)
	off.pressed.connect(func():
		SoundFx.toggle_mute()
		SoundFx.play_click()
		refresh()
	)
	v.add_child(off)
	refresh()


func _row(parent: Node, what: String, words: String) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	parent.add_child(h)
	var l := Label.new()
	l.text = words
	l.custom_minimum_size.x = 74
	l.add_theme_color_override("font_color", Color("#3a2430"))
	UiStyle.set_font(l, 14)
	h.add_child(l)
	var less := _button("-", 40)
	h.add_child(less)
	var bars: Array = []
	for i in range(SoundFx.STEPS):
		var b := ColorRect.new()
		b.custom_minimum_size = Vector2(8, 10 + i * 5)
		b.size_flags_vertical = Control.SIZE_SHRINK_END
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(b)
		bars.append(b)
	rows[what] = bars
	var more := _button("+", 40)
	h.add_child(more)
	for pair in [[less, -1], [more, 1]]:
		pair[0].pressed.connect(func():
			SoundFx.set_level(what, int(SoundFx.get(what)) + pair[1])
			SoundFx.play_coin()
			refresh()
		)


func _button(words: String, wide: int) -> Button:
	var b := Button.new()
	b.text = words
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(wide, 38)
	UiStyle.style_button(b, Color("#e7d3a8"), Color("#3a2430"), Color("#3a2430"), 14)
	return b


func refresh() -> void:
	for what in rows:
		for i in range(rows[what].size()):
			rows[what][i].color = Color("#d9b98a") if SoundFx.muted or i >= int(SoundFx.get(what)) else Color("#d9583b")
	off.text = "소리 켜기" if SoundFx.muted else "모두 끄기"
	changed.emit()


## Opens under the button that was pressed, never past the edge of the screen.
func toggle_under(b: Control) -> void:
	from = b
	visible = not visible
	if visible:
		refresh()
		reset_size()
		var at := b.get_global_rect()
		global_position = Vector2(clampf(at.get_center().x - size.x / 2.0, 6.0, UiStyle.screen().x - size.x - 6.0), at.end.y + 6.0)


## Any press beside the box shuts it. The speaker button does that by itself.
func _input(e: InputEvent) -> void:
	if visible and e is InputEventMouseButton and e.pressed and not get_global_rect().has_point(e.position) and not from.get_global_rect().has_point(e.position):
		visible = false
