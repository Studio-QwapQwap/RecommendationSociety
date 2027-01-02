extends OfficePcModal
class_name DinerOfficeModal
## The restaurant's office: buying ingredients, the menu board, trying out new dishes, and what the AIs say.

const NOTES := {"happy": "%s 맛있게 먹었다고 한다.", "okay": "%s 무난했다고 한다.", "meh": "%s 그저 그랬다고 한다.", "sad": "%s에 실망했다.", "waited": "오래 기다리다 그냥 갔다.", "sold_out": "재료가 떨어져 못 먹었다.", "left": "마음에 드는 메뉴가 없어서 갔다."}

var basket := {}
var trial := {} # the dish on the test table
var question := "" # which of the questions the ranking answers
var tasters: Array = [] # what they said about the last dish that was made
var name_edit: LineEdit
var typed := ""
var made_for := "" # the kind of shop the tabs were written for
var renaming := "" # the dish on the board whose name is being changed


func _tabs() -> Array:
	if not Diner.here.hq().is_empty(): # their food, their recipes
		return [["hq", "본사 소식"], ["food", "재료"], ["menu", "메뉴판"], ["market", "AI 추천 순위"], ["people", "단골 수첩"], ["staff", "직원 채용"], ["decor", "시설·인테리어"]]
	return ([["dough", "내일 반죽"]] if Diner.here == Bakery else []) + [
		["food", "재료 사기"],
		["menu", "메뉴판"],
		["lab", "메뉴 개발"],
		["market", "AI 추천 순위"],
		["people", "단골 수첩"],
		["staff", "직원 채용"],
		["decor", "시설·인테리어"],
	].map(func(t): return [t[0], Diner.here.reword(t[1])])


func open_modal(tab: String = "food") -> void:
	if made_for != Diner.here.sector or tab_buttons.keys() != _tabs().map(func(t): return t[0]):
		made_for = Diner.here.sector
		_make_tabs()
	basket = Diner.here.advised()
	super(tab if tab_buttons.has(tab) else str(Diner.here.words.get("evening", "food")))


func _build_tab() -> void:
	match active_tab:
		"hq":
			_build_hq_tab()
		"dough":
			_build_dough_tab()
		"food":
			_build_food_tab()
		"menu":
			_build_menu_tab()
		"lab":
			_build_lab_tab()
		_:
			super()


func _text(parent: Node, txt: String, size_px: int, col: String) -> Label:
	return super(parent, Diner.here.reword(txt), size_px, col)


func _card(col: String = "#fffaf0") -> Container:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiStyle.make_panel(Color(col), Color("#c99a66"), 10, 1, 8))
	content_box.add_child(card)
	return card


func _button(parent: Node, txt: String, col: String, act: Callable, off: bool = false, light: bool = false) -> Button:
	var b := Button.new()
	b.text = Diner.here.reword(txt)
	b.disabled = off
	UiStyle.style_button(b, Color(col), Color("#1c1917") if light else Color.WHITE, Color(col).darkened(0.25), 12)
	b.pressed.connect(act)
	parent.add_child(b)
	return b


# === THE HEAD OFFICE ===
func _build_hq_tab() -> void:
	var at := Diner.here
	var rules: Dictionary = at.book["franchise"]
	var day := int(GameState.data["day"])
	var evening: bool = at.kept()["evening"]
	var when := "내일" if evening else "오늘"
	var place := at.hq_rank()
	var pull := at.hq_teams()
	_text(_card("#ffe3a8"), "%s  ·  %s\n%s AI 추천 순위 %s  ·  본사 이름 덕분에 %s\n로열티는 매출의 %d%%, 재료값은 시장보다 %d%% 비쌉니다. 메뉴는 본사 것만 팔 수 있어요." % [
		at.hq_name(), at.rival(at.hq()["id"])["flavor"], when, "%d위" % place if place > 0 else "밖",
		"%d팀이 더 와요" % pull if pull > 0 else ("%d팀이 덜 와요" % -pull if pull < 0 else "더 오는 손님은 없어요"),
		roundi(at.royalty_rate() * 100), roundi((float(rules["supply"]) - 1.0) * 100)], 13, "#5b3426")

	if at.lent_until() > 0:
		_text(_card("#e6f4dd"), "본사 주방 직원이 %d일차까지 무료로 일해 줘요. 그 뒤에는 %s" % [at.lent_until(), "하루 ₩%s에 계속 함께할 수 있어요. 나머지는 본사가 내요." % GameState.format_won(at.wage_of(at.role)) if at.wage_of(at.role) < int(MarketRules.STAFF[at.role]["wage"]) else "직접 고용할 수 있어요."], 12, "#5b3426")
	elif float(at.hq().get("wage_share", 0.0)) > 0.0:
		_text(_card("#e6f4dd"), "본사가 주방 직원 일급의 %d%%를 내요. 우리 가게는 하루 ₩%s만 내면 돼요." % [roundi(float(at.hq()["wage_share"]) * 100), GameState.format_won(at.wage_of(at.role))], 12, "#5b3426")
	var special := VBoxContainer.new()
	special.add_theme_constant_override("separation", 6)
	if at.event_on(day):
		_card("#fff3d6").add_child(special)
		_text(special, "%s은 본사 행사 날: 대표 메뉴 「%s」 %d%% 할인" % [when, at.kept()["menu"][0]["name_ko"], roundi(float(rules["event"]["off"]) * 100)], 13, "#b8522d")
		_text(special, "참여하면 손님이 %d팀쯤 더 오고, 깎아 준 값은 거의 본사가 냅니다. 빠지면 행사를 보고 온 손님이 조금 줄어요." % int(rules["event"]["teams"]), 12, "#5b3426")
		var row := HFlowContainer.new()
		row.add_theme_constant_override("h_separation", 6)
		special.add_child(row)
		for pair in [[true, "행사 참여하기"], [false, "이번에는 빠지기"]]:
			var on: bool = at.hq()["event"] == pair[0]
			_button(row, pair[1], "#5cae4b" if on else "#fffaf0", func():
				at.hq()["event"] = pair[0]
				SoundFx.play_click()
				GameState.save_game()
				refresh()
			, GameState.is_open, not on)
	if at.inspection_on(day):
		var want: Dictionary = rules["inspection"]
		_text(_card("#fff3d6"), "%s은 본사 점검 날\n· 버린 닭과 태운 닭 %d마리까지\n· 기다리다 나간 손님 없음\n· 실망한 손님 %d팀까지\n모두 지키면 그날 로열티가 없고, 두 가지를 놓치면 다음 점검까지 로열티가 %d%%로 올라요." % [when, int(want["tossed"]), int(want["sad"]), roundi(float(rules["royalty_warned"]) * 100)], 12, "#5b3426")
	elif not at.event_on(day):
		var next := day
		while not at.inspection_on(next) and not at.event_on(next):
			next += 1
		_text(_card(), "%d일차에 %s 있어요." % [next, "본사 점검이" if at.inspection_on(next) else "본사 행사가"], 12, "#5b3426")

	if not evening:
		_text(_card(), "오늘 쓸 재료는 본사 트럭이 내려놓고 갔어요. 모자라면 재료 화면에서 급히 더 시킬 수 있어요.", 12, "#5b3426")
		return
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 6)
	_card().add_child(lv)
	_text(lv, "내일 아침 본사 트럭이 싣고 올 재료  ·  ₩%s" % GameState.format_won(at.basket_cost(at.lorry())), 13, "#1c1917")
	_text(lv, "본사가 오늘 판 만큼을 보고 보내고, 값은 도착할 때 빠집니다. 얼마나 넉넉히 받을지만 말할 수 있어요. %s" % at.words["keeps"], 12, "#57534e")
	var loads := HFlowContainer.new()
	loads.add_theme_constant_override("h_separation", 6)
	lv.add_child(loads)
	for i in range(rules["loads"].size()):
		var on: bool = int(at.hq()["load"]) == i
		_button(loads, rules["loads"][i][0], "#5cae4b" if on else "#fffaf0", func():
			at.hq()["load"] = i
			SoundFx.play_click()
			GameState.save_game()
			refresh()
		, false, not on)
	var goods := HFlowContainer.new()
	goods.add_theme_constant_override("h_separation", 12)
	goods.add_theme_constant_override("v_separation", 6)
	lv.add_child(goods)
	var load := at.lorry()
	for id in load:
		if int(load[id]) > 0:
			var one := HBoxContainer.new()
			one.add_theme_constant_override("separation", 6)
			one.add_child(UiStyle.make_tray(PixelArt.tex("ing_" + id), 2))
			var l := Label.new()
			l.text = "%s\n%d개" % [at.ingredient(id)["name_ko"], int(load[id]) * int(at.ingredient(id)["pack"])]
			UiStyle.set_font(l, 12)
			l.add_theme_color_override("font_color", Color("#1c1917"))
			one.add_child(l)
			goods.add_child(one)


# === DOUGH FOR TOMORROW (the bakery) ===
func _build_dough_tab() -> void:
	var evening: bool = Bakery.kept()["evening"]
	if not evening:
		_text(content_box, "반죽은 밤새 부풀어야 해서 전날 저녁에 정합니다. 오늘 구울 반죽은 이만큼이에요.", 13, "#57534e")
	var all := Bakery.trays()
	var room := Bakery.mix_room()
	if evening:
		var need := Bakery.advised()
		var cost := Bakery.basket_cost(need)
		var short: bool = cost > int(GameState.data["cash"]) + Bakery.CREDIT
		var full := Bakery.fridge_used(need) > Bakery.fridge_room()
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 6)
		_card("#ffe3a8").add_child(v)
		_text(v, "내일 구울 빵을 몇 판씩 반죽할까요? 한 판은 %d개예요.\n남은 빵은 버리고, 모자라면 손님이 그냥 돌아가요." % int(Bakery.book["tray"]), 13, "#5b3426")
		_text(v, "모두 %d판 (%d개)  ·  반죽대는 %d판까지  ·  오븐 %d대로 하루에 %d판쯤" % [all, all * int(Bakery.book["tray"]), room, Bakery.pieces("kit_oven").size(), Bakery.oven_trays()], 13, "#b8373f" if all > Bakery.oven_trays() else "#5b3426")
		if Bakery.first_days(): # after that it is for the shopkeeper to feel
			_text(v, "내일은 %d팀쯤 올 것 같아요. 처음이니까 %d판쯤이 알맞아요." % [Bakery.teams_today(), Bakery.good_trays()], 12, "#2f7a45")
		var kinds: int = Bakery.kept()["dough"].values().filter(func(n): return int(n) > 0).size()
		if kinds > Bakery.pieces("bread_shelf").size():
			_text(v, "빵은 %d가지인데 진열대는 %d개예요. 한 진열대에는 한 가지만 놓을 수 있어요." % [kinds, Bakery.pieces("bread_shelf").size()], 12, "#b8373f")
		var said := "돈이 모자라요 (₩%s)" % GameState.format_won(cost) if short else ("냉장고가 꽉 찼어요" if full else ("이대로 반죽하기" if cost == 0 else "재료 사서 반죽하기 (-₩%s)" % GameState.format_won(cost)))
		_button(v, said, "#d96b43", func():
			if cost == 0 or Bakery.buy(need):
				GameState.toast_emitted.emit("반죽 %d판을 만들어 뒀어요. 밤새 부풀 거예요." % all)
				close_modal()
		, short or full)
	for d in Bakery.kept()["menu"]:
		var id: String = d["id"]
		var n := int(Bakery.kept()["dough" if evening else "risen"].get(id, 0))
		var h := _row(10)
		_card("#fff3d6" if n > 0 else "#fffaf0").add_child(h)
		h.add_child(UiStyle.make_tray(Bakery.food_art(id), 3))
		_wrap(_text(h, "%s\n%s" % [d["name_ko"], _yesterday(id)], 12, "#1c1917"))
		if not evening:
			_text(h, "%d판" % n, 14, "#1c1917")
			continue
		var stepper := HBoxContainer.new()
		stepper.add_theme_constant_override("separation", 6)
		h.add_child(stepper)
		_button(stepper, " - ", "#efe7d8", func():
			Bakery.set_trays(id, n - 1)
			refresh()
		, n == 0, true).tooltip_text = "%s 한 판 덜기" % d["name_ko"]
		var count := Label.new()
		count.text = "%d판" % n
		count.custom_minimum_size.x = 44
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		count.add_theme_color_override("font_color", Color("#1c1917"))
		UiStyle.set_font(count, 13)
		stepper.add_child(count)
		_button(stepper, " + ", "#efe7d8", func():
			Bakery.set_trays(id, n + 1)
			refresh()
		, all >= room, true).tooltip_text = "%s 한 판 더하기" % d["name_ko"]


## How the same bread did on the last day: the best hint there is for tomorrow.
func _yesterday(id: String) -> String:
	var by: Dictionary = Bakery.kept()["past"].get(id, {})
	if int(by.get("made", 0)) == 0:
		return "아직 구워 본 적이 없어요" if Bakery.kept()["past"].is_empty() or by.is_empty() else "지난번에는 굽지 않았어요"
	return "지난번 %d개 구워 %d개 팔았어요%s" % [int(by["made"]), int(by["sold"]), "\n%s에 다 팔렸어요" % Bakery.clock_words(float(by["out"])) if float(by["out"]) >= 0.0 else ""]


# === INGREDIENTS ===
func _build_food_tab() -> void:
	var evening: bool = Diner.here.kept()["evening"]
	if evening and not Diner.here.hq().is_empty():
		_text(content_box, "재료는 내일 아침 본사 트럭이 싣고 옵니다. 지금 냉장고와 창고에 남은 재료예요.", 13, "#57534e")
		for x in Diner.here.on_sale("ingredients"):
			var line := _row(10)
			_card().add_child(line)
			line.add_child(UiStyle.make_tray(PixelArt.tex("ing_" + x["id"]), 3))
			_text(line, "%s  %d개 남음" % [x["name_ko"], Diner.here.left(x["id"])], 12, "#1c1917")
		return
	var cost := Diner.here.basket_cost(basket)
	var top := _card("#ffe3a8")
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 6)
	top.add_child(tv)
	_text(tv, "내일 아침에 받을 재료를 고르세요. %s" % Diner.here.words["keeps"] if evening else ("아침 시장은 어제저녁에 주문할 때보다 %d%% 비쌉니다. 모자란 것만 사세요." if Diner.here.hq().is_empty() else "본사에 급히 더 시키면 트럭으로 받을 때보다 %d%% 비쌉니다. 모자란 것만 시키세요.") % roundi((float(Diner.here.book["day"]["morning_price"]) - 1.0) * 100.0), 12, "#5b3426")
	var full := false
	for place in Diner.here.rooms(basket):
		var used := int(place[1])
		var room := int(place[2])
		full = full or used > room
		_text(tv, "%s %d/%d칸%s" % [place[0], used, room, "  ·  자리가 모자라요!" if used > room else ""], 13, "#b8373f" if used > room else "#5b3426")
		var bar := ProgressBar.new()
		bar.max_value = room
		bar.value = mini(used, room)
		bar.show_percentage = false
		bar.custom_minimum_size.y = 12
		bar.add_theme_stylebox_override("background", UiStyle.make_panel(Color("#fffaf0"), Color("#5b3426"), 0, 2, 0))
		bar.add_theme_stylebox_override("fill", UiStyle.make_panel(Color("#b8373f") if used > room else Color("#4a9fdf"), Color("#5b3426"), 0, 2, 0))
		tv.add_child(bar)
	var buy_row := HFlowContainer.new()
	buy_row.add_theme_constant_override("h_separation", 8)
	buy_row.add_theme_constant_override("v_separation", 6)
	tv.add_child(buy_row)
	var short: bool = cost > int(GameState.data["cash"]) + Diner.here.CREDIT
	_button(buy_row, "살 것이 없어요" if cost == 0 else ("돈이 모자라요 (₩%s)" if short else "담은 재료 사기 (-₩%s)") % GameState.format_won(cost), "#d96b43", func():
		if Diner.here.buy(basket):
			basket = {}
			GameState.toast_emitted.emit(Diner.here.reword("재료를 샀어요. ") + ("내일 아침에 들어와요." if evening else "제자리에 넣어 뒀어요."))
			if evening: # the day is done
				close_modal()
			else:
				refresh()
	, cost == 0 or short or full or GameState.is_open)
	_button(buy_row, "추천만큼 담기", "#efe7d8", func():
		basket = Diner.here.advised()
		refresh()
	, false, true)
	_button(buy_row, "비우기", "#efe7d8", func():
		basket = {}
		refresh()
	, false, true)

	for x in Diner.here.on_sale("ingredients"):
		var id: String = x["id"]
		var n := int(basket.get(id, 0))
		var h := _row(10)
		_card("#fff3d6" if n > 0 else "#fffaf0").add_child(h)
		h.add_child(UiStyle.make_tray(PixelArt.tex("ing_" + id), 3))
		var l := _text(h, "%s  %d%s 남음\n%d%s 한 봉 ₩%s%s" % [x["name_ko"], Diner.here.left(id), x.get("unit", "개"), x["pack"], x.get("unit", "개"), GameState.format_won(int(x["pack"]) * Diner.here.price_of(id)),
			"  ·  손님에게 ₩%s" % GameState.format_won(Diner.here.guest_price(id)) if Diner.here.guest_price(id) > 0 else ("  ·  지금 메뉴에는 안 써요" if not Diner.here.in_use().has(x) else "")], 12, "#1c1917")
		_wrap(l)
		var stepper := HBoxContainer.new()
		stepper.add_theme_constant_override("separation", 6)
		h.add_child(stepper)
		_button(stepper, " - ", "#efe7d8", func():
			basket[id] = maxi(0, n - 1)
			refresh()
		, n == 0, true).tooltip_text = "%s 덜기" % x["name_ko"]
		var count := Label.new()
		count.text = Diner.here.words.get("pack", "%d봉") % n
		count.custom_minimum_size.x = 44
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		count.add_theme_color_override("font_color", Color("#1c1917"))
		UiStyle.set_font(count, 13)
		stepper.add_child(count)
		_button(stepper, " + ", "#efe7d8", func():
			basket[id] = n + 1
			refresh()
		, false, true).tooltip_text = "%s 담기" % x["name_ko"]


# === THE MENU BOARD ===
func _flavours(d: Dictionary) -> String:
	var t := Diner.here.taste(d)
	var names: Dictionary = Diner.here.words["axes"]
	var each := names.keys().map(func(a): return "%s %s" % [names[a], "●".repeat(t[a]) + "○".repeat(3 - t[a])])
	if Diner.here == Hair: # four long words: two and two read better than a last one cut in half
		return "%s  %s\n%s  %s" % each
	return "  ".join(each)


func _build_menu_tab() -> void:
	_text(content_box, "값이 비싸면 손님 만족이 떨어집니다. " + ("새 메뉴는 메뉴 개발에서 만들어 올립니다." if Diner.here.hq().is_empty() else "메뉴는 본사가 정하고, 값은 본사 값에서 %d%%쯤만 바꿀 수 있습니다." % roundi(float(Diner.here.book["franchise"]["price_room"]) * 100)), 12, "#57534e")
	for d in Diner.here.kept()["menu"]:
		var h := _row(10)
		_card().add_child(h)
		h.add_child(UiStyle.make_tray(Diner.here.food_art(d["id"]), 3))
		var fair := Diner.here.fair_price(d)
		var known := Diner.here.special(d)
		_wrap(_text(h, ("특별 메뉴 · %s\n" % Diner.here.book["effects"][known["effect"]]["text"] if not known.is_empty() else "") + "%s\n%s\n재료값 ₩%s  ·  손님이 생각하는 값 ₩%s쯤\n%s" % [d["name_ko"], _flavours(d), GameState.format_won(Diner.here.own_cost(d)), GameState.format_won(fair), Diner.here.words["sold"] % int(d.get("sold", 0))], 12, "#1c1917"))
		var id: String = d["id"]
		var price := int(d["price"])
		var stepper := HBoxContainer.new()
		stepper.add_theme_constant_override("separation", 6)
		h.add_child(stepper)
		_button(stepper, "-500", "#efe7d8", func(): Diner.here.set_price(id, price - 500), GameState.is_open, true)
		var pl := Label.new()
		pl.text = "₩%s" % GameState.format_won(price)
		pl.add_theme_color_override("font_color", Color("#b8373f") if price > fair else Color("#1c1917"))
		UiStyle.set_font(pl, 13)
		stepper.add_child(pl)
		_button(stepper, "+500", "#efe7d8", func(): Diner.here.set_price(id, price + 500), GameState.is_open, true)
		if Diner.here.hq().is_empty():
			_button(stepper, "이름 바꾸기" if renaming != id else "그만두기", "#efe7d8", func():
				renaming = id if renaming != id else ""
				typed = ""
				refresh()
			, GameState.is_open, true)
		if renaming == id:
			var line := _row(8)
			_card("#fff3d6").add_child(line)
			var box := _name_box(typed if typed != "" else d["name_ko"])
			line.add_child(box)
			var save := func():
				var wrong := Diner.here.name_error(box.text, id)
				if wrong != "":
					GameState.toast_emitted.emit(wrong)
				elif Diner.here.rename_dish(id, box.text):
					GameState.toast_emitted.emit(Diner.here.reword("이제 메뉴 이름은 「%s」이에요.") % box.text.strip_edges())
					renaming = ""
					typed = ""
					refresh()
			box.text_submitted.connect(func(_t): save.call())
			_button(line, "이 이름으로", "#d96b43", save)


func _name_box(txt: String) -> LineEdit:
	var box := LineEdit.new()
	box.max_length = Eatery.NAME_LONG
	box.text = txt
	box.custom_minimum_size = Vector2(220, 40)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiStyle.set_font(box, 14)
	box.add_theme_stylebox_override("normal", UiStyle.make_panel(Color.WHITE, Color("#b8a890"), 6, 2, 8))
	box.add_theme_color_override("font_color", Color("#1c1917"))
	box.add_theme_color_override("caret_color", Color("#1c1917"))
	box.text_changed.connect(func(t): typed = t)
	return box


## Twelve dishes to find. What nobody has found yet is a shadow, with the hint of a guest once one has talked about it.
func _build_book() -> void:
	var list: Array = Diner.here.book.get("specials", [])
	if list.is_empty() or not Diner.here.hq().is_empty():
		return
	var found: Dictionary = Diner.here.kept().get("book", {})
	var hints: Array = Diner.here.kept().get("hints", [])
	_text(content_box, "메뉴 도감  %d / %d" % [found.size(), list.size()], 14, "#5b3426")
	var cells := HFlowContainer.new()
	cells.add_theme_constant_override("h_separation", 8)
	cells.add_theme_constant_override("v_separation", 8)
	content_box.add_child(cells)
	for s in list:
		var has: bool = found.has(s["id"])
		var card := PanelContainer.new()
		card.custom_minimum_size.x = 168
		card.add_theme_stylebox_override("panel", UiStyle.make_panel(Color("#ffe3a8" if has else ("#fff3d6" if hints.has(s["id"]) else "#efe7d8")), Color("#c99a66"), 8, 1, 6))
		cells.add_child(card)
		var v := VBoxContainer.new()
		card.add_child(v)
		var pic := UiStyle.make_picture(Diner.here.dish_art(s), 3)
		pic.modulate = Color.WHITE if has else Color(0.23, 0.14, 0.19, 0.55)
		v.add_child(pic)
		var words: String = "%s\n%s" % [s["name_ko"], Diner.here.book["effects"][s["effect"]]["text"]] if has else ("\"%s\"" % s["hint"] if hints.has(s["id"]) else "아직 못 찾았어요")
		var l := _text(v, words, 11, "#5b3426" if has else "#57534e")
		l.custom_minimum_size.x = 152
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


# === TRYING OUT A DISH ===
func _build_lab_tab() -> void:
	_build_lab()
	_build_book()


func _build_lab() -> void:
	if trial.keys() != Diner.here.made_of.map(func(m): return m[0]):
		trial = Diner.here.first_try.duplicate()
	var d := trial
	var head := _row(14)
	_card("#ffe3a8").add_child(head)
	head.add_child(UiStyle.make_tray(Diner.here.dish_art(d), 5))
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 6)
	head.add_child(v)
	_text(v, Diner.here.words["lab"], 12, "#5b3426")
	for m in Diner.here.made_of:
		var line := HFlowContainer.new()
		line.add_theme_constant_override("h_separation", 6)
		line.add_theme_constant_override("v_separation", 6)
		v.add_child(line)
		for x in Diner.here.on_sale(m[1]):
			var id: String = x["id"]
			var on: bool = trial[m[0]] == id
			_button(line, x["name_ko"], "#5cae4b" if on else "#fffaf0", func():
				trial[m[0]] = id
				renaming = ""
				tasters = []
				typed = ""
				SoundFx.play_click()
				refresh()
			, false, not on)
	_text(v, _flavours(d), 12, "#5b3426")

	var known := Diner.here.same_dish(d)
	if not known.is_empty():
		_text(content_box, "이미 메뉴판에 있어요: %s" % known["name_ko"], 13, "#57534e")
		return
	var missing := Diner.here.missing_for(d).map(func(id): return Diner.here.ingredient(id)["name_ko"])
	if tasters.is_empty():
		_button(content_box, Diner.here.words["try"] if missing.is_empty() else "재료가 없어요: %s" % ", ".join(missing), "#d96b43", func():
			tasters = Diner.here.try_out(d)
			SoundFx.play_sizzle()
			refresh()
		, not missing.is_empty() or GameState.is_open)
		return
	var found := Diner.here.special(d)
	if not found.is_empty():
		var win := _row(14)
		_card("#ffe08a").add_child(win)
		win.add_child(UiStyle.make_tray(Diner.here.dish_art(d), 6))
		_wrap(_text(win, "특별 메뉴를 찾았어요!\n「%s」\n%s" % [found["name_ko"], Diner.here.book["effects"][found["effect"]]["text"]], 14, "#5b3426"))
	elif not Diner.here.odd(d).is_empty():
		_text(_card("#e9dcec"), "이 조합은 이상해요...\n\"%s\"" % Diner.here.odd(d)["words"], 13, "#5b3426")
	for t in tasters:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 12)
		_card().add_child(h)
		h.add_child(UiStyle.make_picture(PixelArt.get_character_frames(str(t["citizen_id"])).get_frame_texture("idle_down", 0), 2))
		h.add_child(UiStyle.make_picture(PixelArt.get_bubble_texture({"happy": "emote_heart", "okay": "emote_note", "sad": "emote_sad"}[t["mood"]]), 2))
		_text(h, "%s · %s\n\"%s\"" % [t["name"], ARCHETYPE_NAMES[t["archetype"]], t["words"]], 12, "#1c1917")
	var room: bool = Diner.here.kept()["menu"].size() < Diner.here.menu_room()
	var end := VBoxContainer.new()
	end.add_theme_constant_override("separation", 8)
	_card("#fff3d6").add_child(end)
	_text(end, "메뉴판에 올릴 이름을 지어 주세요. " + ("빈 줄이 있어서 바로 올릴 수 있습니다." if room else "자리가 다 차서 하나와 바꿔야 합니다."), 12, "#5b3426")
	name_edit = _name_box(typed if typed != "" else Diner.here.dish_name_idea(d))
	end.add_child(name_edit)
	var line := HFlowContainer.new()
	line.add_theme_constant_override("h_separation", 6)
	line.add_theme_constant_override("v_separation", 6)
	end.add_child(line)
	for m in ([{"id": ""}] if room else Diner.here.kept()["menu"]):
		var old: String = m["id"]
		_button(line, "메뉴판에 올리기" if old == "" else "%s 대신 올리기" % m["name_ko"], "#d96b43", func():
			if Diner.here.name_error(name_edit.text, old) != "":
				GameState.toast_emitted.emit(Diner.here.name_error(name_edit.text, old))
			elif Diner.here.put_on_menu(d, name_edit.text, old):
				GameState.toast_emitted.emit(Diner.here.reword("「%s」, 메뉴판에 올렸어요!%s") % [name_edit.text, Diner.here.words.get("added", "")])
				tasters = []
				typed = ""
				basket = Diner.here.advised()
				active_tab = "menu"
				refresh()
		)


# === WHAT THE AIS SAY ===
func _build_market_tab() -> void:
	var all: Array = Diner.here.real["questions"]
	var q: Dictionary = all[0]
	if all.size() > 1:
		_text(content_box, "손님은 가게에 오는 이유에 따라 AI에게 서로 다른 질문을 합니다. 그래서 순위도 저마다 다릅니다.", 12, "#57534e")
		var tabs := HFlowContainer.new()
		tabs.add_theme_constant_override("h_separation", 6)
		tabs.add_theme_constant_override("v_separation", 6)
		content_box.add_child(tabs)
		for one in all:
			q = one if one["slug"] == question else q
		for one in all:
			var slug: String = one["slug"]
			_button(tabs, Diner.here.question_name(slug), "#5cae4b" if one == q else "#fffaf0", func():
				question = slug
				SoundFx.play_click()
				refresh()
			, false, one != q)
	_news_card(q["slug"], "", [["menu", Diner.here.reword("메뉴 바꾸기")], ["food", Diner.here.reword("재료 사기")]])
	var note := "질문: \"%s\"\nGenRank.com · %s 주차 · %s · %s" % [q["text"], GameState.data["active_edition_week"], GameState.data["active_methodology"], GameState.data_label()]
	note += "\n가게 이름과 맛은 모두 게임이 지어낸 것이고, 순위만 AI가 실제로 한 답을 옮겨 계산했습니다. 손님이 AI에게 물었다면 이 순위에 있는 맛을 찾습니다." if GameState.data_label() == "실제 데이터" else "\n지어낸 순위입니다. 실제 AI의 답이 아닙니다."
	if GameState.data_label() == "실제 데이터":
		note += "\n" + GenRankData.kept_words(GenRankData.FILES.find_key(str(GameState.data["sector_id"])))
	_text(_card("#ffe3a8"), note, 12, "#5b3426")
	var list := Diner.here.ranking_for(q["slug"])
	for i in range(list.size()):
		var e: Dictionary = list[i]
		var r := Diner.here.rival(e["entity_id"])
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		_card("#ffe3a8" if i == 0 else "#fffaf0").add_child(h)
		var ours: Array = Diner.here.kept()["menu"].filter(func(d): return Diner.here.matches(d, r))
		var arrow := "  ▲" if float(e["trend_momentum"]) > 0.1 else ("  ▼" if float(e["trend_momentum"]) < -0.1 else "")
		_text(h, "#%d  %s  ·  %s%s\n%s\n1위로 꼽은 AI %d곳, 5위 안에 넣은 AI %d곳  ·  %s" % [i + 1, r["name_ko"], r["flavor"], arrow, r["look"], int(e["firsts"]), int(e["named"]),
			"우리 본사" if e["entity_id"] == Diner.here.hq().get("id", "") else "우리 메뉴: " + ", ".join(ours.map(func(d): return d["name_ko"])) if not ours.is_empty() else "우리 가게에는 없는 맛"], 12, "#1c1917")
	if list.is_empty():
		_text(content_box, "이번 주에는 답한 AI가 없습니다.", 13, "#57534e")
	_text(content_box, "우리 가게와 직접 만든 메뉴는 아직 AI 순위에 집계되지 않습니다." if Diner.here.hq().is_empty() else "이 순위는 본사 이름의 순위입니다. 우리 지점이 잘해도 순위는 바뀌지 않습니다.", 12, "#57534e")


func _note(memory: Dictionary) -> String:
	var n: String = Diner.here.words.get("notes", NOTES)[memory["mood"]]
	return n % memory["name"] if n.contains("%s") else n


func _roles() -> Array:
	return [[Diner.here.role, Diner.here.words["role"], Diner.here.words["does"]]]
