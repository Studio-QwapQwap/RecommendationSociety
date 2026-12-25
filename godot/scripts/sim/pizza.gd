extends "res://scripts/sim/diner.gd"
## The pizza shop: people who like different things share one pizza. The shopkeeper decides how it is divided, stretches
## dough ahead of time, and looks after a wood oven whose pizzas have to be turned and whose fire burns down.
## Numbers: data/diner_pizza.json, answers of the AIs: data/genrank_pizza.json.
## A pizza is written "a", "a+b" (halves) or "a+b+c+d" (quarters, the same dish may come twice). fryers holds the pizzas
## in each oven: {"menu", "t", "turn": points lost by the turning, -1 while it has not been turned}.

var pile: Array = [] # stretched doughs, by dough
var fires := {} # oven id -> how high its fire is, 0 to 3


func _init() -> void:
	sector = "pizza"
	made_of = [["dough", "doughs"], ["sauce", "sauces"], ["topping", "toppings"]]
	always = ["kit"]
	first_try = {"dough": "thin", "sauce": "tomato", "topping": "mushroom"}
	food_word = "피자"
	axis_words = {"cheese": "치즈 듬뿍한", "spicy": "매콤한", "sweet": "달콤한", "crisp": "바삭한"}
	words = {
		"keeps": "도우는 사흘, 버섯은 나흘, 소스는 이레가 지나면 버려야 합니다.", "axes": {"cheese": "치즈", "spicy": "매운맛", "sweet": "단맛", "crisp": "바삭함"}, "sold": "지금까지 %d번 주문",
		"lab": "도우, 소스, 토핑을 골라 한 판 구워 보세요. 동네 사람 셋이 맛을 봐 줍니다.", "try": "한 판 구워서 맛보이기", "pick": "AI가 추천한 피자집", "tossed": "버린 피자: %d판",
		"role": "주방 직원 (만수)", "does": "도우부터 화덕, 자르기까지 맡아 음식 내는 곳에 올려 둡니다. 주문, 서빙, 계산은 사장님이 합니다. 하루 손님이 열 팀을 넘으면 큰 도움이 됩니다.",
	}
	spots = {
		"kit_fridge": [[0, 0], [1, 0]], "kit_stretch": [[2, 0]], "kit_topping": [[4, 0]], "kit_woodoven": [[7, 0], [7, 2]], "kit_cutpass": [[10, 4], [8, 4]], "counter": [[4, 4]],
		"table_set": [[17, 2], [24, 2], [17, 6], [24, 6], [30, 2], [30, 6], [11, 7], [5, 7]],
	}


func _ready() -> void:
	plan = {
		"kitchen": Rect2i(0, 0, 14, 4), "bar": Rect2i(0, 4, 12, 1), "gate": Rect2i(12, 4, 2, 1), "side": Rect2i(14, 0, 1, 5), "pc": Rect2i(12, 0, 2, 1),
		"on_bar": ["kit_cutpass", "counter"], "floor": "brick_red", "wall": "tile_wall_pizza", "till": "prop_till_pizza", "table": "prop_table_pizza",
		"racks": "prop_flour_rack", "bar_tile": "tile_bar_pizza", "hood": "prop_peel_rack", "hood_at": Vector2(106, 146),
	}
	book = Catalog._read("diner_pizza.json")
	real = Catalog._read("genrank_pizza.json")


func start(shop_name: String, use_test_data: bool, _head_office: String = "", draw: int = 0) -> void:
	super(shop_name, use_test_data, "", draw)


## The three brands the AIs name most stand for places whose taste the first ingredients can already make.
func _owners(rng: RandomNumberGenerator) -> Array:
	var first: Array = []
	var later: Array = []
	for r in book["rivals"]:
		(first if int(r["from_day"]) == 1 else later).append(r["id"])
	_shuffle(first, rng)
	later.append(first.pop_back())
	_shuffle(later, rng)
	return first + later


func _shuffle(list: Array, rng: RandomNumberGenerator) -> void:
	for i in range(list.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var t = list[i]
		list[i] = list[j]
		list[j] = t


func _first_pieces() -> Array:
	return [
		_piece("fridge-1", "kit_fridge", 0, 0), _piece("stretch-1", "kit_stretch", 2, 0), _piece("topping-1", "kit_topping", 4, 0), _piece("oven-1", "kit_woodoven", 7, 0),
		_piece("pass-1", "kit_cutpass", 10, 4), _piece("counter-main", "counter", 4, 4),
		_piece("table-1", "table_set", 17, 2), _piece("table-2", "table_set", 24, 2),
		_piece("table-3", "table_set", 17, 6), _piece("table-4", "table_set", 24, 6),
	]


func _practice_guest() -> Array:
	var team: Dictionary = super()[0]
	team["people"] = ["cit-next-door", "cit-across"]
	team["friend"] = "cit-across"
	team["tastes"] = ["regular", "explorer"]
	return [team]


# === ONE PIZZA, SEVERAL TASTES ===
## The same pizza always gets the same name: four quarters of one kind are a whole one.
func pie_id(cells: Array) -> String:
	var ids: Array = kept()["menu"].map(func(m): return m["id"]).filter(func(id): return cells.has(id))
	var n := cells.size()
	while n > 1 and ids.all(func(id): return cells.count(id) * n / cells.size() % 2 == 0):
		n /= 2
	var out: Array = []
	for id in ids:
		for k in range(cells.count(id) * n / cells.size()):
			out.append(id)
	return "+".join(out)


func dish(id: String) -> Dictionary:
	if not id.contains("+"):
		return _find(kept()["menu"], id)
	var cells: Array = Array(id.split("+")).map(func(x): return _find(kept()["menu"], x))
	if cells.any(func(c): return c.is_empty()):
		return {}
	var names: Array = cells.map(func(c): return str(c["name_ko"]).trim_suffix(" 피자"))
	var sum: int = cells.reduce(func(s, c): return s + int(c["price"]), 0)
	return cells[0].merged({"id": id, "halves": cells, "name_ko": "%s 반, %s 반" % names if cells.size() == 2 else "네 칸 피자",
		"price": roundi(sum / float(cells.size()) / 1000.0) * 1000 + int(book["cells"][str(cells.size())]["price"])}, true)


func short_name(menu_id: String) -> String:
	return ["", "", "반반 피자", "", "네 칸 피자"][menu_id.split("+").size()] if menu_id.contains("+") else str(dish(menu_id)["name_ko"])


## Sauce and topping are counted in quarters.
func amount(d: Dictionary, id: String) -> int:
	if not (id.begins_with("sauce_") or id.begins_with("top_")):
		return 1
	var cells: Array = d.get("halves", [d])
	return cells.filter(func(c): return id in ["sauce_" + str(c["sauce"]), "top_" + str(c["topping"])]).size() * 4 / cells.size()


func fair_price(d: Dictionary) -> int:
	return roundi(food_cost(d) * 3.2 / 1000.0) * 1000 + (int(book["cells"][str(d["halves"].size())]["price"]) if d.has("halves") else 0)


func suits(archetype: String, d: Dictionary) -> int:
	if not d.has("halves"):
		return super(archetype, d)
	return roundi(d["halves"].reduce(func(sum, c): return sum + suits(archetype, c), 0) / float(d["halves"].size()))


## How one of so many people likes a pizza: everybody eats an equal share and starts with what suits them best.
func share_joy(archetype: String, d: Dictionary, people: int) -> float:
	var cells: Array = d.get("halves", [d])
	var each: Array = cells.map(func(c): return suits(archetype, c))
	each.sort()
	var hunger := 1.0 / people
	var joy := 0.0
	while hunger > 0.0001:
		var bite := minf(hunger, 1.0 / cells.size())
		joy += float(each.pop_back()) * bite * people
		hunger -= bite
	return joy


func _liking(team: Dictionary, d: Dictionary) -> float:
	var tastes: Array = team["tastes"]
	var n: float = tastes.reduce(func(sum, a): return sum + share_joy(a, d, tastes.size()), 0.0) / tastes.size()
	if tastes.size() > 1 and str(team["ask"].get("rival", "")) != "":
		# rate() takes 10 off for what somebody was promised; a table that got it is pleased all the same
		n += float(book["ask_score"]["met"]) + 10.0 if team["hoped"] else float(book["ask_score"]["missed"])
	if tastes.size() > 2 and d.get("halves", [d]).any(func(c): return special(c).get("effect", "") == "kids"):
		n += float(book["effects"]["kids"]["score"])
	return n


## What a whole table would think of a pizza before it is baked.
func table_joy(team: Dictionary, d: Dictionary) -> float:
	return _liking(team.merged({"hoped": _met(team, d)}, true), d) - (10.0 if _met(team, d) else 0.0) - _price_loss(d)


func _met(team: Dictionary, d: Dictionary) -> bool:
	var want := rival(str(team["ask"].get("rival", "")))
	return not want.is_empty() and d.get("halves", [d]).any(func(c): return matches(c, want))


## The best way to divide a pizza among them, as cells. A simpler pizza wins when it is as good.
func best_split(team: Dictionary) -> Array:
	var best: Array = []
	var top := -INF
	var offer := on_offer().map(func(d): return d["id"])
	for a in offer:
		for b in offer:
			for c in (offer if a <= b else []):
				for d in (offer if b <= c else []):
					if c > d:
						continue
					for cells in ([[a]] if a == d else ([[a, d]] if a == b and c == d else [])) + [[a, b, c, d]]:
						if not one_dough(cells):
							continue
						var pie := dish(pie_id(cells))
						var joy: float = table_joy(team, pie) - 1.5 * float(pie.get("halves", [pie]).size())
						if joy > top and can_make(pie):
							top = joy
							best = cells
	return best


func one_dough(cells: Array) -> bool:
	return cells.all(func(id): return dish(id)["dough"] == dish(cells[0])["dough"])


## The shopkeeper has divided the pizza. False when there is not enough left for it.
func divide(team: Dictionary, cells: Array) -> bool:
	var id := pie_id(cells)
	if cells.is_empty() or cells.has("") or not one_dough(cells) or not can_make(dish(id)):
		return false
	team["split"] = false
	team["hoped"] = _met(team, dish(id))
	_order(team, id)
	return true


func matches(d: Dictionary, r: Dictionary) -> bool:
	return r["match"].keys().all(func(k): return d[k] == r["match"][k])


func asks_for(team: Dictionary) -> String:
	var r := rival(team["ask"]["rival"])
	return "%s에서 %s의 %s를 추천하던데, 여기도 비슷한 거 있어요?" % [team["ask"]["ai_name"], r["name_ko"], r["flavor"]]


## The two things somebody likes best, for the small print under their face.
func short_likes(archetype: String) -> String:
	var like: Dictionary = book["types"][archetype]["like"]
	var axes: Array = like.keys().filter(func(a): return int(like[a]) >= 2)
	axes.sort_custom(func(a, b): return int(like[a]) > int(like[b]))
	return " ".join(axes.slice(0, 2).map(func(a): return {"cheese": "치즈", "spicy": "매콤", "sweet": "달콤", "crisp": "바삭"}[a]))


# === THE DAY ===
func open_day() -> void:
	super()
	pile = []
	fires = {}
	for o in pieces("kit_woodoven"):
		fryers[o["id"]] = []
		fires[o["id"]] = float(book["fire"]["levels"])


func end_practice() -> void:
	super()
	pile = []
	fires = {}


## Who comes along: neighbours who have no visit of their own today, then people from further away.
func _guests() -> Array:
	var out := super()
	var busy := {}
	for t in out:
		busy[t["citizen_id"]] = true
	var others: Array = GameState.data["citizens"].map(func(c): return c["id"]).filter(func(id): return not busy.has(id))
	for i in range(GameState.data["citizens"].size(), 34):
		others.append("cit-%d" % i)
	for t in out:
		var who := str(t["citizen_id"])
		var roll := GameState._daily_roll("how many", who)
		var n := 0
		for chance in book["team_size"]:
			n += 1
			roll -= float(chance)
			if roll <= 0.0:
				break
		t["people"] = [who]
		t["tastes"] = [t["archetype"]]
		while t["people"].size() < n and not others.is_empty():
			var id := str(others.pop_front())
			var known := GameState.find_citizen(id)
			t["people"].append(id)
			t["tastes"].append(known["archetype"] if not known.is_empty() else GameState.ARCHETYPES[int(GameState._daily_roll("taste", id) * GameState.ARCHETYPES.size())])
		t["friend"] = t["people"][1] if t["people"].size() > 1 else ""
		if str(t["hello"]).ends_with(" 자리 있나요?"):
			t["hello"] = "여기 %s 자리 있나요?" % ["한 명", "두 명", "세 명", "네 명"][t["people"].size() - 1]
	return out


func _tick_kitchen(d: float) -> void:
	for id in fryers:
		var slow := float(book["fire"]["low_slows"]) if low_fire(id) else 1.0
		fires[id] = maxf(0.0, float(fires[id]) - d / float(book["fire"]["drops_every"]))
		for x in fryers[id]:
			var before := cook_state(x["t"])
			x["t"] += d / slow
			if cook_state(x["t"]) != before:
				SoundFx.play_ready() if before == "raw" else SoundFx.play_too_long()
			elif x["turn"] < 0 and float(x["t"]) >= float(fry_times()["turn_from"]) and float(x["t"]) - d / slow < float(fry_times()["turn_from"]):
				SoundFx.play_ready()
	for p in plates:
		p["t"] += d


func low_fire(oven: String) -> bool:
	return float(fires.get(oven, 3.0)) <= float(book["fire"]["low"])


func fry_times() -> Dictionary:
	return book["fry"].merged({"turn_by": book["first_days"]["turn_by"], "brown": book["first_days"]["brown"], "burnt": book["first_days"]["burnt"]}, true) if first_days() else book["fry"]


func pass_room() -> int:
	return 3 * pieces("kit_cutpass").size()


## Places in the ovens nobody is on the way to.
func oil_free() -> int:
	var n := fryers.size() * fryer_room()
	for f in fryers.values():
		n -= f.size()
	return n - [me, cook].filter(func(w): return w["hands"].get("kind", "") == "topped" or w["work"].get("id", "") == "top").size()


## Dough on the pile still counts, whatever is on a started pizza is gone already.
func can_make(d: Dictionary) -> bool:
	if d.is_empty():
		return false
	for id in parts(d):
		var there := left(id) + pile.count(id.trim_prefix("dough_"))
		for key in _ordered():
			var open := to_start(key)
			if open > 0 and parts(dish(key)).has(id):
				there -= open * amount(dish(key), id)
		if there < amount(d, id):
			return false
	return true


## The dough to stretch next: what the open orders need first, then what the board uses most. "" when the pile is high enough.
func next_dough(room: int) -> String:
	var spare := pile.duplicate()
	var begun := {}
	for t in _by_wait("food"):
		var id: String = t["menu"]
		begun[id] = int(begun.get(id, under_way(id))) - 1
		if begun[id] >= 0:
			continue
		var need: String = dish(id)["dough"]
		if spare.has(need):
			spare.erase(need)
		elif left("dough_" + need) > 0:
			return need
	if pile.size() >= room or seconds > float(book["day"]["last_call"]) or practice:
		return ""
	var best := ""
	var most := 0.0
	for d in kept()["menu"]:
		var kind: String = d["dough"]
		var users: int = kept()["menu"].filter(func(m): return m["dough"] == kind).size()
		var want := users / float(pile.count(kind) + 1)
		if want > most and left("dough_" + kind) > 0:
			most = want
			best = kind
	return best


# === WORK ===
func tasks(who: Dictionary) -> Array:
	if not GameState.is_open or not who["work"].is_empty():
		return []
	var out: Array = []
	var h: Dictionary = who["hands"]
	var need: Dictionary = book["seconds"]
	var bin := _task("toss", pieces("kit_stretch")[0]["id"], "버리기", need["toss"])
	match str(h.get("kind", "")):
		"topped":
			for id in fryers:
				if fryers[id].size() < fryer_room():
					out.append(_task("bake", id, "화덕에 넣기", need["bake"]))
			out.append(bin)
			return out
		"baked":
			for o in pieces("kit_cutpass"):
				out.append(_task("cut", o["id"], "%s 자르기" % short_name(h["menu"]), need["cut"]))
			if cook_state(h["cooked"]) in ["burnt", "raw"] or waiting_for(h["menu"]) == 0:
				out.push_front(bin)
			else:
				out.append(bin)
			return out
		"plate":
			for t in _by_wait("food").filter(func(t): return t["menu"] == h["menu"]):
				out.append(_task("serve", t["table"], "%s 내기" % short_name(h["menu"]), float(need["serve"]) + float(book["orders"]["each_seconds"]) * extras(t).size(), t["id"]))
			if plates.size() < pass_room():
				for o in pieces("kit_cutpass"):
					out.append(_task("shelve", o["id"], "피자 내려놓기", 0.3))
			if waiting_for(h["menu"]) == 0:
				out.append(bin)
			return out
	var times := fry_times()
	for id in fryers:
		for x in fryers[id]:
			if cook_state(x["t"]) != "raw" and not _taken("lift", id, who):
				out.append(_task("lift", id, "피자 꺼내기 (%s)" % {"good": "딱 좋아요", "brown": "조금 탔어요", "burnt": "탔어요"}[cook_state(x["t"])], need["lift"]))
				break
		if fryers[id].any(func(x): return x["turn"] < 0 and float(x["t"]) >= float(times["turn_from"]) and cook_state(x["t"]) == "raw") and not _taken("turn", id, who):
			out.append(_task("turn", id, "피자 돌리기", need["turn"]))
	for id in fryers:
		if low_fire(id) and not _taken("wood", id, who):
			out.append(_task("wood", id, "장작 넣기 (불이 약해요)", need["wood"]))
	for p in plates:
		if waiting_for(p["menu"]) > 0:
			out.append(_task("take", pieces("kit_cutpass")[0]["id"], "%s 들기" % short_name(p["menu"]), 0.2))
			break
	for t in _by_wait("order"):
		out.append(_task("order", t["table"], "주문 받기", float(need["order"]) + float(need["order_each"]) * party(t).size(), t["id"]))
	for t in teams:
		if t["phase"] == "pay" and t.get("at_counter", false):
			out.append(_task("pay", "counter", "%s님 계산하기" % t["citizen_name"], need["pay"], t["id"]))
			break
	var dirty: Array = tables.keys().filter(func(id): return tables[id]["dirty"]).map(func(id): return _task("clear", id, "식탁 치우기", need["clear"]))
	if teams.any(func(t): return t["phase"] == "line"): # an empty table is urgent now
		out = dirty + out
	else:
		out.append_array(dirty)
	var menu := next_dish()
	if menu != "" and oil_free() > 0 and pile.has(dish(menu)["dough"]) and not _taken("top", "", who):
		out.append(_task("top", pieces("kit_topping")[0]["id"], "%s 토핑 올리기" % short_name(menu), float(need["top"]) + float(need["top_cell"]) * dish(menu).get("halves", [0]).size()))
	var dough := next_dough(int(book["pile"]["cook_keeps" if who == cook else "room"]))
	if dough != "" and not _taken("stretch", "", who):
		out.append(_task("stretch", pieces("kit_stretch")[0]["id"], "%s 펴기 (%d장 있음)" % [_find(book["doughs"], dough)["name_ko"], pile.size()], need["stretch"]))
	for id in fryers:
		if not low_fire(id) and float(fires[id]) <= float(book["fire"]["levels"]) - 1.0 and not _taken("wood", id, who):
			out.append(_task("wood", id, "장작 넣기", need["wood"]))
		if not fryers[id].is_empty() and fryers[id].all(func(x): return cook_state(x["t"]) == "raw"): # too early, but nobody stops you
			out.append(_task("lift", id, "피자 꺼내기 (덜 익었어요)", need["lift"]))
	return out


func cook_tasks() -> Array:
	return tasks(cook).filter(func(t): return t["id"] in ["stretch", "top", "bake", "turn", "wood", "cut", "toss"] or (t["id"] == "lift" and not t["label"].contains("덜 익")))


func begin(who: Dictionary, task: Dictionary) -> void:
	super(who, task)
	if who["work"].get("id", "") == task["id"]:
		match str(task["id"]):
			"bake", "wood":
				SoundFx.play_sizzle()
			"stretch", "top":
				SoundFx.play_box_pickup()


func _finish(who: Dictionary, task: Dictionary) -> void:
	var h: Dictionary = who["hands"]
	match str(task["id"]):
		"stretch":
			var dough := next_dough(int(book["pile"]["room"]))
			if dough != "":
				_use("dough_" + dough)
				pile.append(dough)
				SoundFx.play_shelf_stock()
		"top":
			var id := next_dish()
			if id != "" and pile.has(dish(id)["dough"]):
				var d := dish(id)
				pile.erase(d["dough"])
				for part in parts(d):
					if not part.begins_with("dough_"):
						for k in range(amount(d, part)):
							_use(part)
				who["hands"] = {"kind": "topped", "menu": id}
				SoundFx.play_shelf_stock()
		"bake":
			if fryers[task["at"]].size() < fryer_room():
				fryers[task["at"]].append({"menu": h["menu"], "t": 0.0, "turn": -1})
				who["hands"] = {}
		"turn":
			var times := fry_times()
			var raw: Array = fryers[task["at"]].filter(func(x): return x["turn"] < 0 and float(x["t"]) >= float(times["turn_from"]))
			raw.sort_custom(func(a, b): return a["t"] > b["t"])
			if not raw.is_empty():
				raw[0]["turn"] = 0 if float(raw[0]["t"]) <= float(times["turn_by"]) else int(times["late_turn_loss"])
				SoundFx.play_click()
		"lift":
			var pies: Array = fryers[task["at"]].duplicate()
			pies.sort_custom(func(a, b): return a["t"] > b["t"])
			if not pies.is_empty():
				fryers[task["at"]].erase(pies[0])
				who["hands"] = {"kind": "baked", "menu": pies[0]["menu"], "cooked": pies[0]["t"], "turn": pies[0]["turn"] if pies[0]["turn"] >= 0 else int(book["fry"]["not_turned_loss"])}
				SoundFx.play_box_pickup()
		"wood":
			fires[task["at"]] = minf(float(book["fire"]["levels"]), float(fires[task["at"]]) + 1.0)
			SoundFx.play_shelf_stock()
		"cut":
			var plate := {"menu": h["menu"], "cooked": h["cooked"], "turn": h["turn"], "t": 0.0}
			if who == cook:
				plates.append(plate)
				who["hands"] = {}
			else:
				who["hands"] = plate.merged({"kind": "plate"})
			SoundFx.play_shelf_stock()
		"shelve":
			plates.append({"menu": h["menu"], "cooked": h["cooked"], "turn": h["turn"], "t": h["t"]})
			who["hands"] = {}
		"toss":
			who["hands"] = {}
			tally["burnt"] += 1
			GameState._push_log("피자 한 판을 버렸어요.")
		_:
			super(who, task)


func food_art(menu_id: String) -> Texture2D:
	return pie_art(dish(menu_id), "s")


func dish_art(d: Dictionary) -> Texture2D:
	return pie_art(d, "m")


## size: "s" for bubbles, "m" on tables and in hands, "l" to divide it. eaten: quarters that are gone.
func pie_art(d: Dictionary, size: String, state: String = "good", eaten: int = 0) -> Texture2D:
	return PixelArt.get_pie_texture(d.get("halves", [d]).map(func(c): return [c["dough"], c["sauce"], c["topping"]]), size, state, eaten)


# === GUESTS DECIDE ===
## Somebody alone orders like anywhere else. A table with different tastes leaves it to the shopkeeper.
func _take_order(team: Dictionary) -> void:
	if party(team).size() < 2 or on_offer().is_empty():
		super(team)
		return
	team["phase"] = "choose"
	team["split"] = true
	GameState.modal_paused = true
	must_choose.emit(team)


func review(team: Dictionary) -> String:
	if team.has("tip") or party(team).size() < 2 or cook_state(team["cooked"]) in ["raw", "burnt"]:
		return super(team)
	var d := dish(team["menu"])
	var mood := verdict(team)
	if team["score"] < 60 and (team["cold"] or team["wait"] > patience("long")):
		return super(team)
	if int(team.get("turn", 0)) >= int(book["fry"]["not_turned_loss"]) and mood != "happy":
		return "한쪽만 까맣게 탔어요."
	if team["hoped"] and mood in ["happy", "okay"]:
		return "%s에서 말한 맛이 여기도 있네요!" % team["ask"]["ai_name"]
	if mood == "happy":
		return "한 판으로 다 같이 만족했어요!" if d.has("halves") else "다 같은 걸 좋아하네요. 잘 먹었어요!"
	if mood == "okay":
		return "맛있게 나눠 먹었어요."
	var joys: Array = team["tastes"].map(func(a): return share_joy(a, d, team["tastes"].size()))
	if joys.max() - joys.min() > 25.0:
		return "저는 좋았는데, 같이 온 사람이 별로래요." if joys[0] > joys.min() else "같이 온 사람만 신났네요."
	return "음, 우리 입맛에는 안 맞았어요."


func _serve(team: Dictionary, plate: Dictionary) -> void:
	super(team, plate)
	team["turn"] = plate.get("turn", 0)


func close_day() -> Dictionary:
	var over := pile.size()
	pile = []
	var receipt := super()
	if over > 0:
		receipt["news"].append("펴 둔 도우 %d장은 말라서 버렸어요." % over)
	return receipt


# === THE ORDER FOR TOMORROW ===
func _packs_for(guests: int) -> Dictionary:
	var out := {}
	var menu: Array = kept()["menu"]
	for x in in_use():
		var id: String = x["id"]
		var part := menu.filter(func(d): return parts(d).has(id)).size() / float(menu.size())
		var need := 0
		if id == "kit":
			need = guests
		elif x.has("price"):
			need = ceili(guests * float(x["per_team"]) * 1.8)
		elif id.begins_with("dough_"):
			need = ceili(guests * minf(1.0, part + 0.1)) if part > 0.0 else 0
		else: # quarters; tables choose what suits them, so a bit more of each than its share
			need = ceili(guests * 4 * minf(1.0, part + 0.15)) if part > 0.0 else 0
		out[id] = maxi(0, ceili(float(need - left(id)) / int(x["pack"])))
	return out


func advised() -> Dictionary:
	var out := _packs_for(teams_today() + 1)
	while not fits(out): # less of what there is most of already
		var most := ""
		for id in out:
			if int(out[id]) > 0 and int(ingredient(id)["room"]) > 0 and (most == "" or _shelf_life(id, out) > _shelf_life(most, out)):
				most = id
		if most == "":
			break
		out[most] = int(out[most]) - 1
	return out


## Pizzas that what is there and what is ordered would last for.
func _shelf_life(id: String, basket: Dictionary) -> float:
	return (left(id) + int(basket[id]) * int(ingredient(id)["pack"])) / (1.0 if id.begins_with("dough_") else 4.0)


func fridge_used(basket: Dictionary = {}) -> int:
	var n := 0
	for x in book["ingredients"]:
		if int(x["room"]) > 0:
			var count: int = left(x["id"]) + int(basket.get(x["id"], 0)) * int(x["pack"])
			n += count if x["id"].begins_with("dough_") else ceili(count / float(x["pack"])) * int(x["room"])
	return n


func sample_of(x: Dictionary) -> int:
	return 4 if x.get("unit", "") == "조각분" else 1


func dish_name_idea(d: Dictionary) -> String:
	return special(d)["name_ko"] if not special(d).is_empty() else "%s 피자" % _find(book["toppings"], d["topping"])["name_ko"].get_slice(" ", 1 if d["topping"] == "salami" else 0).replace("치즈만", "치즈")


func _doughs() -> int:
	return book["doughs"].reduce(func(sum, x): return sum + left(x["uses"]), 0)


func _good_morning() -> String:
	return "아침이에요. 냉장고에 도우 %d장이 있어요." % _doughs()


func runs_short() -> String:
	return "도우가 모자라요 (%d장). 재료 사러 가기" % _doughs() if _doughs() < teams_today() else ""


func in_fridge() -> String:
	return "도우 %d장" % _doughs()


# === A DAY LEFT HALFWAY ===
func live() -> Dictionary:
	return super().merged({"pile": pile, "fires": fires})


func restore(l: Dictionary) -> void:
	super(l)
	pile = l.get("pile", [])
	fires = l.get("fires", {})
	for id in fryers:
		fires.get_or_add(id, float(book["fire"]["levels"]))
