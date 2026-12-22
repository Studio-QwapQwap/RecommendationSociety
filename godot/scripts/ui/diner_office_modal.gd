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


func _tabs() -> Array:
	return [
		["food", "재료 사기"],
		["menu", "메뉴판"],
		["lab", "메뉴 개발"],
		["market", "AI 추천 순위"],
		["people", "단골 수첩"],
		["staff", "직원 채용"],
		["decor", "시설·인테리어"],
	]


func open_modal(tab: String = "food") -> void:
	basket = Diner.here.advised()
	super(tab if tab_buttons.has(tab) else "food")


func _build_tab() -> void:
	match active_tab:
		"food":
			_build_food_tab()
		"menu":
			_build_menu_tab()
		"lab":
			_build_lab_tab()
		_:
			super()


func _card(col: String = "#fffaf0") -> Container:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiStyle.make_panel(Color(col), Color("#c99a66"), 10, 1, 8))
	content_box.add_child(card)
	return card


func _button(parent: Node, txt: String, col: String, act: Callable, off: bool = false, light: bool = false) -> Button:
	var b := Button.new()
	b.text = txt
	b.disabled = off
	UiStyle.style_button(b, Color(col), Color("#1c1917") if light else Color.WHITE, Color(col).darkened(0.25), 12)
	b.pressed.connect(act)
	parent.add_child(b)
	return b


# === INGREDIENTS ===
func _build_food_tab() -> void:
	var evening: bool = Diner.here.kept()["evening"]
	var cost := Diner.here.basket_cost(basket)
	var top := _card("#ffe3a8")
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 6)
	top.add_child(tv)
	_text(tv, "내일 아침에 받을 재료를 고르세요. %s" % Diner.here.words["keeps"] if evening else "아침 시장은 어제저녁에 주문할 때보다 %d%% 비쌉니다. 모자란 것만 사세요." % roundi((float(Diner.here.book["day"]["morning_price"]) - 1.0) * 100.0), 12, "#5b3426")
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
			GameState.toast_emitted.emit("재료를 샀어요. " + ("내일 아침에 들어와요." if evening else "제자리에 넣어 뒀어요."))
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
		var l := _text(h, "%s  %d개 남음\n%d개 한 봉 ₩%s%s" % [x["name_ko"], Diner.here.left(id), x["pack"], GameState.format_won(int(x["pack"]) * Diner.here.price_of(id)),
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
		count.text = "%d봉" % n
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
	return "  ".join(names.keys().map(func(a): return "%s %s" % [names[a], "●".repeat(t[a]) + "○".repeat(3 - t[a])]))


func _build_menu_tab() -> void:
	_text(content_box, "값이 비싸면 손님 만족이 떨어집니다. 새 메뉴는 메뉴 개발에서 만들어 올립니다.", 12, "#57534e")
	for d in Diner.here.kept()["menu"]:
		var h := _row(10)
		_card().add_child(h)
		h.add_child(UiStyle.make_tray(Diner.here.food_art(d["id"]), 3))
		var fair := Diner.here.fair_price(d)
		_wrap(_text(h, "%s\n%s\n재료값 ₩%s  ·  손님이 생각하는 값 ₩%s쯤  ·  %s" % [d["name_ko"], _flavours(d), GameState.format_won(Diner.here.food_cost(d)), GameState.format_won(fair), Diner.here.words["sold"] % int(d.get("sold", 0))], 12, "#1c1917"))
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


# === TRYING OUT A DISH ===
func _build_lab_tab() -> void:
	if trial.keys() != Diner.here.made_of.map(func(m): return m[0]):
		trial = {"coat": "crispy", "sauce": "none"} if Diner.here.sector == Diner.sector else {"base": "espresso", "milk": "none", "flavor": "citrus"}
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
	var missing := Diner.here.parts(d).filter(func(id): return Diner.here.left(id) < 1).map(func(id): return Diner.here.ingredient(id)["name_ko"])
	if tasters.is_empty():
		_button(content_box, Diner.here.words["try"] if missing.is_empty() else "재료가 없어요: %s" % ", ".join(missing), "#d96b43", func():
			tasters = Diner.here.try_out(d)
			SoundFx.play_sizzle()
			refresh()
		, not missing.is_empty() or GameState.is_open)
		return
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
	name_edit = LineEdit.new()
	name_edit.max_length = 14
	name_edit.text = typed if typed != "" else Diner.here.dish_name_idea(d)
	name_edit.custom_minimum_size.y = 40
	UiStyle.set_font(name_edit, 14)
	name_edit.add_theme_stylebox_override("normal", UiStyle.make_panel(Color.WHITE, Color("#b8a890"), 6, 2, 8))
	name_edit.add_theme_color_override("font_color", Color("#1c1917"))
	name_edit.text_changed.connect(func(t): typed = t)
	end.add_child(name_edit)
	var line := HFlowContainer.new()
	line.add_theme_constant_override("h_separation", 6)
	line.add_theme_constant_override("v_separation", 6)
	end.add_child(line)
	for m in ([{"id": ""}] if room else Diner.here.kept()["menu"]):
		var old: String = m["id"]
		_button(line, "메뉴판에 올리기" if old == "" else "%s 대신 올리기" % m["name_ko"], "#d96b43", func():
			if name_edit.text.strip_edges() == "":
				GameState.toast_emitted.emit("이름을 먼저 지어 주세요.")
			elif Diner.here.put_on_menu(d, name_edit.text, old):
				GameState.toast_emitted.emit("메뉴판에 「%s」을(를) 올렸어요!" % name_edit.text)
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
		_text(content_box, "손님은 카페에 가는 이유에 따라 AI에게 서로 다른 질문을 합니다. 그래서 순위도 저마다 다릅니다.", 12, "#57534e")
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
	var note := "질문: \"%s\"\nGenRank.com · %s 주차 · %s · %s" % [q["text"], GameState.data["active_edition_week"], GameState.data["active_methodology"], GameState.data_label()]
	note += "\n가게 이름과 맛은 모두 게임이 지어낸 것이고, 순위만 AI가 실제로 한 답을 옮겨 계산했습니다. 손님이 AI에게 물었다면 이 순위에 있는 맛을 찾습니다." if GameState.data_label() == "실제 데이터" else "\n지어낸 순위입니다. 실제 AI의 답이 아닙니다."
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
			"우리 메뉴: " + ", ".join(ours.map(func(d): return d["name_ko"])) if not ours.is_empty() else "우리 가게에는 없는 맛"], 12, "#1c1917")
	if list.is_empty():
		_text(content_box, "이번 주에는 답한 AI가 없습니다.", 13, "#57534e")
	_text(content_box, "우리 가게와 직접 만든 메뉴는 아직 AI 순위에 집계되지 않습니다.", 12, "#57534e")


func _note(memory: Dictionary) -> String:
	var n: String = NOTES[memory["mood"]]
	return n % memory["name"] if n.contains("%s") else n


func _roles() -> Array:
	return [[Diner.here.role, Diner.here.words["role"], Diner.here.words["does"]]]
