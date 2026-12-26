extends Control
class_name GymPicker
## The talk at the desk: what somebody hopes for, the courses this gym can run, and for how long they sign up.
## The shop stands still meanwhile.

const PASSES := [["week", "일주일 회원권"], ["day", "하루만"], ["lesson", "1:1로 함께"]]

var team: Dictionary = {}
var course := ""
var body: BoxContainer
var pass_btns := {}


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
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", UiStyle.make_panel(Color("#fff3d6"), Color("#3a2430"), 4, 4, 8 if UiStyle.compact else 14))
	center.add_child(frame)
	body = BoxContainer.new()
	body.vertical = UiStyle.portrait
	body.add_theme_constant_override("separation", 6 if UiStyle.compact else 14)
	frame.add_child(body)
	if visible:
		_fill()


func open(who: Dictionary) -> void:
	team = who
	course = Gym.on_offer()[0]["id"]
	visible = true
	_fill()


func _fill() -> void:
	for c in body.get_children():
		body.remove_child(c)
		c.queue_free()
	pass_btns = {}
	var wide := 350 if UiStyle.portrait else (330 if UiStyle.compact else 400)
	# Who it is, and what they said
	var left := _box(body, UiStyle.portrait)
	left.custom_minimum_size.x = wide if UiStyle.portrait else (190 if UiStyle.compact else 250)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiStyle.make_panel(Color("#cfd4e6"), Color("#565b73"), 4, 4, 4))
	card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	card.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	card.add_child(UiStyle.make_picture(PixelArt.get_character_frames(str(team["citizen_id"])).get_frame_texture("idle_down", 0), 2 if UiStyle.compact else 4))
	left.add_child(card)
	var talk := _box(left, false)
	talk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	talk.add_theme_constant_override("separation", 2)
	_say(talk, "%s · %s" % [team["citizen_name"], "처음 온 손님" if team["first"] else "다시 온 손님"], "#8a5a3c")
	if team["ask"].get("maker", false):
		_say(talk, "\"%s\"" % Gym.book["maker"]["line"], "#1c1917")
		_say(talk, "사장님: \"%s\"" % Gym.book["maker"]["reply"], "#2f5f8a")
	elif str(team["ask"].get("rival", "")) != "":
		_say(talk, "\"%s\"" % Gym.asks_for(team), "#1c1917")
	_say(talk, "\"%s\"" % Gym.book["types"][team["archetype"]]["wish"], "#1c1917")
	# The courses, what the chosen one is made of, and the three ways to sign up
	var right := _box(body, false)
	right.custom_minimum_size.x = wide
	_say(right, "어떤 코스를 권할까요?", "#8a6a4a")
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	right.add_child(grid)
	for d in Gym.on_offer():
		var id: String = d["id"]
		var b := _button(grid, d["name_ko"], "#ffd84a" if id == course else "#f6f1e7", func(): _choose(id))
		b.icon = Gym.dish_art(d)
		b.set_meta("course", id)
	var now := Gym.dish(course)
	_say(right, " → ".join(Gym.made_of.map(func(m): return Gym._find(Gym.book[m[1]], now[m[0]])["name_ko"])), "#1c1917")
	var t := Gym.taste(now)
	_say(right, "  ·  ".join(Gym.book["axes"].map(func(a): return "%s %d" % [Gym.words["axes"][a], int(t[a])])), "#2f5f8a")
	var row := _box(right, not UiStyle.portrait)
	for p in PASSES:
		var id: String = p[0]
		var text := "%s\n₩%s" % [p[1], GameState.format_won(Gym.pass_price(course, id))]
		if id == "lesson":
			text += " (%d번 남음)" % Gym.lessons_left()
		pass_btns[id] = _button(row, text.replace("\n", "  ") if UiStyle.portrait else text, "#2f7d4f" if id == "week" else "#cfe5f5", func(): _on_pass(id), "#ffffff" if id == "week" else "#1c1917")
		pass_btns[id].disabled = id == "lesson" and Gym.lessons_left() <= 0


func _choose(id: String) -> void:
	course = id
	SoundFx.play_click()
	_fill()


func _on_pass(id: String) -> void:
	if visible and Gym.agreed(team["id"], course, id):
		visible = false


## They keep standing at the desk: the talk can go on later.
func close() -> void:
	visible = false


func _process(_delta: float) -> void:
	if visible and not GameState.is_open:
		close()


func _unhandled_input(event: InputEvent) -> void:
	if not visible or not event is InputEventKey or not event.pressed or event.echo:
		return
	var n: int = event.keycode - KEY_1
	if event.keycode == KEY_ESCAPE:
		close()
	elif event.keycode in [KEY_ENTER, KEY_SPACE, KEY_E]:
		_on_pass("week")
	elif n >= 0 and n < Gym.on_offer().size():
		_choose(Gym.on_offer()[n]["id"])
	else:
		return
	get_viewport().set_input_as_handled()


func _box(parent: Node, flat: bool) -> BoxContainer:
	var b := BoxContainer.new()
	b.vertical = not flat
	b.add_theme_constant_override("separation", 6)
	parent.add_child(b)
	return b


func _say(parent: Node, text: String, color: String) -> void:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiStyle.set_font(l, 12 if UiStyle.compact else 13)
	l.add_theme_color_override("font_color", Color(color))
	parent.add_child(l)


func _button(parent: Node, text: String, bg: String, act: Callable, fg: String = "#1c1917") -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiStyle.style_button(b, Color(bg), Color(fg), Color("#8a5a3c"), 12 if UiStyle.compact else 13, 4)
	b.pressed.connect(act)
	parent.add_child(b)
	return b
