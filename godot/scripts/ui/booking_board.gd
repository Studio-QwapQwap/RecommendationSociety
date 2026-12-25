extends Control
class_name BookingBoard
## The day before it starts: calls are put on a board with a lane for each chair. Dark is work for the shopkeeper's own
## hands, hatched is waiting, so somebody else's cut fits next to it. The lowest line adds up the hands.

const JOB_COLORS := {"cut": "#e3ae6b", "color": "#a47bd0", "perm": "#4a9fdf", "both": "#e2604a"}
const HEAD := 16 # of the hours above the lanes

var picked: Dictionary = {}
var lanes: Control
var cards: HFlowContainer
var hint: Label
var cell := 32
var tall := 44
var edge := 44


func _ready() -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fit()


func fit() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	var room := UiStyle.screen().x
	edge = 34 if UiStyle.compact else 52
	cell = mini(36, floori((room - 36.0 - edge) / 16.0)) if UiStyle.compact else 38
	tall = 34 if UiStyle.compact else 46
	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.06, 0.09, 0.16, 0.45)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", UiStyle.make_panel(Color("#fff3d6"), Color("#3a2430"), 4, 4, 8 if UiStyle.compact else 14))
	center.add_child(frame)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 5 if UiStyle.compact else 8)
	frame.add_child(body)
	hint = Label.new()
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiStyle.set_font(hint, 13)
	hint.add_theme_color_override("font_color", Color("#1c1917"))
	body.add_child(hint)
	lanes = Control.new()
	lanes.draw.connect(_draw_lanes)
	lanes.gui_input.connect(_on_lanes)
	body.add_child(lanes)
	cards = HFlowContainer.new()
	cards.custom_minimum_size.x = edge + cell * 16
	cards.add_theme_constant_override("h_separation", 5)
	cards.add_theme_constant_override("v_separation", 5)
	body.add_child(cards)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	body.add_child(row)
	_button(row, "추천대로 넣기", "#fde9b8", "#1c1917", _on_fill)
	_button(row, "모두 빼기", "#f6f1e7", "#1c1917", _on_clear)
	_button(row, "이대로 문 열기", "#2f7d4f", "#ffffff", _on_open)
	if visible:
		_fill()


func open() -> void:
	picked = {}
	visible = true
	_next()
	_fill()


func _chairs() -> Array:
	return Hair.pieces("hr_chair").map(func(o): return o["id"])


## The first call still waiting is the one in hand.
func _next() -> void:
	var rest := Hair.calls().filter(func(c): return int(c["slot"]) < 0)
	picked = rest[0] if not rest.is_empty() else {}


func _fill() -> void:
	lanes.custom_minimum_size = Vector2(edge + cell * 16, HEAD + tall * (_chairs().size()) + 24)
	lanes.queue_redraw()
	for c in cards.get_children():
		cards.remove_child(c)
		c.queue_free()
	var rest := Hair.calls().filter(func(c): return int(c["slot"]) < 0)
	for c in rest:
		var b := _button(cards, "%s · %s\n%s" % [_name(c), Hair.book["job_words"][c["job"]], Hair.call_words(c)], "#ffd84a" if is_same(c, picked) else "#fffdf0", "#1c1917", func(): _pick(c))
		b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	if picked.is_empty():
		hint.text = "예약을 다 넣었어요. 막대를 누르면 다시 뺄 수 있어요." if rest.is_empty() else "전화 온 손님을 고르세요."
	else:
		hint.text = "%s님 %s: 밝은 칸을 누르면 그 시간에 앉아요. 빗금은 약이 스며드는 시간이라 다른 손님을 볼 수 있어요." % [_name(picked), Hair.book["job_words"][picked["job"]]]


func _name(c: Dictionary) -> String:
	return str(GameState.find_citizen(c["citizen_id"])["name"])


func _pick(c: Dictionary) -> void:
	picked = c
	SoundFx.play_click()
	_fill()


func _draw_lanes() -> void:
	var chairs := _chairs()
	var font: Font = UiStyle.FONT_11
	var ink := Color("#3a2430")
	for s in range(0, 16, 2):
		lanes.draw_string(font, Vector2(edge + s * cell, HEAD - 4), Hair.slot_words(s).get_slice(":", 0) + "시", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#8a6a4a"))
	for i in range(chairs.size()):
		var y := HEAD + i * tall
		lanes.draw_string(font, Vector2(0, y + tall * 0.5 + 4), "의자%d" % (i + 1) if not UiStyle.compact else "%d번" % (i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, ink)
		lanes.draw_rect(Rect2(edge - 1, y + 1, cell * 16 + 1, tall - 2), Color("#c3a071"))
		for s in range(16):
			var free: bool = not picked.is_empty() and Hair.board_error(picked, chairs[i], s) == ""
			lanes.draw_rect(Rect2(edge + s * cell, y + 2, cell - 1, tall - 4), Color("#fffbd6") if free else Color("#e3cda3"))
	for c in Hair.calls():
		var lane := chairs.find(c["chair"])
		if int(c["slot"]) < 0 or lane < 0:
			continue
		var h := Hair.hands_for(c["job"])
		var col := Color(JOB_COLORS[c["job"]])
		var r := Rect2(edge + int(c["slot"]) * cell, HEAD + lane * tall + 3, mini(h.size(), 16 - int(c["slot"])) * cell - 1, tall - 6)
		lanes.draw_rect(r, ink)
		for k in range(h.size()):
			var x := r.position.x + k * cell + (1 if k == 0 else 0)
			if x >= r.end.x:
				break
			var one := Rect2(x, r.position.y + 1, minf(cell, r.end.x - x - 1), r.size.y - 2)
			var busy: bool = float(h[k]) > Hair.slot_seconds() * 0.45
			lanes.draw_rect(one, col if busy else col.lightened(0.55))
			if not busy:
				for q in range(3, int(one.size.x), 6):
					lanes.draw_line(Vector2(one.position.x + q, one.position.y + 1), Vector2(maxf(one.position.x, one.position.x + q - 6), one.end.y - 1), col, 1.0)
		var text := _name(c)
		if r.size.x < 26: # a narrow lane on a phone: one syllable under the other
			var top := r.get_center().y - text.length() * 6.0
			lanes.draw_rect(Rect2(r.position.x + 2, top, r.size.x - 4, text.length() * 12.0 + 1), Color("#fffdf0"))
			for k in range(text.length()):
				lanes.draw_string(font, Vector2(r.position.x, top + 11 + k * 12), text[k], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 12, ink)
			continue
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		lanes.draw_rect(Rect2(r.position + Vector2(3, r.size.y * 0.5 - 8), Vector2(minf(w + 6, r.size.x - 6), 16)), Color("#fffdf0"))
		lanes.draw_string(font, r.position + Vector2(6, r.size.y * 0.5 + 4), text, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 10, 12, ink)
	var base := HEAD + chairs.size() * tall + 4
	lanes.draw_string(font, Vector2(0, base + 13), "내 손", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, ink)
	var load_now := Hair.load_on()
	for s in range(16):
		var part := float(load_now[s]) / Hair.hands_free()
		var box := Rect2(edge + s * cell, base, cell - 1, 16)
		lanes.draw_rect(box, Color("#e8d5b0"))
		lanes.draw_rect(Rect2(box.position.x, box.end.y - box.size.y * minf(part, 1.0), box.size.x, box.size.y * minf(part, 1.0)), Color("#5cae4b") if part <= 0.75 else (Color("#f7c53b") if part <= 1.02 else Color("#b8373f")))


func _on_lanes(event: InputEvent) -> void:
	if not event is InputEventMouseButton or not event.pressed or event.button_index != MOUSE_BUTTON_LEFT:
		return
	var chairs := _chairs()
	var lane := floori((event.position.y - HEAD) / tall)
	var slot := floori((event.position.x - edge) / cell)
	if lane < 0 or lane >= chairs.size() or slot < 0 or slot > 15:
		return
	press(chairs[lane], slot)


## A cell of the board: puts the call in hand there, or takes up the one that lies there.
func press(chair: String, slot: int) -> void:
	for c in Hair.calls():
		if c["chair"] == chair and int(c["slot"]) >= 0 and slot >= int(c["slot"]) and slot < int(c["slot"]) + Hair.hands_for(c["job"]).size():
			Hair.take_off(c)
			picked = c
			SoundFx.play_box_pickup()
			_fill()
			return
	if picked.is_empty():
		return
	var why := Hair.board_error(picked, chair, slot)
	if why == "":
		Hair.book_in(picked, chair, slot)
		SoundFx.play_shelf_stock()
		_next()
		_fill()
	else:
		SoundFx.play_too_long()
		hint.text = "%s님: %s" % [_name(picked), why]


func _on_fill() -> void:
	Hair.fill_board()
	SoundFx.play_shelf_stock()
	_next()
	_fill()


func _on_clear() -> void:
	for c in Hair.calls():
		Hair.take_off(c)
	_next()
	_fill()


func _on_open() -> void:
	visible = false
	Hair.board_done()


func close() -> void:
	visible = false


func _unhandled_input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		close()
		get_viewport().set_input_as_handled()


func _button(parent: Node, text: String, bg: String, fg: String, act: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiStyle.style_button(b, Color(bg), Color(fg), Color("#8a5a3c"), 12, 4)
	b.pressed.connect(act)
	parent.add_child(b)
	return b
