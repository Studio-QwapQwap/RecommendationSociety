extends Control
class_name StackPicker
## One burger, layer by layer, the way the slip wants it. During the first two days the shop stands still meanwhile and
## the next layer glows; afterwards everything goes on, but a dish stacked often enough can be done by heart.

const KEYS := [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9, KEY_0, KEY_Q, KEY_W, KEY_E, KEY_R, KEY_T, KEY_Y, KEY_U, KEY_I, KEY_O, KEY_P]
const TINT := {"bun_": "#fde9b8", "patt": "#f3cdb0", "top_": "#dcefc4", "onio": "#dcefc4", "sauc": "#fbd3c6"}

var at := {} # the burger: {"team", "n"}
var layers: Array = []
var aside := false
var cells: Array = [] # ids on the buttons, in order

var frame: PanelContainer
var title: Label
var asks: VBoxContainer
var picture: TextureRect
var cup: TextureRect
var grid: GridContainer
var note: Label
var heart_btn: Button
var aside_btn: Button
var ok_btn: Button
var wait_bar: ProgressBar


func _ready() -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fit()


## Whether the shop goes on while the window is open.
func live() -> bool:
	return visible and not Burger.first_days() and not Burger.practice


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
	var body := BoxContainer.new()
	body.vertical = UiStyle.portrait
	body.add_theme_constant_override("separation", 8 if UiStyle.compact else 18)
	frame.add_child(body)

	var left := BoxContainer.new()
	left.vertical = not UiStyle.portrait
	left.alignment = BoxContainer.ALIGNMENT_CENTER
	left.add_theme_constant_override("separation", 8)
	body.add_child(left)
	var paper := PanelContainer.new() # the slip
	paper.add_theme_stylebox_override("panel", UiStyle.make_panel(Color("#fffdf6"), Color("#c9b48a"), 1, 2, 8))
	paper.custom_minimum_size = Vector2(150 if UiStyle.portrait else 208, 96)
	paper.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	left.add_child(paper)
	var lines := VBoxContainer.new()
	lines.add_theme_constant_override("separation", 2)
	paper.add_child(lines)
	title = _label(lines, 13, "#8a6a4a")
	asks = VBoxContainer.new()
	asks.add_theme_constant_override("separation", 1)
	lines.add_child(asks)
	wait_bar = ProgressBar.new()
	wait_bar.show_percentage = false
	wait_bar.custom_minimum_size.y = 6
	wait_bar.add_theme_stylebox_override("background", UiStyle.make_panel(Color("#e8dcc0"), Color("#e8dcc0"), 0, 0, 0))
	lines.add_child(wait_bar)
	var stand := Control.new()
	stand.custom_minimum_size = Vector2(208, 168 if UiStyle.portrait else (150 if UiStyle.compact else 210))
	left.add_child(stand)
	var board := ColorRect.new()
	board.color = Color("#c07f45")
	board.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	board.offset_top = -8
	stand.add_child(board)
	picture = UiStyle.make_picture(null, 2)
	picture.stretch_mode = TextureRect.STRETCH_SCALE # the picture is made half as big as this place
	picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stand.add_child(picture)
	cup = UiStyle.make_picture(PixelArt.tex("burger_sauce_cup"), 2)
	cup.position = Vector2(188, stand.custom_minimum_size.y - 24)
	cup.size = Vector2(20, 16)
	stand.add_child(cup)

	var right := VBoxContainer.new()
	right.alignment = BoxContainer.ALIGNMENT_CENTER
	right.custom_minimum_size.x = 340 if UiStyle.compact else 480
	right.add_theme_constant_override("separation", 5 if UiStyle.compact else 8)
	body.add_child(right)
	grid = GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 5)
	grid.add_theme_constant_override("v_separation", 4)
	right.add_child(grid)
	note = _label(right, 12, "#8a6a4a")
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(300, 16)
	var more := HBoxContainer.new()
	more.add_theme_constant_override("separation", 5)
	right.add_child(more)
	_button(more, "하나 빼기", "#f6f1e7", "#1c1917", _on_back)
	aside_btn = _button(more, "소스 따로", "#f6f1e7", "#1c1917", _on_aside)
	heart_btn = _button(more, "손에 익은 대로", "#fde9b8", "#1c1917", _on_heart)
	var last := HBoxContainer.new()
	last.add_theme_constant_override("separation", 5)
	right.add_child(last)
	_button(last, "나중에", "#f6f1e7", "#1c1917", close).size_flags_stretch_ratio = 0.5
	ok_btn = _button(last, "뚜껑 덮기", "#2f7d4f", "#ffffff", _on_ok)
	if visible:
		_fill()


func open(new_at: Dictionary) -> void:
	at = new_at
	layers = []
	aside = false
	var buns: Array = Burger.trays()[0][1]
	if buns.size() == 1:
		layers = [buns[0]]
	visible = true
	_fill()


func _burger() -> Dictionary:
	return Burger.burger(at)


## The paper and the buttons.
func _fill() -> void:
	var b := _burger()
	if b.is_empty():
		return
	var team := Burger._team(at["team"])
	title.text = "%d번 쪽지  %d/%d" % [team["flag"], int(at["n"]) + 1, team["burgers"].size()]
	_clear(asks)
	if _far():
		_label(asks, 13, "#b8522d").text = "AI가 말한 먼 곳의 버거"
		for w in Burger.book["far"]["clues"][int(str(b["menu"]).trim_prefix(Burger.FAR))]["words"]:
			_label(asks, 13, "#1c1917").text = "· " + w
	else:
		_label(asks, 15, "#1c1917").text = Burger.short_name(b["menu"])
		var said := Burger.change_words(b)
		for w in said:
			var line := _label(asks, 15, "#c02a2a")
			line.text = "! " + w
		if said.is_empty():
			_label(asks, 13, "#8a6a4a").text = "그대로 주세요"
	cells = []
	var trays := Burger.trays()
	if trays[0][1].size() == 1:
		trays.pop_front()
	for group in trays:
		cells.append_array(group[1])
	refresh()


func _far() -> bool:
	return str(_burger().get("menu", "")).begins_with(Burger.FAR)


func _want() -> Dictionary:
	return Burger.wanted(_burger())


## The next layer the slip asks for, "" when it is complete.
func next_layer() -> String:
	var want: Dictionary = _want()["layers"]
	for id in Burger.in_order(want):
		if layers.count(id) < int(want[id]):
			return id
	return ""


func _left(id: String) -> int:
	return 99 if id == "onion" else (Burger.warm(id) if id.begins_with("patty_") else Burger.left(id)) - layers.count(id)


func refresh() -> void:
	picture.texture = _tall(layers)
	cup.visible = aside
	var help := Burger.first_days() and not _far()
	var next := next_layer() if help else ""
	_clear(grid)
	for i in range(cells.size()):
		var id: String = cells[i]
		var there := _left(id)
		var n := layers.count(id)
		var b := _button(grid, UiStyle.keys("%s " % OS.get_keycode_string(KEYS[i]) if i < KEYS.size() and not UiStyle.touch else "") + _short(id) + (" ×%d" % n if n > 0 else ""), "#ffd84a" if id == next else TINT[id.left(4)], "#1c1917", func(): _put(id))
		b.icon = PixelArt.get_big_texture("ing_slice_cheese" if id == "top_cheese" else "ing_" + id, 2)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.clip_text = true
		b.disabled = there <= 0
		b.custom_minimum_size = Vector2(108 if UiStyle.compact else 156, 40 if UiStyle.compact else 42)
	UiStyle.style_button(aside_btn, Color("#ffd84a") if aside or (help and next == "" and _want()["aside"] and not aside) else Color("#f6f1e7"), Color("#1c1917"), Color("#8a5a3c"), 13, 4)
	heart_btn.visible = not _far() and Burger.knows(_burger()["menu"])
	ok_btn.disabled = not Burger.can_close(layers)
	note.text = ""
	if _far():
		note.text = "단서 셋 가운데 둘만 맞아도 손님이 반가워해요."
	elif help and not ok_btn.disabled:
		note.text = "쪽지와 똑같아요. 뚜껑을 덮으세요!" if Burger.judge(_burger(), layers, aside)["exact"] else "쪽지와 아직 달라요. 노란 칸을 보세요."
	elif help:
		note.text = "쪽지를 보고 노란 칸부터 쌓아 보세요."
	elif heart_btn.visible:
		note.text = "손에 익은 대로 쌓아도 쪽지는 꼭 보세요." if _burger()["changes"].is_empty() else "이 손님은 바꿔 달라고 했어요."


## The tower stands on the board, whatever its height.
func _tall(what: Array) -> Texture2D:
	return PixelArt.get_burger_texture(what, "l", false, Vector2i(picture.get_parent().custom_minimum_size) / 2) if not what.is_empty() else null


func _short(id: String) -> String:
	if id == "onion":
		return "양파"
	var out := Burger.layer_name(id)
	for pair in [[" 패티", ""], ["바삭 닭다리살", "닭다리"], ["양상추와 토마토", "상추와 토마토"], [" 듬뿍", ""], ["구운 마늘", "마늘"], ["구운 파인애플", "파인애플"]]:
		out = out.replace(pair[0], pair[1])
	return out.replace("상추와 토마토", "상추").replace(" 소스", "") if UiStyle.compact else out


func _put(id: String) -> void:
	if _left(id) <= 0:
		return
	if id.begins_with("bun_"):
		layers = [id] + layers.filter(func(l): return not l.begins_with("bun_"))
	elif layers.size() < 11:
		layers.append(id)
	SoundFx.play_shelf_stock()
	refresh()


func _on_back() -> void:
	if not layers.is_empty() and not (layers.size() == 1 and Burger.trays()[0][1].size() == 1):
		layers.pop_back()
		SoundFx.play_click()
		refresh()


func _on_aside() -> void:
	aside = not aside
	SoundFx.play_click()
	refresh()


func _on_heart() -> void:
	if not heart_btn.visible:
		return
	layers = Burger.by_heart(_burger())
	aside = false
	SoundFx.play_shelf_stock()
	refresh()


func _on_ok() -> void:
	if visible and not ok_btn.disabled and Burger.stacked(layers, aside):
		visible = false


func close() -> void:
	if visible:
		visible = false
		Burger.put_off()


func _process(_delta: float) -> void:
	if not visible:
		return
	if not GameState.is_open or _burger().is_empty(): # they gave up waiting
		close()
		return
	var left := 1.0 - float(Burger._team(at["team"])["wait"]) / Burger.patience("leave")
	wait_bar.value = left * 100.0
	wait_bar.add_theme_stylebox_override("fill", UiStyle.make_panel(Color("#5cae4b") if left > 0.6 else (Color("#e0a92b") if left > 0.3 else Color("#b8373f")), Color("#5cae4b"), 0, 0, 0))


func _unhandled_input(event: InputEvent) -> void:
	if not visible or not event is InputEventKey or not event.pressed or event.echo:
		return
	var i := KEYS.find(event.keycode)
	if i >= 0 and i < cells.size():
		_put(cells[i])
	elif event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		_on_ok()
	elif event.keycode == KEY_BACKSPACE:
		_on_back()
	elif event.keycode == KEY_SPACE:
		_on_heart()
	elif event.keycode == KEY_S:
		_on_aside()
	elif event.keycode == KEY_ESCAPE:
		close()
	else:
		return
	get_viewport().set_input_as_handled()


func _clear(box: Node) -> void:
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()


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
	UiStyle.style_button(b, Color(bg), Color(fg), Color("#8a5a3c"), 13, 4)
	b.pressed.connect(act)
	parent.add_child(b)
	return b
