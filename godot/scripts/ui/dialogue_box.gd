extends Control
class_name DialogueBox
## Discounty-Style RPG Bottom Portrait Dialogue Box for Live Customer Consultations (1-4 Hotkeys)

signal closed

var speaker_lbl: Label
var speech_lbl: Label
var hint_box: PanelContainer
var hint_lbl: Label
var portrait_rect: TextureRect
var choices_box: GridContainer
var margin: MarginContainer
var current_prompt: Dictionary = {}
var suggest_keys := {} # number key -> what it does, while a guest is being advised


func _ready() -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var dimmer := ColorRect.new()
	dimmer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dimmer.color = Color(0.06, 0.09, 0.16, 0.44)
	add_child(dimmer)

	margin = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	margin.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(margin)

	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", UiStyle.make_panel(Color("#fff3d6"), Color("#3a2430"), 18, 4, 12))
	margin.add_child(frame)

	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	frame.add_child(h)

	# Pixel character portrait box (scaled crisp 3x)
	var p_panel := PanelContainer.new()
	p_panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	p_panel.add_theme_stylebox_override("panel", UiStyle.make_panel(Color("#efe7d8"), Color("#d6cbb8"), 12, 2, 6))
	portrait_rect = UiStyle.make_picture(null, 4)
	p_panel.add_child(portrait_rect)
	h.add_child(p_panel)

	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 8)
	h.add_child(v)

	speaker_lbl = Label.new()
	speaker_lbl.add_theme_color_override("font_color", Color("#b8522d"))
	UiStyle.set_font(speaker_lbl, 15)
	speaker_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(speaker_lbl)

	speech_lbl = Label.new()
	speech_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	speech_lbl.add_theme_color_override("font_color", Color("#1c1917"))
	UiStyle.set_font(speech_lbl, 14)
	v.add_child(speech_lbl)

	hint_box = PanelContainer.new()
	hint_box.add_theme_stylebox_override("panel", UiStyle.make_panel(Color("#fef3c7"), Color("#d97706"), 8, 1, 8))
	hint_lbl = Label.new()
	hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint_lbl.add_theme_color_override("font_color", Color("#78350f"))
	UiStyle.set_font(hint_lbl, 12)
	hint_box.add_child(hint_lbl)
	hint_box.visible = false
	v.add_child(hint_box)

	choices_box = GridContainer.new()
	choices_box.add_theme_constant_override("h_separation", 6)
	choices_box.add_theme_constant_override("v_separation", 6)
	v.add_child(choices_box)

	fit()
	GameState.consult_opened.connect(show_consult)


func fit() -> void:
	var side := 6 if UiStyle.compact else 180
	margin.add_theme_constant_override("margin_left", side)
	margin.add_theme_constant_override("margin_right", side)
	margin.offset_bottom = -6 if UiStyle.compact else -32
	margin.offset_top = margin.offset_bottom if UiStyle.compact else -305.0
	choices_box.columns = 2 if UiStyle.compact and not UiStyle.portrait else 1


func show_consult(prompt: Dictionary) -> void:
	current_prompt = prompt
	visible = true
	GameState.modal_paused = true

	UiStyle.set_picture(portrait_rect, PixelArt.get_character_frames(str(prompt["citizen_id"])).get_frame_texture("idle_down", 0), 2 if UiStyle.compact else 4)

	speaker_lbl.text = "%s  ·  %s 이용  ·  예산 ₩%s" % [
		prompt["citizen_name"],
		prompt["ai_name"],
		GameState.format_won(int(prompt["budget"])),
	]
	var ask: Dictionary = prompt.get("ask", {})
	var item_name := str(prompt["requested_item_name"])
	if ask.is_empty():
		speech_lbl.text = "\"사장님, 오늘 %s에서 1위로 추천해 준 「%s」 사러 왔는데요! 바로 살 수 있을까요?\"" % [prompt["ai_name"], item_name]
	elif int(ask["place"]) == 1:
		speech_lbl.text = "\"%s에 '%s' 하고 물었더니 1위가 「%s」였어요! 바로 살 수 있을까요?\"" % [ask["ai_name"], ask["question"], item_name]
	elif int(ask["place"]) > 1:
		speech_lbl.text = "\"%s에 '%s' 하고 물어봤어요. 「%s」도 추천받긴 했는데, 1위는 아니라서 망설여지네요.\"" % [ask["ai_name"], ask["question"], item_name]
	else:
		speech_lbl.text = "\"%s에 '%s' 하고 물어보고 왔는데, 제 AI가 말한 건 여기 없네요. 뭐가 좋을까요?\"" % [ask["ai_name"], ask["question"]]

	var revealed: bool = bool(prompt.get("purpose_revealed", false))
	hint_box.visible = revealed
	if revealed:
		hint_lbl.text = "손님의 진짜 속마음: \"%s\"" % prompt["purpose_hint"]
		var alt := GameState.find_item(str(prompt.get("hidden_alt_id", "")))
		if GameState.get_brand(alt).has("secret"):
			hint_lbl.text += "\n떠오르는 상품: %s. %s" % [GameState.short_name(alt), GameState.get_brand(alt)["secret"]]

	for ch in choices_box.get_children():
		ch.queue_free()

	# Numbered without gaps; the first line stays when it has been asked, so that the others keep their numbers
	suggest_keys = {}
	_add_numbered("사용 목적을 먼저 물어본다" if not revealed else "사용 목적은 들었다", Color("#f6f1e7"), Color("#1c1917"), func(): GameState.ask_consult_purpose(), revealed)

	var can_sell: bool = bool(prompt.get("requested_in_stock", false))
	if item_name != "":
		_add_numbered(
			"「%s」 그대로 판매한다%s" % [prompt["requested_item_name"], "" if can_sell else " (품절)"],
			Color("#e0f2fe"),
			Color("#0c4a6e"),
			func():
				GameState.resolve_consult("sell_ai")
				_hide()
		, not can_sell)

	if str(prompt.get("hidden_alt_id", "")) != "":
		_add_numbered(
			"숨은 보석 「%s」을(를) 추천한다 (신뢰 증가)" % prompt["hidden_alt_name"],
			Color("#dcfce7"),
			Color("#14532d"),
			func():
				GameState.resolve_consult("recommend_hidden")
				_hide()
		)

	_add_numbered(
		"내일까지 「%s」 준비해 두기로 약속한다 (지키면 신뢰 크게 증가)" % GameState.find_item(str(prompt["promise_item_id"]))["name_ko"],
		Color("#f6f1e7"),
		Color("#1c1917"),
		func():
			GameState.resolve_consult("take_reservation")
			_hide()
	)


## A guest wants the flavour their AI named, and it is not on our menu.
func show_suggest(team: Dictionary) -> void:
	current_prompt = {}
	visible = true
	GameState.modal_paused = true
	UiStyle.set_picture(portrait_rect, PixelArt.get_character_frames(str(team["citizen_id"])).get_frame_texture("idle_down", 0), 2 if UiStyle.compact else 4)
	speaker_lbl.text = "%s  ·  %s 이용" % [team["citizen_name"], team["ask"]["ai_name"]]
	speech_lbl.text = "\"%s\"" % Diner.here.asks_for(team)
	if int(team["refused"]) > 0:
		speech_lbl.text = "\"음, 그건 제 취향이 아닌 것 같아요. 다른 건 없어요?\""
	hint_box.visible = true
	hint_lbl.text = "손님 취향: \"%s\"" % Diner.here.likes(team["archetype"])
	for ch in choices_box.get_children():
		ch.queue_free()
	var n := 0
	for d in Diner.here.on_offer():
		if team.get("offered", []).has(d["id"]):
			continue
		n += 1
		var id: String = d["id"]
		var act := func():
			team.get_or_add("offered", []).append(id)
			if not Diner.here.suggest(team, id) and team["phase"] == "choose":
				show_suggest(team)
			else:
				_hide()
		suggest_keys[KEY_0 + n] = act
		_add_choice("[%d] 「%s」 권하기  (₩%s)" % [n, d["name_ko"], GameState.format_won(Diner.here.price_now(d))], Color("#dcfce7"), Color("#14532d"), act)
	var no := func():
		Diner.here.suggest(team, "")
		_hide()
	suggest_keys[KEY_0 + n + 1] = no
	_add_choice("[%d] 그 맛은 없다고 솔직하게 말한다" % (n + 1), Color("#f6f1e7"), Color("#1c1917"), no)


func _add_numbered(label: String, bg: Color, fg: Color, cb: Callable, is_disabled: bool = false) -> void:
	var key: int = KEY_1 + suggest_keys.size()
	suggest_keys[key] = Callable() if is_disabled else cb
	_add_choice("[%d] %s" % [suggest_keys.size(), label], bg, fg, cb, is_disabled)


func _add_choice(label: String, bg: Color, fg: Color, cb: Callable, is_disabled: bool = false) -> void:
	var b := Button.new()
	b.text = UiStyle.keys(label)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if UiStyle.compact:
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.disabled = is_disabled
	UiStyle.style_button(b, bg, fg, bg.darkened(0.22), 13, 10)
	b.pressed.connect(cb)
	choices_box.add_child(b)


func _hide() -> void:
	suggest_keys = {}
	visible = false
	GameState.modal_paused = false
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var act: Callable = suggest_keys.get(event.keycode, Callable())
		if act.is_valid():
			suggest_keys = {}
			act.call()
		elif event.keycode == KEY_ESCAPE and not current_prompt.is_empty(): # later: the customer waits where they stand
			get_viewport().set_input_as_handled()
			GameState.put_off_consult()
			_hide()
