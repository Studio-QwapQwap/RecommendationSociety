extends "res://scripts/sim/cafe.gd"
## The bakery: everything is baked before anybody asks for it. The evening before decides how many trays of each dough
## rise overnight, the oven does one tray at a time, and guests walk along the shelves with a tray of their own.
## What the café already has (growing in steps, one real question per reason to come, places kept per question) is shared.
## Numbers: data/diner_bakery.json, answers of the AIs: data/genrank_bakery.json.

var ovens := {} # oven id -> {} or {"menu", "t"}
var racks: Array = [] # trays that cool: {"menu", "n", "loss", "t"}
var shelves := {} # shelf id -> {"menu", "buns": [{"n", "loss", "t"}]}
var bell_rest := 0.0
var fetched := 0 # spent at the market this morning because something was missing


func _init() -> void:
	sector = "bakery"
	role = "bagger"
	made_of = [["dough", "doughs"], ["filling", "fillings"]]
	always = []
	first_try = {"dough": "butter", "filling": "redbean"}
	food_word = "빵"
	words = {
		"keeps": "생크림은 사흘, 버터 반죽과 단팥은 이레가 지나면 버려야 합니다.", "axes": {"crisp": "바삭함", "sweet": "단맛", "savory": "고소함", "moist": "촉촉함"}, "sold": "판매 %d개", "added": " 오늘 저녁에 반죽하면 내일부터 구울 수 있어요.",
		"lab": "반죽과 속을 골라 하나 구워 보세요. 동네 사람 셋이 맛을 봐 줍니다.", "try": "하나 구워서 맛보이기", "pick": "", "next": "내일 반죽 정하기", "evening": "dough",
		"role": "계산 직원 (해솔)", "does": "빵을 봉투에 담고 계산합니다. 굽기, 진열, 떨이 팻말은 사장님이 합니다. 하루 손님이 서른 팀을 넘으면 큰 도움이 됩니다.",
	}


func _ready() -> void:
	plan = {
		"kitchen": Rect2i(0, 0, 14, 4), "bar": Rect2i(0, 4, 12, 1), "gate": Rect2i(12, 4, 2, 1), "side": Rect2i(14, 0, 1, 5), "pc": Rect2i(12, 0, 2, 1),
		"floor": "bakery_stone", "wall": "tile_wall_bakery", "till": "prop_till_bakery", "racks": "prop_bake_tools", "bar_tile": "tile_bar_bakery",
	}
	book = Catalog._read("diner_bakery.json")
	real = Catalog._read("genrank_bakery.json")


func start(shop_name: String, use_test_data: bool, _head_office: String = "", draw: int = 0) -> void:
	super(shop_name, use_test_data, "", draw)
	var dough: Dictionary = book["start"]["dough"]
	tally = {"cost": 0}
	kept().merge({"dough": dough.duplicate(), "risen": dough.duplicate(), "dough_cost": 0, "past": {}})
	for id in dough: # what is rising already does not lie in the fridge any more
		for k in range(int(dough[id])):
			_knead(dish(id))
	kept()["dough_cost"] = int(tally["cost"])


## The three places the AIs name most often sell what the shop can bake from the first day.
func _owners(rng: RandomNumberGenerator) -> Array:
	var all: Array = book["rivals"].map(func(r): return r["id"])
	return _shuffled(all.slice(0, 3), rng) + _shuffled(all.slice(3), rng)


func _shuffled(list: Array, rng: RandomNumberGenerator) -> Array:
	for i in range(list.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var x = list[i]
		list[i] = list[j]
		list[j] = x
	return list


func _first_pieces() -> Array:
	return [
		_piece("fridge-1", "kit_fridge", 0, 0), _piece("dough-1", "kit_dough", 1, 0), _piece("oven-1", "kit_oven", 5, 0),
		_piece("rack-1", "kit_rack", 9, 0), _piece("counter-main", "counter", 8, 4),
		_piece("trays-1", "tray_stand", 23, 0), _piece("bell-1", "door_bell", 25, 0),
		_piece("shelf-1", "bread_shelf", 17, 4), _piece("shelf-2", "bread_shelf", 22, 4), _piece("shelf-3", "bread_shelf", 27, 4),
		_piece("dec-1", "chalk_aboard", 32, 1),
	]


func question_name(question: String) -> String:
	return {"neighbor": "동네 손님", "pilgrim": "빵지순례 손님"}[_reasons().filter(func(p): return p["question"] == question)[0]["id"]]


## Why people come in by themselves; bargain hunters only come for the sign.
func _reasons() -> Array:
	return book["purposes"].filter(func(p): return p.has("question"))


# === BREAD ===
func fair_price(d: Dictionary) -> int:
	return roundi((2700.0 + food_cost(d) * 0.9) / 100.0) * 100


func dish_art(d: Dictionary) -> Texture2D:
	return PixelArt.get_bread_texture(str(d.get("dough", "plain")), str(d.get("filling", "none")))


func dish_name_idea(d: Dictionary) -> String:
	var f: Dictionary = {"none": "", "redbean": "단팥 ", "salt": "소금 ", "cream": "생크림 ", "choco": "초코 ", "cheese": "치즈 ", "chestnut": "밤 ", "regular_secret": "비법 "}
	return f[d["filling"]] + {"plain": "식빵", "butter": "버터빵", "chewy": "찰빵", "rye": "호밀빵"}[d["dough"]]


func likes(archetype: String) -> String:
	var like: Dictionary = book["types"][archetype]["like"]
	var say := {"crisp": ["바삭하고", "바삭한"], "sweet": ["달콤하고", "달콤한"], "savory": ["고소하고", "고소한"], "moist": ["촉촉하고", "촉촉한"]}
	var axes: Array = like.keys().filter(func(a): return int(like[a]) >= 2)
	axes.sort_custom(func(a, b): return int(like[a]) > int(like[b]))
	var last: String = axes.pop_back()
	return " ".join(axes.map(func(a): return say[a][0]) + [say[last][1]]) + " 게 좋아요."


func bake_times() -> Dictionary:
	return book["bake"].merged({"brown": book["first_days"]["brown"], "burnt": book["first_days"]["burnt"]}, true) if first_days() else book["bake"]


func cook_state(t: float) -> String:
	var b := bake_times()
	return "raw" if t < float(b["ready"]) else ("good" if t <= float(b["brown"]) else ("brown" if t <= float(b["burnt"]) else "burnt"))


func count(shelf: String) -> int:
	return shelves[shelf]["buns"].reduce(func(sum, b): return sum + int(b["n"]), 0)


## Loaves of one kind that lie on the shelves.
func on_shelves(menu_id: String) -> int:
	return shelves.keys().reduce(func(sum, id): return sum + (count(id) if shelves[id]["menu"] == menu_id else 0), 0)


func is_fresh(b: Dictionary) -> bool:
	return float(b["t"]) < float(book["fresh"]["until"])


## What guests would take first: the youngest on the shelf.
func top_bun(shelf: String) -> Dictionary:
	var best := {}
	for b in shelves[shelf]["buns"]:
		if best.is_empty() or float(b["t"]) < float(best["t"]):
			best = b
	return best


func dough_left(menu_id: String = "") -> int:
	return kept()["risen"].keys().reduce(func(sum, id): return sum + (int(kept()["risen"][id]) if menu_id in ["", id] else 0), 0)


## Trays of one kind that are baked or in the oven but not on a shelf yet.
func _on_the_way(menu_id: String) -> int:
	var n := ovens.values().filter(func(o): return o.get("menu", "") == menu_id).size() + racks.filter(func(r): return r["menu"] == menu_id).size()
	return n + int(me["hands"].get("menu", "") == menu_id)


# === THE EVENING BEFORE ===
func mix_room() -> int:
	return int(book["mix_room"]) * pieces("kit_dough").size()


## What one oven gets through on a day, by an attentive baker.
func oven_trays() -> int:
	var day: Dictionary = book["day"]
	return floori((float(day["before"]) + float(day["last_bake"])) / (float(book["bake"]["ready"]) + 4.0)) * pieces("kit_oven").size()


func trays() -> int:
	return kept()["dough"].values().reduce(func(sum, n): return sum + int(n), 0)


## How much is about right; only said on the first evenings, later on this is what the shopkeeper has to feel.
func good_trays() -> int:
	return clampi(roundi(teams_today() * 2.0 / float(book["tray"])), 3, oven_trays())


func set_trays(menu_id: String, n: int) -> void:
	kept()["dough"][menu_id] = clampi(n, 0, mix_room() - trays() + int(kept()["dough"].get(menu_id, 0)))


func _dough_need(id: String) -> int:
	return kept()["menu"].reduce(func(sum, d): return sum + (int(kept()["dough"].get(d["id"], 0)) * int(book["tray"]) if parts(d).has(id) else 0), 0)


func advised() -> Dictionary:
	var out := {}
	for x in in_use():
		var need := teams_today() + 5 if x["id"] == "bag" else _dough_need(x["id"])
		out[x["id"]] = maxi(0, ceili((need - left(x["id"])) / float(x["pack"]))) if kept()["evening"] or x["id"] == "bag" else 0
	return out


func in_use() -> Array:
	return on_sale("ingredients").filter(func(x): return x["id"] == "bag" or left(x["id"]) > 0 or kept()["menu"].any(func(d): return parts(d).has(x["id"])))


func rooms(basket: Dictionary) -> Array:
	return [["냉장고", fridge_used(basket), fridge_room()]]


func case_room() -> int:
	return 0


func guest_price(_id: String) -> int:
	return 0


func _knead(d: Dictionary) -> void:
	for id in parts(d):
		for i in range(int(book["tray"])):
			_use(id)


## The dough rises overnight. Whatever was not ordered is fetched from the morning market, at its price.
func _rise() -> void:
	var late := {}
	for id in kept()["dough"].keys():
		if dish(id).is_empty():
			kept()["dough"].erase(id)
	for x in in_use():
		var short := _dough_need(x["id"]) - left(x["id"])
		if short > 0:
			late[x["id"]] = ceili(short / float(x["pack"]))
	var cost := basket_cost(late)
	fetched = 0
	if cost > 0 and cost <= int(GameState.data["cash"]) + CREDIT:
		GameState.data["cash"] = int(GameState.data["cash"]) - cost
		_put_away(late)
		fetched = cost
	tally["cost"] = 0
	kept()["risen"] = {}
	for d in kept()["menu"]:
		var n := int(kept()["dough"].get(d["id"], 0))
		for id in parts(d):
			n = mini(n, left(id) / int(book["tray"]))
		for k in range(n):
			_knead(d)
		if n > 0:
			kept()["risen"][d["id"]] = n
	kept()["dough_cost"] = int(tally["cost"])


func _new_morning() -> void:
	if kept()["evening"]:
		kept()["evening"] = false
		_rise()
		kept()["evening"] = true
	super()


func _good_morning() -> String:
	return "아침이에요. 반죽 %d판이 부풀었어요.%s" % [dough_left(), " 모자란 재료는 아침 시장에서 샀어요. (-₩%s)" % GameState.format_won(fetched) if fetched > 0 else ""]


func runs_short() -> String:
	return ""


func in_fridge() -> String:
	return "반죽 재료"


## Dough that has risen for a loaf which leaves the board goes back to its ingredients.
func put_on_menu(like: Dictionary, dish_name: String, instead_of: String) -> bool:
	var old := dish(instead_of).duplicate()
	if not super(like, dish_name, instead_of):
		return false
	if not old.is_empty():
		_give_back_dough(old, int(kept()["risen"].get(instead_of, 0)) * int(book["tray"]))
		kept()["risen"].erase(instead_of)
		kept()["dough"].erase(instead_of)
	kept()["dough"][kept()["menu"].filter(func(d): return d["name_ko"] == dish_name.strip_edges())[0]["id"]] = 1 if trays() < mix_room() else 0
	GameState.save_game()
	return true


func _give_back_dough(d: Dictionary, portions: int) -> void:
	for id in parts(d):
		if portions > 0:
			kept()["pantry"].get_or_add(id, []).append([int(GameState.data["day"]), portions])
			kept()["dough_cost"] = int(kept()["dough_cost"]) - portions * cost_of(id)


# === THE DAY ===
func open_day() -> void:
	super()
	tally.merge({"cost": int(kept()["dough_cost"]), "buns": 0, "sold_out": 0, "missed": 0, "sale": false, "bell": 0, "bargain": 0, "by": {}}, true)
	kept()["dough_cost"] = 0
	seconds = -float(book["day"]["before"])
	ovens = {}
	racks = []
	shelves = {}
	bell_rest = 0.0
	for o in pieces("kit_oven"):
		ovens[o["id"]] = {}
	for o in pieces("bread_shelf"):
		shelves[o["id"]] = {"menu": "", "buns": []}
	for d in kept()["menu"]:
		tally["by"][d["id"]] = {"made": 0, "sold": 0, "out": -1.0}
	GameState.toast_emitted.emit(str(book["setup"]["practice"]) if practice else "손님이 오기 전이에요. 첫 빵부터 구워요!")


func teams_today() -> int:
	var n := float(book["day"]["teams"]) + (float(GameState.data["reputation"]) - 3.0) * 5.0 + GameState.regular_count() * 0.3
	n += mini(3, pieces("bread_shelf").size() - 3) - (1.0 if GameState.data.get("bad_word", false) else 0.0)
	n -= float(book["first_days"]["fewer_teams"]) if first_days() else 0.0
	return clampi(roundi(n), 10, GameState.data["citizens"].size() - 4)


func _guests() -> Array:
	var people: Array = GameState.data["citizens"].duplicate()
	people.sort_custom(func(a, b): return GameState._visit_wish(a) > GameState._visit_wish(b))
	var came: Array = people.slice(0, teams_today())
	came.sort_custom(func(a, b): return GameState._daily_roll("hour", str(a["id"])) < GameState._daily_roll("hour", str(b["id"])))
	var last := float(book["day"]["last_call"])
	var out: Array = []
	for k in range(came.size()):
		var at := 2.0 + (last - 2.0) * float(k) / maxf(1.0, came.size() - 1.0) + (GameState._daily_roll("when", str(came[k]["id"])) - 0.5) * 9.0
		at = clampf(at, 1.0, last)
		var why: Dictionary = _reasons()[_draw(_reasons().map(func(p): return p["chance_by_time"][_part_of_day(at)]), GameState._daily_roll("why", str(came[k]["id"])))]
		out.append(_visitor(came[k], at, why))
	out.sort_custom(func(a, b): return a["at"] < b["at"])
	return out


## The neighbour waits outside until there is bread on a shelf.
func _practice_guest() -> Array:
	var team := _visitor(GameState.find_citizen("cit-next-door"), INF, _reasons()[0])
	return [team.merged({"hello": book["setup"]["neighbour"]["hello"], "first": true, "ask": {}, "archetype": "regular", "want": 2, "more": true}, true)]


func end_practice() -> void:
	ovens = {}
	racks = []
	shelves = {}
	super()


func _visitor(c: Dictionary, at: float, why: Dictionary) -> Dictionary:
	var id := str(c["id"])
	var ask := _asked(c, why)
	var hello := greeting(c)
	if ask.get("rival", "") != "":
		hello = "%s가 %s 얘기를 하던데, %s 있을까요?" % [ask["ai_name"], rival(ask["rival"])["name_ko"], rival(ask["rival"])["flavor"]]
	return {
		"id": "t-%d-%s" % [int(GameState.data["day"]), id], "at": at, "citizen_id": id, "citizen_name": c["name"], "archetype": c["archetype"], "kind": "eat",
		"friend": "", "hello": hello, "first": c.get("memory", {}).is_empty(), "ask": ask, "phase": "come", "table": "", "wait": 0.0, "t": 0.0,
		"menu": "", "drink": "", "hoped": false, "refused": 0, "purpose": why["id"], "want": int(why["buys"][int(GameState._daily_roll("want", id) * why["buys"].size())]),
		"shelf": "", "there": false, "bag": [], "scores": [], "paid_sum": 0, "cups": [], "sign": "",
	}


func _asked(cit: Dictionary, why: Dictionary) -> Dictionary:
	if not why.has("question") or GameState._daily_roll("asks", str(cit["id"])) >= float(book["buy"]["asks"]):
		return {}
	var out := {"ai_name": cit["preferred_ai_name"], "rival": "", "place": 0, "question": why["question"]}
	pick_from(out, answer(str(GameState.data["active_edition_week"]), str(cit["preferred_ai"]), str(why["question"])), cit)
	return out


func greeting(c: Dictionary) -> String:
	if c.get("memory", {}).get("mood", "") in ["okay", "meh", "left", "sold_out"]:
		return "오늘은 뭐가 나왔어요?" if c["memory"]["mood"] != "sold_out" else "오늘은 빵이 남아 있나요?"
	return super(c)


## Somebody who is not in the shop today comes in as well.
func _one_more(why: Dictionary, at: float) -> bool:
	var here_today: Array = (teams + coming).map(func(t): return t["citizen_id"]) + tally.get("came", [])
	var others: Array = GameState.data["citizens"].filter(func(c): return not here_today.has(c["id"]))
	if others.is_empty():
		return false
	coming.append(_visitor(others.pick_random(), at, why))
	coming.sort_custom(func(a, b): return a["at"] < b["at"])
	return true


func tick(delta: float) -> void:
	var before := seconds
	super(delta)
	if practice:
		seconds = minf(seconds, -1.0) # the day does not begin, however long it takes
	if before < 0.0 and seconds >= 0.0 and GameState.is_open:
		SoundFx.play_consult_chime()
		GameState.toast_emitted.emit("문을 열었어요. 손님이 들어와요!")


func _tick_kitchen(d: float) -> void:
	bell_rest = maxf(0.0, bell_rest - d)
	for o in ovens.values():
		if o.has("menu"):
			var before := cook_state(o["t"])
			o["t"] += d
			if cook_state(o["t"]) != before:
				SoundFx.play_ready() if before == "raw" else SoundFx.play_too_long()
	for r in racks:
		r["t"] += d
	if me["hands"].has("menu"):
		me["hands"]["t"] += d
	for s in shelves.values():
		for b in s["buns"]:
			b["t"] += d


func line() -> Array:
	return teams.filter(func(t): return t["phase"] == "line")


# === GUESTS HELP THEMSELVES ===
func at_door(team: Dictionary) -> void:
	if team["phase"] != "come":
		return
	tally.get_or_add("came", []).append(team["citizen_id"])
	if teams.filter(func(t): return t["phase"] in ["tray", "browse", "line"]).size() >= int(book["day"]["crowd"]):
		tally["line"] += 1
		_go(team, "", "안이 꽉 찼네요. 다음에 올게요.")
	else:
		team["phase"] = "tray"
		team["there"] = false


## They stand at the trays, or in front of the shelf they were heading for.
func arrived(team: Dictionary) -> void:
	if team["phase"] in ["tray", "browse"] and not team["there"]:
		team["there"] = true
		team["t"] = 0.0


func _tick_team(team: Dictionary, d: float) -> void:
	match str(team["phase"]):
		"tray":
			if team["there"]:
				team["t"] += d
				if team["t"] >= float(book["seconds"]["tray"]):
					_next_shelf(team)
		"browse":
			if team["there"]:
				team["t"] += d
				if team["t"] >= float(book["seconds"]["look"]):
					_take_bun(team)
		"line":
			if [me, cook].any(func(w): return w["work"].get("team", "") == team["id"]):
				return
			team["wait"] += d
			if team["wait"] > patience("leave"):
				tally["left"] += 1
				_put_back(team)
				_go(team, "waited", "계산 줄이 너무 기네요. 그냥 갈게요.")


## How much somebody wants the loaf on top of a shelf, below "enough" they leave it there.
func _pull(team: Dictionary, shelf: String) -> float:
	var s: Dictionary = shelves[shelf]
	var b := top_bun(shelf)
	if b.is_empty():
		return -1.0
	if practice: # takes whatever there is
		return 100.0
	var d := dish(s["menu"])
	var same: int = team["bag"].filter(func(x): return x["menu"] == s["menu"]).size()
	var n := _bun_score(team, d, b) - float(book["buy"]["same"]) * same + (float(book["sale"]["score"]) if tally["sale"] else 0.0)
	if _hopes_for(team, d) and same < (int(book["buy"]["gift"]) if team["purpose"] == "pilgrim" else 1):
		n = maxf(n, 100.0 - same)
	return n


## 0 to 100: taste, price, how it was baked and how long it has been lying there.
func _bun_score(team: Dictionary, d: Dictionary, b: Dictionary) -> float:
	var fresh: Dictionary = book["fresh"]
	var age := float(fresh["score"]) if is_fresh(b) else (-float(fresh["old_loss"]) if float(b["t"]) > float(fresh["old"]) else 0.0)
	return clampf(suits(team["archetype"], d) - _price_loss(d) - float(b["loss"]) + age, 0.0, 100.0)


func _hopes_for(team: Dictionary, d: Dictionary) -> bool:
	var want := rival(str(team["ask"].get("rival", "")))
	return not want.is_empty() and matches(d, want)


func _next_shelf(team: Dictionary) -> void:
	team["there"] = false
	var best := ""
	for id in shelves:
		if _pull(team, id) >= float(book["buy"]["enough"]) and (best == "" or _pull(team, id) > _pull(team, best)):
			best = id
	var want := rival(str(team["ask"].get("rival", "")))
	if not want.is_empty() and not team.has("looked"):
		team["looked"] = true
		if not shelves.values().any(func(s): return not s["buns"].is_empty() and _hopes_for(team, dish(s["menu"]))):
			var ours: Array = kept()["menu"].filter(func(d): return matches(d, want))
			if ours.is_empty() and GameState._daily_roll("gives up", str(team["citizen_id"])) < float(book["buy"]["gives_up"]):
				tally["missed"] += 1
				_go(team, "left", "%s 없네요. 다음에 올게요." % _subject(str(want["flavor"])))
				return
			if not ours.is_empty():
				team["say"] = "%s 벌써 없네요. 다른 걸 볼게요." % _subject(str(ours[0]["name_ko"]))
	if best == "" or team["bag"].size() >= int(team["want"]):
		_to_the_till(team)
		return
	team["phase"] = "browse"
	team["shelf"] = best


func _to_the_till(team: Dictionary) -> void:
	if team["bag"].is_empty():
		var bare: bool = shelves.values().all(func(s): return s["buns"].is_empty())
		tally["sold_out" if bare else "none"] += 1
		_go(team, "sold_out" if bare else "left", "빵이 하나도 없네요..." if bare else "오늘은 끌리는 빵이 없네요.")
		return
	team["phase"] = "line"
	team["wait"] = 0.0
	team["at_counter"] = false


func _take_bun(team: Dictionary) -> void:
	var id := str(team["shelf"])
	if shelves.has(id) and _pull(team, id) >= float(book["buy"]["enough"]): # it may be gone by now
		var s: Dictionary = shelves[id]
		var b := top_bun(id)
		var d := dish(s["menu"])
		b["n"] = int(b["n"]) - 1
		if b["n"] <= 0:
			s["buns"].erase(b)
		if is_fresh(b) and not team.has("more") and GameState._daily_roll("fresh", str(team["citizen_id"])) < float(book["fresh"]["more"]):
			team["more"] = true
			team["want"] += 1
			team["say"] = "따끈따끈해요! 하나 더 담을래요."
		if team["bag"].is_empty():
			team["menu"] = s["menu"]
			team["hoped"] = _hopes_for(team, d)
			if team["hoped"]:
				team["say"] = "찾던 빵이 있네요!"
		team["bag"].append({"menu": s["menu"], "loss": b["loss"], "t": b["t"], "price": price_now(d)})
		team["scores"].append(_bun_score(team, d, b))
		if on_shelves(s["menu"]) == 0 and _on_the_way(s["menu"]) == 0 and dough_left(s["menu"]) == 0:
			tally["by"][s["menu"]]["out"] = GameState.clock_hour
		SoundFx.play_click()
	_next_shelf(team)


## Tired of waiting: the loaves go back to a shelf with the same bread, if there still is one.
func _put_back(team: Dictionary) -> void:
	for x in team["bag"]:
		for s in shelves.values():
			if s["menu"] == x["menu"]:
				s["buns"].append({"n": 1, "loss": x["loss"], "t": x["t"]})
				break
	team["bag"] = []


func bill(team: Dictionary) -> int:
	return team["bag"].reduce(func(sum, x): return sum + int(x["price"]), 0)


func price_now(d: Dictionary) -> int:
	return roundi(int(d["price"]) * (1.0 - (float(book["sale"]["off"]) if tally.get("sale", false) else 0.0)) / 100.0) * 100


func _price_loss(d: Dictionary) -> float:
	return maxf(0.0, float(d["price"]) / fair_price(d) - 1.0) * 100.0


func _pay(team: Dictionary) -> void:
	_earn(team, bill(team))
	_use("bag")
	tally["sold"] += 1
	tally["buns"] += team["bag"].size()
	tally["bargain"] += int(team["purpose"] == "bargain")
	tally["ai"] += int(str(team["ask"].get("rival", "")) != "")
	for x in team["bag"]:
		dish(x["menu"])["sold"] = int(dish(x["menu"]).get("sold", 0)) + 1
		tally["by"][x["menu"]]["sold"] += 1
	team["late"] = team["wait"] > patience("very_long")
	_leave_happy(team)


func _add_up(team: Dictionary) -> void:
	var decor := {}
	for o in GameState.data["layout"]["objects"]:
		if o["kind"] == "decor":
			decor[o["def_id"]] = true
	var n: float = team["scores"].reduce(func(a, b): return a + b, 0.0) / maxf(1.0, team["scores"].size())
	n += minf(5.0, decor.size() * 1.5)
	n -= float(book["wait"]["very_long_loss"]) if team["wait"] > patience("very_long") else (float(book["wait"]["long_loss"]) if team["wait"] > patience("long") else 0.0)
	team["score"] = clampi(roundi(n), 0, 100)


func review(team: Dictionary) -> String:
	var kind: Dictionary = book["types"][team["archetype"]]
	var place := str(rival(str(team["ask"].get("rival", ""))).get("name_ko", ""))
	if team["score"] < 60:
		if team["bag"].any(func(x): return float(x["loss"]) > 0.0):
			return "겉이 좀 탔네요."
		if team["wait"] > patience("long"):
			return "맛보다 기다린 게 기억나요."
		if team["bag"].any(func(x): return float(x["t"]) > float(book["fresh"]["old"])):
			return "나온 지 좀 된 빵 같아요."
	if team["purpose"] == "bargain" and team["score"] >= 40:
		return "이 값에 이 빵이면 좋죠!"
	match verdict(team):
		"happy":
			return "%s랑 비슷해요. AI 말 듣길 잘했네요!" % place if team["hoped"] else _own_words(kind, "happy", team.get("first", false))
		"okay":
			return "잘 먹을게요."
		"meh":
			return "%s만큼은 아니네요." % place if team["hoped"] else "음, 그냥 그래요."
	return _own_words(kind, "sad", team.get("first", false))


func last_call() -> void:
	coming = []
	seconds = maxf(seconds, float(book["day"]["open_seconds"]))
	for team in teams.duplicate():
		if team["phase"] == "come":
			_go(team, "", "벌써 닫는군요.")
	if teams.is_empty():
		GameState.close_business_day()
		return
	GameState.toast_emitted.emit("마감 준비! 안에 있는 %d팀까지만 받고 문을 닫아요." % teams.size())


# === WORK ===
func sale_time() -> bool:
	return seconds >= float(book["day"]["open_seconds"]) - float(book["sale"]["before"])


## Dough to bake next, the kind there is least of first.
func _dough_order() -> Array:
	var out: Array = kept()["risen"].keys().filter(func(id): return int(kept()["risen"][id]) > 0)
	var stock := func(id): return on_shelves(id) + _on_the_way(id) * int(book["tray"])
	out.sort_custom(func(a, b): return stock.call(a) < stock.call(b) if stock.call(a) != stock.call(b) else dough_left(a) > dough_left(b))
	return out


func tasks(who: Dictionary) -> Array:
	if not GameState.is_open or not who["work"].is_empty():
		return []
	var out: Array = []
	var h: Dictionary = who["hands"]
	var need: Dictionary = book["seconds"]
	if h.has("menu"):
		var bread := str(dish(h["menu"])["name_ko"])
		if not h.get("burnt", false):
			for id in _shelves_for(h["menu"]):
				out.append(_task("shelve", id, "%s 진열하기" % bread, need["shelve"]))
			if racks.size() < rack_room():
				for o in pieces("kit_rack"):
					out.append(_task("rest", o["id"], "식힘망에 잠깐 올리기", need["rest"]))
		out.append(_task("toss", pieces("kit_dough")[0]["id"], "탄 빵 버리기" if h.get("burnt", false) else "%s 버리기" % bread, need["toss"]))
		return out
	for id in ovens:
		if ovens[id].has("menu") and cook_state(ovens[id]["t"]) != "raw":
			out.append(_task("take", id, "%s 꺼내기 (%s)" % [dish(ovens[id]["menu"])["name_ko"], {"good": "딱 좋아요", "brown": "조금 탔어요", "burnt": "탔어요"}[cook_state(ovens[id]["t"])]], need["take"]))
	for team in line().slice(0, 1):
		if team.get("at_counter", false) and not _taken("pay", "", who):
			out.append(_task("pay", "counter", "%s님 계산하기 (%d개)" % [team["citizen_name"], team["bag"].size()], float(need["pay"]) + float(need["pay_each"]) * team["bag"].size(), team["id"]))
	if sale_time() and not tally["sale"] and not shelves.values().all(func(s): return s["buns"].is_empty()):
		out.append(_task("sale", "door", "떨이 팻말 걸기 (%d%% 할인)" % roundi(float(book["sale"]["off"]) * 100), need["sale"]))
	for i in range(racks.size()):
		if not _shelves_for(racks[i]["menu"]).is_empty():
			out.append(_task("grab", pieces("kit_rack")[0]["id"], "식힌 %s 들기" % dish(racks[i]["menu"])["name_ko"], need["grab"]))
			break
	if seconds < float(book["day"]["last_bake"]):
		for id in ovens:
			if not ovens[id].has("menu"):
				for menu_id in _dough_order():
					out.append(_task("bake", id, "%s 굽기 (진열 %d개 · 반죽 %d판)" % [dish(menu_id)["name_ko"], on_shelves(menu_id), dough_left(menu_id)], need["put"], menu_id))
				break
	return out


## Shelves a tray of this bread may go to: the same bread first, then an empty one.
func _shelves_for(menu_id: String) -> Array:
	var same: Array = shelves.keys().filter(func(id): return shelves[id]["menu"] == menu_id and not shelves[id]["buns"].is_empty() and count(id) + int(book["tray"]) <= shelf_room())
	if not same.is_empty():
		return same
	return shelves.keys().filter(func(id): return shelves[id]["buns"].is_empty())


func shelf_room() -> int:
	return 16


func rack_room() -> int:
	return 3 * pieces("kit_rack").size()


## Whoever is hired only wraps and takes the money.
func cook_tasks() -> Array:
	return tasks(cook).filter(func(t): return t["id"] == "pay")


func _finish(who: Dictionary, task: Dictionary) -> void:
	var h: Dictionary = who["hands"]
	match str(task["id"]):
		"bake":
			var id := str(task["team"])
			if not ovens[task["at"]].has("menu") and dough_left(id) > 0:
				kept()["risen"][id] = int(kept()["risen"][id]) - 1
				ovens[task["at"]] = {"menu": id, "t": 0.0}
				tally["by"][id]["made"] += int(book["tray"])
				SoundFx.play_box_pickup()
		"take":
			var o: Dictionary = ovens[task["at"]]
			if o.has("menu"):
				var state := cook_state(o["t"])
				who["hands"] = {"kind": "bread", "menu": o["menu"], "n": int(book["tray"]), "loss": float(book["bake"]["brown_loss"]) if state == "brown" else 0.0, "t": 0.0, "burnt": state == "burnt"}
				ovens[task["at"]] = {}
				SoundFx.play_box_pickup()
		"rest":
			if h.has("menu") and racks.size() < rack_room():
				racks.append(h)
				who["hands"] = {}
				SoundFx.play_shelf_stock()
		"grab":
			for r in racks:
				if not _shelves_for(r["menu"]).is_empty():
					racks.erase(r)
					who["hands"] = r
					SoundFx.play_box_pickup()
					break
		"shelve":
			if h.has("menu") and task["at"] in _shelves_for(h["menu"]):
				var s: Dictionary = shelves[task["at"]]
				s["menu"] = h["menu"]
				s["buns"].append({"n": h["n"], "loss": h["loss"], "t": h["t"]})
				who["hands"] = {}
				if practice and not coming.is_empty():
					coming[0]["at"] = seconds
				_ring()
		"toss":
			if h.has("menu"):
				tally["burnt"] += int(h["n"])
				who["hands"] = {}
				GameState._push_log("빵 한 판을 버렸어요.")
		"pay":
			var team := _team(task["team"])
			if team.get("phase", "") == "line":
				_pay(team)
		"sale":
			tally["sale"] = true
			var more: Array = book["sale"]["teams"]
			var n := 0
			for k in range(randi_range(int(more[0]), int(more[1]))):
				n += int(_one_more(purpose("bargain"), seconds + 2.0 + k * 5.0))
			SoundFx.play_consult_chime()
			GameState.toast_emitted.emit("떨이 팻말을 걸었어요. 싸게 산다고 %d팀이 오고 있어요!" % n)


## The bell over the shelves: fresh bread, and now and then somebody passing by follows the smell.
func _ring() -> void:
	SoundFx.play_consult_chime()
	if seconds < 0.0 or seconds > float(book["day"]["last_call"]) or bell_rest > 0.0 or pieces("door_bell").is_empty():
		return
	bell_rest = float(book["bell"]["every"])
	if randf() < float(book["bell"]["chance"]) and _one_more(_reasons()[0], seconds + 2.0):
		tally["bell"] += 1
		GameState._push_log("빵 냄새를 맡고 한 분이 들어와요.")


# === CLOSING ===
func close_day() -> Dictionary:
	var over := 0
	for id in shelves:
		over += count(id)
	for r in racks + [me["hands"]]:
		over += int(r.get("n", 0))
	over += ovens.values().filter(func(o): return o.has("menu")).size() * int(book["tray"])
	var unbaked := dough_left()
	for id in kept()["risen"]: # half of what is in dough nobody baked can be saved
		var portions := int(kept()["risen"][id]) * int(book["tray"]) / 2
		_give_back_dough(dish(id), portions)
	tally["cost"] += int(kept()["dough_cost"])
	kept()["dough_cost"] = 0
	kept()["risen"] = {}
	kept()["past"] = tally["by"]
	var r := super()
	r.merge({"buns": tally["buns"], "over": over, "unbaked": unbaked, "sold_out": tally["sold_out"], "missed": tally["missed"], "bell": tally["bell"], "bargain": tally["bargain"]})
	for d in kept()["menu"]:
		var by: Dictionary = tally["by"].get(d["id"], {})
		if float(by.get("out", -1.0)) >= 0.0 and float(by["out"]) < 17.0:
			r["news"].append("%s %s에 다 팔렸어요. 더 구웠으면 더 팔았을 거예요." % [_topic(d["name_ko"]), clock_words(float(by["out"]))])
	return r


func _topic(word: String) -> String:
	return word + ("은" if (word.unicode_at(word.length() - 1) - 0xAC00) % 28 > 0 else "는")


func clock_words(hour: float) -> String:
	return "%s %d시" % ["오전" if hour < 12.0 else "오후", int(hour) if hour < 13.0 else int(hour) - 12]


func receipt_lines(r: Dictionary) -> Array:
	var out := [
		"손님 %d팀 방문 → %d팀 구매%s" % [r["visitors"], r["sold_count"], " (떨이 %d팀)" % r["bargain"] if int(r["bargain"]) > 0 else ""],
		"판 빵 %d개 · 남아서 버린 빵 %d개" % [r["buns"], r["over"]],
		"맛 평가: %s" % ("없음" if int(r["sold_count"]) == 0 else ("★".repeat(clampi(roundi(r["mean_score"] / 20.0), 1, 5)))),
	]
	for pair in [["lost_to_line", "가게가 꽉 차 돌아간 손님: %d팀"], ["lost_to_wait", "계산을 기다리다 나간 손님: %d팀"], ["sold_out", "빵이 다 떨어져 나간 손님: %d팀"], ["missed", "찾던 맛이 없어 나간 손님: %d팀"], ["lost_to_menu", "끌리는 빵이 없어 나간 손님: %d팀"], ["tossed", "태우거나 버린 빵: %d개"], ["unbaked", "굽지 못한 반죽: %d판 (재료 절반은 건졌어요)"]]:
		if int(r[pair[0]]) > 0:
			out.append(pair[1] % int(r[pair[0]]))
	return out + super(r).slice(-5)


# === A DAY LEFT HALFWAY ===
func live() -> Dictionary:
	return super().merged({"ovens": ovens, "racks": racks, "shelves": shelves, "bell_rest": bell_rest})


func restore(l: Dictionary) -> void:
	ovens = l["ovens"]
	racks = l["racks"]
	shelves = l["shelves"]
	bell_rest = float(l["bell_rest"])
	super(l)
	for t in teams: # they walk up to where they were
		t["there"] = false
		t["at_counter"] = false
