extends Control
class_name TitleScreen
## Steam Indie Game Title Screen + Separate Paper Store-Lease Deed ("새 가게 열기")
## Direction: Live golden-hour 2D pixel shop diorama behind a left-anchored warm-espresso editorial title & vertical game menu.
## Zero signup-form clutter on title, zero emoji bullets, zero purple/glass AI slop.

signal start_new_shop_requested(sector_id: String, shop_name: String, startup_type: String, use_test_data: bool)
signal continue_shop_requested
signal sources_requested

var main_menu_layer: Control
var deed_layer: Control

var btn_continue: Button
var replace_layer: Control # asks before a new shop takes the place of the saved one
var replace_lbl: Label
var board: PanelContainer
var left_col: VBoxContainer
var footer: Label
var btn_ask_again: Button
var rank_pill: PanelContainer
var h1: Label
var scrim: TextureRect
var paper: PanelContainer
var deed_scroll: ScrollContainer
var deed_body: VBoxContainer
var deed_cols: BoxContainer
var deed_foot: BoxContainer
var btn_quit: Button
var data_choice: Control
var data_note: Label
var continue_meta_lbl: Label
var rank_ticker_lbl: Label
var ticker_elapsed: float = 0.0

# Deed form state
var selected_sector_id: String = "electronics"
var selected_startup_type: String = "independent"
var chain_box: VBoxContainer # the head offices to choose from
var chain_grid: GridContainer
var chain_lbl: Label # what the chosen one is known for
var chain_draw := 0 # which made-up chain stands for which real brand this time
var selected_chain := ""
var selected_use_test: bool = false
var shop_name_input: LineEdit
var sector_btns: Dictionary = {}
var startup_btns: Dictionary = {}
var data_btns: Dictionary = {}
var capital_summary_lbl: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Smooth left-to-right warm espresso scrim over the live 2D pixel shop world
	scrim = TextureRect.new()
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scrim.texture = PixelArt.get_title_scrim_texture()
	scrim.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	scrim.stretch_mode = TextureRect.STRETCH_SCALE
	scrim.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(scrim)

	_build_main_title_layer()
	_build_new_shop_deed_layer()
	_build_replace_layer()
	refresh_save_state()


func fit() -> void:
	var size := UiStyle.screen()
	var small := UiStyle.compact
	board.position = Vector2(8, 8) if small else Vector2(44, 72)
	board.size = Vector2(500, 500) if not small else Vector2(size.x - 16, 340) if UiStyle.portrait else Vector2(420, size.y - 16)
	btn_quit.visible = not small and not OS.has_feature("web")
	left_col.position = board.position + (Vector2(16, 14) if small else Vector2(28, 24))
	left_col.size = Vector2(minf(460, board.size.x - 32), 0)
	scrim.visible = not UiStyle.portrait
	rank_pill.visible = not small
	footer.visible = not small
	UiStyle.set_font(h1, 48 if small else 68)
	left_col.get_node("MenuGap").custom_minimum_size.y = 44 if not small else 12 if UiStyle.portrait else 0
	left_col.get_node("English").visible = not small or UiStyle.portrait
	_fit_board()
	paper.add_theme_stylebox_override("panel", UiStyle.make_panel(Color("#fbf7ee"), Color("#633f22"), 12, 3, 10 if small else 28))
	deed_cols.vertical = UiStyle.portrait
	deed_foot.vertical = UiStyle.portrait
	var want := UiStyle.fit_size(Vector2(780, 5000 if small else 500))
	paper.custom_minimum_size = want
	deed_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO if small else ScrollContainer.SCROLL_MODE_DISABLED


## On a phone the board is exactly as tall as the menu on it.
func _fit_board() -> void:
	if UiStyle.compact and board != null:
		var menu := left_col.size.y + 28.0
		board.size.y = menu if UiStyle.portrait else maxf(menu, UiStyle.screen().y - 16.0)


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
				rank_ticker_lbl.text = "AI RANK  #01?"


func show_title() -> void:
	visible = true
	main_menu_layer.visible = true
	deed_layer.visible = false
	replace_layer.visible = false
	refresh_save_state()


func show_deed() -> void:
	visible = true
	main_menu_layer.visible = false
	deed_layer.visible = true
	replace_layer.visible = false
	chain_draw = randi_range(1, 1 << 30)
	selected_chain = ""
	_refresh_deed_ui()


func refresh_save_state() -> void:
	var has_s := GameState.has_save()
	fit.call_deferred()
	if btn_continue:
		btn_continue.visible = has_s
	if continue_meta_lbl:
		continue_meta_lbl.visible = has_s
		var broken := has_s and saved_shop() == ""
		btn_continue.disabled = broken
		continue_meta_lbl.text = "저장된 가게를 읽을 수 없어요. 새 가게를 열어 주세요." if broken else saved_shop()


## Day, name and money of the saved shop, "" when there is none or it cannot be read.
func saved_shop() -> String:
	var f := FileAccess.open(GameState.SAVE_PATH, FileAccess.READ) if GameState.has_save() else null
	var parsed = JSON.parse_string(f.get_as_text()) if f else null
	if not parsed is Dictionary or not parsed.has("shop_name"):
		return ""
	return "%d일차  ·  %s  ·  ₩%s" % [int(parsed.get("day", 1)), str(parsed["shop_name"]), GameState.format_won(int(parsed.get("cash", 0)))]


## There is one save only: signing for a new shop would wipe the old one without a word.
func _build_replace_layer() -> void:
	replace_layer = Control.new()
	replace_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	replace_layer.visible = false
	add_child(replace_layer)
	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.08, 0.05, 0.04, 0.72)
	replace_layer.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	replace_layer.add_child(center)
	var sheet := PanelContainer.new()
	sheet.add_theme_stylebox_override("panel", UiStyle.make_panel(Color("#fdf8ee"), Color("#b84c29"), 10, 3, 16))
	center.add_child(sheet)
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(320, 0)
	v.add_theme_constant_override("separation", 10)
	sheet.add_child(v)
	for line in [["하던 가게가 있어요", 18, "#1c1917"], ["", 14, "#b84c29"], ["새 가게를 열면 이 가게의 저장이 지워져요.\n지운 가게는 되돌릴 수 없어요.", 13, "#57534e"]]:
		var l := Label.new()
		l.text = line[0]
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.custom_minimum_size = Vector2(320, 0)
		UiStyle.set_font(l, line[1])
		l.add_theme_color_override("font_color", Color(line[2]))
		v.add_child(l)
		if line[0] == "":
			replace_lbl = l
	for choice in [["하던 가게 이어하기", "#5cae4b", "#fffdf9"], ["지우고 새 가게 열기", "#b84c29", "#fffdf9"], ["돌아가기", "#e7dfd0", "#1c1917"]]:
		var b := Button.new()
		b.text = choice[0]
		b.custom_minimum_size = Vector2(0, 42)
		UiStyle.style_button(b, Color(choice[1]), Color(choice[2]), Color.TRANSPARENT, 14, 6)
		b.pressed.connect(func():
			replace_layer.visible = false
			SoundFx.play_click()
			match choice[0]:
				"하던 가게 이어하기":
					continue_shop_requested.emit()
				"지우고 새 가게 열기":
					_sign()
		)
		v.add_child(b)


func _sign() -> void:
	SoundFx.play_doorbell()
	start_new_shop_requested.emit(selected_sector_id, shop_name_input.text, "franchise:%s:%d" % [selected_chain, chain_draw] if chain_box.visible else selected_startup_type, selected_use_test)


func _build_main_title_layer() -> void:
	main_menu_layer = Control.new()
	main_menu_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(main_menu_layer)

	# Left editorial column (strict 8px spacing scale, left-aligned!)
	board = PanelContainer.new()
	board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board.add_theme_stylebox_override("panel", UiStyle.make_panel(Color(0.23, 0.14, 0.19, 0.94), Color("#e3ae6b"), 4, 4, 0))
	main_menu_layer.add_child(board)
	left_col = VBoxContainer.new()
	left_col.resized.connect(_fit_board)
	left_col.add_theme_constant_override("separation", 0)
	main_menu_layer.add_child(left_col)

	# Overline studio & data credit
	var eyebrow := Label.new()
	eyebrow.text = "STUDIO QWAPQWAP  /  DATA BY GENRANK.COM"
	eyebrow.add_theme_color_override("font_color", Color("#38cdf0"))
	UiStyle.set_font(eyebrow, 11)
	left_col.add_child(eyebrow)

	var sp1 := Control.new()
	sp1.custom_minimum_size = Vector2(0, 14)
	left_col.add_child(sp1)

	# Loudest Element: Bold Game Wordmark + Live Rank Tag
	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 14)
	title_row.alignment = BoxContainer.ALIGNMENT_BEGIN
	left_col.add_child(title_row)

	h1 = Label.new()
	h1.text = "추천사회"
	UiStyle.set_font(h1, 68)
	h1.add_theme_color_override("font_color", Color("#fffdf9"))
	h1.add_theme_color_override("font_shadow_color", Color("#2a1d17"))
	h1.add_theme_constant_override("shadow_offset_x", 4)
	h1.add_theme_constant_override("shadow_offset_y", 4)
	title_row.add_child(h1)

	# Crisp thematic rank stamp pill beside wordmark (signature visual moment!)
	var tag_wrap := VBoxContainer.new()
	tag_wrap.alignment = BoxContainer.ALIGNMENT_CENTER
	rank_pill = PanelContainer.new()
	var rsb := UiStyle.make_panel(Color("#0f2942"), Color("#38cdf0"), 4, 2, 6)
	rsb.content_margin_left = 10
	rsb.content_margin_right = 10
	rank_pill.add_theme_stylebox_override("panel", rsb)
	rank_ticker_lbl = Label.new()
	rank_ticker_lbl.text = "AI RANK  #???"
	rank_ticker_lbl.add_theme_color_override("font_color", Color("#d9f7ff"))
	UiStyle.set_font(rank_ticker_lbl, 11)
	rank_pill.add_child(rank_ticker_lbl)
	tag_wrap.add_child(rank_pill)
	title_row.add_child(tag_wrap)

	# English sub-wordmark
	var en_sub := Label.new()
	en_sub.name = "English"
	en_sub.text = "RECOMMENDATION  SOCIETY"
	UiStyle.set_font(en_sub, 14)
	en_sub.add_theme_color_override("font_color", Color("#e5c8a2"))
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
	tagline.text = "AI가 추천한 가게로 손님이 몰리는 거리에서,\n내 가게를 꾸리는 게임"
	UiStyle.set_font(tagline, 15)
	tagline.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tagline.add_theme_color_override("font_color", Color("#e7dfd1"))
	left_col.add_child(tagline)

	var sp4 := Control.new()
	sp4.name = "MenuGap"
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
	UiStyle.set_font(continue_meta_lbl, 12)
	continue_meta_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	continue_meta_lbl.add_theme_color_override("font_color", Color("#d4aa78"))
	menu_v.add_child(continue_meta_lbl)

	var btn_new := _make_menu_button("새 가게 열기", not GameState.has_save())
	btn_new.pressed.connect(func():
		SoundFx.play_click()
		show_deed()
	)
	menu_v.add_child(btn_new)

	var btn_sources := _make_menu_button("AI들이 실제로 한 답", false)
	btn_sources.pressed.connect(func():
		SoundFx.play_click()
		sources_requested.emit()
	)
	menu_v.add_child(btn_sources)

	btn_quit = _make_menu_button("게임 종료", false)
	btn_quit.pressed.connect(func():
		SoundFx.play_click()
		get_tree().quit(0)
	)
	menu_v.add_child(btn_quit)

	# Quiet bottom-left build & attribution footer
	footer = Label.new()
	footer.position = Vector2(72, 676)
	UiStyle.set_font(footer, 11)
	footer.add_theme_color_override("font_color", Color(0.85, 0.80, 0.72, 0.65))
	main_menu_layer.add_child(footer)
	btn_ask_again = _make_menu_button("순위 다시 받기", false)
	btn_ask_again.pressed.connect(func():
		SoundFx.play_click()
		GenRankData.ask_the_page()
		_say_week()
	)
	menu_v.add_child(btn_ask_again)
	_say_week()
	GenRankData.weeks_checked.connect(_say_week)


func _say_week() -> void:
	var d := GenRankData.latest_week().split("-")
	var week := "%s년 %d월 %d일 주차" % [d[0], int(d[1]), int(d[2])]
	btn_ask_again.visible = GenRankData.late
	if GenRankData.asking:
		footer.text = "새 순위가 나왔는지 확인하고 있어요."
	elif GenRankData.late:
		footer.text = "이번 주 순위를 받지 못해서 %s 순위로 열었어요. 출처: GenRank.com" % week
	else:
		footer.text = "AI 추천 순위: %s까지, 출처: GenRank.com" % week


## Straight to the contract for one kind of shop (the links on the page about the game).
func open_deed_for(sector: String) -> void:
	if not GameState.SECTORS.has(sector) or sector in MarketRules.NOT_READY:
		return
	selected_sector_id = sector
	selected_use_test = not GenRankData.has_measured(sector)
	if shop_name_input.text.begins_with("나의 작은 "):
		shop_name_input.text = "나의 작은 " + GameState.SECTORS[sector]["name_ko"]
	show_deed()


func _make_menu_button(label_text: String, is_primary: bool) -> Button:
	var b := Button.new()
	b.text = "  " + label_text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(268, 48)
	UiStyle.set_font(b, 17)

	var normal := StyleBoxFlat.new()
	normal.bg_color = Color("#d96b43") if is_primary else Color(0.14, 0.10, 0.08, 0.78)
	normal.border_color = Color("#f29a72") if is_primary else Color(0.84, 0.67, 0.47, 0.35)
	normal.border_width_left = 4
	normal.border_width_top = 1
	normal.border_width_right = 1
	normal.border_width_bottom = 1
	normal.set_corner_radius_all(4)
	normal.corner_detail = 1
	normal.anti_aliasing = false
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

	paper = PanelContainer.new()
	center.add_child(paper)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	deed_body = v
	deed_scroll = ScrollContainer.new()
	deed_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	deed_scroll.scroll_deadzone = 12
	deed_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	deed_scroll.add_child(v)
	var sheet := VBoxContainer.new()
	sheet.add_theme_constant_override("separation", 8 if UiStyle.compact else 16)
	sheet.add_child(deed_scroll)
	paper.add_child(sheet)

	# Deed Header
	var hdr := HBoxContainer.new()
	v.add_child(hdr)
	var hdr_l := VBoxContainer.new()
	hdr_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var doc_kicker := Label.new()
	doc_kicker.text = "네오거리 상가 임대 사무소"
	UiStyle.set_font(doc_kicker, 11)
	doc_kicker.add_theme_color_override("font_color", Color("#9e6f41"))
	var doc_title := Label.new()
	doc_title.text = "신규 상점 개업 계약서"
	UiStyle.set_font(doc_title, 24)
	doc_title.add_theme_color_override("font_color", Color("#1c1917"))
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
	var cols := BoxContainer.new()
	deed_cols = cols
	cols.add_theme_constant_override("separation", 24)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(cols)

	# Left Column: Sector & Shop Sign Name
	var left_v := VBoxContainer.new()
	left_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_v.add_theme_constant_override("separation", 10)
	cols.add_child(left_v)

	left_v.add_child(_make_field_label("무엇을 팔까요?"))
	var sec_grid := GridContainer.new()
	sec_grid.columns = 2
	sec_grid.add_theme_constant_override("h_separation", 8)
	sec_grid.add_theme_constant_override("v_separation", 8)
	for sid in ["electronics", "chicken", "coffee", "bakery", "pizza", "burger", "tteok", "hair", "gym", "supermarket_daiso"]:
		var b := Button.new()
		b.text = GameState.SECTORS[sid]["name_ko"]
		if sid in MarketRules.NOT_READY:
			b.text += "\n준비 중"
			b.disabled = true
		b.custom_minimum_size = Vector2(0, 44)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var s_id: String = sid
		b.pressed.connect(func():
			selected_sector_id = s_id
			selected_use_test = not GenRankData.has_measured(s_id)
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

	left_v.add_child(_make_field_label("간판에 쓸 이름"))
	shop_name_input = LineEdit.new()
	shop_name_input.text = "나의 작은 전자기기 · 가젯 전문점"
	shop_name_input.placeholder_text = "간판에 걸릴 상점 이름을 입력하세요"
	shop_name_input.custom_minimum_size = Vector2(0, 40)
	UiStyle.set_font(shop_name_input, 14)
	var le_sb := UiStyle.make_panel(Color.WHITE, Color("#b8a890"), 6, 2, 8)
	shop_name_input.add_theme_stylebox_override("normal", le_sb)
	shop_name_input.add_theme_color_override("font_color", Color("#1c1917"))
	left_v.add_child(shop_name_input)

	# Right Column: Startup Path + Market Data Source
	var right_v := VBoxContainer.new()
	right_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_v.add_theme_constant_override("separation", 10)
	cols.add_child(right_v)

	right_v.add_child(_make_field_label("어떻게 시작할까요?"))
	var st_h := HBoxContainer.new()
	st_h.add_theme_constant_override("separation", 8)
	for pair in [["independent", "개인 독립 창업\n로열티 0% · 자유 경영"], ["franchise", "프랜차이즈 가맹\n준비 중"]]:
		var b := Button.new()
		b.text = pair[1]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 56)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var st_id: String = pair[0]
		b.pressed.connect(func():
			selected_startup_type = st_id
			SoundFx.play_click()
			_refresh_deed_ui()
		)
		st_h.add_child(b)
		startup_btns[st_id] = b
	right_v.add_child(st_h)

	chain_box = VBoxContainer.new()
	chain_box.add_theme_constant_override("separation", 6)
	chain_box.add_child(_make_field_label("어느 본사와 계약할까요? (이번 주 AI 추천 순위)"))
	chain_lbl = _make_field_label("")
	chain_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	chain_grid = GridContainer.new()
	chain_grid.columns = 2
	chain_grid.add_theme_constant_override("h_separation", 8)
	chain_grid.add_theme_constant_override("v_separation", 6)
	chain_box.add_child(chain_grid)
	chain_box.add_child(chain_lbl)
	right_v.add_child(chain_box)

	var sp_r := Control.new()
	sp_r.custom_minimum_size = Vector2(0, 6)
	right_v.add_child(sp_r)

	right_v.add_child(_make_field_label("AI 추천 순위"))
	var dt_h := HBoxContainer.new()
	dt_h.add_theme_constant_override("separation", 8)
	for pair in [[true, "테스트 스냅샷\n1·2일차 변동 검증"], [false, "실제 GenRank 순위"]]:
		var b := Button.new()
		b.text = pair[1]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 56)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var use_t: bool = pair[0]
		b.pressed.connect(func():
			selected_use_test = use_t
			SoundFx.play_click()
			_refresh_deed_ui()
		)
		dt_h.add_child(b)
		data_btns[use_t] = b
	right_v.add_child(dt_h)
	# Players get the measured weeks wherever they exist; choosing the test trend is for development
	data_choice = dt_h
	data_choice.visible = OS.is_debug_build()
	data_note = _make_field_label("")
	data_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	data_note.visible = not data_choice.visible
	right_v.add_child(data_note)

	# Bottom Stamp & Confirm Row
	var div2 := ColorRect.new()
	div2.custom_minimum_size = Vector2(0, 1)
	div2.color = Color("#d6cbb8")
	sheet.add_child(div2)

	var foot := BoxContainer.new()
	deed_foot = foot
	foot.alignment = BoxContainer.ALIGNMENT_END
	sheet.add_child(foot)

	capital_summary_lbl = Label.new()
	capital_summary_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiStyle.set_font(capital_summary_lbl, 14)
	capital_summary_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	capital_summary_lbl.add_theme_color_override("font_color", Color("#57534e"))
	foot.add_child(capital_summary_lbl)

	var open_b := Button.new()
	open_b.text = "계약 날인 · 가게 문 열기"
	open_b.custom_minimum_size = Vector2(220, 46)
	UiStyle.style_button(open_b, Color("#b84c29"), Color("#fffdf9"), Color("#7c2d12"), 15, 6)
	open_b.pressed.connect(func():
		if GameState.has_save():
			SoundFx.play_click()
			replace_lbl.text = saved_shop() if saved_shop() != "" else "저장된 가게"
			replace_layer.visible = true
		else:
			_sign()
	)
	foot.add_child(open_b)
	UiStyle.pass_drags(v)

	_refresh_deed_ui()


func _make_field_label(txt: String) -> Label:
	var l := Label.new()
	l.text = txt
	UiStyle.set_font(l, 12)
	l.add_theme_color_override("font_color", Color("#7c5832"))
	return l


const CHAIN_SHOP := " 네오거리점"

## The chains as buttons, the best known this week first. Returns what the chosen one asks for its name.
func _refresh_chains() -> int:
	var offers: Array = Diner.chains(chain_draw, selected_use_test)
	if selected_chain == "":
		selected_chain = offers[0]["id"]
	var fee := 0
	for ch in chain_grid.get_children():
		chain_grid.remove_child(ch)
		ch.queue_free()
	for o in offers:
		var id: String = o["id"]
		var on := id == selected_chain
		var r: Dictionary = Diner.rival(id)
		var b := Button.new()
		b.text = "%s · %s\n가맹비 ₩%s" % [r["name_ko"], "%d위" % o["place"] if o["place"] > 0 else "순위 밖", GameState.format_won(o["fee"])]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 44)
		UiStyle.style_button(b, Color("#0284c7") if on else Color("#fffdf9"), Color("#fffdf9") if on else Color("#1c1917"), Color("#075985") if on else Color("#d6cbb8"), 12, 6)
		b.pressed.connect(func():
			selected_chain = id
			SoundFx.play_click()
			_refresh_deed_ui.call_deferred()
		)
		chain_grid.add_child(b)
		if on:
			fee = o["fee"]
			chain_lbl.text = "대표 맛은 %s. %s" % [r["flavor"], r["look"]] + ("\n개업 지원: 본사 주방 직원이 %d일 동안 무료로 일해 줘요. 그 뒤에도 일급의 %d%%를 본사가 내요." % [o["lent"], roundi(o["share"] * 100)] if o["lent"] > 0 else "")
			if shop_name_input.text.begins_with("나의 작은 ") or shop_name_input.text.ends_with(CHAIN_SHOP):
				shop_name_input.text = r["name_ko"] + CHAIN_SHOP
	UiStyle.pass_drags(chain_grid)
	return fee


func _refresh_deed_ui() -> void:
	var place := Diner.of(selected_sector_id)
	var diner := place != null
	var chains_here := place == Diner
	if not chains_here: # a chain may only sell what its head office makes, and no other kind of shop works that way yet
		selected_startup_type = "independent"
	startup_btns["franchise"].disabled = not chains_here
	startup_btns["franchise"].text = "프랜차이즈 가맹\n본사 재료 · 본사 메뉴" if chains_here else "프랜차이즈 가맹\n준비 중"
	startup_btns["independent"].text = place.reword("개인 독립 창업\n내 메뉴 · 로열티 0%") if diner else "개인 독립 창업\n로열티 0% · 자유 경영"
	chain_box.visible = chains_here and selected_startup_type == "franchise"
	var fee := _refresh_chains() if chain_box.visible else 0
	if not chain_box.visible and shop_name_input.text.ends_with(CHAIN_SHOP):
		shop_name_input.text = "나의 작은 " + GameState.SECTORS[selected_sector_id]["name_ko"]
	for sid in sector_btns.keys():
		var active: bool = (sid == selected_sector_id)
		UiStyle.style_button(
			sector_btns[sid],
			Color("#2a1d17") if active else Color("#fffdf9"),
			Color("#fffdf9") if active else Color("#1c1917"),
			Color("#d96b43") if active else Color("#d6cbb8"),
			12,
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
	data_btns[false].text = "실제 GenRank 순위\n2026년 10월 25일 주차부터" if GenRankData.has_measured(selected_sector_id) else "실제 순위 없음"
	data_note.text = "GenRank.com이 실제로 잰 순위로 하루하루가 바뀝니다. (2026년 10월 25일 주차부터)" if GenRankData.has_measured(selected_sector_id) else "이 업종은 가상 순위로 운영합니다."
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
	var cap: int = int(sec.get("starting_capital", 0))
	capital_summary_lbl.text = "가진 돈 ₩%s  ·  하루 임대료 ₩%s" % [
		GameState.format_won(int(place.book["start"]["cash"]) - fee if diner else cap),
		GameState.format_won(int(place.book["start"]["rent"]) if diner else int(sec["daily_rent"])),
	]
