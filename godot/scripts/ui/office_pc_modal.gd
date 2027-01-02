extends Control
class_name OfficePcModal
## Diegetic In-Game Retro-Modern Office Computer OS (QwapOS 2.7)
## Tabs: 도매 발주 | 가격·진열 | GenRank 시장 | 직원 채용 | 인테리어

signal closed

var corner := "" # whose products the lists show
var active_tab: String = "order"
var title_lbl: Label
var monitor: PanelContainer
var scroll: ScrollContainer
var content_box: VBoxContainer
var tab_buttons: Dictionary = {}
var tab_row: HFlowContainer


func _ready() -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.06, 0.09, 0.16, 0.62)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	monitor = PanelContainer.new()
	monitor.add_theme_stylebox_override("panel", UiStyle.make_panel(Color("#fff3d6"), Color("#3a2430"), 16, 5, 0))
	center.add_child(monitor)

	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 0)
	monitor.add_child(root_v)

	# OS Top Bar
	var top_bar := PanelContainer.new()
	top_bar.add_theme_stylebox_override("panel", UiStyle.make_panel(Color("#3a2430"), Color("#3a2430"), 0, 0, 4 if UiStyle.compact else 10))
	root_v.add_child(top_bar)
	var top_h := HBoxContainer.new()
	top_bar.add_child(top_h)
	title_lbl = Label.new()
	title_lbl.text = "사무실 PC"
	title_lbl.add_theme_color_override("font_color", Color("#fff3d6"))
	UiStyle.set_font(title_lbl, 14)
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	top_h.add_child(title_lbl)

	var close_btn := Button.new()
	close_btn.text = UiStyle.keys("전원 끄기 [ESC]")
	UiStyle.style_button(close_btn, Color("#6b4a3f"), Color.WHITE, Color("#2a1922"), 12)
	close_btn.pressed.connect(close_modal)
	top_h.add_child(close_btn)

	# App Tab Bar
	var tab_bar := PanelContainer.new()
	tab_bar.add_theme_stylebox_override("panel", UiStyle.make_panel(Color("#e3ae6b"), Color("#a86f45"), 0, 1, 5 if UiStyle.compact else 8))
	root_v.add_child(tab_bar)
	var tab_h := HFlowContainer.new()
	tab_h.add_theme_constant_override("h_separation", 6)
	tab_h.add_theme_constant_override("v_separation", 6)
	tab_bar.add_child(tab_h)
	tab_row = tab_h
	_make_tabs()

	# Scroll Body
	scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.scroll_deadzone = 12
	root_v.add_child(scroll)

	var pad_margin := MarginContainer.new()
	pad_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad_margin.add_theme_constant_override("margin_left", 14)
	pad_margin.add_theme_constant_override("margin_right", 14)
	pad_margin.add_theme_constant_override("margin_top", 12)
	pad_margin.add_theme_constant_override("margin_bottom", 12)
	scroll.add_child(pad_margin)

	content_box = VBoxContainer.new()
	content_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content_box.add_theme_constant_override("separation", 10)
	pad_margin.add_child(content_box)

	fit()
	GameState.state_changed.connect(func():
		if visible:
			refresh()
	)


func _tabs() -> Array:
	return [
		["order", "도매 발주"],
		["price", "가격·재고"],
		["market", "GenRank 시장"],
		["people", "단골 수첩"],
		["staff", "직원 채용"],
		["decor", "인테리어"],
		["grow", "가게 넓히기"],
	]


func fit() -> void:
	monitor.custom_minimum_size = UiStyle.fit_size(Vector2(760, 5000 if UiStyle.compact else 520))
	scroll.custom_minimum_size = Vector2.ZERO if UiStyle.compact else Vector2(740, 400)
	if visible:
		refresh()


## One line of a list: on a narrow screen the buttons drop to the next line.
func _row(gap: int) -> Container:
	if not UiStyle.portrait:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", gap)
		return h
	var f := HFlowContainer.new()
	f.alignment = FlowContainer.ALIGNMENT_END
	f.add_theme_constant_override("h_separation", 8)
	f.add_theme_constant_override("v_separation", 6)
	return f


## Text in a list line: it wraps on a phone instead of pushing the buttons off the screen.
func _wrap(l: Label) -> void:
	if UiStyle.compact:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 200


func open_modal(tab: String = "order") -> void:
	active_tab = tab
	scroll.scroll_vertical = 0
	visible = true
	GameState.modal_paused = true
	SoundFx.play_click()
	refresh()


func close_modal() -> void:
	visible = false
	GameState.modal_paused = false
	closed.emit()


func refresh() -> void:
	if GameState.data.is_empty():
		return
	title_lbl.text = "₩%s · %d일차" % [GameState.format_won(int(GameState.data["cash"])), int(GameState.data["day"])] if UiStyle.portrait else "%s 사무실  ·  %d일차  ·  ₩%s" % [
		GameState.data["shop_name"],
		int(GameState.data["day"]),
		GameState.format_won(int(GameState.data["cash"])),
	]

	for tid in tab_buttons.keys():
		var b: Button = tab_buttons[tid]
		if tid == active_tab:
			UiStyle.style_button(b, Color("#d96b43"), Color.WHITE, Color("#8f3c1f"), 12)
		else:
			UiStyle.style_button(b, Color("#fff3d6"), Color("#6b4a3f"), Color("#a86f45"), 12)

	if tab_buttons.has("grow"):
		tab_buttons["grow"].visible = GameState.can_grow()
	if active_tab == "grow" and not GameState.can_grow():
		active_tab = "order"
	for ch in content_box.get_children():
		ch.queue_free()

	_build_tab()
	UiStyle.pass_drags(content_box)


func _make_tabs() -> void:
	for ch in tab_row.get_children():
		ch.queue_free()
	tab_buttons.clear()
	for t in _tabs():
		var b := Button.new()
		b.text = t[1]
		var tid: String = t[0]
		b.pressed.connect(func():
			active_tab = tid
			scroll.scroll_vertical = 0
			SoundFx.play_click()
			refresh()
		)
		tab_row.add_child(b)
		tab_buttons[tid] = b


func _build_tab() -> void:
	match active_tab:
		"order":
			_build_order_tab()
		"price":
			_build_price_tab()
		"market":
			_build_market_tab()
		"people":
			_build_people_tab()
		"staff":
			_build_staff_tab()
		"decor":
			_build_decor_tab()
		"grow":
			_build_grow_tab()


## With several corners the lists show one at a time.
func _corner_items() -> Array:
	var open := GameState.open_corners()
	if open.size() < 2:
		return GameState.data["items"]
	if not open.any(func(c): return c["id"] == corner):
		corner = open[0]["id"]
	var bar := HFlowContainer.new()
	bar.add_theme_constant_override("h_separation", 6)
	bar.add_theme_constant_override("v_separation", 6)
	for c in open:
		var id: String = c["id"]
		var b := Button.new()
		b.text = c["name_ko"]
		var on := id == corner
		UiStyle.style_button(b, Color("#5cae4b") if on else Color("#fffaf0"), Color.WHITE if on else Color("#6b4a3f"), Color("#2f7a45") if on else Color("#c99a66"), 12)
		b.pressed.connect(func():
			corner = id
			scroll.scroll_vertical = 0
			SoundFx.play_click()
			refresh()
		)
		bar.add_child(b)
	content_box.add_child(bar)
	return GameState.items_in(corner)


func _build_order_tab() -> void:
	var info := PanelContainer.new()
	info.add_theme_stylebox_override("panel", UiStyle.make_panel(Color("#ffe3a8"), Color("#a86f45"), 10, 1, 10))
	var il := Label.new()
	il.text = "발주하면 가게 왼쪽 위에 배송 박스가 도착합니다. (대기 박스: %d/%d)\n걸어가서 [E]로 들고, 매대 앞에서 [E]를 눌러 진열하세요." % [GameState.data["delivery_boxes"].size(), GameState.box_limit()]
	if GameState.has_staff("stocker"):
		il.text = "발주하면 진열 직원 준호가 박스를 매대로 옮깁니다. (대기 박스: %d/%d)\n영업 중에도 추가로 발주할 수 있습니다." % [GameState.data["delivery_boxes"].size(), GameState.box_limit()]
	il.text = UiStyle.keys(il.text)
	il.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	il.add_theme_color_override("font_color", Color("#5b3426"))
	UiStyle.set_font(il, 12)
	info.add_child(il)
	content_box.add_child(info)

	var goods := _corner_items()
	if GameState.is_measured_shop():
		il.text += "\n" + GenRankData.kept_words(GameState.corner_of(goods[0]))
	var low := GameState.running_low(goods)
	if low.size() > 1:
		var all := Button.new()
		all.text = "거의 떨어진 %d종 한 번에 발주 (-₩%s)" % [low.size(), GameState.format_won(low.reduce(func(sum, it): return sum + GameState.box_cost(it), 0))]
		all.disabled = GameState.is_open and not GameState.has_staff("stocker")
		UiStyle.style_button(all, Color("#5cae4b"), Color.WHITE, Color("#2f7a45"), 12)
		all.pressed.connect(func(): GameState.order_boxes(low))
		content_box.add_child(all)

	for item in goods:
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", UiStyle.make_panel(Color("#fffaf0"), Color("#c99a66"), 10, 1, 10))
		var h := _row(10)
		card.add_child(h)
		h.add_child(UiStyle.make_tray(PixelArt.get_item_texture(str(item["brand_id"])), 3))

		var left := VBoxContainer.new()
		left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var name_l := Label.new()
		name_l.text = "%s  [%s]" % [item["name_ko"], _ai_tag(item)]
		name_l.add_theme_color_override("font_color", Color("#1c1917"))
		UiStyle.set_font(name_l, 14)
		_wrap(name_l)
		var meta_l := Label.new()
		meta_l.text = "재고 %d개  ·  도매가 ₩%s  ·  판매가 ₩%s" % [
			int(item["stock"]),
			GameState.format_won(int(item["wholesale_cost"])) + (" (추천 1위라 올랐어요)" if int(item["wholesale_cost"]) > int(item["wholesale_base"]) else ""),
			GameState.format_won(int(item["player_price"])),
		]
		meta_l.add_theme_color_override("font_color", Color("#57534e"))
		UiStyle.set_font(meta_l, 12)
		_wrap(meta_l)
		left.add_child(name_l)
		left.add_child(meta_l)
		var story := GameState.item_story(item)
		if story != "":
			var story_l := Label.new()
			story_l.text = story
			story_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			story_l.add_theme_color_override("font_color", Color("#a34a2a") if item.get("story_known", false) else Color("#8a7a6a"))
			UiStyle.set_font(story_l, 12)
			left.add_child(story_l)
		h.add_child(left)

		var iid: String = str(item["id"])
		var b5 := Button.new()
		var pieces := GameState.box_size(item)
		b5.text = "%d개 발주 (-₩%s)" % [pieces, GameState.format_won(int(item["wholesale_cost"]) * pieces)]
		b5.disabled = GameState.is_open and not GameState.has_staff("stocker")
		UiStyle.style_button(b5, Color("#d96b43"), Color.WHITE, Color("#b8522d"), 12)
		b5.pressed.connect(func(): GameState.order_delivery_box(iid, pieces))
		h.add_child(b5)

		content_box.add_child(card)


func _build_price_tab() -> void:
	var tip := Label.new()
	tip.text = "비싸면 손님이 망설이거나 나가고, 싸면 소문을 듣고 손님이 더 옵니다."
	tip.add_theme_color_override("font_color", Color("#57534e"))
	UiStyle.set_font(tip, 12)
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content_box.add_child(tip)
	for item in _corner_items():
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", UiStyle.make_panel(Color("#fffaf0"), Color("#c99a66"), 10, 1, 10))
		var h := _row(10)
		card.add_child(h)
		h.add_child(UiStyle.make_tray(PixelArt.get_item_texture(str(item["brand_id"])), 3))

		var l := Label.new()
		l.text = "%s\n재고 %d개  ·  품질 %d점" % [item["name_ko"], int(item["stock"]), int(round(float(item["true_quality"]) * 100.0))]
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.add_theme_color_override("font_color", Color("#1c1917"))
		UiStyle.set_font(l, 13)
		_wrap(l)
		h.add_child(l)

		var rival := int(item.get("rival_price", 0))
		if rival > 0:
			var bmatch := Button.new()
			bmatch.text = "옆 가게 ₩%s\n같은 값으로 맞추기" % GameState.format_won(rival)
			bmatch.disabled = GameState.is_open or int(item["player_price"]) == rival
			UiStyle.style_button(bmatch, Color("#0284c7"), Color.WHITE, Color("#0369a1"), 12)
			bmatch.pressed.connect(func(): GameState.set_item_price(str(item["id"]), rival))
			h.add_child(bmatch)

		var iid: String = str(item["id"])
		var cur_p: int = int(item["player_price"])
		var step := 1000 if int(item["recommended_price"]) < 250000 else (5000 if int(item["recommended_price"]) < 700000 else 10000)
		var stepper := HBoxContainer.new()
		stepper.add_theme_constant_override("separation", 6)
		h.add_child(stepper)
		var bm := Button.new()
		bm.text = "-" + GameState.format_won(step)
		bm.disabled = GameState.is_open
		UiStyle.style_button(bm, Color("#efe7d8"), Color("#1c1917"), Color("#d6cbb8"), 12)
		bm.pressed.connect(func(): GameState.set_item_price(iid, cur_p - step))
		stepper.add_child(bm)

		var pl := Label.new()
		pl.text = " ₩%s " % GameState.format_won(cur_p)
		var over := roundi((float(cur_p) / float(item["recommended_price"]) - 1.0) * 100.0)
		if over != 0:
			pl.text += "\n권장가 %+d%%" % over
		if GameState.bargain_chance(item) > 0.0:
			pl.text += "\n손님 +1명 확률 %d%%" % roundi(GameState.bargain_chance(item) * 100.0)
		pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		pl.add_theme_color_override("font_color", Color("#b8373f") if over > 0 else Color("#1c1917"))
		UiStyle.set_font(pl, 13)
		stepper.add_child(pl)

		var bp := Button.new()
		bp.text = "+" + GameState.format_won(step)
		bp.disabled = GameState.is_open
		UiStyle.style_button(bp, Color("#efe7d8"), Color("#1c1917"), Color("#d6cbb8"), 12)
		bp.pressed.connect(func(): GameState.set_item_price(iid, cur_p + step))
		stepper.add_child(bp)

		content_box.add_child(card)


func _ai_tag(item: Dictionary) -> String:
	if not GameState.is_measured(item):
		return "AI 미집계"
	if GameState.is_measured_shop():
		return "AI 답 %d개에 등장" % int(GameState.week_entry(item).get("named", 0))
	return "AI %d%%" % int(round(float(item["ai_visibility"]) * 100.0))


## What moved on the street this week, and straight on to doing something about it.
func _news_card(question: String, corner: String, ways: Array) -> void:
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", UiStyle.make_panel(Color("#fffef9"), Color("#8f3c1f"), 4, 3, 12))
	content_box.add_child(box)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	box.add_child(v)
	_text(v, "%s 주차 AI 상권 소식" % GameState.data["active_edition_week"], 15, "#8f3c1f")
	for line in StreetNews.lines(StreetNews.of(question, corner)):
		_text(v, "%s: %s" % line, 13, "#1c1917")
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 6)
	v.add_child(row)
	for w in ways:
		var b := Button.new()
		b.text = w[1]
		UiStyle.style_button(b, Color("#d96b43"), Color.WHITE, Color("#8f3c1f"), 13)
		b.pressed.connect(func():
			active_tab = w[0]
			scroll.scroll_vertical = 0
			SoundFx.play_click()
			refresh()
		)
		row.add_child(b)


func _build_market_tab() -> void:
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", UiStyle.make_panel(Color("#ffe3a8"), Color("#a86f45"), 10, 1, 10))
	var bl := Label.new()
	bl.text = "GenRank.com 순위 · %s 주차 · %s\n오늘 하루는 이 순위가 바뀌지 않습니다. 우리 가게의 AI 노출: %d점" % [
		GameState.data["active_edition_week"],
		GameState.data_label(),
		int(GameState.data["ai_visibility_meter"]),
	]
	bl.add_theme_color_override("font_color", Color("#5b3426"))
	if GameState.is_measured_shop():
		bl.text += "\n아래 순위는 GenRank.com이 잰 AI 답을 가게의 가상 상품에 짝지어 게임이 계산한 값입니다."
		bl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiStyle.set_font(bl, 12)
	box.add_child(bl)
	content_box.add_child(box)

	var goods := _corner_items()
	if not goods.is_empty() and GameState.is_measured_shop():
		_news_card("", GameState.corner_of(goods[0]), [["order", "이번 주 발주 계획 세우기"]])
	var sorted: Array = goods.filter(func(it): return GameState.is_measured(it))
	sorted.sort_custom(func(a, b): return float(a["ai_visibility"]) > float(b["ai_visibility"]))
	for i in range(sorted.size()):
		var it: Dictionary = sorted[i]
		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", UiStyle.make_panel(Color("#ffe3a8") if i == 0 else Color("#fffaf0"), Color("#a86f45"), 8, 1, 8))
		var rl := Label.new()
		var trend_arrow := " ▲ 급상승" if float(it["trend_momentum"]) > 0.1 else (" ▼ 하락" if float(it["trend_momentum"]) < -0.1 else "")
		rl.text = "#%d  %s  —  AI 추천 영향도 %d%%%s" % [i + 1, it["name_ko"], int(round(float(it["ai_visibility"]) * 100.0)), trend_arrow]
		if GameState.is_measured_shop():
			var e := GameState.week_entry(it)
			rl.text = "#%d  %s  ·  %s%s" % [i + 1, it["name_ko"], "이번 주 답에 없음" if e.is_empty() else "1위로 꼽은 답 %d개, 5위 안에 든 답 %d개" % [int(e["firsts"]), int(e["named"])], trend_arrow if not e.is_empty() else ""]
		rl.add_theme_color_override("font_color", Color("#1c1917"))
		UiStyle.set_font(rl, 13)
		rl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_wrap(rl)
		var rh := HBoxContainer.new()
		rh.add_theme_constant_override("separation", 10)
		rh.add_child(UiStyle.make_picture(PixelArt.get_item_texture(str(it["brand_id"])), 2))
		rh.add_child(rl)
		row.add_child(rh)
		content_box.add_child(row)
	var unmeasured: Array = goods.filter(func(it): return not GameState.is_measured(it))
	if not unmeasured.is_empty():
		var ul := Label.new()
		ul.text = "AI 추천을 집계하지 않는 상품: " + ", ".join(unmeasured.map(func(it): return it["name_ko"]))
		ul.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ul.add_theme_color_override("font_color", Color("#57534e"))
		UiStyle.set_font(ul, 12)
		content_box.add_child(ul)


const ARCHETYPE_NAMES := {"ai_devotee": "AI 말을 잘 믿는 손님", "rational": "꼼꼼히 따지는 손님", "taste_driven": "취향이 뚜렷한 손님", "trend_chaser": "유행을 좇는 손님", "regular": "동네 손님", "explorer": "새것을 찾는 손님"}
const MOOD_NOTES := {"happy": "%s에 크게 만족했다.", "okay": "%s 구매. 무난했다고 한다.", "sad": "%s에 실망했다.", "waited": "줄이 길어서 그냥 갔다.", "sold_out": "%s 품절이라 못 샀다.", "left": "%s 앞에서 망설이다 갔다."}


func _note(memory: Dictionary) -> String:
	var note := str(MOOD_NOTES[memory["mood"]])
	return note % GameState.short_name(GameState.find_item(str(memory["item_id"]))) if note.contains("%s") else note


## The shopkeeper's notes: who comes, how close they are and what happened last time.
func _build_people_tab() -> void:
	var people: Array = GameState.data["citizens"].duplicate()
	people.sort_custom(func(a, b): return float(a["shop_trust"]) > float(b["shop_trust"]))
	for c in people:
		var memory: Dictionary = c.get("memory", {})
		var known: bool = not memory.is_empty() or c["is_regular"]
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", UiStyle.make_panel(Color("#fff3d6") if c["is_regular"] else Color("#fffaf0"), Color("#d97706") if c["is_regular"] else Color("#c99a66"), 10, 1, 8))
		var h := _row(12)
		card.add_child(h)
		var face := UiStyle.make_picture(PixelArt.get_character_frames(str(c["id"])).get_frame_texture("idle_down", 0), 2)
		if not known:
			face.modulate = Color(0.1, 0.07, 0.1, 0.55)
		h.add_child(face)
		var l := Label.new()
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.add_theme_color_override("font_color", Color("#1c1917"))
		UiStyle.set_font(l, 12)
		_wrap(l)
		if known:
			var note := "아직 산 물건이 없다." if not Diner.on() else "아직 먹고 간 적이 없다."
			if not memory.is_empty():
				note = _note(memory)
				note = "%d일차: %s" % [int(memory["day"]), note]
			l.text = "%s%s · %s\n%s" % [c["name"], " (단골)" if c["is_regular"] else "", ARCHETYPE_NAMES[c["archetype"]], note]
			if int(c.get("promise", {}).get("day", 0)) >= int(GameState.data["day"]):
				l.text += "\n약속: %d일차에 %s" % [int(c["promise"]["day"]), GameState.short_name(GameState.find_item(str(c["promise"]["item_id"])))]
		else:
			l.text = "???\n아직 만난 적 없는 손님"
		h.add_child(l)
		var hearts := Label.new()
		var full := roundi(float(c["shop_trust"]) * 5.0) if known else 0
		hearts.text = "♥".repeat(full) + "♡".repeat(5 - full)
		hearts.add_theme_color_override("font_color", Color("#b8373f"))
		UiStyle.set_font(hearts, 16)
		h.add_child(hearts)
		content_box.add_child(card)


func _roles() -> Array:
	return [
		["stocker", "진열 직원 (준호)", "박스를 매대까지 옮겨 진열합니다. 영업 중에도 추가 발주할 수 있습니다."],
		["cashier", "계산 직원 (서연)", "계산대를 맡습니다. 그동안 망설이는 손님에게 직접 권할 수 있습니다."],
	]


func _build_staff_tab() -> void:
	for role_info in _roles():
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", UiStyle.make_panel(Color("#fffaf0"), Color("#c99a66"), 10, 1, 10))
		var h := _row(12)
		card.add_child(h)
		h.add_child(UiStyle.make_picture(PixelArt.get_character_frames("staff-" + role_info[0]).get_frame_texture("idle_down", 0), 2))
		var l := Label.new()
		l.text = "%s · 계약금 ₩%s · 일급 ₩%s\n%s" % [role_info[1], GameState.format_won(Diner.here.fee_of(role_info[0]) if Diner.on() else MarketRules.STAFF[role_info[0]]["fee"]), GameState.format_won(Diner.here.wage_of(role_info[0]) if Diner.on() else MarketRules.STAFF[role_info[0]]["wage"]), role_info[2]]
		if Diner.on() and Diner.here.wage_of(role_info[0]) < int(MarketRules.STAFF[role_info[0]]["wage"]):
			l.text += "\n본사가 계약금을 내고 일급의 %d%%를 나눠 내요." % roundi(float(Diner.here.hq()["wage_share"]) * 100)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.add_theme_color_override("font_color", Color("#1c1917"))
		UiStyle.set_font(l, 12)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		h.add_child(l)
		var rid: String = role_info[0]
		var hired := false
		for s in GameState.data["staff"]:
			if s["role"] == rid:
				hired = true
		var b := Button.new()
		b.text = "근무 중" if hired else "채용하기"
		if hired and GameState.data["staff"].any(func(s): return s["role"] == rid and s.has("lent_until")):
			b.text = "본사 지원"
		b.disabled = hired or GameState.is_open
		UiStyle.style_button(b, Color("#16a34a") if hired else Color("#d96b43"), Color.WHITE, Color.TRANSPARENT, 12)
		b.pressed.connect(func(): GameState.hire_staff(rid))
		h.add_child(b)
		content_box.add_child(card)


func _text(parent: Node, txt: String, size_px: int, col: String) -> Label:
	var l := Label.new()
	l.text = txt
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_theme_color_override("font_color", Color(col))
	UiStyle.set_font(l, size_px)
	parent.add_child(l)
	return l


## The landlord's contract: what the bigger shop gives and what it costs, and a stamp to sign it with.
func _build_grow_tab() -> void:
	var s2 := GameState.growth()
	var signed: bool = GameState.data.get("growth_signed", false)
	var paper := PanelContainer.new()
	paper.add_theme_stylebox_override("panel", UiStyle.make_panel(Color("#fffef9"), Color("#7c5832"), 4, 2, 12 if UiStyle.compact else 20))
	content_box.add_child(paper)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	paper.add_child(v)
	_text(v, "네오거리 상가 임대 사무소", 11, "#9e6f41")
	var stage := GameState.shop_stage()
	var opens := Catalog.opened_by(stage + 1)
	var here := GameState.stage_rules(stage)
	var fresh := GameState.new_goods(stage + 1)
	_text(v, "가게 확장 계약서" if opens.is_empty() else "%s 코너 계약서" % opens["name_ko"], 20, "#1c1917")
	_text(v, "안쪽 창고가 비었습니다. 벽을 터서 가게를 넓혀 드립니다. 지금 가게로 남아도 괜찮지만, 한번 넓히면 되돌릴 수 없습니다." if opens.is_empty() else "가게를 더 넓히고 %s 코너를 새로 엽니다. 매대 %d개에 첫 상품을 진열해 드립니다. 지금 가게로 남아도 괜찮지만, 한번 넓히면 되돌릴 수 없습니다." % [opens["name_ko"], ceili(fresh.size() / 4.0)], 12, "#57534e")

	var now := GameState.fixed_costs(stage)
	var then := GameState.fixed_costs(stage + 1)
	var table := GridContainer.new()
	table.columns = 3
	table.add_theme_constant_override("h_separation", 10)
	table.add_theme_constant_override("v_separation", 6)
	v.add_child(table)
	for row in [
		["", "지금 가게", "넓힌 가게"],
		["파는 상품", "%d종" % GameState.data["items"].size(), "%d종" % (GameState.data["items"].size() + fresh.size())],
		["바닥", "%d×%d칸" % [GameState.FLOOR_COLS, here["rows"]], "%d×%d칸" % [GameState.FLOOR_COLS, s2["rows"]]],
		["하루 손님", "%d명쯤" % (int(here["shoppers"]) + 1), "%d명쯤" % (int(s2["shoppers"]) + 1)],
		["하루 임대료", "₩" + GameState.format_won(now["rent"]), "₩" + GameState.format_won(then["rent"])],
		["하루 관리비", "₩" + GameState.format_won(now["staff"]), "₩" + GameState.format_won(then["staff"])],
	]:
		for i in range(3):
			var worse: bool = i == 2 and str(row[0]) in ["하루 임대료", "하루 관리비"]
			_text(table, row[i], 13, "#9e6f41" if i == 0 or row[0] == "" else ("#b8373f" if worse else ("#2f7a45" if i == 2 else "#1c1917")))

	_text(v, "새로 들어오는 상품 (%d개씩 공사비에 포함)" % s2["first_stock"], 12, "#9e6f41")
	var goods := HFlowContainer.new()
	goods.add_theme_constant_override("h_separation", 8)
	goods.add_theme_constant_override("v_separation", 8)
	v.add_child(goods)
	for b in fresh:
		var cell := VBoxContainer.new()
		cell.custom_minimum_size.x = 84
		var tray := UiStyle.make_tray(PixelArt.get_item_texture(str(b["id"])), 3)
		tray.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		cell.add_child(tray)
		_text(cell, b["short"], 12, "#1c1917").horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		goods.add_child(cell)

	var foot := _row(12)
	v.add_child(foot)
	var terms := VBoxContainer.new()
	terms.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(terms)
	if signed:
		_text(terms, "오늘 영업을 마치면 밤새 공사합니다. 내일 아침에 만나요!", 13, "#1c1917")
	else:
		for t in GameState.growth_terms():
			_text(terms, "%s %s" % ["●" if t[1] else "○", t[0]], 13, "#2f7a45" if t[1] else "#b8373f")
	var stamp := Button.new()
	stamp.text = "계약 완료" if signed else "도장 찍기"
	stamp.disabled = signed or GameState.is_open or not GameState.growth_terms().all(func(t): return t[1])
	stamp.custom_minimum_size = Vector2(150, 52)
	UiStyle.style_button(stamp, Color("#b8373f"), Color.WHITE, Color("#7a2438"), 16)
	stamp.pressed.connect(func(): GameState.sign_growth())
	foot.add_child(stamp)


func _build_decor_tab() -> void:
	var top_h := HFlowContainer.new()
	top_h.add_theme_constant_override("h_separation", 8)
	top_h.add_theme_constant_override("v_separation", 8)
	var b_move := Button.new()
	b_move.text = "시설·가구 옮기기" if Diner.on() else "매대·가구 옮기기"
	b_move.disabled = GameState.is_open
	UiStyle.style_button(b_move, Color("#d96b43"), Color.WHITE, Color("#b8522d"), 13)
	b_move.pressed.connect(func():
		close_modal()
		GameState.set_build_mode("move")
	)
	top_h.add_child(b_move)

	var b_rem := Button.new()
	b_rem.text = "철거 모드"
	b_rem.disabled = GameState.is_open
	UiStyle.style_button(b_rem, Color("#efe7d8"), Color("#1c1917"), Color("#d6cbb8"), 13)
	b_rem.pressed.connect(func():
		close_modal()
		GameState.set_build_mode("remove")
	)
	top_h.add_child(b_rem)
	content_box.add_child(top_h)

	# Floor themes
	var th_h := HFlowContainer.new()
	th_h.add_theme_constant_override("h_separation", 6)
	th_h.add_theme_constant_override("v_separation", 6)
	for th in GameState.FLOOR_THEMES:
		if th.get("sector", GameState.data["sector_id"]) != GameState.data["sector_id"]:
			continue
		var b := Button.new()
		var active: bool = GameState.data["layout"]["floor_theme"] == th["id"]
		b.text = "%s%s" % [th["name_ko"], " (사용 중)" if active else ""]
		b.disabled = GameState.is_open
		UiStyle.style_button(b, Color("#0284c7") if active else Color.WHITE, Color.WHITE if active else Color("#1c1917"), Color("#a86f45"), 11)
		var th_id: String = th["id"]
		b.pressed.connect(func(): GameState.apply_floor_theme(th_id))
		th_h.add_child(b)
	content_box.add_child(th_h)

	# Placeable Decor & Extra Shelves
	for d in FurnitureCatalog.sold_to(str(GameState.data["sector_id"])):
		if d.has("corner") and not GameState.open_corners().any(func(c): return c["id"] == d["corner"]):
			continue
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", UiStyle.make_panel(Color("#fffaf0"), Color("#c99a66"), 10, 1, 8))
		var h := _row(10)
		card.add_child(h)
		var frame := CenterContainer.new()
		frame.custom_minimum_size = Vector2(66, 54)
		frame.add_child(UiStyle.make_picture(PixelArt.get_furniture_texture(d["id"], 0), 1))
		h.add_child(frame)
		var l := Label.new()
		l.text = "%s  ₩%s\n%d×%d칸%s · %s" % [d["name_ko"], GameState.format_won(int(d["cost"])), d["size"].x, d["size"].y, " · 상품 %d종" % d["slots"] if d.has("slots") else "", d["desc"]]
		_wrap(l)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.add_theme_color_override("font_color", Color("#1c1917"))
		UiStyle.set_font(l, 12)
		h.add_child(l)
		var did: String = d["id"]
		var bp := Button.new()
		bp.text = "바닥에 배치 →"
		bp.tooltip_text = "%s 놓기" % d["name_ko"]
		bp.disabled = GameState.is_open
		UiStyle.style_button(bp, Color("#16a34a"), Color.WHITE, Color("#15803d"), 12)
		bp.pressed.connect(func():
			close_modal()
			GameState.set_build_mode("place", did)
		)
		h.add_child(bp)
		content_box.add_child(card)
