extends Node
## Main Scene Controller for Recommendation Society (Godot 4.7 + GDScript)
## Connects the playable 2D pixel-art ShopWorld with diegetic HUD, Build Overlay, Office PC, DialogueBox, Checkout POS, and Receipt.

var world: ShopWorld
var ui_layer: CanvasLayer
var ui_root: Control

# HUD controls
var hud_container: Control
var hud_day_lbl: Label
var hud_weather_icon: TextureRect
var hud_cash_lbl: Label
var hud_rep_lbl: Label
var hud_ai_lbl: Label
var hud_love_lbl: Label
var btn_build: Button
var btn_pc: Button
var btn_open_close: Button
var btn_speed: Button
var btn_mute: Button
var sound_box: SoundBox

var build_bar: PanelContainer
var build_bar_hint: Label
var btn_remove: Button
var build_buttons: Array = [] # not needed while the opening boxes are unpacked
var btn_skip: Button
var build_overlay: BuildOverlay
var interact_chip: PanelContainer
var interact_lbl: Label
var quick_actions_v: VBoxContainer
var quick_actions_key := ""
var feed_panel: PanelContainer
var feed_lbl: Label
var ticker_lbl: Label
var toast_panel: PanelContainer
var toast_lbl: Label
var toast_timer: float = 0.0
var hud_bar: BoxContainer
var hud_status: Container
var btn_put: Button
var receipt_scroll: ScrollContainer
var receipt_card: PanelContainer
var canvas := Vector2i.ZERO

# Modals
var title_screen: TitleScreen
var office_pc: OfficePcModal
var dialogue_box: DialogueBox
var pie_picker: PiePicker
var stack_picker: StackPicker
var pan_picker: PanPicker
var stick_counter: StickCounter
var hair_picker: HairPicker
var booking_board: BookingBoard
var gym_picker: GymPicker
var spotter: Spotter
var source_sheet: SourceSheet
var checkout_pos: CheckoutPosModal
var shelf_modal: ShelfModal
var receipt_overlay: Control
var receipt_body_lbl: Label
var receipt_next_btn: Button
var receipt_shield: Control # over the card at first: a finger still busy with the last guest must not turn the page
var receipt_cols: BoxContainer
var receipt_report: VBoxContainer
var receipt_ai := {}
var receipt_news_btn: Button
var receipt_menu_btn: Button
var receipt_week := ""
var guide_panel: PanelContainer # the kitchen steps, in the first days of a restaurant
var guide_lbl: Label
var guide_steps := {}
var guide_row: HBoxContainer
var ending_screen: EndingScreen
const SAVE_EVERY := 5.0 # seconds of an open day
var unsaved := 0.0
var receipt_from := 0
var guide_again := 0.0
var page_left: JavaScriptObject # kept, or the browser loses the function


func _ready() -> void:
	_measure_screen()
	world = ShopWorld.new()
	add_child(world)
	_listen_to_world()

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
	_listen_to_page()
	get_window().size_changed.connect(_on_screen_changed)
	_fit()

	GameState.state_changed.connect(_refresh_hud)
	GameState.layout_changed.connect(_rebuild_build_grid)
	GameState.boxes_changed.connect(_refresh_hud)
	GameState.checkout_queue_changed.connect(_refresh_hud)
	GameState.toast_emitted.connect(_show_toast)
	GameState.day_closed.connect(_show_receipt)
	for place in [Diner, Cafe, Bakery, Pizza, Burger, Tteok, Hair, Gym]:
		place.must_choose.connect(func(team): spotter.open(team["spot"]) if team.has("spot") else gym_picker.open(team) if team.get("kind", "") == "gym" else booking_board.open() if team.has("board") else hair_picker.open(team) if team.has("steps") else pan_picker.open(team["pan"]) if team.has("pan") else stick_counter.open(team["sticks"]) if team.has("sticks") and not team.has("id") else stack_picker.open(team["stack"]) if team.has("stack") else pie_picker.open(team) if team.get("split", false) else dialogue_box.show_suggest(team))

	# Check for automated live GUI capture flags
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--playtest-capture="):
			var out_dir := arg.trim_prefix("--playtest-capture=")
			call_deferred("_run_live_playtest_capture", out_dir)
			return
		elif arg.begins_with("--capture-title="):
			var out_dir := arg.trim_prefix("--capture-title=")
			call_deferred("_run_title_capture", out_dir)
			return
	if get_tree().current_scene == self: # not when a test plays the game
		_open_with_the_studio()


## The studio's logo, before anything else. The title waits behind it.
func _open_with_the_studio() -> void:
	var above := CanvasLayer.new()
	above.layer = 50
	add_child(above)
	var intro := StudioIntro.new()
	above.add_child(intro)
	await intro.finished
	SoundFx.start_tune()
	above.queue_free()


func _listen_to_world() -> void:
	world.request_open_office_pc.connect(func(): office_pc.open_modal("order"))
	world.request_office_tab.connect(func(tab: String): office_pc.open_modal(tab))
	world.request_open_shelf.connect(func(shelf): shelf_modal.open_modal(shelf))
	world.request_open_checkout.connect(func(): checkout_pos.open_modal())
	world.nearby_prompt_changed.connect(_on_nearby_prompt_changed)


## A restaurant has another floor and another office than a shop. Call before starting or loading one.
func _use_world(sector: String) -> void:
	var diner := Diner.of(sector) != null
	var kind: Script = {Diner.sector: DinerWorld, Cafe.sector: CafeWorld, Bakery.sector: BakeryWorld, Pizza.sector: PizzaWorld, Burger.sector: BurgerWorld, Tteok.sector: TteokWorld, Hair.sector: HairWorld, Gym.sector: GymWorld, "electronics": GadgetWorld}.get(sector, ShopWorld)
	if world.get_script() == kind:
		return
	GameState.data = {}
	var old := world
	remove_child(old)
	old.free() # at once: it must not hear about the new shop
	world = kind.new()
	add_child(world)
	move_child(world, 0)
	world.camera.make_current()
	_listen_to_world()
	build_overlay.world = world
	var at := office_pc.get_index()
	office_pc.free()
	office_pc = DinerOfficeModal.new() if diner else OfficePcModal.new()
	ui_root.add_child(office_pc)
	ui_root.move_child(office_pc, at)
	office_pc.closed.connect(func():
		if Diner.on() and not GameState.is_open:
			Diner.here.morning()
	)
	quick_actions_key = ""


func _process(delta: float) -> void:
	if toast_timer > 0.0:
		toast_timer -= delta
		if toast_timer <= 0.0:
			toast_panel.visible = false
	hud_container.visible = not title_screen.visible and not ending_screen.visible
	guide_again -= delta
	if guide_again <= 0.0:
		guide_again = 0.1
		_show_guide()
		_place_chip()
	_see_through_actions()
	var any_modal := title_screen.visible or office_pc.visible or dialogue_box.visible or pie_picker.visible or stack_picker.visible or pan_picker.visible or stick_counter.visible or hair_picker.visible or booking_board.visible or gym_picker.visible or spotter.visible or checkout_pos.visible or shelf_modal.visible or receipt_overlay.visible or ending_screen.visible or source_sheet.visible
	world.set_input_blocked(any_modal)
	GameState.modal_paused = any_modal and not stack_picker.live()
	if GameState.is_open and not GameState.modal_paused: # a closed tab says nothing: the day has to be on disk already
		unsaved += delta
		if unsaved >= SAVE_EVERY:
			unsaved = 0.0
			GameState.save_game()


func _show_guide() -> void:
	var step: Dictionary = world.guide_step() if world is DinerWorld else {}
	guide_panel.visible = not step.is_empty()
	if build_bar.visible and not UiStyle.compact:
		build_bar.offset_top = _under_board()
		build_bar.offset_bottom = build_bar.offset_top
	var words := str(step.get("words", ""))
	if UiStyle.portrait:
		words = words.replace(". ", ".\n").replace("! ", "!\n")
	if build_bar.visible:
		words += " " # another place on the screen than without the bar
	if step.is_empty():
		return
	if guide_lbl.text == words:
		_place_guide()
		return
	guide_lbl.text = words
	guide_row.visible = not step.get("inspection", false) and GameState.is_open
	if guide_steps.keys() != world.steps.map(func(s): return s[0]): # another kind of kitchen
		for l in guide_steps.values():
			l.free()
		guide_steps = {}
		for s in world.steps:
			var l := Label.new()
			l.text = s[1]
			UiStyle.set_font(l, 12)
			guide_row.add_child(l)
			guide_steps[s[0]] = l
	for id in guide_steps:
		var now: bool = id == step["id"]
		var box := UiStyle.make_panel(Color("#d96b43") if now else Color("#f3dfb4"), Color("#3a2430") if now else Color("#d9b981"), 3, 1, 3)
		guide_steps[id].add_theme_stylebox_override("normal", box)
		guide_steps[id].add_theme_color_override("font_color", Color.WHITE if now else Color("#8a5a34"))
	_place_guide()


## Just below the billboard with the real ranking, over the street. Nothing that stays on the screen covers the billboard.
func _under_board() -> float:
	return maxf(hud_bar.position.y + hud_bar.size.y + 6.0, (world.bg_layer.get_global_transform_with_canvas() * Vector2(0, 62)).y + 3.0)


func _place_guide() -> void:
	var wide := guide_panel.get_combined_minimum_size().x
	if UiStyle.compact and not UiStyle.portrait: # a phone on its side has no room under the bar: the corner above the source line
		guide_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
		guide_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
		guide_panel.offset_left = 8.0
		guide_panel.offset_right = 8.0 + wide
		guide_panel.offset_bottom = -38.0 - (build_bar.size.y + 4.0 if build_bar.visible else 0.0)
		guide_panel.offset_top = guide_panel.offset_bottom
		return
	guide_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	guide_panel.offset_left = -wide * 0.5
	guide_panel.offset_right = wide * 0.5
	guide_panel.grow_vertical = Control.GROW_DIRECTION_END
	guide_panel.offset_top = _under_board()
	if build_bar.visible and not UiStyle.compact:
		guide_panel.offset_top += build_bar.size.y + 2.0
	guide_panel.offset_bottom = guide_panel.offset_top


func _measure_screen() -> bool:
	var want := UiStyle.measure(Vector2(get_window().size))
	if want == canvas:
		return false
	canvas = want
	get_window().content_scale_size = want
	return true


## Turning the phone or resizing the browser lays everything out again.
func _on_screen_changed() -> void:
	if _measure_screen():
		_fit.call_deferred()


func _fit() -> void:
	var small := UiStyle.compact
	hud_bar.vertical = UiStyle.portrait
	for lbl in [hud_day_lbl, hud_cash_lbl, hud_rep_lbl, hud_love_lbl, hud_ai_lbl]:
		UiStyle.set_font(lbl, 12 if small else 14)
	interact_chip.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var side := 6.0 if small else 14.0

	quick_actions_v.offset_right = -side
	quick_actions_v.offset_left = -side - (UiStyle.screen().x - 12.0 if UiStyle.portrait else 296.0)
	quick_actions_v.offset_bottom = -36
	quick_actions_v.offset_top = -36 if small else -150
	quick_actions_v.grow_vertical = Control.GROW_DIRECTION_BEGIN
	toast_panel.set_anchors_preset(Control.PRESET_CENTER_TOP if small else Control.PRESET_CENTER_BOTTOM)
	var half := minf(300.0, UiStyle.screen().x * 0.5 - 6.0)
	toast_panel.offset_left = -half
	toast_panel.offset_right = half
	toast_panel.offset_top = (96.0 if UiStyle.portrait else 60.0) if small else -114.0
	toast_panel.offset_bottom = toast_panel.offset_top + 34.0
	toast_panel.grow_vertical = Control.GROW_DIRECTION_END if small else Control.GROW_DIRECTION_BEGIN
	build_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE if small else Control.PRESET_TOP_LEFT)
	build_bar.grow_vertical = Control.GROW_DIRECTION_BEGIN if small else Control.GROW_DIRECTION_END
	build_bar.offset_left = 6 if small else 280
	build_bar.offset_right = -6 if small else 1000
	build_bar.offset_top = -38 if small else 54
	build_bar.offset_bottom = -38 if small else 100
	receipt_card.custom_minimum_size = UiStyle.fit_size(Vector2(900, 0))
	for screen in [title_screen, office_pc, dialogue_box, pie_picker, stack_picker, pan_picker, stick_counter, hair_picker, booking_board, gym_picker, spotter, checkout_pos, ending_screen, source_sheet]:
		screen.fit()
	if shelf_modal.visible:
		shelf_modal.refresh()
	_fit_receipt()
	quick_actions_key = ""
	world.looking = false
	world.aim_camera()
	_rebuild_build_grid()
	_refresh_hud()


## The till slip and the report on the AIs side by side; on a narrow screen the report comes first.
func _fit_receipt() -> void:
	receipt_cols.vertical = UiStyle.portrait
	var inner := receipt_card.custom_minimum_size.x - 56.0
	var wide := inner if UiStyle.portrait else floorf((inner - 28.0) / 2.0)
	receipt_scroll.custom_minimum_size.y = 0
	receipt_body_lbl.custom_minimum_size.x = wide
	receipt_body_lbl.size = Vector2(wide, 0)
	if not receipt_ai.is_empty():
		AiPaper.fill(receipt_report, receipt_ai, receipt_week, wide)
	for i in range(3): # wrapped lines know their height only then
		await get_tree().process_frame
	var room := UiStyle.screen().y - (receipt_card.get_combined_minimum_size().y - receipt_scroll.get_combined_minimum_size().y) - 16.0
	receipt_scroll.custom_minimum_size.y = minf(receipt_cols.get_combined_minimum_size().y, maxf(80.0, room))


## On a phone the prompt is a button just above the other actions, unless one of those does the same.
func _place_chip() -> void:
	if UiStyle.compact:
		var top := quick_actions_v.get_combined_minimum_size().y
		interact_chip.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		interact_chip.offset_left = quick_actions_v.offset_left
		interact_chip.offset_right = quick_actions_v.offset_right
		interact_chip.offset_bottom = -36.0 - (top + 6.0 if top > 0.0 else 0.0)
		interact_chip.offset_top = interact_chip.offset_bottom - UiStyle.TOUCH_HEIGHT
	else:
		interact_chip.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
		interact_chip.offset_left = -210
		interact_chip.offset_right = 210
		interact_chip.offset_top = -70
		interact_chip.offset_bottom = -36
	var same := false
	if UiStyle.touch:
		for b in quick_actions_v.get_children():
			if Diner.on():
				same = same or (b is Button and world.last_prompt.ends_with(b.text))
			for word in ["상담", "망설이는", "계산대", "배송 박스"]:
				same = same or (b is Button and b.text.contains(word) and world.last_prompt.contains(word))
	interact_chip.visible = world.last_prompt != "" and not same and not title_screen.visible


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		GameState.save_game()
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_looked_away()


## Another window or tab: the keys are let go there, and the page may never come back.
func _looked_away() -> void:
	if world != null and world.player != null:
		world.player.let_go()
	if GameState.is_open:
		GameState.save_game()


func _listen_to_page() -> void:
	if not OS.has_feature("web"):
		return
	page_left = JavaScriptBridge.create_callback(func(_args): _looked_away())
	JavaScriptBridge.get_interface("window").addEventListener("blur", page_left)
	JavaScriptBridge.get_interface("document").addEventListener("visibilitychange", page_left)


func _unhandled_input(event: InputEvent) -> void:
	if source_sheet.visible and event.is_action_pressed("ui_cancel"):
		source_sheet.close()
		return
	if receipt_overlay.visible and not source_sheet.visible and event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_E, KEY_SPACE, KEY_ENTER, KEY_ESCAPE] and Time.get_ticks_msec() > receipt_from + 600: # not with a key meant for the shop
			get_viewport().set_input_as_handled()
			receipt_next_btn.pressed.emit()
		return
	if title_screen.visible or receipt_overlay.visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			if office_pc.visible:
				office_pc.close_modal()
			elif shelf_modal.visible:
				shelf_modal.visible = false
			elif checkout_pos.visible:
				checkout_pos.close_modal()
			elif GameState.build_mode != "none":
				GameState.set_build_mode("none")
		elif event.keycode == KEY_B and not GameState.is_open and not office_pc.visible and not checkout_pos.visible and not shelf_modal.visible and not dialogue_box.visible and not pie_picker.visible and not stack_picker.visible and not pan_picker.visible and not stick_counter.visible and not hair_picker.visible and not booking_board.visible and not gym_picker.visible and not spotter.visible:
			GameState.set_build_mode("move" if GameState.build_mode == "none" else "none")
		elif (event.keycode == KEY_TAB or event.keycode == KEY_P) and not checkout_pos.visible and not shelf_modal.visible and not dialogue_box.visible and not pie_picker.visible and not stack_picker.visible and not pan_picker.visible and not stick_counter.visible and not hair_picker.visible and not booking_board.visible and not gym_picker.visible and not spotter.visible:
			if office_pc.visible:
				office_pc.close_modal()
			elif world.pc_available():
				world.walk_and_do("pc")


func _build_hud() -> void:
	hud_container = Control.new()
	hud_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_container.visible = false
	ui_root.add_child(hud_container)

	# Loose plates over the street: status on the left, tools on the right
	var bar := BoxContainer.new()
	hud_bar = bar
	bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	bar.offset_left = 8
	bar.offset_right = -8
	bar.offset_top = 8
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_constant_override("separation", 5)
	hud_container.add_child(bar)
	var h: Container = HFlowContainer.new()
	hud_status = h
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("h_separation", 3 if UiStyle.compact else 5)
	h.add_theme_constant_override("v_separation", 5)
	bar.add_child(h)

	var cream := Color("#fff3d6")
	var ink := Color("#3a2430")
	hud_day_lbl = UiStyle.add_plate(h, "sun", cream, ink, ink)
	hud_weather_icon = hud_day_lbl.get_parent().get_child(0)
	hud_cash_lbl = UiStyle.add_plate(h, "coin", cream, ink, ink)
	hud_rep_lbl = UiStyle.add_plate(h, "star", cream, ink, ink)
	hud_love_lbl = UiStyle.add_plate(h, "heart", cream, ink, ink)
	hud_ai_lbl = UiStyle.add_plate(h, "antenna", Color("#d8f1fb"), Color("#1d4f7a"), ink)

	h = HBoxContainer.new()
	h.size_flags_horizontal = Control.SIZE_SHRINK_END
	h.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", 5)
	bar.add_child(h)

	btn_build = _hud_button(h, "hammer", "가구 배치 (B)", cream, ink)
	btn_build.pressed.connect(func(): GameState.set_build_mode("move" if GameState.build_mode == "none" else "none"))
	btn_pc = _hud_button(h, "pc", "사무실 PC (Tab)", cream, ink)
	btn_pc.pressed.connect(func(): world.walk_and_do("pc"))
	btn_speed = _hud_button(h, "speed", "게임 속도", cream, ink)
	btn_speed.pressed.connect(func():
		GameState.sim_speed = 2 if GameState.sim_speed == 1 else (3 if GameState.sim_speed == 2 else 1)
		_refresh_hud()
	)
	btn_mute = _hud_button(h, "sound", "소리 크기", cream, ink)
	btn_mute.pressed.connect(func(): sound_box.toggle_under(btn_mute))
	sound_box = SoundBox.new()
	sound_box.changed.connect(func(): UiStyle.set_icon(btn_mute, "mute" if SoundFx.muted else "sound"))
	var home_b := _hud_button(h, "home", "저장하고 처음 화면으로", cream, ink)
	home_b.pressed.connect(func():
		GameState.save_game()
		title_screen.show_title()
	)
	btn_open_close = _hud_button(h, "door", "", Color("#e8743b"), Color.WHITE)
	btn_open_close.pressed.connect(func():
		if GameState.is_open:
			GameState.request_close()
		else:
			world.walk_and_do("door")
	)

	# Build Mode Floating Bar
	build_bar = PanelContainer.new()
	build_bar.add_theme_stylebox_override("panel", UiStyle.make_panel(Color(0.11, 0.09, 0.08, 0.94), Color("#f59e0b"), 14, 2, 8))
	build_bar.visible = false
	hud_container.add_child(build_bar)
	var bbh := HFlowContainer.new()
	bbh.add_theme_constant_override("h_separation", 8)
	bbh.add_theme_constant_override("v_separation", 6)
	build_bar.add_child(bbh)
	var b_m := Button.new()
	b_m.text = "위치 이동"
	UiStyle.style_button(b_m, Color("#d96b43"), Color.WHITE, Color.TRANSPARENT, 12)
	b_m.pressed.connect(func(): GameState.set_build_mode("move"))
	bbh.add_child(b_m)
	var b_t := Button.new()
	b_t.text = UiStyle.keys("돌리기 [R]")
	UiStyle.style_button(b_t, Color("#0284c7"), Color.WHITE, Color.TRANSPARENT, 12)
	b_t.pressed.connect(func(): build_overlay.turn())
	bbh.add_child(b_t)
	btn_put = Button.new()
	btn_put.text = "여기에 놓기"
	UiStyle.style_button(btn_put, Color("#16a34a"), Color.WHITE, Color.TRANSPARENT, 12)
	btn_put.pressed.connect(func(): build_overlay.put_down())
	bbh.add_child(btn_put)
	var b_r := Button.new()
	b_r.text = "철거"
	UiStyle.style_button(b_r, Color("#44403c"), Color.WHITE, Color.TRANSPARENT, 12)
	btn_remove = b_r
	b_r.pressed.connect(func(): GameState.set_build_mode("remove"))
	bbh.add_child(b_r)
	var b_done := Button.new()
	b_done.text = UiStyle.keys("완료 [ESC]")
	UiStyle.style_button(b_done, Color("#16a34a"), Color.WHITE, Color.TRANSPARENT, 12)
	b_done.pressed.connect(func(): GameState.set_build_mode("none"))
	bbh.add_child(b_done)
	btn_skip = Button.new()
	btn_skip.text = "알아서 놓아 주세요"
	UiStyle.style_button(btn_skip, Color("#44403c"), Color.WHITE, Color.TRANSPARENT, 12)
	btn_skip.pressed.connect(func(): Diner.here.skip_setup())
	bbh.add_child(btn_skip)
	build_buttons = [b_m, b_done]
	build_bar_hint = Label.new()
	build_bar_hint.text = "옮길 매대를 클릭한 뒤 빈 초록 타일을 클릭하세요!"
	build_bar_hint.add_theme_color_override("font_color", Color("#fef3c7"))
	UiStyle.set_font(build_bar_hint, 12)
	bbh.add_child(build_bar_hint)

	# Bottom-Center Contextual [E] Prompt Chip
	interact_chip = PanelContainer.new()
	interact_chip.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	interact_chip.offset_left = -210
	interact_chip.offset_right = 210
	interact_chip.offset_top = -70
	interact_chip.offset_bottom = -36
	interact_chip.add_theme_stylebox_override("panel", UiStyle.make_panel(Color("#3a2430"), Color("#f7c53b"), 4, 2, 6))
	interact_chip.visible = false
	interact_lbl = Label.new()
	interact_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	interact_lbl.add_theme_color_override("font_color", Color("#f8fafc"))
	UiStyle.set_font(interact_lbl, 13)
	interact_chip.add_child(interact_lbl)
	interact_chip.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and world.active_interact_callable.is_valid():
			interact_chip.accept_event()
			world.active_interact_callable.call()
	)
	hud_container.add_child(interact_chip)

	# Bottom-Right Quick Action Stack (Box Pickup/Stock, Customer Consult, Barcode POS)
	guide_panel = PanelContainer.new()
	guide_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	guide_panel.visible = false
	guide_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	guide_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	guide_panel.add_theme_stylebox_override("panel", UiStyle.make_panel(Color("#fff3d6"), Color("#3a2430"), 6, 3, 6))
	hud_container.add_child(guide_panel)
	var gv := VBoxContainer.new()
	gv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gv.add_theme_constant_override("separation", 4)
	guide_panel.add_child(gv)
	var gh := HBoxContainer.new()
	gh.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gh.alignment = BoxContainer.ALIGNMENT_CENTER
	gh.add_theme_constant_override("separation", 2)
	gv.add_child(gh)
	guide_row = gh
	guide_lbl = Label.new()
	guide_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	guide_lbl.add_theme_color_override("font_color", Color("#3a2430"))
	UiStyle.set_font(guide_lbl, 13)
	gv.add_child(guide_lbl)

	quick_actions_v = VBoxContainer.new()
	quick_actions_v.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	quick_actions_v.offset_left = -310
	quick_actions_v.offset_right = -14
	quick_actions_v.offset_top = -150
	quick_actions_v.offset_bottom = -36
	quick_actions_v.alignment = BoxContainer.ALIGNMENT_END
	quick_actions_v.add_theme_constant_override("separation", 6)
	hud_container.add_child(quick_actions_v)
	quick_actions_v.child_entered_tree.connect(func(b): b.pressed.connect(func():
		world.button_at = get_viewport().get_mouse_position()
		world.button_until = Time.get_ticks_msec() + 450
	))

	# Bottom-Left Live Shop Feed / Controls Hint
	feed_panel = PanelContainer.new()
	feed_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	feed_panel.offset_left = 8
	feed_panel.offset_right = 332
	feed_panel.offset_top = -72
	feed_panel.offset_bottom = -38
	feed_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	feed_panel.add_theme_stylebox_override("panel", UiStyle.make_panel(Color("#fff3d6"), Color("#3a2430"), 4, 2, 8))
	feed_lbl = Label.new()
	feed_lbl.text = "[WASD/클릭] 이동   [E] 행동   [B] 가구 배치"
	feed_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	feed_lbl.add_theme_color_override("font_color", Color("#3a2430"))
	UiStyle.set_font(feed_lbl, 12)
	feed_panel.add_child(feed_lbl)
	hud_container.add_child(feed_panel)

	# GenRank attribution, always on screen
	ticker_lbl = UiStyle.add_plate(hud_container, "", Color("#3a2430"), Color("#8fd7f2"), Color("#3a2430"), 11)
	var ticker := ticker_lbl.get_parent().get_parent() as Control
	ticker.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	ticker.offset_left = 8
	ticker.offset_top = -32
	ticker.offset_bottom = -6
	ticker_lbl.text = "출처 GenRank.com"

	# Toast Notification Pill (positioned cleanly at bottom-center above [E] prompt, never covering GenRank billboard!)
	toast_panel = PanelContainer.new()
	toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	toast_panel.offset_left = -300
	toast_panel.offset_right = 300
	toast_panel.offset_top = -114
	toast_panel.offset_bottom = -80
	toast_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN # two lines must not cover the prompt below
	toast_panel.add_theme_stylebox_override("panel", UiStyle.make_panel(Color("#fffdf0"), Color("#e8743b"), 4, 3, 8))
	toast_panel.visible = false
	toast_lbl = Label.new()
	toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	toast_lbl.add_theme_color_override("font_color", Color("#3a2430"))
	UiStyle.set_font(toast_lbl, 13)
	toast_panel.add_child(toast_lbl)
	hud_container.add_child(toast_panel)


func _hud_button(parent: Node, icon_name: String, tip: String, bg: Color, fg: Color) -> Button:
	var b := Button.new()
	b.tooltip_text = tip
	b.focus_mode = Control.FOCUS_NONE
	UiStyle.style_button(b, bg, fg, Color("#3a2430"), 14)
	UiStyle.set_icon(b, icon_name)
	parent.add_child(b)
	return b


func _build_grid_overlay() -> void:
	build_overlay = BuildOverlay.new()
	build_overlay.world = world
	ui_layer.add_child(build_overlay)
	ui_layer.move_child(build_overlay, 0) # the bar and buttons stay on top of it


func _rebuild_build_grid() -> void:
	var active := (not GameState.is_open) and (GameState.build_mode != "none") and not GameState.data.is_empty()
	build_bar.visible = active
	btn_remove.visible = not Diner.on() or Diner.here.setup_step() == "" # nothing of the opening gift can be sold
	btn_skip.visible = active and Diner.on() and Diner.here.unpacking()
	for b in build_buttons:
		b.visible = not btn_skip.visible
	build_overlay.visible = active
	feed_panel.visible = not active and not UiStyle.compact
	btn_put.visible = UiStyle.touch and not GameState.get_build_held().is_empty()
	if not active:
		return
	if not GameState.get_build_held().is_empty():
		build_bar_hint.text = "손가락으로 끌어 자리를 잡으세요" if UiStyle.touch else "놓을 자리를 클릭하세요. 돌리기는 [R]"
	elif GameState.build_mode == "move":
		build_bar_hint.text = "옮기거나 돌릴 가구를 고르세요"
	else:
		build_bar_hint.text = UiStyle.keys("철거할 가구를 클릭하세요")


func _build_modals() -> void:
	office_pc = OfficePcModal.new()
	ui_root.add_child(office_pc)

	dialogue_box = DialogueBox.new()
	ui_root.add_child(dialogue_box)
	pie_picker = PiePicker.new()
	ui_root.add_child(pie_picker)
	stack_picker = StackPicker.new()
	ui_root.add_child(stack_picker)
	pan_picker = PanPicker.new()
	ui_root.add_child(pan_picker)
	stick_counter = StickCounter.new()
	ui_root.add_child(stick_counter)
	hair_picker = HairPicker.new()
	ui_root.add_child(hair_picker)
	booking_board = BookingBoard.new()
	ui_root.add_child(booking_board)
	gym_picker = GymPicker.new()
	ui_root.add_child(gym_picker)
	spotter = Spotter.new()
	ui_root.add_child(spotter)

	checkout_pos = CheckoutPosModal.new()
	ui_root.add_child(checkout_pos)

	shelf_modal = ShelfModal.new()
	ui_root.add_child(shelf_modal)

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
	receipt_card = card
	card.add_theme_stylebox_override("panel", UiStyle.make_panel(Color("#fffef9"), Color("#7c5832"), 18, 3, 20))
	rc.add_child(card)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 12)
	card.add_child(rv)
	var r_title := Label.new()
	r_title.text = "오늘 영업을 마쳤어요"
	r_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	r_title.add_theme_color_override("font_color", Color("#1c1917"))
	UiStyle.set_font(r_title, 19)
	rv.add_child(r_title)

	receipt_body_lbl = Label.new()
	receipt_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	receipt_body_lbl.add_theme_color_override("font_color", Color("#292524"))
	UiStyle.set_font(receipt_body_lbl, 13)
	receipt_scroll = ScrollContainer.new()
	receipt_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	receipt_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	receipt_body_lbl.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	receipt_cols = BoxContainer.new()
	receipt_cols.add_theme_constant_override("separation", 28)
	receipt_scroll.add_child(receipt_cols)
	receipt_cols.add_child(receipt_body_lbl)
	receipt_report = VBoxContainer.new()
	receipt_report.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	receipt_cols.add_child(receipt_report)
	rv.add_child(receipt_scroll)

	receipt_next_btn = Button.new()
	receipt_next_btn.text = "다음 영업일 출근하기 →"
	UiStyle.style_button(receipt_next_btn, Color("#d96b43"), Color.WHITE, Color("#b8522d"), 14)
	receipt_next_btn.pressed.connect(func():
		receipt_overlay.visible = false
		GameState.modal_paused = false
		SoundFx.play_click()
		_refresh_hud()
		if GameState.ending_waits():
			ending_screen.play(world)
		else:
			_to_the_morning()
	)
	var more := HFlowContainer.new()
	more.add_theme_constant_override("h_separation", 8)
	more.add_theme_constant_override("v_separation", 8)
	rv.add_child(more)
	var go := func(words: String, act: Callable) -> Button:
		var b := Button.new()
		b.text = words
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UiStyle.style_button(b, Color("#f6f1e7"), Color("#1c1917"), Color("#7c5832"), 13)
		b.pressed.connect(func():
			SoundFx.play_click()
			act.call()
		)
		more.add_child(b)
		return b
	receipt_menu_btn = go.call("내일의 메뉴 바꾸기", func(): _from_receipt("menu" if Diner.on() else "order"))
	receipt_news_btn = go.call("상권 소식 보기", func(): _from_receipt("market"))
	go.call("AI들의 실제 답 보기", func(): source_sheet.open(str(GameState.data["sector_id"]), receipt_week))
	rv.add_child(receipt_next_btn)
	receipt_shield = Control.new()
	receipt_shield.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	receipt_shield.mouse_filter = Control.MOUSE_FILTER_STOP
	receipt_overlay.add_child(receipt_shield)
	ui_root.add_child(receipt_overlay)

	ending_screen = EndingScreen.new()
	ui_root.add_child(ending_screen)
	ending_screen.carried_on.connect(func():
		world.end_last_night()
		GameState.carry_on()
		_to_the_morning()
	)
	ending_screen.try_again.connect(func():
		world.end_last_night()
		GameState.try_last_day_again()
	)
	ending_screen.new_shop.connect(func():
		world.end_last_night()
		title_screen.show_title()
		title_screen.show_deed()
	)


func _to_the_morning() -> void:
	if Diner.on():
		if Diner.here.kept()["evening"]:
			office_pc.open_modal(Diner.here.words.get("evening", "food") if Diner.here.hq().is_empty() else "hq")
	elif GameState.data.get("just_grown", false):
		GameState.data.erase("just_grown")
		GameState.save_game()
		world.celebrate_growth()


func _build_title_overlay() -> void:
	title_screen = TitleScreen.new()
	title_screen.start_new_shop_requested.connect(func(sid: String, sname: String, stype: String, use_t: bool):
		_use_world(sid)
		GameState.start_new_shop(sid, sname, stype, use_t)
		title_screen.visible = false
		hud_container.visible = true
		if Diner.on():
			Diner.here.practice = false
			Diner.here.begin_setup()
	)
	title_screen.continue_shop_requested.connect(func():
		_use_world(GameState.saved_sector())
		if GameState.load_game():
			title_screen.visible = false
			hud_container.visible = true
			if GameState.ending_waits(): # the game was left before the choice was made
				ending_screen.show_card()
	)
	ui_root.add_child(sound_box)
	ui_root.add_child(title_screen)
	title_screen.sources_requested.connect(func(): source_sheet.open())
	source_sheet = SourceSheet.new() # above the title too
	ui_root.add_child(source_sheet)
	if OS.has_feature("web"):
		var asked := str(JavaScriptBridge.eval("new URLSearchParams(location.search).get('shop') || ''", true))
		if asked != GameState.saved_sector() or title_screen.saved_shop() == "": # the page was loaded again: go on with that shop
			title_screen.open_deed_for(asked)
			if not GameState.has_save() and asked == title_screen.selected_sector_id and str(JavaScriptBridge.eval("new URLSearchParams(location.search).get('start') || ''", true)) != "":
				_start_from_the_page.call_deferred(str(JavaScriptBridge.eval("new URLSearchParams(location.search).get('start')", true)) == "news")


## "Try ordering by this ranking" on the page: no contract to fill in, the order list is already open.
## From the street's news the shop opens in the newest week, the one the page just told about; the shop itself comes first.
## Only when nothing is saved, so a shop is never replaced unasked.
func _start_from_the_page(with_news: bool = false) -> void:
	title_screen._sign()
	if with_news:
		GameState.begin_in_newest_week()
		GameState.toast_emitted.emit("방금 본 상권 소식의 순위로 시작해요. 소식은 가게 컴퓨터에서 다시 볼 수 있어요.")
	elif not Diner.on():
		office_pc.open_modal("order")


func _run_title_capture(out_dir: String) -> void:
	await get_tree().process_frame
	await get_tree().create_timer(0.4).timeout
	await _save_shot(out_dir.path_join("godot_title_screen.png"))
	title_screen.show_deed()
	await get_tree().create_timer(0.3).timeout
	await _save_shot(out_dir.path_join("godot_new_shop_deed.png"))
	get_tree().quit(0)


func _refresh_hud() -> void:
	if GameState.data.is_empty():
		return
	var clock_str := "준비" if UiStyle.portrait else "개장 준비"
	if GameState.is_open:
		var h := int(floor(clampf(GameState.clock_hour, 0.0, 21.99)))
		var m := 0 if (GameState.clock_hour - float(h)) < 0.5 else 30
		clock_str = "%02d:%02d" % [h, m]
	hud_weather_icon.texture = PixelArt.get_icon("rain" if GameState.data["weather"] == "rainy" else "sun")
	hud_day_lbl.text = "%d일차  %s" % [int(GameState.data["day"]), clock_str]
	hud_cash_lbl.text = "₩%s" % GameState.format_won(int(GameState.data["cash"]))
	hud_rep_lbl.text = "%.1f" % float(GameState.data["reputation"])
	hud_ai_lbl.text = ("%d" if UiStyle.compact else "AI 노출 %d") % int(GameState.data["ai_visibility_meter"])
	hud_ai_lbl.get_parent().get_parent().visible = not UiStyle.compact and not Diner.on() # phones show it in the market tab
	hud_love_lbl.text = ("%d" if UiStyle.compact else "단골 %d명") % GameState.regular_count()

	btn_build.visible = not GameState.is_open
	btn_pc.visible = world.pc_available()
	btn_open_close.text = "영업 마감" if GameState.is_open else "영업 시작"
	btn_speed.text = "%dx" % GameState.sim_speed

	# Bottom-left feed
	if GameState.is_open and not GameState.live_logs.is_empty():
		feed_lbl.text = "%s | 판매 %d건 (+₩%s)\n%s" % [
			clock_str,
			int(Diner.here.tally["sold"]) if Diner.on() else GameState.day_sold_count,
			GameState.format_won(int(Diner.here.tally["revenue"]) if Diner.on() else GameState.day_revenue),
			"\n".join(GameState.live_logs.slice(0, 2)),
		]
	else:
		feed_lbl.text = "[WASD/클릭] 이동   [E] 행동   [B] 가구 배치"

	# Bottom ticker
	ticker_lbl.text = "출처 GenRank.com  %s 주차 (%s)" % [
		GameState.data["active_edition_week"],
		GameState.data_label(),
	]

	if Diner.on():
		_diner_actions()
		return

	# Quick Action Buttons (bottom-right). Rebuilt only when they change: this runs every frame while open,
	# and a button replaced between press and release never fires.
	var qa_key := str([
		GameState.is_open, GameState.build_mode, GameState.carrying_box_id, GameState.waiting_boxes().size(),
		GameState.consult_ready, GameState.active_consult.is_empty(), GameState.checkout_queue.size(),
		world.deciding_shopper() != null,
	])
	if qa_key == quick_actions_key:
		return
	_after_actions.call_deferred()
	quick_actions_key = qa_key
	for ch in quick_actions_v.get_children():
		ch.queue_free()

	if not GameState.is_open and GameState.build_mode == "none":
		if GameState.carrying_box_id != "":
			var b_st := Button.new()
			b_st.text = "들고 있는 박스 선반에 진열하기 [E]"
			UiStyle.style_button(b_st, Color("#16a34a"), Color.WHITE, Color("#15803d"), 13)
			b_st.pressed.connect(func(): world.walk_and_do("shelf"))
			quick_actions_v.add_child(b_st)
		elif not GameState.waiting_boxes().is_empty():
			var b_pk := Button.new()
			b_pk.text = "배송 박스 들기 (%d개) [E]" % GameState.waiting_boxes().size()
			UiStyle.style_button(b_pk, Color("#d97706"), Color.WHITE, Color("#b45309"), 13)
			b_pk.pressed.connect(func(): world.walk_and_do("box"))
			quick_actions_v.add_child(b_pk)

	if GameState.is_open:
		if GameState.consult_ready and GameState.active_consult.is_empty():
			var b_cn := Button.new()
			b_cn.text = "손님 상담 응대하기! [E]"
			UiStyle.style_button(b_cn, Color("#0284c7"), Color.WHITE, Color("#0369a1"), 13)
			b_cn.pressed.connect(func(): world.walk_and_do("consult"))
			quick_actions_v.add_child(b_cn)
		if world.deciding_shopper() != null:
			var b_ad := Button.new()
			b_ad.text = "망설이는 손님에게 가기"
			UiStyle.style_button(b_ad, Color("#d97706"), Color.WHITE, Color("#b45309"), 13)
			b_ad.pressed.connect(func(): world.walk_and_do("advise"))
			quick_actions_v.add_child(b_ad)
		if not GameState.checkout_queue.is_empty() and not GameState.has_cashier():
			var b_pos := Button.new()
			b_pos.text = "바코드 계산대 열기 (%d명 대기)" % GameState.checkout_queue.size()
			UiStyle.style_button(b_pos, Color("#16a34a"), Color.WHITE, Color("#15803d"), 13)
			b_pos.pressed.connect(func(): world.walk_and_do("counter"))
			quick_actions_v.add_child(b_pos)


const TASK_COLORS := {"lift": "#b8373f", "order": "#0284c7", "pay": "#16a34a", "serve": "#16a34a", "take": "#16a34a", "clear": "#8f5230"}

## The restaurant's next jobs as buttons, each one walks the shopkeeper there.
func _diner_actions() -> void:
	var jobs: Array = []
	if GameState.build_mode == "none" and GameState.is_open:
		jobs = world.actions()
	var key := str([GameState.is_open, GameState.build_mode, jobs.map(func(t): return [t["id"], t["at"], t["label"]]), Diner.here.runs_short(), Diner.here.short_of_hands(), Diner.here.setup_step()])
	if key == quick_actions_key:
		return
	quick_actions_key = key
	for ch in quick_actions_v.get_children():
		ch.queue_free()
	var setup := Diner.here.setup_step()
	if setup != "" and not GameState.is_open:
		if GameState.build_mode == "none":
			jobs = [{"id": setup, "label": {"put": "상자 풀고 놓기", "practice": "옆 가게 사장님 맞이하기", "pc": "발주 PC 켜기", "door": "가게 문 열기"}[setup]}]
			if setup in ["put", "practice"]:
				jobs.append({"id": "skip", "label": "알아서 놓아 주세요"})
	elif not GameState.is_open and GameState.build_mode == "none":
		if Diner.here.runs_short() != "":
			jobs.append({"id": "fridge", "label": Diner.here.runs_short()})
		if Diner.here.short_of_hands():
			jobs.append({"id": "help", "label": "일손이 모자라요. 직원 구하러 가기"})
	for t in jobs:
		var b := Button.new()
		b.text = t["label"]
		UiStyle.style_button(b, Color(TASK_COLORS.get(t["id"], "#d97706")), Color.WHITE, Color(TASK_COLORS.get(t["id"], "#d97706")).darkened(0.25), 13)
		b.pressed.connect(func():
			if t["id"] in ["fridge", "pc", "door", "help"]:
				world.walk_and_do(t["id"])
			elif t["id"] == "put":
				Diner.here.next_box()
			elif t["id"] == "practice":
				GameState.open_business_day()
			elif t["id"] == "skip":
				Diner.here.skip_setup()
			else:
				world.do_task(t)
		)
		quick_actions_v.add_child(b)


## The shopkeeper stays in sight under the buttons.
func _see_through_actions() -> void:
	var box := quick_actions_v.get_global_rect()
	var at: Vector2 = world.player.get_global_transform_with_canvas().origin if world.player != null else Vector2.INF
	var on_top := false
	for b in quick_actions_v.get_children():
		on_top = on_top or b.get_global_rect().grow(4).intersects(Rect2(at + Vector2(-24, -70), Vector2(48, 74)))
	on_top = on_top and not box.has_point(get_viewport().get_mouse_position())
	quick_actions_v.modulate.a = move_toward(quick_actions_v.modulate.a, 0.45 if on_top else 1.0, 0.08)


func _after_actions() -> void:
	for b in quick_actions_v.get_children():
		if b is Button:
			b.text = UiStyle.keys(b.text)


func _on_nearby_prompt_changed(prompt: String) -> void:
	interact_lbl.text = UiStyle.keys(prompt)
	_place_chip()


func _show_toast(msg: String) -> void:
	toast_lbl.text = UiStyle.keys(msg)
	if UiStyle.compact:
		toast_panel.offset_top = _under_board() + (guide_panel.size.y + 4.0 if guide_panel.visible and UiStyle.portrait else 0.0)
		toast_panel.offset_bottom = toast_panel.offset_top + 34.0
	toast_panel.visible = true
	toast_timer = 3.2


func _show_receipt(receipt: Dictionary) -> void:
	receipt_week = str(receipt["edition_week"])
	receipt_ai = receipt.get("ai_report", {})
	receipt_report.visible = not receipt_ai.is_empty()
	receipt_menu_btn.text = Diner.here.reword("내일의 메뉴 바꾸기") if Diner.on() else "상품 발주하기"
	receipt_menu_btn.visible = not GameState.ending_waits()
	receipt_news_btn.visible = not GameState.ending_waits()
	receipt_overlay.visible = true
	receipt_from = Time.get_ticks_msec()
	receipt_shield.visible = true
	get_tree().create_timer(0.6).timeout.connect(func(): receipt_shield.visible = false)
	GameState.modal_paused = true
	if Diner.on():
		var out := ["%d일차 영업 마감 (GenRank %s 주차)" % [int(receipt["day"]), receipt["edition_week"]], "-".repeat(30 if UiStyle.portrait else 40)]
		out.append_array(Diner.here.receipt_lines(receipt))
		if not receipt["news"].is_empty():
			out.append("-".repeat(30 if UiStyle.portrait else 40))
			out.append_array(receipt["news"])
		receipt_body_lbl.text = "\n".join(out)
		receipt_next_btn.text = _after_receipt(Diner.here.words.get("next", "내일 쓸 재료 주문하기") if Diner.here.hq().is_empty() else "본사 소식 보기")
		_fit_receipt.call_deferred()
		return
	var lines := [
		"%d일차 영업 마감 (GenRank %s 주차)" % [int(receipt["day"]), receipt["edition_week"]],
		"-".repeat(30 if UiStyle.portrait else 40),
		"방문객 / 실제 판매: %d명 방문 → %d건 판매" % [int(receipt["visitors"]), int(receipt["sold_count"])],
		"판매 구성: AI 유입 %d건  ·  단골·로컬 %d건" % [int(receipt["ai_sales"]), int(receipt["organic_sales"])],
		"매출 합계: +₩%s" % GameState.format_won(int(receipt["gross_revenue"])),
		"팔린 상품 원가: -₩%s" % GameState.format_won(int(receipt.get("goods_cost", 0))),
		"임대료 + 인건비: -₩%s" % GameState.format_won(int(receipt["rent_cost"]) + int(receipt["staff_cost"])),
		"오늘 순이익: %s₩%s" % ["+" if int(receipt["net_profit"]) >= 0 else "-", GameState.format_won(absi(int(receipt["net_profit"])))],
		"마감 잔액: ₩%s" % GameState.format_won(int(receipt["ending_cash"])),
		"-".repeat(30 if UiStyle.portrait else 40),
		"%d일차 시장: GenRank %s 주차" % [int(GameState.data["day"]), GameState.data["active_edition_week"]],
	]
	lines.append_array(receipt.get("news", []))
	if int(receipt.get("lost_to_rival", 0)) > 0:
		lines.insert(3, "옆 가게로 간 손님: %d명 (옆 가게가 더 쌌습니다)" % int(receipt["lost_to_rival"]))
	if int(receipt.get("lost_to_price", 0)) > 0:
		lines.insert(3, "비싸서 그냥 나간 손님: %d명" % int(receipt["lost_to_price"]))
	if int(receipt.get("lost_to_budget", 0)) > 0:
		lines.insert(3, "예산이 모자라서 나간 손님: %d명" % int(receipt["lost_to_budget"]))
	if int(receipt.get("lost_to_wait", 0)) > 0:
		lines.insert(3, "계산을 기다리다 나간 손님: %d명" % int(receipt["lost_to_wait"]))
	receipt_body_lbl.text = "\n".join(lines)
	receipt_next_btn.text = _after_receipt("%d일차 출근하기" % int(GameState.data["day"]))
	_fit_receipt.call_deferred()


## Straight from the report to what can be done about it.
func _from_receipt(tab: String) -> void:
	receipt_overlay.visible = false
	GameState.modal_paused = false
	_refresh_hud()
	_to_the_morning()
	office_pc.open_modal(tab)


func _after_receipt(usual: String) -> String:
	if not GameState.ending_waits():
		return usual
	return "가게 불 끄기" if GameState.is_closed_down() else "일주일을 돌아보기"


## Live GUI Automated Playtest & Viewport Screenshot Capture Driver
func _run_live_playtest_capture(out_dir: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame

	# 1. Start fresh Electronics shop in TEST mode
	GameState.start_new_shop("electronics", "쾁쾁 전자 테스트점", "independent", true)
	title_screen.visible = false
	hud_container.visible = true
	await get_tree().create_timer(0.25).timeout

	var day1_top_init := GameState.get_top_trend_item()
	var day1_week_init := str(GameState.data["active_edition_week"])

	# 2. Move shelf sh-1 from (0,0) -> (4,1) via Build Mode!
	GameState.set_build_mode("move")
	GameState.handle_floor_tile_click(3, 1)
	GameState.handle_floor_tile_click(23, 4)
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
		"day2_sh1_pos": [int(sh1_day2.get("tx", -1)), int(sh1_day2.get("ty", -1))],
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
