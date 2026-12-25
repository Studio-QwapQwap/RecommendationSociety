extends Control
class_name PiePicker
## The shopkeeper divides one pizza for a table of up to four: whole, halves or quarters. Everybody's face shows at once
## how they would like it. Tap a part of the pizza, then a dish; the marks walk on by themselves.

const MOODS := [[80, "emote_heart", "좋아요!"], [60, "emote_note", "괜찮아요"], [40, "emote_dots", "글쎄요"], [-999, "emote_sad", "별로예요"]]

var team: Dictionary = {}
var cells: Array = [""]
var at := 0 # the part that is filled next
var note := ""

var frame: PanelContainer
var body: BoxContainer
var title: Label
var says: Label
var pie: TextureRect
var marks: Control
var people: Array = [] # one {face, mood, words} for each guest
var sides: Array = []
var cut_row: HBoxContainer
var menu_box: GridContainer
var total: Label
var ok_btn: Button
var tip_btn: Button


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
	dim.color = Color(0.06, 0.09, 0.16, 0.5)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	frame = PanelContainer.new()
	frame.add_theme_stylebox_override("panel", UiStyle.make_panel(Color("#fff3d6"), Color("#3a2430"), 4, 4, 8 if UiStyle.compact else 16))
	center.add_child(frame)
	body = BoxContainer.new()
	body.vertical = UiStyle.portrait
	body.add_theme_constant_override("separation", 8 if UiStyle.compact else 20)
	frame.add_child(body)

	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 4 if UiStyle.compact else 10)
	body.add_child(left)
	title = _label(left, 15, "#b8522d")
	says = _label(left, 13 if not UiStyle.compact else 12, "#1c1917")
	says.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	says.custom_minimum_size.x = 340
	var table := HBoxContainer.new()
	table.alignment = BoxContainer.ALIGNMENT_CENTER
	table.add_theme_constant_override("separation", 4 if UiStyle.compact else 12)
	left.add_child(table)
	sides = []
	for i in range(2):
		var side := VBoxContainer.new()
		side.alignment = BoxContainer.ALIGNMENT_CENTER
		side.custom_minimum_size.x = 64 if UiStyle.compact else 92
		side.add_theme_constant_override("separation", 6 if UiStyle.compact else 14)
		sides.append(side)
	table.add_child(sides[0])
	pie = UiStyle.make_picture(null, 2)
	pie.custom_minimum_size = Vector2(208, 208)
	pie.mouse_filter = Control.MOUSE_FILTER_STOP
	pie.gui_input.connect(_on_pie_input)
	table.add_child(pie)
	table.add_child(sides[1])
	marks = Control.new()
	marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marks.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	marks.draw.connect(_draw_marks)
	pie.add_child(marks)

	var right := VBoxContainer.new()
	right.alignment = BoxContainer.ALIGNMENT_CENTER
	right.custom_minimum_size.x = 340 if UiStyle.compact else 380
	right.add_theme_constant_override("separation", 5 if UiStyle.compact else 9)
	body.add_child(right)
	cut_row = HBoxContainer.new()
	cut_row.add_theme_constant_override("separation", 6)
	right.add_child(cut_row)
	menu_box = GridContainer.new()
	menu_box.columns = 2 if UiStyle.compact else 1
	menu_box.add_theme_constant_override("h_separation", 6)
	menu_box.add_theme_constant_override("v_separation", 5)
	right.add_child(menu_box)
	total = _label(right, 13, "#78350f")
	total.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	total.custom_minimum_size = Vector2(300, 34)
	var last := HBoxContainer.new()
	last.add_theme_constant_override("separation", 6)
	right.add_child(last)
	tip_btn = _button(last, "추천 조합 보기", "#f6f1e7", "#1c1917", _on_tip)
	ok_btn = _button(last, "이렇게 구울게요", "#2f7d4f", "#ffffff", _on_ok)
	if visible:
		_seat()
		refresh()


func open(new_team: Dictionary) -> void:
	team = new_team
	cells = [""]
	at = 0
	note = ""
	visible = true
	GameState.modal_paused = true
	_seat()
	refresh()


func _seat() -> void:
	people = []
	for side in sides:
		for c in side.get_children():
			c.queue_free()
	var who: Array = team["people"]
	for i in range(who.size()):
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 1)
		sides[i % 2].add_child(box)
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		box.add_child(row)
		row.add_child(UiStyle.make_picture(PixelArt.get_character_frames(str(who[i])).get_frame_texture("idle_down", 0), 2))
		var mood := UiStyle.make_picture(null, 2)
		mood.custom_minimum_size = Vector2(20, 20)
		row.add_child(mood)
		var likes := _label(box, 12, "#1c1917")
		likes.text = Pizza.short_likes(team["tastes"][i])
		likes.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var words := _label(box, 12, "#8a6a4a")
		words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		people.append({"mood": mood, "words": words})
	title.text = "%s님 일행 %s" % [team["citizen_name"], ["한 명", "두 명", "세 명", "네 명"][who.size() - 1]]
	says.text = "\"%s\"" % (Pizza.asks_for(team) if str(team["ask"].get("rival", "")) != "" else "입맛이 다 달라요. 한 판으로 나눠 먹을 수 있을까요?")


func refresh() -> void:
	var full := not cells.has("")
	var base := "thin"
	for id in cells:
		if id != "":
			base = Pizza.dish(id)["dough"]
	pie.texture = PixelArt.get_pie_texture(cells.map(func(id): return [base, "", ""] if id == "" else [base, Pizza.dish(id)["sauce"], Pizza.dish(id)["topping"]]), "l")
	marks.queue_redraw()
	var d := Pizza.dish(Pizza.pie_id(cells)) if full else {}
	for i in range(people.size()):
		var joy := Pizza.share_joy(team["tastes"][i], d, people.size()) if full else 0.0
		var mood: Array = MOODS.filter(func(m): return joy >= m[0])[0]
		people[i]["mood"].texture = PixelArt.tex(mood[1]) if full else null
		people[i]["words"].text = mood[2] if full else " "
	_clear(cut_row)
	for n in [1, 2, 4]:
		var more := int(Pizza.book["cells"][str(n)]["price"]) if n > 1 else 0
		var b := _button(cut_row, {1: "통판", 2: "반반", 4: "네 칸"}[n] + (" +%s" % GameState.format_won(more) if more > 0 else ""), "#d9502e" if cells.size() == n else "#f6f1e7", "#ffffff" if cells.size() == n else "#1c1917", func(): _cut(n))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_clear(menu_box)
	var k := 0
	for m in Pizza.on_offer():
		k += 1
		var id: String = m["id"]
		var b := _button(menu_box, UiStyle.keys("[%d] " % k if k < 5 else "") + "%s ₩%s" % [m["name_ko"], GameState.format_won(Pizza.price_now(m))], "#fde9b8" if cells.has(id) else "#f6f1e7", "#1c1917", func(): _put(id))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.clip_text = UiStyle.compact
		b.icon = Pizza.pie_art(m, "m")
	var can := full and Pizza.can_make(d)
	ok_btn.disabled = not can
	tip_btn.visible = Pizza.first_days()
	total.text = note
	if full:
		total.text = "%s  ₩%s" % [d["name_ko"], GameState.format_won(Pizza.price_now(d))] if can else "재료가 모자라서 이렇게는 못 구워요."
	elif note == "":
		total.text = "메뉴를 골라 피자를 채우세요."


func _cut(n: int) -> void:
	SoundFx.play_click()
	var old := cells
	cells = []
	for i in range(n): # what was chosen stays where it can
		cells.append(old[i * old.size() / n] if n >= old.size() else old[i * old.size() / n])
	at = 0 if n < old.size() or cells.has("") else 1
	note = "" if n == 1 else "바꿀 칸을 누르고 메뉴를 고르세요."
	refresh()


func _put(id: String) -> void:
	SoundFx.play_shelf_stock()
	note = ""
	for i in range(cells.size()):
		if i != at and cells[i] != "" and Pizza.dish(cells[i])["dough"] != Pizza.dish(id)["dough"]:
			cells[i] = ""
			note = "도우가 달라서 나머지 칸은 다시 골라야 해요."
	cells[at] = id
	at = (at + 1) % cells.size()
	refresh()


func _on_tip() -> void:
	var best := Pizza.best_split(team)
	if not best.is_empty():
		cells = best.duplicate()
		at = 0
		refresh()


func _on_ok() -> void:
	if ok_btn.disabled or not visible:
		return
	if Pizza.divide(team, cells):
		visible = false
		GameState.modal_paused = false


func _on_pie_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var p: Vector2 = event.position - pie.size / 2.0
		at = 0 if cells.size() == 1 else (int(p.x > 0) if cells.size() == 2 else int(p.x > 0) + 2 * int(p.y > 0))
		SoundFx.play_click()
		marks.queue_redraw()


## Where it is cut, and the part that is filled next.
func _draw_marks() -> void:
	var c := marks.size / 2.0
	var ink := Color("#3a2430")
	if cells.size() > 1:
		marks.draw_rect(Rect2(c.x - 2, c.y - 104, 4, 208), ink)
	if cells.size() == 4:
		marks.draw_rect(Rect2(c.x - 104, c.y - 2, 208, 4), ink)
	var mid := c
	if cells.size() == 2:
		mid = c + Vector2(-50 + 100 * at, 0)
	elif cells.size() == 4:
		mid = c + Vector2(-46 + 92 * (at % 2), -46 + 92 * (at / 2))
	if cells.size() > 1 or cells[0] == "":
		for s in [[Vector2(-18, -18), 1, 1], [Vector2(18, -18), -1, 1], [Vector2(-18, 18), 1, -1], [Vector2(18, 18), -1, -1]]:
			var q: Vector2 = mid + s[0]
			for box in [[ink, 2.0], [Color.WHITE, 0.0]]:
				for r in [Rect2(q, Vector2(10 * s[1], 4 * s[2])), Rect2(q, Vector2(4 * s[1], 10 * s[2]))]:
					marks.draw_rect(r.abs().grow(box[1]), box[0])


func _unhandled_input(event: InputEvent) -> void:
	if not visible or not event is InputEventKey or not event.pressed or event.echo:
		return
	var offer := Pizza.on_offer()
	if event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		_on_ok()
	elif event.keycode > KEY_0 and event.keycode <= KEY_0 + offer.size():
		_put(offer[event.keycode - KEY_1]["id"])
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
