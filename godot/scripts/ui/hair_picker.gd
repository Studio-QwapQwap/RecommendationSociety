extends Control
class_name HairPicker
## The talk before the first cut: what a guest says is vague, two questions make it clearer, and the mirror shows what
## the chosen length, wave and colour would look like on them. The shop stands still meanwhile.

const KEYS := [KEY_1, KEY_2, KEY_3, KEY_4]
const ASK := ["length", "easy", "mood", "no"]
const FIELDS := [["length", "길이", "lengths"], ["wave", "결", "waves"], ["color", "색", "colors"]]

var team: Dictionary = {}
var style: Dictionary = {}
var body: BoxContainer
var ok_btn: Button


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
	var may := Hair.choices(team)
	style = {"length": may["length"][-1], "wave": may["wave"][0], "color": may["color"][0]}
	if not team["last"].is_empty() and FIELDS.all(func(f): return may[f[0]].has(team["last"][f[0]])):
		style = team["last"].duplicate()
	visible = true
	_fill()


func _fill() -> void:
	for c in body.get_children():
		body.remove_child(c)
		c.queue_free()
	var who := str(team["citizen_id"])
	var wide := 350 if UiStyle.portrait else (300 if UiStyle.compact else 380)
	# The mirror, and what was said in front of it
	var left := _box(body, UiStyle.portrait)
	left.custom_minimum_size.x = wide if UiStyle.portrait else (190 if UiStyle.compact else 250)
	var look := style.merged({"root": team["now"].get("root", false) and style["color"] == team["now"]["color"]})
	var glass := PanelContainer.new()
	glass.add_theme_stylebox_override("panel", UiStyle.make_panel(Color("#cfeaf6"), Color("#c07f45"), 4, 4, 4))
	glass.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	glass.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	glass.add_child(UiStyle.make_picture(PixelArt.get_mirror_texture(who, look, Hair.natural(who), "calm"), 2 if UiStyle.compact else 4))
	left.add_child(glass)
	var talk := _box(left, false)
	talk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	talk.add_theme_constant_override("separation", 2)
	_say(talk, "%s · %s" % [team["citizen_name"], Hair.book["job_words"][team["job"]]], "#8a5a3c")
	if str(team["ask"].get("rival", "")) != "":
		_say(talk, "\"%s\"" % Hair.asks_for(team), "#1c1917")
	_say(talk, "\"%s\"" % team["words"], "#1c1917")
	for q in team["asked"]:
		_say(talk, "· %s" % Hair.told(team, q), "#2f5f8a")
	# Questions, then what will be done
	var right := _box(body, false)
	right.custom_minimum_size.x = wide
	var left_over := Hair.questions_left(team)
	_say(right, "물어보기 (%d번 남음)" % left_over if left_over > 0 else "더 물어보면 귀찮아해요. 이제 정해 주세요.", "#8a6a4a")
	var grid := GridContainer.new()
	grid.columns = 2
	right.add_child(grid)
	for i in range(ASK.size()):
		var q: String = ASK[i]
		var b := _button(grid, UiStyle.keys("%d " % (i + 1) if not UiStyle.touch else "") + str(Hair.book["say"]["ask"][q]), "#cfe5f5", func(): _ask(q))
		b.disabled = left_over <= 0 or team["asked"].has(q)
	var may := Hair.choices(team)
	for f in FIELDS:
		var ids: Array = may[f[0]]
		if ids.size() < 2:
			continue
		_say(right, str(f[1]), "#8a6a4a")
		var row := HFlowContainer.new()
		row.add_theme_constant_override("h_separation", 4)
		row.add_theme_constant_override("v_separation", 4)
		right.add_child(row)
		for id in ids:
			var b := _button(row, Hair._find(Hair.book[f[2]], id)["name_ko"], "#ffd84a" if style[f[0]] == id else "#f6f1e7", func(): _choose(f[0], id))
			b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			b.set_meta("pick", [f[0], id])
	var price := Hair.price_now(Hair.dish(Hair.style_id(Hair.done_to(team.merged({"style": style}, true)))))
	ok_btn = _button(right, "이렇게 할게요 (₩%s)" % GameState.format_won(price), "#2f7d4f", _on_ok, "#ffffff")


func _ask(q: String) -> void:
	if visible and Hair.ask(team, q) != "":
		SoundFx.play_click()
		_fill()


func _choose(field: String, id: String) -> void:
	style[field] = id
	SoundFx.play_click()
	_fill()


func _on_ok() -> void:
	if visible and Hair.agreed(team["id"], style):
		visible = false


## They keep sitting there: the talk can go on later.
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
	elif event.keycode in [KEY_ENTER, KEY_SPACE, KEY_E]:
		_on_ok()
	elif KEYS.has(event.keycode):
		_ask(ASK[KEYS.find(event.keycode)])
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
