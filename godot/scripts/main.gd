extends Node
## Main Scene Controller for Recommendation Society (Godot 4.7 + GDScript)
## Connects the playable 2D pixel-art ShopWorld with diegetic HUD, Build Overlay, Office PC, DialogueBox, Checkout POS, and Receipt.

var world: ShopWorld
var ui_layer: CanvasLayer
var ui_root: Control

# HUD controls
var hud_day_lbl: Label
var hud_week_lbl: Label
var hud_cash_lbl: Label
var hud_rep_lbl: Label
var hud_ai_lbl: Label
var hud_love_lbl: Label
var btn_build: Button
var btn_pc: Button
var btn_open_close: Button
var btn_speed: Button
var btn_mute: Button

var build_bar: PanelContainer
var build_bar_hint: Label
var build_grid_container: Control
var interact_chip: PanelContainer
var interact_lbl: Label
var quick_actions_v: VBoxContainer
var feed_panel: PanelContainer
var feed_lbl: Label
var ticker_lbl: Label
var toast_panel: PanelContainer
var toast_lbl: Label
var toast_timer: float = 0.0

# Modals
var title_overlay: Control
var office_pc: OfficePcModal
var dialogue_box: DialogueBox
var checkout_pos: CheckoutPosModal
var receipt_overlay: Control
var receipt_body_lbl: Label
var receipt_next_btn: Button

# Title state
var selected_sector_id: String = "electronics"
var selected_use_test: bool = true
var shop_name_input: LineEdit


func _ready() -> void:
	world = ShopWorld.new()
	add_child(world)

	ui_layer = CanvasLayer.new()
	ui_layer.layer = 10
	add_child(ui_layer)

	ui_root = Control.new()
	ui_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_layer.add_child(ui_root)

	_build_hud()
	_build_grid_overlay()
	_build_modals()
	_build_title_overlay()

	world.request_open_office_pc.connect(func(): office_pc.open_modal("order"))
	world.request_open_checkout.connect(func(): checkout_pos.open_modal())
	world.nearby_prompt_changed.connect(_on_nearby_prompt_changed)

	GameState.state_changed.connect(_refresh_hud)
	GameState.layout_changed.connect(_rebuild_build_grid)
	GameState.boxes_changed.connect(_refresh_hud)
	GameState.checkout_queue_changed.connect(_refresh_hud)
	GameState.toast_emitted.connect(_show_toast)
	GameState.day_closed.connect(_show_receipt)

	# Check for automated live GUI playtest capture flag: -- --playtest-capture=<dir>
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--playtest-capture="):
			var out_dir := arg.trim_prefix("--playtest-capture=")
			call_deferred("_run_live_playtest_capture", out_dir)
			return


func _process(delta: float) -> void:
	if toast_timer > 0.0:
		toast_timer -= delta
		if toast_timer <= 0.0:
			toast_panel.visible = false
	var any_modal := title_overlay.visible or office_pc.visible or dialogue_box.visible or checkout_pos.visible or receipt_overlay.visible
	world.set_input_blocked(any_modal)


func _unhandled_input(event: InputEvent) -> void:
	if title_overlay.visible or receipt_overlay.visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			if office_pc.visible:
				office_pc.close_modal()
			elif checkout_pos.visible:
				checkout_pos.close_modal()
			elif GameState.build_mode != "none":
				GameState.set_build_mode("none")
		elif event.keycode == KEY_B and not GameState.is_open and not office_pc.visible and not checkout_pos.visible and not dialogue_box.visible:
			GameState.set_build_mode("move" if GameState.build_mode == "none" else "none")
		elif (event.keycode == KEY_TAB or event.keycode == KEY_P) and not checkout_pos.visible and not dialogue_box.visible:
			if office_pc.visible:
				office_pc.close_modal()
			else:
				office_pc.open_modal("order")


func _build_hud() -> void:
	# Top Floating Game HUD Bar
	var top_bar := PanelContainer.new()
	top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_bottom = 44
	top_bar.add_theme_stylebox_override("panel", UiStyle.make_panel(Color(1.0, 0.992, 0.976, 0.96), Color("#d6cbb8"), 0, 1, 6))
	ui_layer.add_child(top_bar)

	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	top_bar.add_child(h)

	var home_b := Button.new()
	home_b.text = "🏠"
	UiStyle.style_button(home_b, Color("#efe7d8"), Color("#1c1917"), Color("#d6cbb8"), 12)
	home_b.pressed.connect(func():
		title_overlay.visible = true
		_refresh_title_buttons()
	)
	h.add_child(home_b)

	var p_day := UiStyle.make_pill_label("Day 1 · 개장 준비", Color("#f6f1e7"), Color("#1c1917"), Color("#d6cbb8"), 12)
	hud_day_lbl = p_day.get_child(0) as Label
	h.add_child(p_day)

	var p_week := UiStyle.make_pill_label("📅 2026-11-01", Color("#e0f2fe"), Color("#0369a1"), Color("#7dd3fc"), 12)
	hud_week_lbl = p_week.get_child(0) as Label
	h.add_child(p_week)

	var p_cash := UiStyle.make_pill_label("💰 ₩0", Color("#f6f1e7"), Color("#1c1917"), Color("#d6cbb8"), 12)
	hud_cash_lbl = p_cash.get_child(0) as Label
	h.add_child(p_cash)

	var p_rep := UiStyle.make_pill_label("★3.0", Color("#f6f1e7"), Color("#1c1917"), Color("#d6cbb8"), 12)
	hud_rep_lbl = p_rep.get_child(0) as Label
	h.add_child(p_rep)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(spacer)

	var p_ai := UiStyle.make_pill_label("📡 AI 50", Color("#e0f2fe"), Color("#0369a1"), Color("#7dd3fc"), 12)
	hud_ai_lbl = p_ai.get_child(0) as Label
	h.add_child(p_ai)

	var p_love := UiStyle.make_pill_label("♥ 단골 20", Color("#fef3c7"), Color("#92400e"), Color("#fcd34d"), 12)
	hud_love_lbl = p_love.get_child(0) as Label
	h.add_child(p_love)

	btn_build = Button.new()
	btn_build.text = "🛠️ 인테리어 [B]"
	UiStyle.style_button(btn_build, Color("#efe7d8"), Color("#1c1917"), Color("#d6cbb8"), 12)
	btn_build.pressed.connect(func(): GameState.set_build_mode("move" if GameState.build_mode == "none" else "none"))
	h.add_child(btn_build)

	btn_pc = Button.new()
	btn_pc.text = "💻 PC [Tab]"
	UiStyle.style_button(btn_pc, Color("#efe7d8"), Color("#1c1917"), Color("#d6cbb8"), 12)
	btn_pc.pressed.connect(func(): office_pc.open_modal("order"))
	h.add_child(btn_pc)

	btn_open_close = Button.new()
	btn_open_close.text = "☀️ 영업 시작"
	UiStyle.style_button(btn_open_close, Color("#d96b43"), Color.WHITE, Color("#b8522d"), 12)
	btn_open_close.pressed.connect(func():
		if GameState.is_open:
			GameState.close_business_day()
		else:
			GameState.open_business_day()
	)
	h.add_child(btn_open_close)

	btn_speed = Button.new()
	btn_speed.text = "1x"
	UiStyle.style_button(btn_speed, Color("#efe7d8"), Color("#1c1917"), Color("#d6cbb8"), 12)
	btn_speed.pressed.connect(func():
		GameState.sim_speed = 2 if GameState.sim_speed == 1 else (3 if GameState.sim_speed == 2 else 1)
		_refresh_hud()
	)
	h.add_child(btn_speed)

	btn_mute = Button.new()
	btn_mute.text = "🔊"
	UiStyle.style_button(btn_mute, Color("#efe7d8"), Color("#1c1917"), Color("#d6cbb8"), 12)
	btn_mute.pressed.connect(func():
		var m := SoundFx.toggle_mute()
		btn_mute.text = "🔇" if m else "🔊"
	)
	h.add_child(btn_mute)

	# Build Mode Floating Bar
	build_bar = PanelContainer.new()
	build_bar.position = Vector2(280, 54)
	build_bar.add_theme_stylebox_override("panel", UiStyle.make_panel(Color(0.11, 0.09, 0.08, 0.94), Color("#f59e0b"), 14, 2, 8))
	build_bar.visible = false
	ui_layer.add_child(build_bar)
	var bbh := HBoxContainer.new()
	bbh.add_theme_constant_override("separation", 8)
	build_bar.add_child(bbh)
	var b_m := Button.new()
	b_m.text = "↔️ 위치 이동"
	UiStyle.style_button(b_m, Color("#d96b43"), Color.WHITE, Color.TRANSPARENT, 12)
	b_m.pressed.connect(func(): GameState.set_build_mode("move"))
	bbh.add_child(b_m)
	var b_r := Button.new()
	b_r.text = "🧹 철거"
	UiStyle.style_button(b_r, Color("#44403c"), Color.WHITE, Color.TRANSPARENT, 12)
	b_r.pressed.connect(func(): GameState.set_build_mode("remove"))
	bbh.add_child(b_r)
	var b_done := Button.new()
	b_done.text = "완료 [ESC]"
	UiStyle.style_button(b_done, Color("#16a34a"), Color.WHITE, Color.TRANSPARENT, 12)
	b_done.pressed.connect(func(): GameState.set_build_mode("none"))
	bbh.add_child(b_done)
	build_bar_hint = Label.new()
	build_bar_hint.text = "옮길 매대를 클릭한 뒤 빈 초록 타일을 클릭하세요!"
	build_bar_hint.add_theme_color_override("font_color", Color("#fef3c7"))
	build_bar_hint.add_theme_font_size_override("font_size", 12)
	bbh.add_child(build_bar_hint)

	# Bottom-Center Contextual [E] Prompt Chip
	interact_chip = PanelContainer.new()
	interact_chip.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	interact_chip.offset_left = -210
	interact_chip.offset_right = 210
	interact_chip.offset_top = -70
	interact_chip.offset_bottom = -36
	interact_chip.add_theme_stylebox_override("panel", UiStyle.make_panel(Color(0.06, 0.09, 0.16, 0.92), Color("#38bdf8"), 16, 2, 6))
	interact_chip.visible = false
	interact_lbl = Label.new()
	interact_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	interact_lbl.add_theme_color_override("font_color", Color("#f8fafc"))
	interact_lbl.add_theme_font_size_override("font_size", 13)
	interact_chip.add_child(interact_lbl)
	ui_layer.add_child(interact_chip)

	# Bottom-Right Quick Action Stack (Box Pickup/Stock, Customer Consult, Barcode POS)
	quick_actions_v = VBoxContainer.new()
	quick_actions_v.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	quick_actions_v.offset_left = -310
	quick_actions_v.offset_right = -14
	quick_actions_v.offset_top = -150
	quick_actions_v.offset_bottom = -36
	quick_actions_v.alignment = BoxContainer.ALIGNMENT_END
	quick_actions_v.add_theme_constant_override("separation", 6)
	ui_layer.add_child(quick_actions_v)

	# Bottom-Left Live Shop Feed / Controls Hint
	feed_panel = PanelContainer.new()
	feed_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	feed_panel.offset_left = 12
	feed_panel.offset_right = 410
	feed_panel.offset_top = -104
	feed_panel.offset_bottom = -34
	feed_panel.add_theme_stylebox_override("panel", UiStyle.make_panel(Color(0.11, 0.09, 0.08, 0.84), Color("#44403c"), 10, 1, 8))
	feed_lbl = Label.new()
	feed_lbl.text = "조작: [WASD/클릭] 이동 · [E] PC·박스·진열·문 · [B] 매대 배치"
	feed_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	feed_lbl.add_theme_color_override("font_color", Color("#f5f5f4"))
	feed_lbl.add_theme_font_size_override("font_size", 11)
	feed_panel.add_child(feed_lbl)
	ui_layer.add_child(feed_panel)

	# Bottom GenRank Attribution Ticker
	var ticker := PanelContainer.new()
	ticker.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	ticker.offset_top = -26
	ticker.add_theme_stylebox_override("panel", UiStyle.make_panel(Color("#1c1917"), Color("#1c1917"), 0, 0, 4))
	ticker_lbl = Label.new()
	ticker_lbl.text = "📡 GenRank.com · Godot 4.7 Pixel Top-Down Tycoon"
	ticker_lbl.add_theme_color_override("font_color", Color("#38bdf8"))
	ticker_lbl.add_theme_font_size_override("font_size", 11)
	ticker.add_child(ticker_lbl)
	ui_layer.add_child(ticker)

	# Toast Notification Pill (positioned cleanly at bottom-center above [E] prompt, never covering GenRank billboard!)
	toast_panel = PanelContainer.new()
	toast_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	toast_panel.offset_left = -300
	toast_panel.offset_right = 300
	toast_panel.offset_top = -114
	toast_panel.offset_bottom = -80
	toast_panel.add_theme_stylebox_override("panel", UiStyle.make_panel(Color(0.11, 0.09, 0.08, 0.94), Color("#fbbf24"), 16, 1, 8))
	toast_panel.visible = false
	toast_lbl = Label.new()
	toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_lbl.add_theme_color_override("font_color", Color.WHITE)
	toast_lbl.add_theme_font_size_override("font_size", 12)
	toast_panel.add_child(toast_lbl)
	ui_root.add_child(toast_panel)


func _build_grid_overlay() -> void:
	build_grid_container = Control.new()
	build_grid_container.set_anchors_preset(Control.PRESET_FULL_RECT)
	build_grid_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	build_grid_container.visible = false
	ui_layer.add_child(build_grid_container)


func _rebuild_build_grid() -> void:
	var active := (not GameState.is_open) and (GameState.build_mode != "none") and not GameState.data.is_empty()
	build_bar.visible = active
	build_grid_container.visible = active
	for ch in build_grid_container.get_children():
		ch.queue_free()
	if not active:
		return

	if GameState.build_mode == "move":
		build_bar_hint.text = "이동할 빈 초록 타일을 클릭하세요!" if GameState.build_moving_obj_id != "" else "옮길 매대나 가구를 클릭하세요!"
	elif GameState.build_mode == "place":
		build_bar_hint.text = "설치할 빈 초록 타일을 클릭하세요!"
	else:
		build_bar_hint.text = "철거할 가구를 클릭하세요!"

	var objs: Array = GameState.data["layout"]["objects"]
	for r in range(ShopWorld.GRID_ROWS):
		for c in range(ShopWorld.GRID_COLS):
			var occ: Dictionary = {}
			for o in objs:
				if int(o["col"]) == c and int(o["row"]) == r:
					occ = o
					break
			var is_sel: bool = GameState.build_moving_obj_id != "" and str(occ.get("id", "")) == GameState.build_moving_obj_id
			var is_target: bool = occ.is_empty() and (GameState.build_mode == "place" or (GameState.build_mode == "move" and GameState.build_moving_obj_id != ""))
			var bg := Color(0.98, 0.75, 0.14, 0.55) if is_sel else (Color(0.53, 0.94, 0.67, 0.48) if is_target else Color(1, 1, 1, 0.22))
			var bd := Color("#d97706") if is_sel else (Color("#16a34a") if is_target else Color(0.35, 0.32, 0.30, 0.6))

			var b := Button.new()
			var rect := world.world_to_viewport_rect(c, r)
			b.position = rect.position
			b.size = rect.size
			b.text = "✋ 선택됨" if is_sel else ("✅ 여기 배치" if is_target else ("🗄️ 매대" if occ.get("kind", "") == "shelf" else ("💳 계산대" if occ.get("kind", "") == "counter" else ("🪴 소품" if not occ.is_empty() else "%d,%d" % [c + 1, r + 1]))))
			UiStyle.style_button(b, bg, Color("#1c1917"), bd, 12, 10)
			var col_i := c
			var row_i := r
			b.pressed.connect(func(): GameState.handle_floor_tile_click(col_i, row_i))
			build_grid_container.add_child(b)


func _build_modals() -> void:
	office_pc = OfficePcModal.new()
	ui_root.add_child(office_pc)

	dialogue_box = DialogueBox.new()
	ui_root.add_child(dialogue_box)

	checkout_pos = CheckoutPosModal.new()
	ui_root.add_child(checkout_pos)

	# Day Close Thermal Receipt Modal
	receipt_overlay = Control.new()
	receipt_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	receipt_overlay.visible = false
	var r_bg := ColorRect.new()
	r_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	r_bg.color = Color(0.06, 0.09, 0.16, 0.62)
	receipt_overlay.add_child(r_bg)
	var rc := CenterContainer.new()
	rc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	receipt_overlay.add_child(rc)
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(460, 360)
	card.add_theme_stylebox_override("panel", UiStyle.make_panel(Color("#fffef9"), Color("#7c5832"), 18, 3, 20))
	rc.add_child(card)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 12)
	card.add_child(rv)
	var r_title := Label.new()
	r_title.text = "🧾 일일 영업 마감 영수증"
	r_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	r_title.add_theme_color_override("font_color", Color("#1c1917"))
	r_title.add_theme_font_size_override("font_size", 19)
	rv.add_child(r_title)

	receipt_body_lbl = Label.new()
	receipt_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	receipt_body_lbl.add_theme_color_override("font_color", Color("#292524"))
	receipt_body_lbl.add_theme_font_size_override("font_size", 13)
	rv.add_child(receipt_body_lbl)

	receipt_next_btn = Button.new()
	receipt_next_btn.text = "다음 영업일 출근하기 →"
	UiStyle.style_button(receipt_next_btn, Color("#d96b43"), Color.WHITE, Color("#b8522d"), 14)
	receipt_next_btn.pressed.connect(func():
		receipt_overlay.visible = false
		GameState.modal_paused = false
		SoundFx.play_click()
		_refresh_hud()
	)
	rv.add_child(receipt_next_btn)
	ui_root.add_child(receipt_overlay)


func _build_title_overlay() -> void:
	title_overlay = Control.new()
	title_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color("#f6f1e7")
	title_overlay.add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	title_overlay.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(680, 460)
	card.add_theme_stylebox_override("panel", UiStyle.make_panel(Color("#fffdf9"), Color("#d6cbb8"), 22, 2, 26))
	center.add_child(card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	card.add_child(v)

	var eyebrow := Label.new()
	eyebrow.text = "📡 Powered by GenRank.com API v2  ·  Godot 4.7 + GDScript  ·  Studio QwapQwap"
	eyebrow.add_theme_color_override("font_color", Color("#0284c7"))
	eyebrow.add_theme_font_size_override("font_size", 12)
	v.add_child(eyebrow)

	var h1 := Label.new()
	h1.text = "추천사회 (Recommendation Society)"
	h1.add_theme_color_override("font_color", Color("#1c1917"))
	h1.add_theme_font_size_override("font_size", 30)
	v.add_child(h1)

	var sub := Label.new()
	sub.text = "AI에게 추천받지 못하면 존재하기조차 어려워지는 도시 — 직접 가게를 꾸미고 운영하는 2D 픽셀 타이쿤"
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.add_theme_color_override("font_color", Color("#7c5832"))
	sub.add_theme_font_size_override("font_size", 13)
	v.add_child(sub)

	# Sector picker
	var sec_lbl := Label.new()
	sec_lbl.text = "1. 창업 업종 선택"
	sec_lbl.add_theme_color_override("font_color", Color("#1c1917"))
	sec_lbl.add_theme_font_size_override("font_size", 13)
	v.add_child(sec_lbl)

	var sec_h := HBoxContainer.new()
	sec_h.add_theme_constant_override("separation", 6)
	var sec_btns: Dictionary = {}
	for sid in ["electronics", "chicken", "coffee", "supermarket_daiso"]:
		var b := Button.new()
		b.text = GameState.SECTORS[sid]["name_ko"]
		var s_id: String = sid
		b.pressed.connect(func():
			selected_sector_id = s_id
			for k in sec_btns.keys():
				UiStyle.style_button(sec_btns[k], Color("#d96b43") if k == selected_sector_id else Color("#efe7d8"), Color.WHITE if k == selected_sector_id else Color("#1c1917"), Color("#d6cbb8"), 12)
		)
		UiStyle.style_button(b, Color("#d96b43") if sid == selected_sector_id else Color("#efe7d8"), Color.WHITE if sid == selected_sector_id else Color("#1c1917"), Color("#d6cbb8"), 12)
		sec_h.add_child(b)
		sec_btns[sid] = b
	v.add_child(sec_h)

	# Data Mode picker
	var mode_h := HBoxContainer.new()
	mode_h.add_theme_constant_override("separation", 8)
	var b_test := Button.new()
	var b_live := Button.new()
	b_test.text = "🧪 테스트 데이터 (1·2일차 트렌드 변동 검증)"
	b_live.text = "📡 GenRank 실데이터 프록시 연동"
	var refresh_mode_btns := func():
		UiStyle.style_button(b_test, Color("#0284c7") if selected_use_test else Color("#efe7d8"), Color.WHITE if selected_use_test else Color("#1c1917"), Color("#7dd3fc"), 12)
		UiStyle.style_button(b_live, Color("#0284c7") if not selected_use_test else Color("#efe7d8"), Color.WHITE if not selected_use_test else Color("#1c1917"), Color("#7dd3fc"), 12)
	b_test.pressed.connect(func():
		selected_use_test = true
		refresh_mode_btns.call()
	)
	b_live.pressed.connect(func():
		selected_use_test = false
		refresh_mode_btns.call()
	)
	refresh_mode_btns.call()
	mode_h.add_child(b_test)
	mode_h.add_child(b_live)
	v.add_child(mode_h)

	shop_name_input = LineEdit.new()
	shop_name_input.text = "쾁쾁 전자 테스트점"
	shop_name_input.placeholder_text = "상점 이름을 입력하세요"
	shop_name_input.add_theme_font_size_override("font_size", 14)
	v.add_child(shop_name_input)

	var act_h := HBoxContainer.new()
	act_h.name = "ActionRow"
	act_h.add_theme_constant_override("separation", 10)
	v.add_child(act_h)

	var start_b := Button.new()
	start_b.text = "🚀 새 상점 창업하기"
	UiStyle.style_button(start_b, Color("#d96b43"), Color.WHITE, Color("#b8522d"), 15)
	start_b.pressed.connect(func():
		GameState.start_new_shop(selected_sector_id, shop_name_input.text, "independent", selected_use_test)
		title_overlay.visible = false
	)
	act_h.add_child(start_b)

	var cont_b := Button.new()
	cont_b.name = "ContinueBtn"
	cont_b.text = "▶ 기존 상점 이어하기"
	UiStyle.style_button(cont_b, Color("#efe7d8"), Color("#1c1917"), Color("#d6cbb8"), 14)
	cont_b.pressed.connect(func():
		if GameState.load_game():
			title_overlay.visible = false
	)
	act_h.add_child(cont_b)
	_refresh_title_buttons()

	ui_root.add_child(title_overlay)


func _refresh_title_buttons() -> void:
	var cont := title_overlay.find_child("ContinueBtn", true, false) as Button
	if cont:
		cont.visible = GameState.has_save()


func _refresh_hud() -> void:
	if GameState.data.is_empty():
		return
	var clock_str := "개장 준비"
	if GameState.is_open:
		var h := int(floor(clampf(GameState.clock_hour, 9.0, 21.99)))
		var m := 0 if (GameState.clock_hour - float(h)) < 0.5 else 30
		clock_str = "🕒 %02d:%02d" % [h, m]
	var w_str := "🌧 비" if GameState.data["weather"] == "rainy" else "☀ 맑음"
	hud_day_lbl.text = "Day %d · %s · %s" % [int(GameState.data["day"]), clock_str, w_str]
	hud_week_lbl.text = "📅 %s" % GameState.data["active_edition_week"]
	hud_cash_lbl.text = "💰 ₩%s" % GameState.format_won(int(GameState.data["cash"]))
	hud_rep_lbl.text = "★%.1f" % float(GameState.data["reputation"])
	hud_ai_lbl.text = "📡 AI %d" % int(GameState.data["ai_visibility_meter"])
	hud_love_lbl.text = "♥ 단골 %d" % int(GameState.data["beloved_meter"])

	btn_build.visible = not GameState.is_open
	btn_pc.visible = not GameState.is_open
	btn_build.text = "🛠️ 배치 종료 [B]" if GameState.build_mode != "none" else "🛠️ 인테리어 [B]"
	btn_open_close.text = "⏩ 영업 마감" if GameState.is_open else "☀️ 영업 시작"
	btn_speed.text = "%dx" % GameState.sim_speed

	# Bottom-left feed
	if GameState.is_open and not GameState.live_logs.is_empty():
		feed_lbl.text = "🕒 %s | 판매 %d건 (+₩%s)\n%s" % [
			clock_str,
			GameState.day_sold_count,
			GameState.format_won(GameState.day_revenue),
			"\n".join(GameState.live_logs.slice(0, 3)),
		]
	else:
		feed_lbl.text = "조작: [WASD/클릭] 이동 · [E] PC·박스·진열·문 · [B] 매대 배치"

	# Bottom ticker
	var top := GameState.get_top_trend_item()
	var status_s := "LIVE" if str(GameState.data["snapshot"].get("status", "")) == "LIVE" else "TEST_SNAPSHOT"
	ticker_lbl.text = " 📡 GenRank.com (%s · %s)  |  Day %d 트렌드 고정 — #1 %s (AI %d%%)" % [
		GameState.data["active_edition_week"],
		status_s,
		int(GameState.data["day"]),
		top.get("name_ko", ""),
		int(round(float(top.get("ai_visibility", 0.0)) * 100.0)),
	]

	# Quick Action Buttons (bottom-right)
	for ch in quick_actions_v.get_children():
		ch.queue_free()

	if not GameState.is_open and GameState.build_mode == "none":
		if GameState.carrying_box_id != "":
			var b_st := Button.new()
			b_st.text = "✅ 들고 있는 박스 선반에 진열하기 [E]"
			UiStyle.style_button(b_st, Color("#16a34a"), Color.WHITE, Color("#15803d"), 13)
			b_st.pressed.connect(func(): GameState.stock_carried_box())
			quick_actions_v.add_child(b_st)
		elif not GameState.data["delivery_boxes"].is_empty():
			var b_pk := Button.new()
			b_pk.text = "📦 배송 박스 들기 (%d개) [E]" % GameState.data["delivery_boxes"].size()
			UiStyle.style_button(b_pk, Color("#d97706"), Color.WHITE, Color("#b45309"), 13)
			b_pk.pressed.connect(func(): GameState.pickup_delivery_box())
			quick_actions_v.add_child(b_pk)

	if GameState.is_open:
		if GameState.consult_ready and GameState.active_consult.is_empty():
			var b_cn := Button.new()
			b_cn.text = "💬 손님 상담 응대하기! [E]"
			UiStyle.style_button(b_cn, Color("#0284c7"), Color.WHITE, Color("#0369a1"), 13)
			b_cn.pressed.connect(func(): GameState.trigger_consult())
			quick_actions_v.add_child(b_cn)
		if not GameState.checkout_queue.is_empty():
			var b_pos := Button.new()
			b_pos.text = "💳 바코드 계산대 열기 (%d명 대기)" % GameState.checkout_queue.size()
			UiStyle.style_button(b_pos, Color("#16a34a"), Color.WHITE, Color("#15803d"), 13)
			b_pos.pressed.connect(func(): checkout_pos.open_modal())
			quick_actions_v.add_child(b_pos)


func _on_nearby_prompt_changed(prompt: String) -> void:
	interact_chip.visible = (prompt != "") and not title_overlay.visible
	interact_lbl.text = prompt


func _show_toast(msg: String) -> void:
	toast_lbl.text = msg
	toast_panel.visible = true
	toast_timer = 3.2


func _show_receipt(receipt: Dictionary) -> void:
	receipt_overlay.visible = true
	GameState.modal_paused = true
	var lines := [
		"Day %d (%s 주차) 영업 마감" % [int(receipt["day"]), receipt["edition_week"]],
		"----------------------------------------",
		"방문객 / 실제 판매: %d명 방문 → %d건 판매" % [int(receipt["visitors"]), int(receipt["sold_count"])],
		"판매 구성: 📡 AI 유입 %d건  ·  ♥ 단골·로컬 %d건" % [int(receipt["ai_sales"]), int(receipt["organic_sales"])],
		"매출 합계: +₩%s" % GameState.format_won(int(receipt["gross_revenue"])),
		"임대료 + 인건비: -₩%s" % GameState.format_won(int(receipt["rent_cost"]) + int(receipt["staff_cost"])),
		"오늘 순이익: %s₩%s" % ["+" if int(receipt["net_profit"]) >= 0 else "", GameState.format_won(int(receipt["net_profit"]))],
		"마감 잔액: ₩%s" % GameState.format_won(int(receipt["ending_cash"])),
		"----------------------------------------",
		"📅 다음 영업일 Day %d 시장 트렌드: %s 주차 적용!" % [int(GameState.data["day"]), GameState.data["active_edition_week"]],
		"(배치한 매대·남은 재고·미입고 배송박스가 그대로 이월됩니다)",
	]
	receipt_body_lbl.text = "\n".join(lines)
	receipt_next_btn.text = "Day %d 출근하기 →" % int(GameState.data["day"])


## Live GUI Automated Playtest & Viewport Screenshot Capture Driver
func _run_live_playtest_capture(out_dir: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame

	# 1. Start fresh Electronics shop in TEST mode
	GameState.start_new_shop("electronics", "쾁쾁 전자 테스트점", "independent", true)
	title_overlay.visible = false
	await get_tree().create_timer(0.25).timeout

	var day1_top_init := GameState.get_top_trend_item()
	var day1_week_init := str(GameState.data["active_edition_week"])

	# 2. Move shelf sh-1 from (0,0) -> (4,1) via Build Mode!
	GameState.set_build_mode("move")
	GameState.handle_floor_tile_click(0, 0)
	GameState.handle_floor_tile_click(4, 1)
	GameState.set_build_mode("none")

	# 3. Order 2 delivery boxes (5 units each), pick up & stock 1 box today, leave 1 box for Day 2!
	var item0_id := str(GameState.data["items"][0]["id"])
	var stock_before_order := int(GameState.data["items"][0]["stock"])
	GameState.order_delivery_box(item0_id, 5)
	GameState.order_delivery_box(item0_id, 5)
	GameState.pickup_delivery_box()
	GameState.stock_carried_box()
	var stock_after_stock := int(GameState.data["items"][0]["stock"])

	# 4. Reload save on the SAME Day 1 -> verify trend lock & moved shelf persisted!
	GameState.load_game()
	var day1_top_reload := GameState.get_top_trend_item()
	var same_day_locked := (str(GameState.data["active_edition_week"]) == day1_week_init and str(day1_top_reload["id"]) == str(day1_top_init["id"]))
	await get_tree().create_timer(0.35).timeout
	await _save_shot(out_dir.path_join("godot_day1_shop.png"))

	# 5. Open Day 1 -> Customer Consultation!
	GameState.sim_speed = 3
	GameState.open_business_day()
	await get_tree().create_timer(0.6).timeout
	# Trigger consultation & reveal purpose
	GameState.trigger_consult()
	GameState.ask_consult_purpose()
	await get_tree().create_timer(0.3).timeout
	await _save_shot(out_dir.path_join("godot_day1_consult.png"))
	var consult_outcome := GameState.resolve_consult("recommend_hidden")
	dialogue_box.visible = false
	GameState.modal_paused = false

	# 6. Wait for shopper to reach Checkout Counter -> Manual Barcode POS Checkout!
	for _i in range(40):
		if not GameState.checkout_queue.is_empty():
			break
		await get_tree().create_timer(0.15).timeout

	var head_item_id := str(GameState.checkout_queue[0]["item_id"]) if not GameState.checkout_queue.is_empty() else ""
	var stock_before_pos := int(GameState.find_item(head_item_id).get("stock", 0))
	var cash_before_pos := int(GameState.data["cash"])
	checkout_pos.open_modal()
	checkout_pos.do_scan()
	await get_tree().create_timer(0.25).timeout
	await _save_shot(out_dir.path_join("godot_day1_checkout.png"))
	if checkout_pos.is_cash:
		checkout_pos.set_exact_change()
	checkout_pos.do_complete_payment()
	checkout_pos.close_modal()
	var stock_after_pos := int(GameState.find_item(head_item_id).get("stock", 0))
	var cash_after_pos := int(GameState.data["cash"])
	var mid_day_week := str(GameState.data["active_edition_week"])

	# 7. Close Day 1 -> Dismiss Receipt -> Day 2!
	GameState.close_business_day()
	receipt_overlay.visible = false
	GameState.modal_paused = false
	await get_tree().create_timer(0.35).timeout
	await _save_shot(out_dir.path_join("godot_day2_shop.png"))

	var day2_top := GameState.get_top_trend_item()
	var sh1_day2: Dictionary = {}
	for o in GameState.data["layout"]["objects"]:
		if o["id"] == "sh-1":
			sh1_day2 = o

	var report := {
		"engine": "Godot 4.7 + GDScript",
		"day1_week": day1_week_init,
		"day1_top": day1_top_init.get("name_ko", ""),
		"same_day_reload_locked": same_day_locked,
		"mid_day_week_locked": mid_day_week == day1_week_init,
		"stock_before_order": stock_before_order,
		"stock_after_stock": stock_after_stock,
		"consult_outcome": consult_outcome,
		"pos_item_id": head_item_id,
		"stock_before_pos": stock_before_pos,
		"stock_after_pos": stock_after_pos,
		"cash_before_pos": cash_before_pos,
		"cash_after_pos": cash_after_pos,
		"day2_day": int(GameState.data["day"]),
		"day2_week": str(GameState.data["active_edition_week"]),
		"day2_top": day2_top.get("name_ko", ""),
		"day2_trend_changed": (str(GameState.data["active_edition_week"]) != day1_week_init and str(day2_top["id"]) != str(day1_top_init["id"])),
		"day2_sh1_pos": [int(sh1_day2.get("col", -1)), int(sh1_day2.get("row", -1))],
		"day2_carried_boxes": GameState.data["delivery_boxes"].size(),
		"day2_item0_stock": int(GameState.data["items"][0]["stock"]),
	}
	var rf := FileAccess.open(out_dir.path_join("godot_playtest_report.json"), FileAccess.WRITE)
	if rf:
		rf.store_string(JSON.stringify(report, "\t"))
		rf.close()
	print("GODOT_PLAYTEST_REPORT: " + JSON.stringify(report))
	get_tree().quit(0)


func _save_shot(abs_path: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(abs_path)
