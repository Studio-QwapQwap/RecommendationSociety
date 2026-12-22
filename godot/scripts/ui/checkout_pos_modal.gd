extends Control
class_name CheckoutPosModal
## Supermarket Simulator Style Manual Barcode Scanner & Cash/Card Checkout POS
## Immediately decrements stock by 1 and increments cash balance on completion!

signal closed

var header_lbl: Label
var modal: PanelContainer
var body: BoxContainer
var customer_lbl: Label
var item_panel: PanelContainer
var item_lbl: Label
var customer_pic: TextureRect
var item_pic: TextureRect
var scan_btn: Button
var lcd_lbl: Label
var pay_box: VBoxContainer

var scanned: bool = false
var is_cash: bool = true
var tendered_cash: int = 0
var required_change: int = 0
var given_change: int = 0
var current_head: Dictionary = {}


func _ready() -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var dimmer := ColorRect.new()
	dimmer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dimmer.color = Color(0.06, 0.09, 0.16, 0.62)
	add_child(dimmer)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	modal = PanelContainer.new()
	modal.add_theme_stylebox_override("panel", UiStyle.make_panel(Color("#fff3d6"), Color("#3a2430"), 18, 4, 0))
	center.add_child(modal)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	modal.add_child(v)

	# POS Dark Header
	var hdr := PanelContainer.new()
	hdr.add_theme_stylebox_override("panel", UiStyle.make_panel(Color("#3a2430"), Color("#3a2430"), 0, 0, 4 if UiStyle.compact else 10))
	v.add_child(hdr)
	var hh := HBoxContainer.new()
	hdr.add_child(hh)
	header_lbl = Label.new()
	header_lbl.text = "계산대 바코드 스캐너"
	header_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_lbl.add_theme_color_override("font_color", Color("#4ade80"))
	UiStyle.set_font(header_lbl, 14)
	hh.add_child(header_lbl)

	var close_b := Button.new()
	close_b.text = UiStyle.keys("닫기 [ESC]")
	UiStyle.style_button(close_b, Color("#6b4a3f"), Color.WHITE, Color("#2a1922"), 12)
	close_b.pressed.connect(close_modal)
	hh.add_child(close_b)

	# Body
	var body_m := MarginContainer.new()
	body_m.add_theme_constant_override("margin_left", 16)
	body_m.add_theme_constant_override("margin_right", 16)
	body_m.add_theme_constant_override("margin_top", 14)
	body_m.add_theme_constant_override("margin_bottom", 14)
	v.add_child(body_m)

	# Goods on one side, till on the other when the screen is too low to stack them
	body = BoxContainer.new()
	body.vertical = true
	body.add_theme_constant_override("separation", 12)
	body_m.add_child(body)
	var bv := VBoxContainer.new()
	bv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bv.add_theme_constant_override("separation", 12)
	body.add_child(bv)
	var till := VBoxContainer.new()
	till.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	till.add_theme_constant_override("separation", 12)
	body.add_child(till)

	customer_lbl = Label.new()
	customer_lbl.add_theme_color_override("font_color", Color("#1c1917"))
	UiStyle.set_font(customer_lbl, 14)
	var who := HBoxContainer.new()
	who.add_theme_constant_override("separation", 10)
	customer_pic = UiStyle.make_picture(null, 2)
	who.add_child(customer_pic)
	who.add_child(customer_lbl)
	bv.add_child(who)

	item_panel = PanelContainer.new()
	item_lbl = Label.new()
	item_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	item_lbl.add_theme_color_override("font_color", Color("#1c1917"))
	UiStyle.set_font(item_lbl, 14)
	item_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var goods := HBoxContainer.new()
	goods.add_theme_constant_override("separation", 12)
	item_pic = UiStyle.make_picture(null, 4)
	goods.add_child(item_pic)
	goods.add_child(item_lbl)
	item_panel.add_child(goods)
	bv.add_child(item_panel)

	scan_btn = Button.new()
	scan_btn.text = UiStyle.keys("바코드 스캔하기 (클릭 또는 Space)")
	scan_btn.pressed.connect(do_scan)
	bv.add_child(scan_btn)

	# LCD Screen
	var lcd_panel := PanelContainer.new()
	lcd_panel.add_theme_stylebox_override("panel", UiStyle.make_panel(Color("#3a2430"), Color("#6b4a3f"), 10, 2, 10))
	lcd_lbl = Label.new()
	lcd_lbl.add_theme_color_override("font_color", Color("#4ade80"))
	UiStyle.set_font(lcd_lbl, 13)
	lcd_panel.add_child(lcd_lbl)
	till.add_child(lcd_panel)

	pay_box = VBoxContainer.new()
	pay_box.add_theme_constant_override("separation", 8)
	till.add_child(pay_box)
	fit()


func fit() -> void:
	body.vertical = not UiStyle.compact or UiStyle.portrait
	modal.custom_minimum_size = Vector2(490, 420) if not UiStyle.compact else Vector2(UiStyle.fit_size(Vector2(490 if UiStyle.portrait else 760, 0)).x, 0)


func open_modal() -> void:
	if GameState.checkout_queue.is_empty():
		return
	visible = true
	GameState.modal_paused = true
	_load_head()


func close_modal() -> void:
	visible = false
	GameState.modal_paused = false
	closed.emit()


func _load_head() -> void:
	if GameState.checkout_queue.is_empty():
		close_modal()
		return
	current_head = GameState.checkout_queue[0]
	scanned = false
	given_change = 0
	var price: int = int(current_head["price"])
	is_cash = (str(current_head["id"]).hash() % 2 == 0)
	tendered_cash = int(ceil(float(price) / 10000.0)) * 10000
	if tendered_cash == price:
		tendered_cash += 10000
	required_change = maxi(0, tendered_cash - price)
	_refresh_ui()


func do_scan() -> void:
	if scanned:
		return
	scanned = true
	SoundFx.play_barcode_beep()
	_refresh_ui()


func do_complete_payment() -> void:
	if not scanned:
		return
	if is_cash and given_change != required_change:
		return
	GameState.complete_checkout_head(true)
	if GameState.checkout_queue.is_empty():
		close_modal()
	else:
		_load_head()


func set_exact_change() -> void:
	given_change = required_change
	SoundFx.play_click()
	_refresh_ui()


func _refresh_ui() -> void:
	var item := GameState.find_item(str(current_head["item_id"]))
	var price: int = int(current_head["price"])
	var tip: int = maxi(500, int(round(price * 0.05)))

	header_lbl.text = "계산대 스캐너 (%d명 대기 중)" % GameState.checkout_queue.size()
	UiStyle.set_picture(customer_pic, PixelArt.get_character_frames(str(current_head["citizen_id"])).get_frame_texture("idle_down", 0), 2)
	UiStyle.set_picture(item_pic, PixelArt.get_item_texture(str(item["brand_id"])), 4)
	customer_lbl.text = "%s  (%s)" % [current_head["citizen_name"], "현금 결제" if is_cash else "카드 결제"]

	item_panel.add_theme_stylebox_override(
		"panel",
		UiStyle.make_panel(Color("#dcfce7") if scanned else Color("#fef3c7"), Color("#16a34a") if scanned else Color("#d97706"), 10, 2, 12)
	)
	item_lbl.text = "%s\n₩%s  (직접 계산 보너스 ₩%s)" % [
		current_head["item_name"],
		GameState.format_won(price),
		GameState.format_won(tip),
	]

	scan_btn.disabled = scanned
	scan_btn.text = "삐빅! 바코드 스캔 완료" if scanned else UiStyle.keys("바코드 스캔하기 (클릭 또는 Space)")
	UiStyle.style_button(scan_btn, Color("#e7dfd1") if scanned else Color("#0284c7"), Color("#1c1917") if scanned else Color.WHITE, Color.TRANSPARENT, 13)

	if is_cash:
		lcd_lbl.text = "결제 금액: ₩%s\n받은 현금: ₩%s\n거스름돈: ₩%s / ₩%s" % [
			GameState.format_won(price),
			GameState.format_won(tendered_cash),
			GameState.format_won(given_change),
			GameState.format_won(required_change),
		]
	else:
		lcd_lbl.text = "결제 금액: ₩%s\n카드를 단말기에 꽂았습니다." % GameState.format_won(price)

	for ch in pay_box.get_children():
		ch.queue_free()

	if not is_cash:
		var card_b := Button.new()
		card_b.text = "카드 단말기 승인 (+₩%s)" % GameState.format_won(price + tip)
		card_b.disabled = not scanned
		UiStyle.style_button(card_b, Color("#16a34a"), Color.WHITE, Color("#15803d"), 14)
		card_b.pressed.connect(do_complete_payment)
		pay_box.add_child(card_b)
	else:
		var grid := GridContainer.new()
		grid.columns = 4
		grid.add_theme_constant_override("h_separation", 6)
		grid.add_theme_constant_override("v_separation", 6)
		for val in [10000, 5000, 1000, 500, 100]:
			var b := Button.new()
			b.text = "+₩%s" % GameState.format_won(val)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.disabled = not scanned
			UiStyle.style_button(b, Color.WHITE, Color("#1c1917"), Color("#a86f45"), 12)
			var add_v: int = val
			b.pressed.connect(func():
				given_change += add_v
				SoundFx.play_click()
				_refresh_ui()
			)
			grid.add_child(b)
		var b_reset := Button.new()
		b_reset.text = "초기화"
		b_reset.disabled = not scanned
		UiStyle.style_button(b_reset, Color("#efe7d8"), Color("#1c1917"), Color("#d6cbb8"), 12)
		b_reset.pressed.connect(func():
			given_change = 0
			_refresh_ui()
		)
		grid.add_child(b_reset)

		var b_exact := Button.new()
		b_exact.text = "정확히 맞추기"
		b_exact.disabled = not scanned
		UiStyle.style_button(b_exact, Color("#e0f2fe"), Color("#0369a1"), Color("#7dd3fc"), 12)
		b_exact.pressed.connect(set_exact_change)
		grid.add_child(b_exact)
		pay_box.add_child(grid)

		var done_b := Button.new()
		var exact := (given_change == required_change)
		done_b.text = "거스름돈 지급 및 결제 완료 (+₩%s)" % GameState.format_won(price + tip) if exact else "거스름돈 ₩%s을 맞춰주세요" % GameState.format_won(required_change)
		done_b.disabled = (not scanned) or (not exact)
		UiStyle.style_button(done_b, Color("#16a34a") if exact else Color("#78716c"), Color.WHITE, Color.TRANSPARENT, 13)
		done_b.pressed.connect(do_complete_payment)
		pay_box.add_child(done_b)


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			close_modal()
		elif event.keycode == KEY_SPACE and not scanned:
			do_scan()
			get_viewport().set_input_as_handled()
