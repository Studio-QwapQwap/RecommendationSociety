extends Control
class_name SourceSheet
## What the AIs really answered, with the real names: the one place in the game that shows them. The street, the shops
## and everything else use made-up names. Data: data/genrank_names.json (names and places only, never an answer's words).

var corner := 0
var question := 0
var week := ""

var frame: PanelContainer
var title: Label
var when: Label
var asked: Label
var list: VBoxContainer
var scroll: ScrollContainer
var corner_row: HFlowContainer
var count: Label
var close_btn: Button
var was_paused := false


func _ready() -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fit()


## Built anew for the shape of the screen.
func fit() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.06, 0.09, 0.16, 0.62)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	frame = PanelContainer.new()
	frame.add_theme_stylebox_override("panel", UiStyle.make_panel(Color("#fffef9"), Color("#7c5832"), 4, 3, 10 if UiStyle.compact else 20))
	frame.custom_minimum_size = UiStyle.fit_size(Vector2(760, 610))
	center.add_child(frame)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6 if UiStyle.compact else 10)
	frame.add_child(v)

	title = _label(v, 18 if not UiStyle.compact else 15, "#1c1917")
	title.text = "AI들이 실제로 한 답"
	when = _label(v, 12, "#78350f")
	corner_row = HFlowContainer.new()
	corner_row.add_theme_constant_override("h_separation", 6)
	corner_row.add_theme_constant_override("v_separation", 6)
	v.add_child(corner_row)
	var turn := HBoxContainer.new()
	turn.add_theme_constant_override("separation", 8)
	v.add_child(turn)
	_button(turn, "이전", "#f6f1e7", "#1c1917", func(): _turn(-1))
	asked = _label(turn, 14, "#1c1917")
	asked.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	asked.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_button(turn, "다음", "#f6f1e7", "#1c1917", func(): _turn(1))

	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.scroll_deadzone = 12
	v.add_child(scroll)
	list = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	scroll.add_child(list)

	var last := HBoxContainer.new()
	last.add_theme_constant_override("separation", 8)
	v.add_child(last)
	_button(last, "GenRank.com에서 보기", "#f6f1e7", "#1c1917", func(): OS.shell_open(str(_question()["page"]))).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	close_btn = _button(last, "닫기", "#d96b43", "#ffffff", close)
	close_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if visible:
		refresh()


## sector: the kind of shop to start with; at_week: the week to show, "" for the latest one.
func open(sector: String = "", at_week: String = "") -> void:
	corner = 0
	question = 0
	week = at_week
	for i in range(GenRankData.names()["corners"].size()):
		if GenRankData.names()["corners"][i]["shop"] == sector:
			corner = i
			break
	was_paused = GameState.modal_paused
	GameState.modal_paused = true
	visible = true
	refresh()


func close() -> void:
	SoundFx.play_click()
	visible = false
	GameState.modal_paused = was_paused


func _question() -> Dictionary:
	return GenRankData.names()["corners"][corner]["questions"][question]


func _turn(by: int) -> void:
	SoundFx.play_click()
	question = posmod(question + by, GenRankData.names()["corners"][corner]["questions"].size())
	refresh()


func refresh() -> void:
	var all: Dictionary = GenRankData.names()
	var c: Dictionary = all["corners"][corner]
	var shown: String = week if c["weeks"].has(week) else str(c["weeks"][-1])
	var d := shown.split("-")
	when.text = "측정: %s년 %d월 %d일 주차  ·  출처: GenRank.com\n이 창의 이름만 실제 이름이에요. 거리의 가게와 상품은 모두 지어낸 이름이에요." % [d[0], int(d[1]), int(d[2])]
	for b in corner_row.get_children():
		corner_row.remove_child(b)
		b.queue_free()
	for i in range(all["corners"].size()):
		var on: bool = i == corner
		_button(corner_row, all["corners"][i]["title"], "#5cae4b" if on else "#f6f1e7", "#ffffff" if on else "#1c1917", func():
			SoundFx.play_click()
			corner = i
			question = 0
			refresh()
		, 12)
	asked.text = "\"%s\"  (%d/%d)" % [_question()["text"], question + 1, c["questions"].size()]
	for r in list.get_children():
		list.remove_child(r)
		r.queue_free()
	var said: Dictionary = c["said"].get(_question()["slug"], {}).get(shown, {})
	for ai in GenRankData.AI_SURFACES:
		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", UiStyle.make_panel(Color("#fff3d6"), Color("#e5cf9f"), 4, 1, 8))
		list.add_child(row)
		var h := BoxContainer.new()
		h.vertical = UiStyle.portrait
		h.add_theme_constant_override("separation", 2 if UiStyle.portrait else 10)
		row.add_child(h)
		var who := _label(h, 13, "#b8522d")
		who.text = ai["name"]
		who.custom_minimum_size.x = 130
		var places := HFlowContainer.new() # a place and its name never part at the end of a line
		places.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		places.add_theme_constant_override("h_separation", 14)
		places.add_theme_constant_override("v_separation", 2)
		h.add_child(places)
		var room := frame.custom_minimum_size.x - (70.0 if UiStyle.portrait else 230.0)
		for p in said.get(ai["id"], []):
			_place(places, "%d위 %s" % [int(p[1]), all["names"][int(p[0])]], room)
		if places.get_child_count() == 0:
			_place(places, "이 주에는 순위를 말하지 않았어요.", room)
	scroll.scroll_vertical = 0
	UiStyle.pass_drags(list)


func _place(parent: Node, text: String, room: float) -> void:
	var l := _label(parent, 12, "#1c1917")
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.text = text
	if l.get_minimum_size().x > room:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = room


func _label(parent: Node, font_size: int, color: String) -> Label:
	var l := Label.new()
	UiStyle.set_font(l, font_size)
	l.add_theme_color_override("font_color", Color(color))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(l)
	return l


func _button(parent: Node, text: String, bg: String, fg: String, on: Callable, font_size: int = 13) -> Button:
	var b := Button.new()
	b.text = text
	UiStyle.style_button(b, Color(bg), Color(fg), Color("#7c5832"), font_size, 4)
	if UiStyle.touch:
		b.custom_minimum_size.y = UiStyle.TOUCH_HEIGHT
	b.pressed.connect(on)
	parent.add_child(b)
	return b
