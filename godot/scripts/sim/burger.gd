extends "res://scripts/sim/diner.gd"
## The burger shop: everybody orders and pays at the till, takes a numbered flag to a table and gets a burger of their own.
## Four in ten want something changed. Patties are smashed, flipped and kept warm in a drawer; the shopkeeper stacks each
## burger as the slip says, and what is stacked is what the guest gets. Noon and evening are crowded.
## Numbers: data/diner_burger.json, answers of the AIs: data/genrank_burger.json.
## fryers holds what is in the oil, grills the patties on each griddle: {"id", "t", "flipped": seconds since, -1 before, "loss"}.
## A layer of a burger is the id of its ingredient, or "onion" from the kit that goes with every burger.

const FAR := "far" # a dish that is not on the board: a guest wants what an AI said about a place far away

var grills := {}
var drawer: Array = [] # warm patties, oldest first: {"id", "loss", "t"}
var returned := 0 # trays on the return shelf
var stacking := {} # the burger in the window: {"team", "n"}


func _init() -> void:
	sector = "burger"
	order_first = true
	made_of = [["bun", "buns"], ["patty", "patties"], ["sauce", "sauces"], ["topping", "toppings"]]
	always = ["kit"]
	first_try = {"bun": "sesame", "patty": "beef", "sauce": "house", "topping": "cheese"}
	food_word = "버거"
	axis_words = {"meaty": "고기 맛 진한", "spicy": "매콤한", "sweet": "달콤한", "crunch": "아삭한"}
	words = {
		"keeps": "번과 고기는 사흘, 채소는 이틀, 소스는 이레가 지나면 버려야 합니다.", "axes": {"meaty": "고기 맛", "spicy": "매운맛", "sweet": "단맛", "crunch": "아삭함"}, "sold": "지금까지 %d개",
		"lab": "번, 고기, 소스, 토핑을 골라 하나 만들어 보세요. 동네 사람 셋이 맛을 봐 줍니다.", "try": "하나 만들어서 맛보이기", "pick": "AI가 추천한 햄버거집", "tossed": "버린 패티: %d장",
		"role": "주방 직원 (만수)", "does": "철판과 튀김기를 보고, 쪽지대로 버거를 쌓아 쟁반에 올려 둡니다. 주문, 서빙, 퇴식대는 사장님이 합니다. 점심과 저녁에 줄이 길어지면 큰 도움이 됩니다.",
	}
	spots = {
		"kit_fridge": [[0, 0], [1, 0]], "kit_griddle": [[3, 0], [3, 2]], "kit_drawer": [[6, 0], [7, 0]], "kit_fries": [[8, 0], [9, 0]], "kit_stack": [[8, 4]], "kit_tray": [[10, 4]], "counter": [[4, 4]], "tray_return": [[21, 0], [22, 0]],
		"table_set": [[17, 2], [24, 2], [17, 6], [24, 6], [30, 2], [30, 6], [11, 7], [5, 7]],
	}


func _ready() -> void:
	plan = {
		"kitchen": Rect2i(0, 0, 14, 4), "bar": Rect2i(0, 4, 12, 1), "gate": Rect2i(12, 4, 2, 1), "side": Rect2i(14, 0, 1, 5), "pc": Rect2i(12, 0, 2, 1),
		"on_bar": ["kit_stack", "kit_tray", "counter"], "floor": "diner_check", "wall": "tile_wall_burger", "till": "prop_till_burger", "table": "prop_table_booth",
		"racks": "prop_bun_rack", "bar_tile": "tile_bar_burger", "hood": "prop_order_rail", "hood_at": Vector2(140, 145),
	}
	book = Catalog._read("diner_burger.json")
	real = Catalog._read("genrank_burger.json")


func start(shop_name: String, use_test_data: bool, _head_office: String = "", draw: int = 0) -> void:
	super(shop_name, use_test_data, "", draw)


func _owners(rng: RandomNumberGenerator) -> Array:
	return _early_owners(rng)


func _first_pieces() -> Array:
	return [
		_piece("fridge-1", "kit_fridge", 0, 0), _piece("griddle-1", "kit_griddle", 3, 0), _piece("drawer-1", "kit_drawer", 6, 0), _piece("fries-1", "kit_fries", 8, 0),
		_piece("stack-1", "kit_stack", 8, 4), _piece("tray-1", "kit_tray", 10, 4), _piece("counter-main", "counter", 4, 4), _piece("return-1", "tray_return", 21, 0),
		_piece("table-1", "table_set", 17, 2), _piece("table-2", "table_set", 24, 2),
		_piece("table-3", "table_set", 17, 6), _piece("table-4", "table_set", 24, 6),
	]


func _practice_guest() -> Array:
	var team: Dictionary = super()[0]
	team["people"] = ["cit-next-door"]
	team["tastes"] = ["regular"]
	return [team]


# === BURGERS ===
func dish(id: String) -> Dictionary:
	if not id.begins_with(FAR):
		return super(id)
	var d: Dictionary = book["far"]["clues"][int(id.trim_prefix(FAR))]["like"].duplicate()
	d.merge({"id": id, "bun": "sesame", "name_ko": book["far"]["name_ko"]})
	d["price"] = fair_price(d)
	return d


func amount(d: Dictionary, id: String) -> int:
	return int(_find(book["patties"], d.get("patty", "")).get("n", 1)) if id.begins_with("patty_") else 1


func fair_price(d: Dictionary) -> int:
	return roundi(food_cost(d) * 2.6 / 500.0) * 500


func matches(d: Dictionary, r: Dictionary) -> bool:
	return r["match"].keys().all(func(k): return d.get(k, "") == r["match"][k])


func asks_for(team: Dictionary) -> String:
	var r := rival(team["ask"]["rival"])
	return "%s에서 %s의 %s를 추천하던데, 여기도 비슷한 거 있어요?" % [team["ask"]["ai_name"], r["name_ko"], str(r["flavor"]).trim_suffix("를")]


## The layers of a burger as the slip wants it: {"layers": {id: how many}, "aside": whether the sauce comes in a cup}
func wanted(burger: Dictionary) -> Dictionary:
	var d := dish(burger["menu"])
	var out := {"onion": 1}
	for id in parts(d):
		if id != "kit":
			out[id] = amount(d, id)
	var aside := false
	for c in burger["changes"]:
		match str(c["kind"]):
			"no":
				out.erase(c["id"])
			"more":
				out[c["id"]] = int(out[c["id"]]) + 1
			"aside":
				aside = true
	return {"layers": out, "aside": aside}


## In the order a burger is built.
func in_order(layers: Dictionary) -> Array:
	var out: Array = []
	for start_with in ["bun_", "patty_", "top_", "sauce_", "onion"]:
		for id in layers:
			if str(id).begins_with(start_with):
				for k in range(int(layers[id])):
					out.append(id)
	return out


func layer_name(id: String) -> String:
	return "양파" if id == "onion" else str(ingredient(id)["name_ko"])


## What can be reached at the stacking place: what the board needs, and what an open order needs. [[name, ids], ...]
func trays() -> Array:
	var ids := {}
	for d in kept()["menu"] + _open_burgers().map(func(b): return dish(b["menu"])):
		for id in parts(d):
			ids[id] = true
	var out: Array = []
	for g in [["번", "bun_"], ["고기", "patty_"], ["토핑", "top_"], ["소스", "sauce_"]]:
		out.append([g[0], book["ingredients"].map(func(x): return x["id"]).filter(func(id): return ids.has(id) and id.begins_with(g[1]))])
	out[2][1].append("onion")
	return out


func warm(id: String) -> int:
	return drawer.filter(func(p): return p["id"] == id).size()


## How well what was stacked fits the slip: {"loss", "exact", "words"}
func judge(burger: Dictionary, layers: Array, aside: bool) -> Dictionary:
	var rules: Dictionary = book["stack"]
	var got := {}
	for id in layers:
		got[id] = int(got.get(id, 0)) + 1
	if str(burger["menu"]).begins_with(FAR):
		var like := dish(burger["menu"])
		var right: int = ["patty", "sauce", "topping"].filter(func(k):
			var id := str(_find(book[{"patty": "patties", "sauce": "sauces", "topping": "toppings"}[k]], like[k])["uses"])
			return int(got.get(id, 0)) == amount(like, id)).size()
		return {"loss": 0.0, "exact": right >= int(book["far"]["need"]), "right": right, "words": ""}
	var want := wanted(burger)
	var loss := 0.0
	var says := ""
	for id in want["layers"]:
		if int(got.get(id, 0)) < int(want["layers"][id]):
			loss += float(rules["wrong"])
			says = "%s%s 빠졌는데요?" % [layer_name(id), _subject(layer_name(id))] if says == "" else says
	for id in got:
		if int(got[id]) > int(want["layers"].get(id, 0)):
			var not_wanted: bool = burger["changes"].any(func(c): return c["kind"] == "no" and c["id"] == id)
			loss += float(rules["left_in" if not_wanted else "wrong"])
			if not_wanted:
				says = "%s 빼 달라고 했는데 들어 있어요." % layer_name(id)
			elif says == "":
				says = "%s%s 왜 들어 있죠?" % [layer_name(id), _subject(layer_name(id))]
	if aside != want["aside"]:
		loss += float(rules["wrong"])
		says = "소스는 따로 달라고 했는데요." if says == "" else says
	return {"loss": minf(loss, float(rules["most"])), "exact": loss == 0.0, "words": says}


## 이 or 가, by whether the last letter ends in a consonant.
func _subject(word: String) -> String:
	var last := word.unicode_at(word.length() - 1)
	return "이" if last >= 0xAC00 and last <= 0xD7A3 and (last - 0xAC00) % 28 > 0 else "가"


# === THE DAY ===
func open_day() -> void:
	super()
	grills = {}
	drawer = []
	returned = 0
	stacking = {}
	for o in pieces("kit_griddle"):
		grills[o["id"]] = []
	for o in pieces("kit_fries"):
		fryers[o["id"]] = []
	tally.merge({"burgers": 0, "exact": 0, "streak": 0, "flag": 0})


func end_practice() -> void:
	super()
	grills = {}
	drawer = []
	stacking = {}
	returned = 0


func teams_today() -> int:
	var n := float(book["day"]["teams"]) + (float(GameState.data["reputation"]) - 3.0) * 4.0 + GameState.regular_count() * 0.5
	n += minf(4.0, pieces("table_set").size() - 4.0) - (1.0 if GameState.data.get("bad_word", false) else 0.0)
	n -= float(book["first_days"]["fewer_teams"]) if first_days() else 0.0
	n += int(book["effects"]["photo"]["teams"]) if int(kept().get("photo_day", 0)) == int(GameState.data["day"]) else 0
	return clampi(roundi(n), 8, GameState.data["citizens"].size() - 2)


## Noon and evening take more than their share of the guests.
func _guests() -> Array:
	var out := _with_company(super())
	var last := float(book["day"]["last_call"])
	var whole := _crowd_until(last)
	for t in out:
		var part := (float(t["at"]) - 3.0) / (last - 3.0) * whole
		var at := 3.0
		while at < last and _crowd_until(at) < part:
			at += 1.0
		t["at"] = at
	return out


func _crowd_until(at: float) -> float:
	var day: Dictionary = book["day"]
	var n := (at - 3.0) * float(day["calm_times"])
	for r in day["rush"]:
		n += maxf(0.0, minf(at, float(r[1])) - float(r[0])) * (float(day["rush_times"]) - float(day["calm_times"]))
	return n


## Which crowded time it is at this second of the day, -1 for a calm one.
func rush_at(at: float) -> int:
	for i in range(book["day"]["rush"].size()):
		if at >= float(book["day"]["rush"][i][0]) and at < float(book["day"]["rush"][i][1]):
			return i
	return -1


func tick(delta: float) -> void:
	var before := rush_at(seconds + float(book["precook"]["ahead"]))
	super(delta)
	var now := rush_at(seconds + float(book["precook"]["ahead"]))
	if now >= 0 and now != before and GameState.is_open and not practice:
		GameState.toast_emitted.emit("곧 %s 시간이에요! 패티를 미리 구워 서랍에 넣어 두세요." % book["day"]["rush_names"][now])


func grill_times() -> Dictionary:
	if not first_days():
		return book["grill"]
	var out: Dictionary = book["grill"].duplicate()
	for k in ["flip_by", "side_burnt", "good_until", "burnt"]:
		out[k] = float(out[k]) * float(book["first_days"]["slower"])
	return out


## "raw", "flip" (turn it now), "late" (still turn it), "back" (the other side is cooking), "good", "brown", "burnt"
func patty_state(p: Dictionary) -> String:
	var g := grill_times()
	if float(p["flipped"]) < 0.0:
		var t := float(p["t"])
		return "raw" if t < g["flip_from"] else ("flip" if t <= g["flip_by"] else ("late" if t <= g["side_burnt"] else "burnt"))
	var t := float(p["flipped"])
	return "back" if t < g["ready"] else ("good" if t <= g["good_until"] else ("brown" if t <= g["burnt"] else "burnt"))


func _tick_kitchen(d: float) -> void:
	for g in grills.values():
		for p in g:
			var before := patty_state(p)
			p["t" if float(p["flipped"]) < 0.0 else "flipped"] += d
			var now := patty_state(p)
			if now != before:
				if now in ["flip", "good"]:
					SoundFx.play_ready()
				elif now in ["late", "brown", "burnt"]:
					SoundFx.play_too_long()
	for f in fryers.values():
		for x in f.duplicate():
			x["t"] += d
			if x["t"] >= float(ingredient(x["side"])["fry"]): # the basket comes up by itself
				f.erase(x)
				sides_done[x["side"]] = int(sides_done.get(x["side"], 0)) + int(x["n"])
				SoundFx.play_ready()
	var cold := 0
	for p in drawer.duplicate():
		p["t"] += d
		if p["t"] > float(book["drawer"]["good_seconds"]) and not practice:
			drawer.erase(p)
			cold += 1
	if cold > 0:
		tally["burnt"] += cold
		GameState._push_log("서랍에서 오래된 패티 %d장을 버렸어요." % cold)
	for t in teams:
		for b in t.get("burgers", []):
			if b["state"] == "done" and t["phase"] in ["seat", "food"]:
				b["t"] += d


func line() -> Array:
	return teams.filter(func(t): return t["phase"] in ["line", "choose"])


func at_door(team: Dictionary) -> void:
	if team["phase"] != "come":
		return
	if line().size() >= int(book["line"]["room"]):
		tally["line"] += 1
		_go(team, "", "줄이 너무 기네요. 다음에 올게요.")
	else:
		team["phase"] = "line"
		team["t"] = 0.0


func sat_down(team: Dictionary) -> void:
	if team["phase"] == "seat":
		team["phase"] = "food"


func _tick_team(team: Dictionary, d: float) -> void:
	match str(team["phase"]):
		"line":
			team["t"] += d
			if me["work"].get("team", "") != team["id"] and team["t"] > float(book["line"]["patience"]) * (float(book["first_days"]["patience"]) if first_days() else 1.0):
				tally["line"] += 1
				_go(team, "waited", "빈자리가 안 나네요. 다음에 올게요." if free_table() == "" else "줄이 안 줄어드네요. 다음에 올게요.")
		"seat", "food":
			team["wait"] += d
			if team["wait"] > patience("leave") and stacking.get("team", "") != team["id"]:
				tally["left"] += 1
				tally["sold"] -= 1
				GameState.data["cash"] = int(GameState.data["cash"]) - int(team["paid_sum"])
				tally["revenue"] -= int(team["paid_sum"])
				if me["hands"].get("team", "") == team["id"]:
					me["hands"] = {}
				for id in team["sides"]: # bags that were fried for them go to the next ones
					if not _is_fried(id):
						kept()["pantry"].get_or_add(id, []).append([int(GameState.data["day"]), 1])
				_go(team, "waited", "너무 오래 걸리네요. 돈은 돌려받을게요.")
		"eat":
			team["t"] -= d
			if team["t"] <= 0.0:
				var room := returned + teams.filter(func(t): return t.get("carries", false)).size() < tray_room()
				tables[team["table"]] = {"team": "", "dirty": not room}
				team["carries"] = room
				_leave(team)


func tray_room() -> int:
	return int(book["trays"]["room"]) * pieces("tray_return").size()


## Somebody who has eaten put their tray on the shelf by the door.
func tray_back(team: Dictionary) -> void:
	if team.get("carries", false):
		team["carries"] = false
		returned += 1
		SoundFx.play_click()


func gone(team: Dictionary) -> void:
	tray_back(team)
	super(team)


# === WHAT IS STILL TO BE MADE ===
## Every burger that is not done, the longest waiting team first.
func _open_burgers() -> Array:
	var out: Array = []
	for t in _waiting():
		out.append_array(t["burgers"].filter(func(b): return b["state"] != "done"))
	return out


func _waiting() -> Array:
	var out := teams.filter(func(t): return t["phase"] in ["seat", "food"])
	out.sort_custom(func(a, b): return int(a["flag"]) < int(b["flag"]))
	return out


## What the open burgers will use up, by ingredient.
func _spoken_for() -> Dictionary:
	var out := {}
	for b in _open_burgers():
		out["kit"] = int(out.get("kit", 0)) + 1
		var want: Dictionary = wanted(b)["layers"]
		for id in want:
			out[id] = int(out.get(id, 0)) + int(want[id])
	return out


## A free table is not needed to promise a burger, only what goes into it.
func can_make(d: Dictionary) -> bool:
	if d.is_empty():
		return false
	var spoken := _spoken_for()
	return parts(d).all(func(id): return left(id) + (cooked(id) if id.begins_with("patty_") else 0) - int(spoken.get(id, 0)) >= amount(d, id))


## Patties on the griddle and in the drawer.
func cooked(id: String) -> int:
	return warm(id) + grills.values().reduce(func(n, g): return n + g.filter(func(p): return p["id"] == id and patty_state(p) != "burnt").size(), 0)


## The next patties to put down: {"id", "n", "ahead"}, {} when there are enough.
func next_patties() -> Dictionary:
	var free := grill_free()
	if free <= 0:
		return {}
	var spare := {}
	for b in _open_burgers():
		for id in wanted(b)["layers"]:
			if id.begins_with("patty_"):
				spare[id] = int(spare.get(id, cooked(id))) - int(wanted(b)["layers"][id])
				if spare[id] < 0 and left(id) > 0:
					return {"id": id, "n": mini(mini(free, left(id)), _short(id)), "ahead": false}
	if practice or seconds > float(book["day"]["last_call"]) - 5.0:
		return {}
	var most := ""
	var best := 0.0
	var extra := 0
	for x in book["ingredients"]:
		var id: String = x["id"]
		if id.begins_with("patty_"):
			var users: int = kept()["menu"].filter(func(d): return parts(d).has(id)).size()
			var over := int(spare.get(id, cooked(id)))
			extra += maxi(0, over)
			if left(id) > 0 and users / float(maxi(0, over) + 1) > best:
				best = users / float(maxi(0, over) + 1)
				most = id
	var goal := int(book["precook"]["rush" if rush_at(seconds + float(book["precook"]["ahead"])) >= 0 or rush_at(seconds) >= 0 else "calm"])
	return {"id": most, "n": mini(mini(free, left(most)), goal - extra), "ahead": true} if most != "" and extra < goal else {}


## How many of these the open burgers need beyond what is cooked.
func _short(id: String) -> int:
	return int(_spoken_for().get(id, 0)) - cooked(id)


func grill_free() -> int:
	return grills.values().reduce(func(n, g): return n + int(book["grill"]["room"]) - g.size(), 0)


## The next burger somebody can stack: its patties are warm, and nobody else has it in hand.
func next_burger(who: Dictionary) -> Dictionary:
	var there := {}
	for t in _waiting():
		for b in t["burgers"]:
			if b["state"] != "todo" or (is_same(who, cook) and str(b["menu"]).begins_with(FAR)): # only the shopkeeper heard the guest
				continue
			var need: Dictionary = wanted(b)["layers"]
			var here_too := true
			for id in need:
				if id.begins_with("patty_"):
					there[id] = int(there.get(id, warm(id))) - int(need[id])
					here_too = here_too and there[id] >= 0
			if here_too:
				return {"team": t["id"], "n": b["n"]}
	return {}


func burger(at: Dictionary) -> Dictionary:
	var t := _team(str(at.get("team", "")))
	return t["burgers"][int(at["n"])] if t.has("burgers") else {}


## "치즈버거 (양파 빼고, 치즈 하나 더)"
func slip(b: Dictionary) -> String:
	var said := change_words(b)
	return str(dish(b["menu"])["name_ko"]) + (" (%s)" % ", ".join(said) if not said.is_empty() else "")


func change_words(b: Dictionary) -> Array:
	return b["changes"].map(func(c): return {"no": "%s 빼고", "more": "%s 하나 더", "aside": "소스 따로%s"}[c["kind"]] % ("" if c["kind"] == "aside" else short_layer(c["id"])))


func short_layer(id: String) -> String:
	return "양파" if id == "onion" else str(_find(book["toppings"], id.trim_prefix("top_")).get("short", ingredient(id)["name_ko"]))


func tray_ready(team: Dictionary) -> bool:
	return team["phase"] == "food" and team["burgers"].all(func(b): return b["state"] == "done") and side_ready(team)


func side_ready(team: Dictionary) -> bool:
	return team["sides"].all(func(id): return int(sides_done.get(id, 0)) >= team["sides"].count(id))


## What to fry next and how many bags of it: {"id", "n"} or {}.
func next_fries() -> Dictionary:
	var spare := sides_done.duplicate()
	for f in fryers.values():
		for x in f:
			spare[x["side"]] = int(spare.get(x["side"], 0)) + int(x["n"])
	var first := ""
	var n := 0
	for t in _waiting():
		for id in t["sides"]:
			spare[id] = int(spare.get(id, 0)) - 1
			if spare[id] < 0:
				first = id if first == "" else first
				n += int(id == first)
	return {"id": first, "n": mini(n, int(ingredient(first)["batch"]))} if first != "" else {}


# === WORK ===
func tasks(who: Dictionary) -> Array:
	if not GameState.is_open or not who["work"].is_empty() or (not is_same(who, cook) and not stacking.is_empty()):
		return []
	var out: Array = []
	var h: Dictionary = who["hands"]
	var need: Dictionary = book["seconds"]
	if h.get("kind", "") == "tray":
		var team := _team(h["team"])
		if not team.is_empty() and team["phase"] == "food":
			out.append(_task("serve", team["table"], "%d번 쟁반 내기" % team["flag"], need["serve"], team["id"]))
		out.append(_task("shelve", pieces("kit_tray")[0]["id"], "쟁반 내려놓기", 0.3))
		return out
	for id in grills:
		var ready: Array = grills[id].filter(func(p): return patty_state(p) in ["good", "brown", "burnt"])
		if not ready.is_empty() and not _taken("lift", id, who):
			var worst := "good"
			for p in ready:
				worst = patty_state(p) if patty_state(p) == "burnt" or worst == "good" else worst
			out.append(_task("lift", id, "패티 %d장 서랍에 넣기 (%s)" % [ready.size(), {"good": "딱 좋아요", "brown": "조금 탔어요", "burnt": "탄 건 버려요"}[worst]], float(need["lift"]) + float(need["lift_each"]) * ready.size()))
		var turn: Array = grills[id].filter(func(p): return patty_state(p) in ["flip", "late"])
		if not turn.is_empty() and not _taken("flip", id, who):
			out.append(_task("flip", id, "패티 %d장 뒤집기" % turn.size(), float(need["flip"]) + float(need["flip_each"]) * turn.size()))
	if not is_same(who, cook):
		for t in _waiting():
			if tray_ready(t):
				out.append(_task("take", pieces("kit_tray")[0]["id"], "%d번 쟁반 들기" % t["flag"], 0.2, t["id"]))
				break
		for t in line().slice(0, 1):
			if t["phase"] == "line" and t.get("at_counter", false) and free_table() != "":
				out.append(_task("order", "counter", "주문받고 계산하기", float(need["order"]) + float(need["order_each"]) * party(t).size(), t["id"]))
	if returned >= tray_room() or (line().size() > 0 and free_table() == ""):
		out.append_array(_tidy())
	var fries := next_fries()
	if not fries.is_empty() and not _taken("fries", "", who):
		for id in fryers:
			if fryers[id].is_empty():
				out.append(_task("fries", id, "%s %d봉지 튀기기" % [ingredient(fries["id"])["name_ko"], fries["n"]], need["fries"]))
				break
	var meat := next_patties()
	if not meat.is_empty() and not _taken("smash", "", who):
		for id in grills:
			if grills[id].size() < int(book["grill"]["room"]):
				var job := _task("smash", id, "%s %d장%s 굽기" % [ingredient(meat["id"])["name_ko"], meat["n"], " 미리" if meat["ahead"] else ""], float(need["smash"]) + float(need["smash_each"]) * int(meat["n"]))
				job["ahead"] = meat["ahead"]
				out.append(job)
				break
	var b := next_burger(who)
	if not b.is_empty():
		var job := _task("stack", pieces("kit_stack")[0]["id"], ("%s 직접 쌓기" if GameState.has_staff(role) and str(burger(b)["menu"]).begins_with(FAR) else "%s 쌓기") % short_name(burger(b)["menu"]), need["cook_stack"], b["team"])
		job["n"] = b["n"]
		if not out.is_empty() and out[-1].get("ahead", false): # what is ordered comes before what may be
			out.insert(out.size() - 1, job)
		else:
			out.append(job)
	for t in _tidy():
		if not out.any(func(o): return o["id"] == t["id"] and o["at"] == t["at"]):
			out.append(t)
	return out


func _tidy() -> Array:
	var out: Array = []
	if returned >= 4:
		out.append(_task("empty", pieces("tray_return")[0]["id"], "퇴식대 비우기 (쟁반 %d개)" % returned, book["seconds"]["empty"]))
	for id in tables:
		if tables[id]["dirty"]:
			out.append(_task("clear", id, "식탁 치우기", book["seconds"]["clear"]))
	return out


func cook_tasks() -> Array:
	return tasks(cook).filter(func(t): return t["id"] in ["lift", "flip", "smash", "fries", "stack"])


func begin(who: Dictionary, task: Dictionary) -> void:
	if task["id"] == "stack" and is_same(who, me):
		var b := next_burger(me)
		if who["work"].is_empty() and stacking.is_empty() and not b.is_empty() and GameState.is_open:
			stacking = b
			burger(b)["state"] = "busy"
			must_choose.emit({"stack": b})
		return
	super(who, task)
	if who["work"].get("id", "") != task["id"]:
		return
	match str(task["id"]):
		"stack":
			var b := next_burger(cook)
			who["work"].merge({"team": b["team"], "n": b["n"]}, true)
			burger(b)["state"] = "busy"
		"smash", "fries":
			SoundFx.play_sizzle()


## The burger in the window is left for later.
func put_off() -> void:
	var b := burger(stacking) if not stacking.is_empty() else {}
	if not b.is_empty():
		b["state"] = "todo"
	stacking = {}


## The lid goes on: what was stacked is used up and lies on the tray.
func stacked(layers: Array, aside: bool) -> bool:
	var b := burger(stacking) if not stacking.is_empty() else {}
	if b.is_empty() or not can_close(layers):
		return false
	_build(b, layers, aside)
	var streak := int(tally["streak"])
	var need: Dictionary = book["seconds"]
	var secs := maxf(0.15, float(need["stack_live"]) - minf(float(book["stack"]["streak_most"]), float(book["stack"]["streak_each"]) * streak))
	me["work"] = {"id": "wrap", "at": pieces("kit_stack")[0]["id"], "label": "", "seconds": secs, "team": stacking["team"], "n": stacking["n"], "left": secs, "total": secs}
	b["state"] = "busy"
	stacking = {}
	return true


## A bun and some meat are the least there is to a burger.
func can_close(layers: Array) -> bool:
	return layers.any(func(id): return id.begins_with("bun_")) and layers.any(func(id): return id.begins_with("patty_"))


func _build(b: Dictionary, layers: Array, aside: bool) -> void:
	_use("kit")
	var loss := 0.0
	for id in layers:
		if id.begins_with("patty_"):
			for p in drawer:
				if p["id"] == id:
					loss = maxf(loss, float(p["loss"]))
					drawer.erase(p)
					break
		elif id != "onion":
			_use(id)
	var j := judge(b, layers, aside)
	b.merge({"layers": layers, "aside": aside, "loss": j["loss"], "exact": j["exact"], "right": int(j.get("right", 0)), "words": j["words"], "burnt": loss, "t": 0.0}, true)
	tally["burgers"] += 1
	tally["exact"] += int(j["exact"])
	tally["streak"] = int(tally["streak"]) + 1 if j["exact"] else 0
	if j["exact"] and not str(b["menu"]).begins_with(FAR):
		var hand: Dictionary = kept().get_or_add("hand", {})
		hand[b["menu"]] = int(hand.get(b["menu"], 0)) + 1


## Whether this dish has been stacked often enough to do it without thinking.
func knows(menu_id: String) -> bool:
	return int(kept().get("hand", {}).get(menu_id, 0)) >= 3


## Everything the board says, without a look at the slip.
func by_heart(b: Dictionary) -> Array:
	return in_order(wanted({"menu": b["menu"], "changes": []})["layers"])


func _finish(who: Dictionary, task: Dictionary) -> void:
	match str(task["id"]):
		"order":
			var team := _team(task["team"])
			if team.get("phase", "") == "line":
				_take_order(team)
		"smash":
			var meat := next_patties()
			if not meat.is_empty():
				for k in range(mini(int(meat["n"]), int(book["grill"]["room"]) - grills[task["at"]].size())):
					_use(meat["id"])
					grills[task["at"]].append({"id": meat["id"], "t": 0.0, "flipped": -1.0, "loss": 0.0})
				SoundFx.play_sizzle()
		"flip":
			for p in grills[task["at"]]:
				if patty_state(p) in ["flip", "late"]:
					p["loss"] = float(book["grill"]["late_flip_loss"]) if patty_state(p) == "late" else 0.0
					p["flipped"] = 0.0
			SoundFx.play_sizzle()
		"lift":
			var burnt := 0
			for p in grills[task["at"]].duplicate():
				var state := patty_state(p)
				if state in ["good", "brown", "burnt"]:
					grills[task["at"]].erase(p)
					if state == "burnt":
						burnt += 1
					else:
						drawer.append({"id": p["id"], "loss": float(p["loss"]) + (float(book["grill"]["late_loss"]) if state == "brown" else 0.0), "t": 0.0})
			if burnt > 0:
				tally["burnt"] += burnt
				GameState._push_log("탄 패티 %d장을 버렸어요." % burnt)
			SoundFx.play_box_pickup()
		"fries":
			var f := next_fries()
			if not f.is_empty() and fryers[task["at"]].is_empty():
				fryers[task["at"]].append({"side": f["id"], "n": f["n"], "menu": "", "t": 0.0})
		"stack", "wrap":
			var b := burger(task)
			if b.is_empty():
				return
			if task["id"] == "stack":
				var w := wanted(b)
				_build(b, in_order(w["layers"]), w["aside"])
			b["state"] = "done"
			SoundFx.play_shelf_stock()
			var team := _team(task["team"])
			if is_same(who, me) and tray_ready(team) and who["hands"].is_empty():
				_take_tray(who, team)
		"take":
			var team := _team(task["team"])
			if team.has("burgers") and tray_ready(team):
				_take_tray(who, team)
		"shelve":
			var team := _team(who["hands"].get("team", ""))
			if not team.is_empty():
				for id in team["sides"]:
					sides_done[id] = int(sides_done.get(id, 0)) + 1
			who["hands"] = {}
		"serve":
			var team := _team(task["team"])
			if team.get("phase", "") == "food":
				_serve(team, {})
			who["hands"] = {}
		"empty":
			returned = 0
			SoundFx.play_shelf_stock()
		_:
			super(who, task)


func _take_tray(who: Dictionary, team: Dictionary) -> void:
	for id in team["sides"]:
		sides_done[id] = int(sides_done[id]) - 1
	who["hands"] = {"kind": "tray", "team": team["id"]}
	SoundFx.play_box_pickup()


func food_art(menu_id: String) -> Texture2D:
	return dish_art(dish(menu_id))


func dish_art(d: Dictionary) -> Texture2D:
	return burger_art(in_order(parts(d).filter(func(id): return id != "kit").reduce(func(out, id): out[id] = amount(d, id); return out, {"onion": 1})), "s", true)


## The layers as they were stacked, from the bottom up. size: "s" on tables and buttons, "l" in the window.
func burger_art(layers: Array, size: String, lid: bool) -> Texture2D:
	return PixelArt.get_burger_texture(layers, size, lid)


# === GUESTS DECIDE ===
func _take_order(team: Dictionary) -> void:
	var offer := on_offer()
	if offer.is_empty():
		tally["none"] += 1
		_go(team, "sold_out", "재료가 떨어졌다고요? 아쉽네요.")
		return
	var want := rival(str(team["ask"].get("rival", "")))
	if want.has("far"):
		for i in range(book["far"]["clues"].size()):
			if int(book["far"]["clues"][i]["from_day"]) <= int(GameState.data["day"]) and can_make(dish(FAR + str(i))):
				_order(team, FAR + str(i))
				return
	elif not want.is_empty():
		for d in offer:
			if matches(d, want):
				team["hoped"] = true
				_order(team, d["id"])
				return
		team["phase"] = "choose"
		GameState.modal_paused = true
		must_choose.emit(team)
		return
	_order(team, _favourite(team, 0, offer))


func _favourite(team: Dictionary, i: int, offer: Array) -> String:
	if practice:
		return offer[0]["id"]
	var wish := func(d): return suits(team["tastes"][i], d) - _price_loss(d) + 12.0 * GameState._daily_roll("whim", str(team["people"][i]) + str(d["id"]))
	offer.sort_custom(func(a, b): return wish.call(a) > wish.call(b))
	return offer[0]["id"]


## Everybody says what they want, the till takes the money, and a flag goes to the table.
func _order(team: Dictionary, menu_id: String) -> void:
	team["menu"] = menu_id
	team["burgers"] = []
	team["sides"] = []
	team["drinks"] = []
	team["sets"] = 0
	team["missing"] = false
	tally["flag"] += 1
	team["flag"] = tally["flag"]
	team["wait"] = 0.0
	_seat(team, free_table())
	for i in range(party(team).size()):
		var who := str(team["people"][i])
		var offer := on_offer()
		if i > 0 and offer.is_empty():
			team["missing"] = true
			break
		var b := {"n": i, "menu": menu_id if i == 0 else _favourite(team, i, offer), "changes": [], "state": "todo", "t": 0.0, "loss": 0.0, "burnt": 0.0, "words": ""}
		b["changes"] = _changes(b, who)
		team["burgers"].append(b)
		_and_more(team, who, b)
	var sum := bill(team)
	team["paid_sum"] = sum
	GameState.data["cash"] = int(GameState.data["cash"]) + sum
	tally["revenue"] += sum
	tally["sold"] += 1
	tally["sides"] = int(tally.get("sides", 0)) + team["sides"].size()
	tally["drinks"] = int(tally.get("drinks", 0)) + team["drinks"].size()
	if str(team["ask"].get("rival", "")) != "":
		tally["ai"] += 1
	team["words"] = _order_words(team)
	GameState._push_log("%s: \"%s\" (+₩%s)" % [team["citizen_name"], team["words"], GameState.format_won(sum)])
	SoundFx.play_coin()
	GameState.sale_completed.emit(sum)


## What one of them wants done differently.
func _changes(b: Dictionary, who: String) -> Array:
	var d := dish(b["menu"])
	if b["menu"].begins_with(FAR):
		return []
	var top := "top_" + str(d["topping"])
	if practice:
		return [{"kind": "no", "id": "onion"}, {"kind": "more", "id": top}]
	var roll := GameState._daily_roll("change", who) / float(book["stack"]["change_chance"])
	if roll < 0.4:
		return [{"kind": "no", "id": "onion"}]
	if roll < 0.75 and left(top) - int(_spoken_for().get(top, 0)) >= 2:
		return [{"kind": "more", "id": top}]
	return [{"kind": "aside", "id": ""}] if roll < 1.0 else []


## Fries and a drink make a set; some only want a drink.
func _and_more(team: Dictionary, who: String, b: Dictionary) -> void:
	if practice:
		return
	var thirsty := has_effect(b["menu"], "thirst")
	var side := ""
	if GameState._daily_roll("set", who) < float(book["set"]["chance"]):
		side = _pick_extra("side", GameState._daily_roll("which side", who))
		team["missing"] = team["missing"] or side == ""
	if side != "":
		team["sides"].append(side)
		_use(side)
	if side == "" and not thirsty and GameState._daily_roll("soft", who) > 0.4:
		return
	var drink := _pick_extra("drink", GameState._daily_roll("which drink", who))
	if drink == "":
		team["missing"] = true
		return
	team["drinks"].append(drink)
	_use(drink)
	team["sets"] += int(side != "")


func extras(team: Dictionary) -> Array:
	return team.get("sides", []) + team.get("drinks", [])


func bill(team: Dictionary) -> int:
	var more := int(book["stack"].get("more_price", 0))
	return team["burgers"].reduce(func(sum, b): return sum + price_now(dish(b["menu"])) + more * b["changes"].filter(func(c): return c["kind"] == "more").size(), 0) \
		+ extras(team).reduce(func(sum, id): return sum + int(ingredient(id)["price"]), 0) - int(team["sets"]) * int(book["set"]["off"])


func _order_words(team: Dictionary) -> String:
	var b: Dictionary = team["burgers"][0]
	if b["menu"].begins_with(FAR):
		return str(book["far"]["line"])
	var said := change_words(b)
	var n: int = team["burgers"].size()
	return "%s%s%s 주세요!" % [short_name(b["menu"]), " 포함해서 버거 %d개" % n if n > 1 else " 하나", ", " + ", ".join(said) if not said.is_empty() else ""]


## 0 to 100 for one burger in the hands of the person who ordered it.
func _judge(team: Dictionary, b: Dictionary) -> float:
	var d := dish(b["menu"])
	if b["menu"].begins_with(FAR):
		return (72.0 + float(book["far"]["score"]) * (int(b["right"]) - 1) if b["exact"] else 45.0) - float(b["burnt"])
	return suits(team["tastes"][int(b["n"])], d) - _price_loss(d) - float(b["loss"]) - float(b["burnt"])


func _serve(team: Dictionary, _plate: Dictionary) -> void:
	team["phase"] = "eat"
	team["t"] = float(book["seconds"]["eat"])
	var n: float = team["burgers"].reduce(func(sum, b): return sum + _judge(team, b), 0.0) / team["burgers"].size()
	team["cold"] = team["burgers"].any(func(b): return b["t"] > float(book["cold"]["after"]) and not has_effect(b["menu"], "no_cold"))
	n -= float(book["cold"]["loss"]) if team["cold"] else 0.0
	n -= float(book["orders"]["missing_loss"]) if team["missing"] else 0.0
	n -= 10.0 if team["hoped"] else 0.0
	if party(team).size() > 1 and team["burgers"].any(func(b): return has_effect(b["menu"], "kids")):
		n += float(book["effects"]["kids"]["score"])
	team["late"] = team["wait"] > patience("very_long")
	n -= float(book["wait"]["very_long_loss"]) if team["late"] else (float(book["wait"]["long_loss"]) if team["wait"] > patience("long") else 0.0)
	var decor := {}
	for o in GameState.data["layout"]["objects"]:
		if o["kind"] == "decor":
			decor[o["def_id"]] = true
	team["score"] = clampi(roundi(n + minf(5.0, decor.size() * 1.5)), 0, 100)
	SoundFx.play_consult_chime()


func _is_far(team: Dictionary) -> bool:
	return str(team["menu"]).begins_with(FAR)


func review(team: Dictionary) -> String:
	if practice:
		return book["setup"]["neighbour"]["happy" if team["burgers"][0]["exact"] else "sad"]
	if team.has("tip"):
		return team["tip"]
	var wrong: Array = team["burgers"].filter(func(b): return b["words"] != "")
	if not wrong.is_empty():
		return wrong[0]["words"]
	if _is_far(team):
		return "거기까지 안 가도 되겠네요! 정말 비슷해요." if team["burgers"][0]["exact"] else "말한 거랑은 좀 다르지만, 이것도 먹을 만하네요."
	if team["score"] < 60:
		if team["burgers"].any(func(b): return b["burnt"] >= float(book["grill"]["late_loss"])):
			return "고기가 좀 탔어요."
		if team["cold"]:
			return "다 식어서 나왔어요."
		if team["wait"] > patience("long"):
			return "맛보다 기다린 게 기억나요."
		if not odd(dish(team["menu"])).is_empty():
			return odd(dish(team["menu"]))["words"]
	var kind: Dictionary = book["types"][team["archetype"]]
	var changed: bool = team["burgers"].any(func(b): return not b["changes"].is_empty())
	match verdict(team):
		"happy":
			if team["hoped"]:
				return "%s 맛이랑 비슷해요. AI 말 듣길 잘했네요!" % rival(team["ask"]["rival"])["name_ko"]
			return "말한 대로 딱 만들어 주셨네요!" if changed and GameState._daily_roll("thanks", team["id"]) < 0.5 else _own_words(kind, "happy", team.get("first", false))
		"okay":
			return "맛있게 먹었어요."
		"meh":
			return "%s만큼은 아니네요." % rival(team["ask"]["rival"])["name_ko"] if team["hoped"] else "음, 그냥 그래요."
	return _own_words(kind, "sad", team.get("first", false))


## They paid when they ordered, so all that is left is what they think of it.
func _leave(team: Dictionary) -> void:
	var mood := verdict(team)
	tally["scores"].append(int(team["score"]))
	tally["late"] = int(tally.get("late", 0)) + int(team["late"])
	var own := false
	for b in team["burgers"]:
		if not b["menu"].begins_with(FAR):
			dish(b["menu"])["sold"] = int(dish(b["menu"]).get("sold", 0)) + 1
			own = own or b["menu"].begins_with("own-")
	if mood == "happy" and team["burgers"].any(func(b): return has_effect(b["menu"], "photo")):
		kept()["photo_day"] = int(GameState.data["day"]) + 1
	if not practice:
		_maybe_tip(team)
	var by_ai := str(team["ask"].get("rival", "")) != ""
	var near: bool = _is_far(team) and team["burgers"][0]["exact"]
	var story := ""
	if team["hoped"] or near:
		story = {"happy": "helped", "okay": "helped", "sad": "misfit", "meh": "misfit"}[mood]
	elif mood == "happy" or (by_ai and mood == "okay"):
		story = "found"
	if near:
		var cit := GameState.find_citizen(str(team["citizen_id"]))
		cit["shop_trust"] = clampf(float(cit["shop_trust"]) + float(book["far"]["trust"]), 0.0, 1.0)
	GameState._keep_story(team["hoped"] or near, own and mood == "happy", story, team, str(dish(team["menu"])["name_ko"]))
	team["paid"] = true
	_go(team, mood, "")
	GameState._push_log("%s: \"%s\"" % [team["citizen_name"], review(team)])


# === CLOSING, AND THE ORDER FOR TOMORROW ===
func close_day() -> Dictionary:
	var r := super()
	r.merge({"burgers": tally["burgers"], "exact": tally["exact"]})
	return r


func receipt_lines(r: Dictionary) -> Array:
	var out := super(r)
	if int(r.get("burgers", 0)) > 0:
		out.insert(2, "쪽지대로 쌓은 버거: %d개 중 %d개" % [r["burgers"], r["exact"]])
	return out


func _packs_for(guests: int) -> Dictionary:
	var out := {}
	for x in in_use():
		out[x["id"]] = maxi(0, ceili(float(_need(x, guests) - left(x["id"])) / int(x["pack"])))
	return out


## How much of this so many teams will want.
func _need(x: Dictionary, guests: int) -> int:
	var id: String = x["id"]
	var menu: Array = kept()["menu"]
	var burgers := guests * 1.85
	if id == "kit":
		return ceili(burgers)
	if x.has("price"):
		return ceili(burgers * float(x["per_team"]) * 0.8)
	var part: float = menu.reduce(func(sum, d): return sum + (amount(d, id) if parts(d).has(id) else 0), 0) / float(menu.size())
	return ceili(burgers * minf(1.0, part + 0.12)) + (2 if id.begins_with("patty_") else 0) if part > 0.0 else 0


func advised() -> Dictionary:
	var out := _packs_for(teams_today() + 1)
	while not fits(out): # one pack less of whatever would still last longest without it
		var most := ""
		var longest := -1.0
		for id in out:
			var x := ingredient(id)
			if int(out[id]) > 0 and int(x["room"]) > 0:
				var lasts := (left(id) + (int(out[id]) - 1) * int(x["pack"])) / float(maxi(1, _need(x, teams_today() + 1))) + (0.35 if x.has("price") else 0.0) # a burger matters more than what goes with it
				if lasts > longest:
					longest = lasts
					most = id
		if most == "":
			break
		out[most] = int(out[most]) - 1
	return out


func fridge_used(basket: Dictionary = {}) -> int:
	var n := 0
	for x in book["ingredients"]:
		if int(basket.get(x["id"], 0)) == 0 and left(x["id"]) <= sample_of(x): # a sample fits between the rest
			continue
		n += ceili((left(x["id"]) + int(basket.get(x["id"], 0)) * int(x["pack"])) / float(x["pack"])) * int(x["room"])
	return n


func sample_of(x: Dictionary) -> int:
	return 2 if str(x["id"]).begins_with("patty_") else 1


func dish_name_idea(d: Dictionary) -> String:
	if not special(d).is_empty():
		return special(d)["name_ko"]
	var meat := str(_find(book["patties"], d["patty"]).get("short", ""))
	return "%s%s버거" % [_find(book["toppings"], d["topping"])["short"], " " + meat if meat != "" else ""]


func _meat() -> int:
	return book["ingredients"].reduce(func(sum, x): return sum + (left(x["id"]) if str(x["id"]).begins_with("patty_") else 0), 0)


func _good_morning() -> String:
	return "아침이에요. 냉장고에 패티 %d장이 있어요." % _meat()


func runs_short() -> String:
	return "패티가 모자라요 (%d장). 재료 사러 가기" % _meat() if _meat() < roundi(teams_today() * 1.7) else ""


func in_fridge() -> String:
	return "패티 %d장" % _meat()


# === A DAY LEFT HALFWAY ===
func live() -> Dictionary:
	return super().merged({"grills": grills, "drawer": drawer, "returned": returned})


func restore(l: Dictionary) -> void:
	super(l)
	grills = l.get("grills", {})
	drawer = l.get("drawer", [])
	returned = int(l.get("returned", 0))
	stacking = {}
	for t in teams:
		if t["phase"] == "order": # was asked something at the till
			t["phase"] = "line"
		for b in t.get("burgers", []):
			b["state"] = "todo" if b["state"] == "busy" else b["state"]
