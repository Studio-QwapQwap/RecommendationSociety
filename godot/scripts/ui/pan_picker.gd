extends Control
class_name PanPicker
## What goes into an empty pan: a sauce with its rice cakes, and how much of it. The shop stands still meanwhile.

const KEYS := [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9, KEY_0, KEY_Q, KEY_W]

var pan := ""
var choices: Array = [] # [base, portions, whether it can be done], in the order of the keys
var frame: PanelContainer
var body: VBoxContainer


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
	dim.color = Color(0.06, 0.09, 0.16, 0.3)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	frame = PanelContainer.new()
	frame.add_theme_stylebox_override("panel", UiStyle.make_panel(Color("#fff3d6"), Color("#3a2430"), 4, 4, 8 if UiStyle.compact else 14))
	center.add_child(frame)
	body = VBoxContainer.new()
	body.add_theme_constant_override("separation", 5 if UiStyle.compact else 8)
	body.custom_minimum_size.x = 340 if UiStyle.portrait else 480
	frame.add_child(body)
	if visible:
		_fill()


func open(id: String) -> void:
	pan = id
	visible = true
	_fill()


func _bases() -> Array:
	return [Tteok.pans[pan]["base"]] if Tteok.practice else Tteok.bases()


func _fill() -> void:
	for c in body.get_children():
		body.remove_child(c)
		c.queue_free()
	choices = []
	var p: Dictionary = Tteok.pans.get(pan, {})
	if p.is_empty():
		return
	if int(p["n"]) > 0: # asked for by a click: throw away what is in it?
		_label(body, 15, "#1c1917").text = "%s 떡볶이가 %d인분 남아 있어요." % [Tteok.short_base(p["base"]), p["n"]]
		_label(body, 13, "#8a6a4a").text = "비우면 버린 것으로 셉니다. 다른 맛을 끓일 수 있어요."
		var last := _row()
		_button(last, "그대로 두기", "#2f7d4f", "#ffffff", close)
		_button(last, "판 비우기", "#f6d9cf", "#1c1917", _on_empty)
		return
	_label(body, 15, "#1c1917").text = "어떤 떡볶이를 끓일까요?"
	var amounts: Array = Tteok.book["pan"]["fill"]
	for base in _bases():
		var why := Tteok.fill_error(pan, base)
		var row := _row()
		row.add_child(UiStyle.make_picture(PixelArt.get_big_texture("ing_" + Tteok.sauce_id(base), 2 if UiStyle.compact else 3), 1))
		var text := VBoxContainer.new()
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text.add_theme_constant_override("separation", 0)
		row.add_child(text)
		_label(text, 13, "#1c1917").text = Tteok.base_name(base).replace(" 양념", "")
		var waits := Tteok.needed(base) - Tteok.in_pans(base)
		var small := _label(text, 12, "#b8522d" if why != "" or waits > 0 else "#8a6a4a")
		small.text = why if why != "" else ("기다리는 접시 %d개" % waits if waits > 0 else "다른 판에 %d인분" % Tteok.in_pans(base) if Tteok.in_pans(base) > 0 else "재료 %d인분" % Tteok.raw_left(base))
		for k in range(1 if Tteok.practice else 2):
			var n := mini(int(amounts[k]), Tteok.raw_left(base))
			var can: bool = why == "" and (k == 0 or n > int(amounts[0]))
			choices.append([base, int(amounts[k]), can])
			var nr := choices.size() - 1
			var b := _button(row, UiStyle.keys("%s " % OS.get_keycode_string(KEYS[nr]) if nr < KEYS.size() and not UiStyle.touch else "") + "%d인분" % (n if can else int(amounts[k])), "#ffd84a" if waits > 0 else "#fde9b8", "#1c1917", func(): _pick(nr))
			b.disabled = not can
			b.size_flags_horizontal = Control.SIZE_SHRINK_END
			b.custom_minimum_size = Vector2(74 if UiStyle.compact else 96, 42)
	_label(body, 12, "#8a6a4a").text = "적게 끓이면 금방 떨어지고, 많이 끓이면 오래 졸아요."
	_button(_row(), "나중에", "#f6f1e7", "#1c1917", close)


func _pick(nr: int) -> void:
	if visible and nr < choices.size() and choices[nr][2] and Tteok.fill(pan, choices[nr][0], choices[nr][1]):
		visible = false


func _on_empty() -> void:
	visible = false
	Tteok.empty_pan(pan)


func close() -> void:
	visible = false


func _process(_delta: float) -> void:
	if visible and not GameState.is_open:
		close()


func _unhandled_input(event: InputEvent) -> void:
	if not visible or not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode == KEY_ESCAPE:
		close()
	elif KEYS.has(event.keycode):
		_pick(KEYS.find(event.keycode))
	else:
		return
	get_viewport().set_input_as_handled()


func _row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	body.add_child(row)
	return row


func _label(parent: Node, size_px: int, color: String) -> Label:
	var l := Label.new()
	UiStyle.set_font(l, size_px)
	l.add_theme_color_override("font_color", Color(color))
	parent.add_child(l)
	return l


func _button(parent: Node, text: String, bg: String, fg: String, act: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size.y = 42
	UiStyle.style_button(b, Color(bg), Color(fg), Color("#8a5a3c"), 13, 4)
	b.pressed.connect(act)
	parent.add_child(b)
	return b
