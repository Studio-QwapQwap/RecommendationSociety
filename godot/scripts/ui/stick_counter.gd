extends Control
class_name StickCounter
## Empty skewers in a tin at the till: how many are there? The guests helped themselves, so nobody wrote it down.

var team_id := ""
var frame: PanelContainer
var note: Label
var tin: Control
var most := 6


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
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 8)
	frame.add_child(body)
	var title := Label.new()
	UiStyle.set_font(title, 15)
	title.add_theme_color_override("font_color", Color("#1c1917"))
	title.text = "빈 꼬치가 몇 개예요?"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(title)
	tin = Control.new()
	tin.custom_minimum_size = Vector2(300, 216)
	tin.clip_contents = true
	body.add_child(tin)
	note = Label.new()
	UiStyle.set_font(note, 12)
	note.add_theme_color_override("font_color", Color("#8a6a4a"))
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(note)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	body.add_child(row)
	for n in range(1, most + 1):
		var b := Button.new()
		b.text = "%d개" % n
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(46, 44)
		UiStyle.style_button(b, Color("#fde9b8"), Color("#1c1917"), Color("#8a5a3c"), 13, 4)
		b.pressed.connect(func(): _say(n))
		row.add_child(b)
	if visible:
		_fill()


func open(id: String) -> void:
	team_id = id
	visible = true
	_fill()


## The skewers stand in the tin at a slant. Later on they lie closer together.
func _fill() -> void:
	for c in tin.get_children():
		tin.remove_child(c)
		c.queue_free()
	var team := Tteok._team(team_id)
	if team.is_empty():
		return
	note.text = "꼬치 하나에 ₩%s. 끝이 빨간 막대를 세어 보세요." % GameState.format_won(int(Tteok.book["skewer"]["price"]))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(team_id)
	var n := int(team["sticks"])
	var gap := 30.0 if Tteok.first_days() else 21.0
	for i in range(n):
		var stick := Sprite2D.new()
		stick.texture = PixelArt.tex("tteok_stick")
		stick.scale = Vector2(3, 3)
		stick.offset = Vector2(0, -23)
		stick.position = Vector2(150 + (i - (n - 1) * 0.5) * gap + rng.randf_range(-3, 3), 172)
		stick.rotation = (i - (n - 1) * 0.5) * 0.09 + rng.randf_range(-0.05, 0.05)
		tin.add_child(stick)
	var can := Sprite2D.new()
	can.texture = PixelArt.tex("tteok_tin")
	can.scale = Vector2(3, 3)
	can.position = Vector2(150, 156)
	tin.add_child(can)


func _say(n: int) -> void:
	if visible:
		visible = false
		Tteok.counted(team_id, n)


func close() -> void:
	visible = false


func _process(_delta: float) -> void:
	if visible and (not GameState.is_open or Tteok._team(team_id).get("phase", "") != "pay"):
		close()


func _unhandled_input(event: InputEvent) -> void:
	if not visible or not event is InputEventKey or not event.pressed or event.echo:
		return
	var n: int = event.keycode - KEY_0
	if n >= 1 and n <= most:
		_say(n)
	elif event.keycode == KEY_ESCAPE:
		close()
	else:
		return
	get_viewport().set_input_as_handled()
