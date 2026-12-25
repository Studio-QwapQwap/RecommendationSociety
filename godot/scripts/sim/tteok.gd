extends "res://scripts/sim/diner.gd"
## The tteokbokki shop: two wide pans boil all day in front of the guests. A pan is filled with one kind of rice cake and
## one sauce, gets good, then thick, then swollen, and sticks when nobody stirs it; the topping goes on each plate.
## Skewers are taken by the guests themselves and counted at the till, broth is free, and after school pupils crowd in for
## a paper cup at the standing shelf.
## Numbers: data/diner_tteok.json, answers of the AIs: data/genrank_tteokbokki.json.
## pans: furniture id -> {"base": "rice|sauce", "n": portions, "t": seconds on the fire, "still": seconds since it was
## stirred, "loss", "stuck", "broth": ladles added}. A guest's plate: {"n": who, "menu", "state", "loss", "extra", "t"}.

var pans := {}


func _init() -> void:
	sector = "tteok"
	role = "hall"
	made_of = [["rice", "rices"], ["sauce", "sauces"], ["topping", "toppings"]]
	always = ["kit"]
	first_try = {"rice": "rice", "sauce": "market", "topping": "fishcake"}
	food_word = "떡볶이"
	axis_words = {"spicy": "매콤한", "sweet": "달콤한", "savory": "감칠맛 나는", "chewy": "쫄깃한"}
	words = {
		"keeps": "떡과 어묵은 사흘, 김밥은 그날, 양념은 이레가 지나면 버려야 합니다.", "axes": {"spicy": "매운맛", "sweet": "단맛", "savory": "감칠맛", "chewy": "쫄깃함"}, "sold": "지금까지 %d접시",
		"lab": "떡, 양념, 토핑을 골라 한 접시 만들어 보세요. 동네 사람 셋이 맛을 봐 줍니다.", "try": "한 접시 만들어서 맛보이기", "pick": "AI가 추천한 떡볶이집", "tossed": "버린 떡볶이: %d인분",
		"role": "홀 직원 (다온)", "does": "다 된 접시를 나르고, 꼬치를 세어 계산하고, 식탁을 치웁니다. 주문받기와 판 돌보기는 사장님이 합니다. 하루 손님이 스무 팀을 넘으면 큰 도움이 됩니다.",
	}
	spots = {
		"kit_fridge": [[0, 0], [1, 0]], "kit_frypot": [[4, 0], [5, 0]], "kit_steamer": [[7, 0], [8, 0]], "counter": [[0, 4]], "kit_pass": [[4, 4]],
		"kit_tteokpan": [[6, 4], [8, 4], [9, 0]], "kit_oden": [[10, 4]], "stand_shelf": [[29, 0], [24, 0]],
		"table_set": [[17, 3], [24, 3], [17, 7], [24, 7], [30, 3], [30, 7], [11, 7], [5, 7]],
	}


func _ready() -> void:
	plan = {
		"kitchen": Rect2i(0, 0, 14, 4), "bar": Rect2i(0, 4, 12, 1), "gate": Rect2i(12, 4, 2, 1), "side": Rect2i(14, 0, 1, 5), "pc": Rect2i(12, 0, 2, 1),
		"on_bar": ["kit_pass", "kit_tteokpan", "kit_oden", "counter"], "floor": "school_green", "wall": "tile_wall_tteok", "till": "prop_till_tteok", "table": "prop_table_steel",
		"racks": "prop_ladle_rack", "bar_tile": "tile_bar_tteok", "hood": "prop_sauce_shelf", "hood_at": Vector2(150, 144),
	}
	book = Catalog._read("diner_tteok.json")
	real = Catalog._read("genrank_tteokbokki.json")


func start(shop_name: String, use_test_data: bool, _head_office: String = "", draw: int = 0) -> void:
	super(shop_name, use_test_data, "", draw)
	kept()["pans"] = {"pan-1": base_of(dish(book["start"]["pans"][0])), "pan-2": base_of(dish(book["start"]["pans"][1]))}


## The two brands the AIs argue about stand for different sauces, so the two pans decide whose guests are pleased.
func _owners(rng: RandomNumberGenerator) -> Array:
	return _early_owners(rng)


func _early_owners(rng: RandomNumberGenerator) -> Array:
	var first: Array = ["tv-1", "tv-2", "tv-3"]
	var later: Array = book["rivals"].map(func(r): return r["id"]).filter(func(id): return not first.has(id))
	_shuffle(first, rng)
	_shuffle(later, rng)
	return first + later


func _first_pieces() -> Array:
	return [
		_piece("fridge-1", "kit_fridge", 0, 0), _piece("frypot-1", "kit_frypot", 4, 0), _piece("steamer-1", "kit_steamer", 7, 0),
		_piece("counter-main", "counter", 0, 4), _piece("pass-1", "kit_pass", 4, 4), _piece("pan-1", "kit_tteokpan", 6, 4), _piece("pan-2", "kit_tteokpan", 8, 4), _piece("oden-1", "kit_oden", 10, 4),
		_piece("shelf-1", "stand_shelf", 29, 0),
		_piece("table-1", "table_set", 17, 3), _piece("table-2", "table_set", 24, 3),
		_piece("table-3", "table_set", 17, 7), _piece("table-4", "table_set", 24, 7),
	]


## A pan belongs on the counter; one more may stand at the wall.
func spot_error(def_id: String, rect: Rect2i) -> String:
	if def_id == "kit_tteokpan" and plan["kitchen"].encloses(rect):
		return "발주 PC가 있는 자리입니다." if plan["pc"].intersects(rect) else ""
	return super(def_id, rect)


func _practice_guest() -> Array:
	var team: Dictionary = super()[0]
	team["people"] = ["cit-next-door"]
	team["tastes"] = ["rational"]
	team["archetype"] = "rational"
	return [team]


# === PANS ===
func base_of(d: Dictionary) -> String:
	return "%s|%s" % [d["rice"], d["sauce"]]


## Every rice cake and sauce the board asks for, each pair once.
func bases() -> Array:
	var out: Array = []
	for d in kept()["menu"]:
		if not out.has(base_of(d)):
			out.append(base_of(d))
	return out


func rice_id(base: String) -> String:
	return str(_find(book["rices"], base.get_slice("|", 0))["uses"])


func sauce_id(base: String) -> String:
	return str(_find(book["sauces"], base.get_slice("|", 1))["uses"])


func base_name(base: String) -> String:
	return "%s, %s" % [ingredient(sauce_id(base))["name_ko"], ingredient(rice_id(base))["name_ko"]]


func short_base(base: String) -> String:
	return str(_find(book["sauces"], base.get_slice("|", 1))["short"])


## What this pan is meant to hold next.
func meant(id: String) -> String:
	var all := bases()
	var was: String = kept().get_or_add("pans", {}).get(id, "")
	return was if all.has(was) else str(all[mini(pans.keys().find(id), all.size() - 1)])


func pan_times() -> Dictionary:
	if not first_days():
		return book["pan"]
	var out: Dictionary = book["pan"].duplicate()
	for k in ["thick", "swollen", "stir_every", "stick_after"]:
		out[k] = float(out[k]) * float(book["first_days"]["slower"])
	return out


## "" for an empty pan, then "raw", "thin", "good", "thick", "swollen".
func pan_state(p: Dictionary) -> String:
	if int(p["n"]) <= 0:
		return ""
	var g := pan_times()
	var t := float(p["t"])
	return "raw" if t < g["ready"] else ("thin" if t < g["good"] else ("good" if t <= g["thick"] else ("thick" if t <= g["swollen"] or practice else "swollen")))


func sells(p: Dictionary) -> bool:
	return pan_state(p) in ["thin", "good", "thick"]


func pan_loss(p: Dictionary) -> float:
	return float(p["loss"]) + float({"thin": book["pan"]["thin_loss"], "thick": book["pan"]["thick_loss"]}.get(pan_state(p), 0.0))


func in_pans(base: String) -> int:
	return pans.values().reduce(func(n, p): return n + (int(p["n"]) if p["base"] == base and pan_state(p) != "swollen" else 0), 0)


## Portions somebody ordered that are not on a plate yet.
func needed(base: String) -> int:
	return _waiting().reduce(func(n, t): return n + t["plates"].filter(func(x): return x["state"] == "todo" and base_of(dish(x["menu"])) == base).size(), 0)


## Portions that could still go into a pan, leaving alone what other orders need.
func raw_left(base: String) -> int:
	var spoken := 0
	for other in bases():
		if other != base and rice_id(other) == rice_id(base):
			spoken += maxi(0, needed(other) - in_pans(other))
	return maxi(0, mini(left(rice_id(base)) - spoken, left(sauce_id(base))))


func _spoken_for(id: String) -> int:
	return _waiting().reduce(func(n, t): return n + t["plates"].filter(func(x): return x["state"] == "todo" and parts(dish(x["menu"])).has(id)).size(), 0)


func can_make(d: Dictionary) -> bool:
	if d.is_empty() or left("ttop_" + str(d["topping"])) <= _spoken_for("ttop_" + str(d["topping"])) or left("kit") <= _spoken_for("kit"):
		return false
	var base := base_of(d)
	var more := raw_left(base) if pans.keys().any(func(id): return pans[id]["base"] == base) else 0
	return in_pans(base) + more > needed(base)


## Why this pan cannot be filled with that now, "" when it can.
func fill_error(id: String, base: String) -> String:
	if raw_left(base) <= 0:
		return "재료가 없어요"
	var now: String = pans[id]["base"]
	if base != now and needed(now) > in_pans(now) and not pans.keys().any(func(other): return other != id and pans[other]["base"] == now):
		return "먼저 주문받은 맛이 있어요"
	return ""


func fill(id: String, base: String, n: int) -> bool:
	if not pans.has(id) or int(pans[id]["n"]) > 0 or fill_error(id, base) != "" or not me["work"].is_empty():
		return false
	kept().get_or_add("pans", {})[id] = base
	pans[id]["base"] = base
	var secs := float(book["seconds"]["fill"])
	me["work"] = {"id": "fill", "at": id, "label": "", "seconds": secs, "team": "", "n": mini(n, raw_left(base)), "left": secs, "total": secs}
	SoundFx.play_box_pickup()
	return true


## What is left in this pan is thrown away to boil something else.
func empty_pan(id: String) -> void:
	if int(pans.get(id, {"n": 0})["n"]) > 0 and me["work"].is_empty():
		var secs := float(book["seconds"]["dump"])
		me["work"] = {"id": "dump", "at": id, "label": "", "seconds": secs, "team": "", "left": secs, "total": secs}


# === DISHES ===
func fair_price(d: Dictionary) -> int:
	return roundi(food_cost(d) * 3.0 / 500.0) * 500


func matches(d: Dictionary, r: Dictionary) -> bool:
	return r["match"].keys().all(func(k): return d.get(k, "") == r["match"][k])


func asks_for(team: Dictionary) -> String:
	var r := rival(team["ask"]["rival"])
	return "%s에서 %s의 %s를 추천하던데, 여기도 비슷한 거 있어요?" % [team["ask"]["ai_name"], r["name_ko"], r["flavor"]]


func dish_art(d: Dictionary) -> Texture2D:
	return PixelArt.get_tteok_plate(d.get("sauce", "market"), d.get("topping", "fishcake"))


func dish_name_idea(d: Dictionary) -> String:
	if not special(d).is_empty():
		return special(d)["name_ko"]
	return "%s %s 떡볶이" % [_find(book["toppings"], d["topping"])["short"], _find(book["sauces"], d["sauce"])["short"]]


# === THE DAY ===
func open_day() -> void:
	super()
	pans = {}
	for o in pieces("kit_tteokpan"):
		pans[o["id"]] = {"base": "", "n": 0, "t": 0.0, "still": 0.0, "loss": 0.0, "stuck": false, "broth": 0}
	for id in pans:
		pans[id]["base"] = base_of(dish("hot")) if practice else meant(id)
	for o in pieces("kit_frypot"):
		fryers[o["id"]] = []
	tally.merge({"cups": 0, "skewers": 0, "missed": 0, "leftover": 0})


func end_practice() -> void:
	super()
	pans = {}


func teams_today() -> int:
	var n := float(book["day"]["teams"]) + (float(GameState.data["reputation"]) - 3.0) * 4.0 + GameState.regular_count() * 0.5
	n += minf(4.0, pieces("table_set").size() - 4.0) - (1.0 if GameState.data.get("bad_word", false) else 0.0)
	n -= float(book["first_days"]["fewer_teams"]) if first_days() else 0.0
	n += int(book["effects"]["photo"]["teams"]) if int(kept().get("photo_day", 0)) == int(GameState.data["day"]) else 0
	return clampi(roundi(n), 8, GameState.data["citizens"].size() - 2)


func pupils_today() -> int:
	return int(book["day"]["students"]) - (2 if first_days() else 0) + 2 * (pieces("stand_shelf").size() - 1)


func _guests() -> Array:
	var out := _with_company(super())
	var from := float(book["day"]["school"][0])
	var kinds: Array = book["students"]["kinds"]
	for k in range(pupils_today()):
		var id := "pupil-%d" % ((int(GameState.data["day"]) * 5 + k) % 8)
		out.append({
			"id": "s-%d-%d" % [int(GameState.data["day"]), k], "at": from + (k / 3) * 14.0 + (k % 3) * 1.2, "citizen_id": id, "citizen_name": "학생", "kind": "pupil",
			"archetype": kinds[int(GameState._daily_roll("pupil", id) * 3.99)], "friend": "", "people": [id], "tastes": [], "first": false, "ask": {}, "hello": "", "phase": "come",
			"table": "", "wait": 0.0, "t": 0.0, "menu": "", "drink": "", "hoped": false, "refused": 0, "spot": -1,
		})
	out.sort_custom(func(a, b): return a["at"] < b["at"])
	return out


func school_out() -> bool:
	return seconds >= float(book["day"]["school"][0]) and seconds < float(book["day"]["school"][1])


func tick(delta: float) -> void:
	var ahead := float(book["day"]["school"][0]) - 25.0
	var before := seconds
	super(delta)
	if before < ahead and seconds >= ahead and GameState.is_open and not practice:
		GameState.toast_emitted.emit("곧 학교가 끝나요! 학생들이 오기 전에 판을 채워 두세요.")


func _tick_kitchen(d: float) -> void:
	var g := pan_times()
	for p in pans.values():
		if int(p["n"]) <= 0:
			continue
		var before := pan_state(p)
		p["t"] += d
		p["still"] += d
		if not p["stuck"] and not practice and float(p["still"]) > float(g["stick_after"]):
			p["stuck"] = true
			p["loss"] += float(g["stick_loss"])
			SoundFx.play_too_long()
		if pan_state(p) != before:
			if before == "raw":
				SoundFx.play_ready()
			elif pan_state(p) == "swollen":
				SoundFx.play_too_long()
	for f in fryers.values():
		for x in f.duplicate():
			x["t"] += d
			if x["t"] >= float(ingredient(x["side"])["fry"]): # the basket comes up by itself
				f.erase(x)
				sides_done[x["side"]] = int(sides_done.get(x["side"], 0)) + int(x["n"])
				SoundFx.play_ready()
	for t in teams:
		for x in t.get("plates", []):
			if x["state"] == "done" and t["phase"] == "food":
				x["t"] += d


func is_pupil(team: Dictionary) -> bool:
	return team.get("kind", "") == "pupil"


func at_door(team: Dictionary) -> void:
	if not is_pupil(team):
		super(team)
		return
	if team["phase"] != "come":
		return
	for i in range(int(book["students"]["room"]) * pieces("stand_shelf").size()):
		if not teams.any(func(t): return t.get("spot", -1) == i and t["phase"] in ["shelf", "cup"]):
			team["spot"] = i
			team["phase"] = "shelf"
			return
	tally["line"] += 1
	_go(team, "", book["students"]["full"][0])


func _tick_team(team: Dictionary, d: float) -> void:
	match str(team["phase"]):
		"shelf":
			team["wait"] += d
			if team["wait"] > float(book["students"]["patience"]) * (float(book["first_days"]["patience"]) if first_days() else 1.0):
				tally["left"] += 1
				_go(team, "", book["students"]["slow"][0])
		"cup":
			team["t"] -= d
			if team["t"] <= 0.0:
				_go(team, "", "")
				team["paid"] = true
		"food":
			if me["work"].get("team", "") == team["id"] or cook["work"].get("team", "") == team["id"]:
				return
			var before: String = team["phase"]
			super(team, d)
			if team["phase"] != before: # their fried food and plates go back
				for w in [me, cook]:
					if w["hands"].get("team", "") == team["id"]:
						w["hands"] = {}
			elif _hopeless(team):
				tally["none"] += 1
				_go(team, "sold_out", "재료가 떨어졌다고요? 아쉽네요.")
		_:
			if float(team.get("hot", 0.0)) > 0.0:
				team["hot"] = maxf(0.0, float(team["hot"]) - d) if not practice else team["hot"]
			super(team, d)


## Nothing in the pans or the fridge for a plate that was promised.
func _hopeless(team: Dictionary) -> bool:
	return team["plates"].any(func(x):
		var base := base_of(dish(x["menu"]))
		return x["state"] == "todo" and in_pans(base) == 0 and mini(left(rice_id(base)), left(sauce_id(base))) == 0 and not [me, cook].any(func(w): return w["work"].get("id", "") == "fill"))


func _waiting() -> Array:
	return _by_wait("food")


func pupils_waiting() -> Array:
	var out := teams.filter(func(t): return t["phase"] == "shelf")
	out.sort_custom(func(a, b): return a["wait"] > b["wait"])
	return out


func side_ready(team: Dictionary) -> bool:
	return team["sides"].all(func(id): return not _is_fried(id) or int(sides_done.get(id, 0)) >= team["sides"].count(id))


func tray_ready(team: Dictionary) -> bool:
	return team["phase"] == "food" and team["plates"].all(func(x): return x["state"] == "done") and side_ready(team) and not [me, cook].any(func(w): return w["hands"].get("team", "") == team["id"])


## What to fry next and how many plates of it: {"id", "n"} or {}.
func next_fries() -> Dictionary:
	var spare := sides_done.duplicate()
	for f in fryers.values():
		for x in f:
			spare[x["side"]] = int(spare.get(x["side"], 0)) + int(x["n"])
	var first := ""
	var n := 0
	for t in _waiting():
		if [me, cook].any(func(w): return w["hands"].get("team", "") == t["id"]):
			continue
		for id in t["sides"].filter(_is_fried):
			spare[id] = int(spare.get(id, 0)) - 1
			if spare[id] < 0:
				first = id if first == "" else first
				n += int(id == first)
	return {"id": first, "n": mini(n, int(ingredient(first)["batch"]))} if first != "" else {}


## The plates that can go out of this pan now, for whoever waits longest: {"team", "n"} or {}.
func next_plates(id: String) -> Dictionary:
	var p: Dictionary = pans[id]
	if not sells(p):
		return {}
	for t in _waiting():
		var n: int = t["plates"].filter(func(x): return x["state"] == "todo" and base_of(dish(x["menu"])) == p["base"]).size()
		if n > 0 and not [me, cook].any(func(w): return w["work"].get("id", "") == "plate" and w["work"]["team"] == t["id"]):
			return {"team": t["id"], "n": mini(n, int(p["n"]))}
	return {}


# === WORK ===
func tasks(who: Dictionary) -> Array:
	if not GameState.is_open or not who["work"].is_empty():
		return []
	var out: Array = []
	var h: Dictionary = who["hands"]
	var need: Dictionary = book["seconds"]
	match str(h.get("kind", "")):
		"tray":
			var team := _team(h["team"])
			if team.get("phase", "") == "food":
				out.append(_task("serve", team["table"], "떡볶이 내기", float(need["serve"]) + float(book["orders"]["each_seconds"]) * extras(team).size(), team["id"]))
			out.append(_task("shelve", pieces("kit_pass")[0]["id"], "접시 내려놓기", 0.3))
			return out
		"cups":
			for o in pieces("stand_shelf"):
				if not pupils_waiting().is_empty():
					out.append(_task("hand", o["id"], "컵떡볶이 건네기", need["serve"]))
			if out.is_empty():
				out.append(_task("toss", pieces("kit_pass")[0]["id"], "컵떡볶이 버리기", need["toss"]))
			return out
		"broth":
			var team := _team(h["team"])
			if team.get("phase", "") == "eat" and float(team.get("hot", 0.0)) > 0.0:
				out.append(_task("cool", team["table"], "어묵 국물 건네기", need["cup"], team["id"]))
			else:
				out.append(_task("toss", pieces("kit_oden")[0]["id"], "국물 도로 붓기", 0.3))
			return out
	var g := pan_times()
	for t in _waiting():
		if tray_ready(t) and not [me, cook].any(func(w): return w["work"].get("id", "") == "take" and w["work"]["team"] == t["id"]):
			out.append(_task("take", pieces("kit_pass")[0]["id"], "다 된 떡볶이 들기", 0.2, t["id"]))
			break
	for id in pans:
		var p: Dictionary = pans[id]
		if int(p["n"]) > 0 and float(p["still"]) >= float(g["stir_every"]) and pan_state(p) != "swollen" and not _taken("stir", id, who):
			out.append(_task("stir", id, "판 젓기", need["stir"]))
		if pan_state(p) == "thick" and not practice:
			out.append(_task("broth", id, "육수 한 국자 붓기" + (" (두 번째는 싱거워요)" if int(p["broth"]) > 0 else ""), need["broth"]))
	for id in pans: # an empty pan makes everybody wait, so it comes early
		var p: Dictionary = pans[id]
		var base: String = p["base"]
		if int(p["n"]) <= 0 and not _taken("fill", id, who) and (needed(base) > in_pans(base) or not practice and seconds < float(book["day"]["last_call"]) - 20.0) and bases().any(func(b): return raw_left(b) > 0) and (not practice or pans.values().all(func(x): return int(x["n"]) == 0)):
			out.append(_task("fill", id, "떡볶이 끓이기", need["fill"]))
	for id in pans:
		var next := next_plates(id)
		if not next.is_empty():
			var job := _task("plate", id, "%s 떡볶이 %d접시 담기" % [short_base(pans[id]["base"]), next["n"]], float(need["plate"]) + float(need["plate_more"]) * (int(next["n"]) - 1), next["team"])
			job["n"] = next["n"]
			out.append(job)
	for t in teams:
		if t["phase"] == "eat" and float(t.get("hot", 0.0)) > 3.0 and not [me, cook].any(func(w): return w["work"].get("id", "") == "cup" or w["hands"].get("kind", "") == "broth"):
			out.append(_task("cup", pieces("kit_oden")[0]["id"], "어묵 국물 뜨기", need["cup"], t["id"]))
			break
	var pupils := pupils_waiting().size()
	if pupils > 0 and not _taken("cups", "", who):
		var best := ""
		for id in pans:
			if sells(pans[id]) and int(pans[id]["n"]) > needed(pans[id]["base"]) and (best == "" or pan_loss(pans[id]) < pan_loss(pans[best])):
				best = id
		if best != "":
			var n := mini(pupils, int(pans[best]["n"]) - needed(pans[best]["base"]))
			var job := _task("cups", best, "컵떡볶이 %d개 담기" % n, float(need["cups"]) + float(need["cups_each"]) * n)
			job["n"] = n
			out.append(job)
	for t in _by_wait("order"):
		out.append(_task("order", t["table"], "주문 받기", need["order"], t["id"]))
	for t in teams:
		if t["phase"] == "pay" and t.get("at_counter", false) and not _taken("pay", "", who):
			out.append(_task("pay", "counter", "꼬치 세고 계산하기" if int(t["sticks"]) > 0 else "%s님 계산하기" % t["citizen_name"], need["pay"], t["id"]))
			break
	var fries := next_fries()
	if not fries.is_empty() and not _taken("fries", "", who):
		for id in fryers:
			if fryers[id].is_empty():
				out.append(_task("fries", id, "%s %d접시 튀기기" % [ingredient(fries["id"])["name_ko"], fries["n"]], need["fries"]))
				break
	for id in tables:
		if tables[id]["dirty"] and not _taken("clear", id, who):
			out.append(_task("clear", id, "식탁 치우기", need["clear"]))
	for id in pans:
		var p: Dictionary = pans[id]
		if pan_state(p) == "swollen":
			out.append(_task("dump", id, "불어 버린 떡볶이 비우기", need["dump"]))
		elif int(p["n"]) > 0 and not practice:
			if float(p["still"]) >= float(g["stir_every"]) * 0.5 and not _taken("stir", id, who) and not out.any(func(t): return t["id"] == "stir" and t["at"] == id):
				out.append(_task("stir", id, "판 미리 젓기", need["stir"]))
			if needed(p["base"]) == 0:
				out.append(_task("dump", id, "판 비우고 바꾸기", need["dump"]))
	if teams.any(func(t): return t["phase"] == "line"):
		var clears := out.filter(func(t): return t["id"] == "clear")
		out = clears + out.filter(func(t): return t["id"] != "clear")
	return out


## Whoever is hired works between the counter and the tables.
func cook_tasks() -> Array:
	return tasks(cook).filter(func(t): return t["id"] in ["take", "serve", "pay", "clear"])


func begin(who: Dictionary, task: Dictionary) -> void:
	if is_same(who, me) and (task["id"] in ["fill", "pay"] or (task["id"] == "dump" and pan_state(pans[task["at"]]) != "swollen")):
		var now := tasks(me).filter(func(t): return t["id"] == task["id"] and t["at"] == task["at"])
		if now.is_empty():
			return
		task = now[0]
		if task["id"] in ["fill", "dump"]:
			must_choose.emit({"pan": task["at"]})
			return
		var team := _team(task["team"])
		if int(team.get("sticks", 0)) > 0:
			must_choose.emit({"sticks": team["id"]})
			return
	super(who, task)
	if who["work"].get("id", "") == "fries":
		SoundFx.play_sizzle()


## The shopkeeper has counted the empty skewers: too few and they are given away, too many and the guest says so.
func counted(team_id: String, n: int) -> void:
	var team := _team(team_id)
	if team.get("phase", "") != "pay" or not me["work"].is_empty():
		return
	var real_n := int(team["sticks"])
	if n > real_n:
		GameState.toast_emitted.emit("\"저희 %d개 먹었는데요?\" 다시 세어 %d개로 계산했어요." % [real_n, real_n])
	elif n < real_n and team["archetype"] == "regular":
		GameState.toast_emitted.emit("\"%d개 더 먹었어요!\" 손님이 먼저 말해 줬어요." % (real_n - n))
		n = real_n
	team["counted"] = mini(n, real_n)
	var secs := float(book["seconds"]["pay"]) * 0.5
	me["work"] = {"id": "pay", "at": "counter", "label": "", "seconds": secs, "team": team_id, "left": secs, "total": secs}


func _finish(who: Dictionary, task: Dictionary) -> void:
	match str(task["id"]):
		"fill":
			var p: Dictionary = pans[task["at"]]
			var n := mini(int(task["n"]), raw_left(p["base"]))
			for k in range(n):
				_use(rice_id(p["base"]))
				_use(sauce_id(p["base"]))
			p.merge({"n": n, "t": 0.0, "still": 0.0, "loss": 0.0, "stuck": false, "broth": 0}, true)
			SoundFx.play_sizzle()
		"stir":
			pans[task["at"]]["still"] = 0.0
			pans[task["at"]]["stuck"] = false
			SoundFx.play_shelf_stock()
		"broth":
			var p: Dictionary = pans[task["at"]]
			if pan_state(p) == "thick":
				p["t"] = float(pan_times()["good"])
				p["still"] = 0.0
				p["stuck"] = false
				p["broth"] += 1
				p["loss"] += float(book["pan"]["broth_loss"]) if int(p["broth"]) > 1 else 0.0
				SoundFx.play_sizzle()
		"dump":
			tally["burnt"] += int(pans[task["at"]]["n"])
			pans[task["at"]]["n"] = 0
			SoundFx.play_shelf_stock()
		"plate":
			var team := _team(task["team"])
			var p: Dictionary = pans[task["at"]]
			if team.get("phase", "") != "food" or not sells(p):
				return
			for x in team["plates"]:
				if x["state"] == "todo" and int(p["n"]) > 0 and base_of(dish(x["menu"])) == p["base"]:
					_use("kit")
					_use("ttop_" + str(dish(x["menu"])["topping"]))
					p["n"] -= 1
					x.merge({"state": "done", "loss": pan_loss(p) if int(p["n"]) > 0 else float(p["loss"]) + _last_loss(p), "t": 0.0}, true)
					if seconds >= float(book["extra"]["from"]) and int(p["n"]) > needed(p["base"]): # there is some to spare before closing
						p["n"] -= 1
						x["extra"] = true
			SoundFx.play_shelf_stock()
			if is_same(who, me) and tray_ready(team) and not GameState.has_staff(role):
				_take_tray(who, team)
		"take":
			var team := _team(task["team"])
			if team.has("plates") and tray_ready(team):
				_take_tray(who, team)
		"shelve":
			var team := _team(who["hands"].get("team", ""))
			for id in team.get("sides", []):
				if _is_fried(id):
					sides_done[id] = int(sides_done.get(id, 0)) + 1
			who["hands"] = {}
		"serve":
			var team := _team(task["team"])
			if team.get("phase", "") == "food":
				_serve(team, {})
			who["hands"] = {}
		"cups":
			var p: Dictionary = pans[task["at"]]
			var n := mini(int(task["n"]), int(p["n"]))
			if n > 0 and sells(p):
				var loss := pan_loss(p)
				p["n"] -= n
				who["hands"] = {"kind": "cups", "n": n, "loss": loss, "base": p["base"]}
				SoundFx.play_shelf_stock()
		"hand":
			_hand_out(who)
		"cup":
			who["hands"] = {"kind": "broth", "team": task["team"]}
			SoundFx.play_box_pickup()
		"cool":
			var team := _team(task["team"])
			if team.get("phase", "") == "eat" and not team.get("cooled", false):
				team["cooled"] = true
				team["hot"] = 0.0
				team["score"] = mini(100, int(team["score"]) + int(book["broth_cup"]["score"]))
				SoundFx.play_consult_chime()
			who["hands"] = {}
		"toss":
			tally["burnt"] += int(who["hands"].get("n", 0)) if who["hands"].get("kind", "") == "cups" else 0
			who["hands"] = {}
		"fries":
			var f := next_fries()
			if not f.is_empty() and fryers[task["at"]].is_empty():
				fryers[task["at"]].append({"side": f["id"], "n": f["n"], "menu": "", "t": 0.0})
		"pay":
			var team := _team(task["team"])
			if is_same(who, cook) and team.has("sticks"): # always counts right
				team["counted"] = team["sticks"]
			super(who, task)
		_:
			super(who, task)


## pan_state() of an emptied pan is "", so the last plate looks at the clock itself.
func _last_loss(p: Dictionary) -> float:
	return pan_loss(p.merged({"n": 1, "loss": 0.0}, true))


func _take_tray(who: Dictionary, team: Dictionary) -> void:
	for id in team["sides"]:
		if _is_fried(id):
			sides_done[id] = int(sides_done[id]) - 1
	who["hands"] = {"kind": "tray", "team": team["id"]}
	SoundFx.play_box_pickup()


## A cup for each pupil at the shelf, paid on the spot.
func _hand_out(who: Dictionary) -> void:
	var h: Dictionary = who["hands"]
	var got := 0
	for t in pupils_waiting():
		if got >= int(h["n"]):
			break
		got += 1
		var joy := cup_joy(t["archetype"], h["base"]) - float(h["loss"])
		t["score"] = clampi(roundi(joy), 0, 100)
		t["phase"] = "cup"
		t["t"] = float(book["seconds"]["eat_stand"])
		t["base"] = h["base"]
		tally["scores"].append(int(t["score"]))
	var gain := got * int(book["students"]["price"])
	GameState.data["cash"] = int(GameState.data["cash"]) + gain
	tally["revenue"] += gain
	tally["sold"] += got
	tally["cups"] += got
	if got > 0:
		SoundFx.play_coin()
		GameState.sale_completed.emit(gain)
		GameState._push_log("학생 %d명에게 컵떡볶이를 건넸어요. (+₩%s)" % [got, GameState.format_won(gain)])
	h["n"] = int(h["n"]) - got
	if int(h["n"]) <= 0:
		who["hands"] = {}


## A cup has no topping, so it is judged a little more kindly than a plate.
func cup_joy(archetype: String, base: String) -> float:
	var like: Dictionary = book["types"][archetype]["like"]
	var rice: Dictionary = _find(book["rices"], base.get_slice("|", 0))["taste"]
	var with: Dictionary = _find(book["sauces"], base.get_slice("|", 1))["taste"]
	var off := 0
	for axis in like:
		off += absi(int(like[axis]) - int(rice.get(axis, 0)) - int(with.get(axis, 0)))
	return clampf(108.0 - 8.0 * off, 0.0, 100.0)


# === GUESTS DECIDE ===
func _favourite(team: Dictionary, i: int, offer: Array) -> String:
	if practice:
		return "hot"
	var wish := func(d): return suits(team["tastes"][i], d) - _price_loss(d) + 12.0 * GameState._daily_roll("whim", str(team["people"][i]) + str(d["id"]))
	offer.sort_custom(func(a, b): return wish.call(a) > wish.call(b))
	return offer[0]["id"]


func _take_order(team: Dictionary) -> void:
	if practice:
		_order(team, "hot")
	elif on_offer().is_empty() or not rival(str(team["ask"].get("rival", ""))).is_empty():
		super(team)
	else:
		_order(team, _favourite(team, 0, on_offer()))


## A plate for everybody, something to go with it, and skewers they help themselves to.
func _order(team: Dictionary, menu_id: String) -> void:
	team.merge({"menu": menu_id, "phase": "food", "plates": [], "sides": [], "drinks": [], "missing": false, "sticks": 0, "counted": 0}, true)
	for i in range(party(team).size()):
		var offer := on_offer()
		if i > 0 and offer.is_empty():
			team["missing"] = true
			break
		team["plates"].append({"n": i, "menu": menu_id if i == 0 else _favourite(team, i, offer), "state": "todo", "loss": 0.0, "extra": false, "t": 0.0})
	if not practice:
		var roll := func(what: String, i: int = 0) -> float: return GameState._daily_roll(what, str(team["people"][i]))
		if roll.call("side") < float(book["orders"]["side"]) + 0.15 * (party(team).size() - 1):
			_add(team, "sides", _pick_extra("side", roll.call("which side")))
		for i in range(party(team).size()):
			if roll.call("drink", i) < float(book["orders"]["drink"]) or team["plates"].any(func(x): return x["n"] == i and has_effect(x["menu"], "thirst")):
				_add(team, "drinks", _pick_extra("drink", roll.call("which drink", i)))
	team["words"] = _order_words(team)
	GameState._push_log("%s: \"%s\"" % [team["citizen_name"], team["words"]])
	SoundFx.play_barcode_beep()


func _add(team: Dictionary, list: String, id: String) -> void:
	if id == "":
		team["missing"] = true
		return
	team[list].append(id)
	_use(id)


func extras(team: Dictionary) -> Array:
	return team.get("sides", []) + team.get("drinks", [])


func _order_words(team: Dictionary) -> String:
	var counts := {}
	for x in team["plates"]:
		counts[x["menu"]] = int(counts.get(x["menu"], 0)) + 1
	var list: Array = counts.keys().map(func(id): return "%s %s" % [dish(id)["name_ko"], ["하나", "둘", "셋", "넷"][counts[id] - 1]])
	for id in extras(team):
		if not list.has(ingredient(id)["name_ko"]):
			list.append(ingredient(id)["name_ko"])
	return ", ".join(list) + " 주세요!"


func bill(team: Dictionary) -> int:
	return team["plates"].reduce(func(sum, x): return sum + price_now(dish(x["menu"])), 0) + extras(team).reduce(func(sum, id): return sum + int(ingredient(id)["price"]), 0) + int(team["counted"]) * int(book["skewer"]["price"])


func _serve(team: Dictionary, _plate: Dictionary) -> void:
	team["phase"] = "eat"
	team["t"] = float(book["seconds"]["eat"])
	var n := 0.0
	var extra := false
	for x in team["plates"]:
		var d := dish(x["menu"])
		n += suits(team["tastes"][int(x["n"])], d) - _price_loss(d) - float(x["loss"])
		extra = extra or x["extra"]
		if int(taste(d)["spicy"]) > int(book["types"][team["tastes"][int(x["n"])]]["like"]["spicy"]):
			team["hot"] = float(book["broth_cup"]["for_seconds"])
	n /= team["plates"].size()
	team["off"] = team["plates"].reduce(func(most, x): return maxf(most, float(x["loss"])), 0.0)
	team["cold"] = team["plates"].any(func(x): return x["t"] > float(book["cold"]["after"]) and not has_effect(x["menu"], "no_cold"))
	n -= float(book["cold"]["loss"]) if team["cold"] else 0.0
	n += float(book["extra"]["score"]) if extra else 0.0
	n -= float(book["orders"]["missing_loss"]) if team["missing"] else 0.0
	n -= 10.0 if team["hoped"] else 0.0
	if party(team).size() > 1 and team["plates"].any(func(x): return has_effect(x["menu"], "kids")):
		n += float(book["effects"]["kids"]["score"])
	team["late"] = team["wait"] > patience("very_long")
	n -= float(book["wait"]["very_long_loss"]) if team["late"] else (float(book["wait"]["long_loss"]) if team["wait"] > patience("long") else 0.0)
	var decor := {}
	for o in GameState.data["layout"]["objects"]:
		if o["kind"] == "decor":
			decor[o["def_id"]] = true
	team["score"] = clampi(roundi(n + minf(5.0, decor.size() * 1.5)), 0, 100)
	# Skewers are right there in the broth
	var chances: Array = book["skewer"]["chance"]
	for i in range(party(team).size()):
		var roll := GameState._daily_roll("skewer", str(team["people"][i]))
		var k := 2 if practice else (0 if roll < float(chances[0]) else (1 if roll < float(chances[0]) + float(chances[1]) else 2))
		for j in range(mini(k, left("skewer"))):
			_use("skewer")
			team["sticks"] += 1
	SoundFx.play_consult_chime()


func review(team: Dictionary) -> String:
	if is_pupil(team):
		var list: Array = book["students"]["happy" if int(team.get("score", 0)) >= 75 else ("okay" if int(team.get("score", 0)) >= 50 else "sad")]
		return list[int(GameState._daily_roll("says", str(team["id"])) * (list.size() - 0.01))]
	if practice:
		return book["setup"]["neighbour"]["happy" if team.get("cooled", false) else "sad"]
	if team.has("tip"):
		return team["tip"]
	if team["score"] < 60:
		if float(team["off"]) >= float(book["pan"]["stick_loss"]):
			return "밑이 눌어붙었는지 탄 맛이 나요."
		if team["cold"]:
			return "다 식어서 나왔어요."
		if team["wait"] > patience("long"):
			return "맛보다 기다린 게 기억나요."
		if not odd(dish(team["menu"])).is_empty():
			return odd(dish(team["menu"]))["words"]
	var kind: Dictionary = book["types"][team["archetype"]]
	match verdict(team):
		"happy":
			if team["hoped"]:
				return "%s 맛이랑 비슷해요. AI 말 듣길 잘했네요!" % rival(team["ask"]["rival"])["name_ko"]
			if team.get("cooled", false):
				return "매웠는데 국물 덕분에 다 먹었어요!"
			return _own_words(kind, "happy", team.get("first", false))
		"okay":
			return "맛있게 먹었어요."
		"meh":
			return "%s만큼은 아니네요." % rival(team["ask"]["rival"])["name_ko"] if team["hoped"] else "음, 그냥 그래요."
	return _own_words(kind, "sad", team.get("first", false))


func _pay(team: Dictionary) -> void:
	var gain := bill(team)
	var mood := verdict(team)
	GameState.data["cash"] = int(GameState.data["cash"]) + gain
	tally["revenue"] += gain
	tally["sold"] += 1
	tally["skewers"] += int(team["counted"])
	tally["missed"] += int(team["sticks"]) - int(team["counted"])
	tally["sides"] = int(tally.get("sides", 0)) + team["sides"].size()
	tally["drinks"] = int(tally.get("drinks", 0)) + team["drinks"].size()
	tally["scores"].append(int(team["score"]))
	tally["late"] = int(tally.get("late", 0)) + int(team["late"])
	var by_ai := str(team["ask"].get("rival", "")) != ""
	tally["ai"] += int(by_ai)
	var own := false
	for x in team["plates"]:
		dish(x["menu"])["sold"] = int(dish(x["menu"]).get("sold", 0)) + 1
		own = own or str(x["menu"]).begins_with("own-")
	if mood == "happy" and team["plates"].any(func(x): return has_effect(x["menu"], "photo")):
		kept()["photo_day"] = int(GameState.data["day"]) + 1
	if not practice:
		_maybe_tip(team)
	var story := ""
	if team["hoped"]:
		story = {"happy": "helped", "okay": "helped", "sad": "misfit", "meh": "misfit"}[mood]
	elif mood == "happy" or (by_ai and mood == "okay"):
		story = "found"
	GameState._keep_story(team["hoped"], own and mood == "happy", story, team, str(dish(team["menu"])["name_ko"]))
	SoundFx.play_coin()
	GameState.sale_completed.emit(gain)
	_go(team, mood, "")
	team["paid"] = true
	GameState._push_log("%s: \"%s\" (+₩%s)" % [team["citizen_name"], review(team), GameState.format_won(gain)])


# === CLOSING, AND THE ORDER FOR TOMORROW ===
func close_day() -> Dictionary:
	for p in pans.values():
		tally["leftover"] += int(p["n"])
	var r := super()
	r.merge({"cups": tally["cups"], "skewers": tally["skewers"], "missed": tally["missed"], "leftover": tally["leftover"]})
	return r


func receipt_lines(r: Dictionary) -> Array:
	var out := super(r)
	if int(r.get("cups", 0)) + int(r.get("skewers", 0)) > 0:
		out.insert(2, "컵떡볶이 %d개, 어묵 꼬치 %d개%s" % [r["cups"], r["skewers"], " (못 센 꼬치 %d개)" % r["missed"] if int(r["missed"]) > 0 else ""])
	if int(r.get("leftover", 0)) > 0:
		out.insert(3, "문 닫을 때 남은 떡볶이: %d인분" % r["leftover"])
	return out


func _packs_for(guests: int) -> Dictionary:
	var out := {}
	for x in in_use():
		out[x["id"]] = maxi(0, ceili(float(_need(x, guests) - left(x["id"])) / int(x["pack"])))
	return out


## What the pans were filled with last.
func planned() -> Array:
	var out: Array = []
	for o in pieces("kit_tteokpan"):
		var base: String = kept().get("pans", {}).get(o["id"], "")
		out.append(base if bases().has(base) else bases()[0])
	return out


## How much of this so many teams will want.
func _need(x: Dictionary, guests: int) -> int:
	var id: String = x["id"]
	var plates_n := guests * 1.8
	if id == "kit":
		return ceili(plates_n * 1.1)
	if id == "skewer":
		return ceili(plates_n * 0.85)
	if x.has("price"):
		return ceili(guests * float(x["per_team"]) * (1.2 if int(x["keep"]) > 1 else 0.9)) # what does not keep is better sold out than thrown away
	var now := planned()
	if id.begins_with("ttop_"):
		var sold: Array = kept()["menu"].filter(func(d): return now.has(base_of(d)))
		var with := sold.filter(func(d): return parts(d).has(id)).size()
		return ceili(plates_n * minf(1.0, with / float(maxi(1, sold.size())) + 0.12)) if with > 0 else 0
	var share: int = now.filter(func(b): return id in [rice_id(b), sauce_id(b)]).size()
	return ceili((plates_n + pupils_today() + 8.0) * minf(1.0, share / float(now.size()) + (0.1 if share < now.size() else 0.0))) if share > 0 else 0


func advised() -> Dictionary:
	var out := _packs_for(teams_today() + 1)
	while not fits(out): # one pack less of whatever would still last longest without it
		var most := ""
		var longest := -1.0
		for id in out:
			var x := ingredient(id)
			if int(out[id]) > 0 and int(x["room"]) > 0:
				var lasts := (left(id) + (int(out[id]) - 1) * int(x["pack"])) / float(maxi(1, _need(x, teams_today() + 1))) + (0.35 if x.has("price") else 0.0)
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


func _cakes() -> int:
	return book["ingredients"].reduce(func(sum, x): return sum + (left(x["id"]) if str(x["id"]).begins_with("rice_") else 0), 0)


func _good_morning() -> String:
	return "아침이에요. 냉장고에 떡 %d인분이 있어요." % _cakes()


func runs_short() -> String:
	return "떡이 모자라요 (%d인분). 재료 사러 가기" % _cakes() if _cakes() < roundi(teams_today() * 1.7) + pupils_today() else ""


func in_fridge() -> String:
	return "떡 %d인분" % _cakes()


# === A DAY LEFT HALFWAY ===
func live() -> Dictionary:
	return super().merged({"pans": pans})


func restore(l: Dictionary) -> void:
	super(l)
	pans = l.get("pans", {})
