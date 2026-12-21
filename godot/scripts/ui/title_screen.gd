extends Control
class_name TitleScreen
## Steam Indie Game Title Screen + Separate Paper Store-Lease Deed ("새 가게 열기")
## Direction: Live golden-hour 2D pixel shop diorama behind a left-anchored warm-espresso editorial title & vertical game menu.
## Zero signup-form clutter on title, zero emoji bullets, zero purple/glass AI slop.

signal start_new_shop_requested(sector_id: String, shop_name: String, startup_type: String, use_test_data: bool)
signal continue_shop_requested

var font_bold: Font
var main_menu_layer: Control
var deed_layer: Control

var btn_continue: Button
var continue_meta_lbl: Label
var rank_ticker_lbl: Label
var ticker_elapsed: float = 0.0

# Deed form state
var selected_sector_id: String = "electronics"
var selected_startup_type: String = "independent"
var selected_use_test: bool = true
var shop_name_input: LineEdit
var sector_btns: Dictionary = {}
var startup_btns: Dictionary = {}
var data_btns: Dictionary = {}
var capital_summary_lbl: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	font_bold = load("res://assets/fonts/Pretendard-Bold.otf")

	# Smooth left-to-right warm espresso scrim over the live 2D pixel shop world
	var scrim := TextureRect.new()
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scrim.texture = PixelArt.get_title_scrim_texture()
	scrim.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	scrim.stretch_mode = TextureRect.STRETCH_SCALE
	scrim.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(scrim)

	_build_main_title_layer()
	_build_new_shop_deed_layer()
	refresh_save_state()


func _process(delta: float) -> void:
	if not visible or not main_menu_layer.visible:
		return
	ticker_elapsed += delta
	# Subtle thematic live rank-tag blink ("AI RANK #???" -> "UNRANKED" -> "#01?")
	var phase := int(floor(ticker_elapsed / 2.2)) % 3
	if rank_ticker_lbl:
		match phase:
			0:
				rank_ticker_lbl.text = "AI RANK  #???"
			1:
				rank_ticker_lbl.text = "UNRANKED SHOP"
			_:
				rank_ticker_lbl.text = "GENRANK LIVE"


func show_title() -> void:
	visible = true
	main_menu_layer.visible = true
	deed_layer.visible = false
	refresh_save_state()


func show_deed() -> void:
	visible = true
	main_menu_layer.visible = false
	deed_layer.visible = true
	_refresh_deed_ui()


func refresh_save_state() -> void:
	var has_s := GameState.has_save()
	if btn_continue:
		btn_continue.visible = has_s
	if continue_meta_lbl:
		continue_meta_lbl.visible = has_s
		if has_s:
			var f := FileAccess.open(GameState.SAVE_PATH, FileAccess.READ)
			if f:
				var parsed = JSON.parse_string(f.get_as_text())
				f.close()
				if typeof(parsed) == TYPE_DICTIONARY and parsed.has("shop_name"):
					continue_meta_lbl.text = "Day %d  ·  %s  ·  ₩%s" % [
						int(parsed.get("day", 1)),
						str(parsed.get("shop_name", "")),
						GameState.format_won(int(parsed.get("cash", 0))),
					]


func _build_main_title_layer() -> void:
	main_menu_layer = Control.new()
	main_menu_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(main_menu_layer)

	# Left editorial column (strict 8px spacing scale, left-aligned!)
	var left_col := VBoxContainer.new()
	left_col.position = Vector2(72, 96)
	left_col.size = Vector2(460, 560)
	left_col.add_theme_constant_override("separation", 0)
	main_menu_layer.add_child(left_col)

	# Overline studio & data credit
	var eyebrow := Label.new()
	eyebrow.text = "STUDIO QWAPQWAP  /  DATA BY GENRANK.COM"
	eyebrow.add_theme_color_override("font_color", Color("#38cdf0"))
	eyebrow.add_theme_font_size_override("font_size", 11)
	if font_bold:
		eyebrow.add_theme_font_override("font", font_bold)
	left_col.add_child(eyebrow)

	var sp1 := Control.new()
	sp1.custom_minimum_size = Vector2(0, 14)
	left_col.add_child(sp1)

	# Loudest Element: Bold Game Wordmark + Live Rank Tag
	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 14)
	title_row.alignment = BoxContainer.ALIGNMENT_BEGIN
	left_col.add_child(title_row)

	var h1 := Label.new()
	h1.text = "추천사회"
	h1.add_theme_font_size_override("font_size", 68)
	h1.add_theme_color_override("font_color", Color("#fffdf9"))
	h1.add_theme_color_override("font_shadow_color", Color("#2a1d17"))
	h1.add_theme_constant_override("shadow_offset_x", 4)
	h1.add_theme_constant_override("shadow_offset_y", 4)
	if font_bold:
		h1.add_theme_font_override("font", font_bold)
	title_row.add_child(h1)

	# Crisp thematic rank stamp pill beside wordmark (signature visual moment!)
	var tag_wrap := VBoxContainer.new()
	tag_wrap.alignment = BoxContainer.ALIGNMENT_CENTER
	var rank_pill := PanelContainer.new()
	var rsb := UiStyle.make_panel(Color("#0f2942"), Color("#38cdf0"), 4, 2, 6)
	rsb.content_margin_left = 10
	rsb.content_margin_right = 10
	rank_pill.add_theme_stylebox_override("panel", rsb)
	rank_ticker_lbl = Label.new()
	rank_ticker_lbl.text = "AI RANK  #???"
	rank_ticker_lbl.add_theme_color_override("font_color", Color("#d9f7ff"))
	rank_ticker_lbl.add_theme_font_size_override("font_size", 11)
	if font_bold:
		rank_ticker_lbl.add_theme_font_override("font", font_bold)
	rank_pill.add_child(rank_ticker_lbl)
	tag_wrap.add_child(rank_pill)
	title_row.add_child(tag_wrap)

	# English sub-wordmark
	var en_sub := Label.new()
	en_sub.text = "RECOMMENDATION  SOCIETY"
	en_sub.add_theme_font_size_override("font_size", 14)
	en_sub.add_theme_color_override("font_color", Color("#e5c8a2"))
	if font_bold:
		en_sub.add_theme_font_override("font", font_bold)
	left_col.add_child(en_sub)

	var sp2 := Control.new()
	sp2.custom_minimum_size = Vector2(0, 12)
	left_col.add_child(sp2)

	# Thin warm terracotta rule
	var rule := ColorRect.new()
	rule.custom_minimum_size = Vector2(96, 3)
	rule.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	rule.color = Color("#d96b43")
	left_col.add_child(rule)

	var sp3 := Control.new()
	sp3.custom_minimum_size = Vector2(0, 16)
	left_col.add_child(sp3)

	# Quiet 2-line premise
	var tagline := Label.new()
	tagline.text = "AI에게 추천받지 못하면 존재하기조차 어려워지는 거리.\n추천받는 것과 사랑받는 것은 같은 것일까?"
	tagline.add_theme_font_size_override("font_size", 15)
	tagline.add_theme_color_override("font_color", Color("#e7dfd1"))
	left_col.add_child(tagline)

	var sp4 := Control.new()
	sp4.custom_minimum_size = Vector2(0, 44)
	left_col.add_child(sp4)

	# Vertical Game Menu (Clean, Tactile, Left-Aligned — NOT form soup!)
	var menu_v := VBoxContainer.new()
	menu_v.add_theme_constant_override("separation", 10)
	menu_v.custom_minimum_size = Vector2(280, 0)
	menu_v.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	left_col.add_child(menu_v)

	# Continue Button (primary when save exists)
	btn_continue = _make_menu_button("이어하기", true)
	btn_continue.pressed.connect(func():
		SoundFx.play_click()
		continue_shop_requested.emit()
	)
	menu_v.add_child(btn_continue)

	continue_meta_lbl = Label.new()
	continue_meta_lbl.add_theme_font_size_override("font_size", 12)
	continue_meta_lbl.add_theme_color_override("font_color", Color("#d4aa78"))
	menu_v.add_child(continue_meta_lbl)

	var btn_new := _make_menu_button("새 가게 열기", not GameState.has_save())
	btn_new.pressed.connect(func():
		SoundFx.play_click()
		show_deed()
	)
	menu_v.add_child(btn_new)

	var btn_quit := _make_menu_button("게임 종료", false)
	btn_quit.pressed.connect(func():
		SoundFx.play_click()
		get_tree().quit(0)
	)
	menu_v.add_child(btn_quit)

	# Quiet bottom-left build & attribution footer
	var footer := Label.new()
	footer.position = Vector2(72, 676)
	footer.text = "VER 0.4  ·  GODOT 4.7 PIXEL EDITION  ·  GENRANK.COM DATA ATTRIBUTION"
	footer.add_theme_font_size_override("font_size", 11)
	footer.add_theme_color_override("font_color", Color(0.85, 0.80, 0.72, 0.65))
	main_menu_layer.add_child(footer)


func _make_menu_button(label_text: String, is_primary: bool) -> Button:
	var b := Button.new()
	b.text = "  " + label_text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(268, 48)
	if font_bold:
		b.add_theme_font_override("font", font_bold)
	b.add_theme_font_size_override("font_size", 17)

	var normal := StyleBoxFlat.new()
	normal.bg_color = Color("#d96b43") if is_primary else Color(0.14, 0.10, 0.08, 0.78)
	normal.border_color = Color("#f29a72") if is_primary else Color(0.84, 0.67, 0.47, 0.35)
	normal.border_width_left = 4
	normal.border_width_top = 1
	normal.border_width_right = 1
	normal.border_width_bottom = 1
	normal.set_corner_radius_all(6)
	normal.content_margin_left = 14
	normal.content_margin_right = 16
	normal.content_margin_top = 10
	normal.content_margin_bottom = 10

	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color("#e37b54") if is_primary else Color("#2a1d17")
	hover.border_color = Color("#fffdf9") if is_primary else Color("#d96b43")
	hover.border_width_left = 6

	var pressed := hover.duplicate() as StyleBoxFlat
	pressed.bg_color = Color("#b8522d")

	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("focus", hover)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_color_override("font_color", Color("#fffdf9"))
	b.add_theme_color_override("font_hover_color", Color("#fffdf9"))
	b.add_theme_color_override("font_focus_color", Color("#fffdf9"))
	b.add_theme_color_override("font_pressed_color", Color("#fffdf9"))
	return b


## Separate Tactile Paper "상점 임대 계약서" Sheet (Only opens when player clicks '새 가게 열기')
func _build_new_shop_deed_layer() -> void:
	deed_layer = Control.new()
	deed_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	deed_layer.visible = false
	add_child(deed_layer)

	var dimmer := ColorRect.new()
	dimmer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dimmer.color = Color(0.08, 0.06, 0.05, 0.66)
	deed_layer.add_child(dimmer)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	deed_layer.add_child(center)

	var paper := PanelContainer.new()
	paper.custom_minimum_size = Vector2(780, 500)
	paper.add_theme_stylebox_override("panel", UiStyle.make_panel(Color("#fbf7ee"), Color("#633f22"), 12, 3, 28))
	center.add_child(paper)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	paper.add_child(v)

	# Deed Header
	var hdr := HBoxContainer.new()
	v.add_child(hdr)
	var hdr_l := VBoxContainer.new()
	hdr_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var doc_kicker := Label.new()
	doc_kicker.text = "NEO-SIREN DISTRICT  ·  COMMERCIAL LEASE DEED"
	doc_kicker.add_theme_font_size_override("font_size", 11)
	doc_kicker.add_theme_color_override("font_color", Color("#9e6f41"))
	if font_bold:
		doc_kicker.add_theme_font_override("font", font_bold)
	var doc_title := Label.new()
	doc_title.text = "신규 상점 개업 계약서"
	doc_title.add_theme_font_size_override("font_size", 24)
	doc_title.add_theme_color_override("font_color", Color("#1c1917"))
	if font_bold:
		doc_title.add_theme_font_override("font", font_bold)
	hdr_l.add_child(doc_kicker)
	hdr_l.add_child(doc_title)
	hdr.add_child(hdr_l)

	var back_b := Button.new()
	back_b.text = "← 타이틀로"
	UiStyle.style_button(back_b, Color("#efe7d8"), Color("#1c1917"), Color("#d6cbb8"), 13, 6)
	back_b.pressed.connect(func():
		SoundFx.play_click()
		show_title()
	)
	hdr.add_child(back_b)

	var div := ColorRect.new()
	div.custom_minimum_size = Vector2(0, 2)
	div.color = Color("#d6cbb8")
	v.add_child(div)

	# 2-Column Lease Terms
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 24)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(cols)

	# Left Column: Sector & Shop Sign Name
	var left_v := VBoxContainer.new()
	left_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_v.add_theme_constant_override("separation", 10)
	cols.add_child(left_v)

	left_v.add_child(_make_field_label("01. 취급 업종"))
	var sec_grid := GridContainer.new()
	sec_grid.columns = 2
	sec_grid.add_theme_constant_override("h_separation", 8)
	sec_grid.add_theme_constant_override("v_separation", 8)
	for sid in ["electronics", "chicken", "coffee", "supermarket_daiso"]:
		var b := Button.new()
		b.text = GameState.SECTORS[sid]["name_ko"]
		b.custom_minimum_size = Vector2(168, 42)
		var s_id: String = sid
		b.pressed.connect(func():
			selected_sector_id = s_id
			if shop_name_input and shop_name_input.text.begins_with("나의 작은 "):
				shop_name_input.text = "나의 작은 " + GameState.SECTORS[s_id]["name_ko"]
			SoundFx.play_click()
			_refresh_deed_ui()
		)
		sec_grid.add_child(b)
		sector_btns[sid] = b
	left_v.add_child(sec_grid)

	var sp_l := Control.new()
	sp_l.custom_minimum_size = Vector2(0, 6)
	left_v.add_child(sp_l)

	left_v.add_child(_make_field_label("02. 매장 간판 이름"))
	shop_name_input = LineEdit.new()
	shop_name_input.text = "나의 작은 전자기기 · 가젯 전문점"
	shop_name_input.placeholder_text = "간판에 걸릴 상점 이름을 입력하세요"
	shop_name_input.custom_minimum_size = Vector2(0, 40)
	shop_name_input.add_theme_font_size_override("font_size", 14)
	var le_sb := UiStyle.make_panel(Color.WHITE, Color("#b8a890"), 6, 2, 8)
	shop_name_input.add_theme_stylebox_override("normal", le_sb)
	shop_name_input.add_theme_color_override("font_color", Color("#1c1917"))
	left_v.add_child(shop_name_input)

	# Right Column: Startup Path + Market Data Source
	var right_v := VBoxContainer.new()
	right_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_v.add_theme_constant_override("separation", 10)
	cols.add_child(right_v)

	right_v.add_child(_make_field_label("03. 창업 방식"))
	var st_h := HBoxContainer.new()
	st_h.add_theme_constant_override("separation", 8)
	for pair in [["independent", "개인 독립 창업\n로열티 0% · 자유 경영"], ["franchise", "프랜차이즈 가맹\n초기 AI 1위 버프"]]:
		var b := Button.new()
		b.text = pair[1]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 56)
		var st_id: String = pair[0]
		b.pressed.connect(func():
			selected_startup_type = st_id
			SoundFx.play_click()
			_refresh_deed_ui()
		)
		st_h.add_child(b)
		startup_btns[st_id] = b
	right_v.add_child(st_h)

	var sp_r := Control.new()
	sp_r.custom_minimum_size = Vector2(0, 6)
	right_v.add_child(sp_r)

	right_v.add_child(_make_field_label("04. GenRank 시장 데이터"))
	var dt_h := HBoxContainer.new()
	dt_h.add_theme_constant_override("separation", 8)
	for pair in [[true, "테스트 스냅샷\n1·2일차 변동 검증"], [false, "GenRank 실데이터\n로컬 프록시 연동"]]:
		var b := Button.new()
		b.text = pair[1]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 56)
		var use_t: bool = pair[0]
		b.pressed.connect(func():
			selected_use_test = use_t
			SoundFx.play_click()
			_refresh_deed_ui()
		)
		dt_h.add_child(b)
		data_btns[use_t] = b
	right_v.add_child(dt_h)

	# Bottom Stamp & Confirm Row
	var div2 := ColorRect.new()
	div2.custom_minimum_size = Vector2(0, 1)
	div2.color = Color("#d6cbb8")
	v.add_child(div2)

	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_END
	v.add_child(foot)

	capital_summary_lbl = Label.new()
	capital_summary_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	capital_summary_lbl.add_theme_font_size_override("font_size", 14)
	capital_summary_lbl.add_theme_color_override("font_color", Color("#57534e"))
	foot.add_child(capital_summary_lbl)

	var open_b := Button.new()
	open_b.text = "계약 날인 · 가게 문 열기"
	open_b.custom_minimum_size = Vector2(220, 46)
	if font_bold:
		open_b.add_theme_font_override("font", font_bold)
	UiStyle.style_button(open_b, Color("#b84c29"), Color("#fffdf9"), Color("#7c2d12"), 15, 6)
	open_b.pressed.connect(func():
		SoundFx.play_doorbell()
		start_new_shop_requested.emit(selected_sector_id, shop_name_input.text, selected_startup_type, selected_use_test)
	)
	foot.add_child(open_b)

	_refresh_deed_ui()


func _make_field_label(txt: String) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", 12)
	l.add_theme_color_override("font_color", Color("#7c5832"))
	if font_bold:
		l.add_theme_font_override("font", font_bold)
	return l


func _refresh_deed_ui() -> void:
	for sid in sector_btns.keys():
		var active: bool = (sid == selected_sector_id)
		UiStyle.style_button(
			sector_btns[sid],
			Color("#2a1d17") if active else Color("#fffdf9"),
			Color("#fffdf9") if active else Color("#1c1917"),
			Color("#d96b43") if active else Color("#d6cbb8"),
			13,
			6
		)
	for st in startup_btns.keys():
		var active: bool = (st == selected_startup_type)
		UiStyle.style_button(
			startup_btns[st],
			Color("#d96b43") if (active and st == "independent") else (Color("#0284c7") if active else Color("#fffdf9")),
			Color("#fffdf9") if active else Color("#1c1917"),
			Color("#7c2d12") if active else Color("#d6cbb8"),
			12,
			6
		)
	for dt in data_btns.keys():
		var active: bool = (dt == selected_use_test)
		UiStyle.style_button(
			data_btns[dt],
			Color("#0f2942") if active else Color("#fffdf9"),
			Color("#d9f7ff") if active else Color("#1c1917"),
			Color("#38cdf0") if active else Color("#d6cbb8"),
			12,
			6
		)
	var sec: Dictionary = GameState.SECTORS.get(selected_sector_id, GameState.SECTORS["electronics"])
	var cap: int = int(sec["starting_capital"]) - (450000 if selected_startup_type == "franchise" else 0)
	capital_summary_lbl.text = "초기 운용 자본금  ₩%s   ·   일일 임대료 ₩%s" % [
		GameState.format_won(cap),
		GameState.format_won(int(sec["daily_rent"])),
	]
