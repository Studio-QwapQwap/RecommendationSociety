extends Eatery
## The café: guests queue, pay when they order, and either wait by the pickup counter or sit down for a while.
## The machine pulls two cups at once, for any two guests. What a guest hopes for depends on why they came: each
## purpose is a different real question the AIs were asked. Numbers: data/diner_cafe.json, answers: data/genrank_cafe.json.

## A cup: {"n" (its number), "team", "menu", "who" (the taste it is judged by), "shot" (seconds in the machine), "t" (seconds since it was finished)}
var todo: Array = [] # paid for, nobody has started on them; the longest waiting first
var machines := {} # machine id -> {"cups": [...], "t"}
var boards := {} # question -> the weeks' standings, worked out once


func _init() -> void:
	sector = "coffee"
	role = "barista"
	made_of = [["base", "bases"], ["milk", "milks"], ["flavor", "flavors"]]
	always = ["cup"]
	first_try = {"base": "espresso", "milk": "none", "flavor": "citrus"}
	food_word = "커피"
	words = {
		"keeps": "우유는 나흘, 크루아상은 하루가 지나면 버려야 합니다.", "axes": {"bitter": "쌉쌀함", "sweet": "달콤함", "smooth": "부드러움", "fresh": "상큼함"}, "sold": "지금까지 %d잔",
		"lab": "커피와 우유, 시럽을 골라 한 잔 만들어 보세요. 동네 사람 셋이 맛을 봐 줍니다.", "try": "한 잔 만들어서 맛보이기", "pick": "",
		"role": "바리스타 (보리)", "does": "샷을 내리고 음료를 완성해 픽업대에 올려 둡니다. 주문, 서빙, 한 잔 더 권하기, 자리 치우기는 사장님이 합니다. 하루 손님이 스물다섯 팀을 넘으면 큰 도움이 됩니다.",
	}


func _ready() -> void:
	# Two rows deep: a counter along the wall for making, a bar towards the guests for ordering and handing out, open at the door side
	plan = {
		"kitchen": Rect2i(0, 0, 14, 3), "back": Rect2i(0, 0, 12, 1), "bar": Rect2i(0, 3, 14, 1), "gate": Rect2i(14, 0, 1, 2), "side": Rect2i(14, 2, 1, 2), "pc": Rect2i(12, 0, 2, 1),
		"on_bar": ["kit_pickup", "kit_case", "counter"], "floor": "cafe_oak", "wall": "tile_wall_cafe", "till": "prop_till_cafe", "table": "prop_table_cafe", "drawn": 3,
	}
	spots = {
		"kit_fridge": [[0, 0], [1, 0], [11, 0]], "kit_machine": [[4, 0], [8, 0], [2, 0]], "kit_make": [[6, 0], [10, 0]], "kit_pickup": [[1, 3], [3, 3]], "counter": [[6, 3]], "kit_case": [[10, 3], [12, 3]],
		"table_set": [[19, 2], [23, 6], [10, 7], [30, 6], [4, 7], [16, 7], [27, 4]], "seat_outlet": [[27, 2], [30, 4], [23, 2]],
	}
	book = Catalog._read("diner_cafe.json")
	real = Catalog._read("genrank_cafe.json")


func start(shop_name: String, use_test_data: bool, _head_office: String = "", draw: int = 0) -> void:
	boards = {}
	super(shop_name, use_test_data, "", draw)
	kept()["stage"] = 1


## Two of the four places named most often can be answered with what the shop starts with.
func _owners(rng: RandomNumberGenerator) -> Array:
	var early: Array = book["rivals"].filter(func(r): return int(r["unlock_stage"]) == 1).map(func(r): return r["id"])
	while true:
		var owners := super(rng)
		if [0, 1, 4, 6].filter(func(g): return owners[g] in early).size() >= 2:
			return owners
	return []


func _townspeople() -> Array:
	var out: Array = super()
	for stage in [3, 4, 5]:
		out += GameState.NEW_CITIZENS[stage].map(func(p): return p[0])
	return out


func _first_pieces() -> Array:
	return [
		_piece("fridge-1", "kit_fridge", 1, 0), _piece("machine-1", "kit_machine", 4, 0), _piece("make-1", "kit_make", 6, 0),
		_piece("pickup-1", "kit_pickup", 2, 3), _piece("counter-main", "counter", 6, 3), _piece("case-1", "kit_case", 10, 3),
		_piece("table-1", "table_set", 19, 2), _piece("table-2", "table_set", 23, 6), _piece("table-3", "table_set", 10, 7),
		_piece("outlet-1", "seat_outlet", 27, 2), _piece("dec-1", "monstera_plant", 32, 1),
	]


## Two to practise with: a cup to take away, then one to drink here.
func _practice_guest() -> Array:
	var out: Array = []
	for x in [["cit-next-door", "neighbour", 0.5, true], ["cit-across", "second", 24.0, false]]:
		out.append({"id": "t-" + x[0], "at": x[2], "citizen_id": x[0], "citizen_name": book["setup"][x[1]]["name"], "archetype": "regular", "kind": "eat", "friend": "",
			"hello": book["setup"][x[1]]["hello"], "first": true, "ask": {}, "phase": "come", "table": "", "wait": 0.0, "t": 0.0, "menu": "", "drink": "", "hoped": false, "refused": 0,
			"purpose": "any", "takeout": x[3], "want": 1, "cups": [], "scores": [], "paid_sum": 0, "dessert": "", "likes_dessert": false, "stay": 6.0, "long": false, "sign": "", "asked_more": true})
	return out


# === WHAT THE AIS SAY ===
func renew(fresh: Dictionary) -> void:
	super(fresh)
	boards = {}


func _said(question: String) -> Dictionary:
	return real["answers"][question if question != "" else str(real["questions"][0]["slug"])]


func purpose(id: String) -> Dictionary:
	return _find(book["purposes"], id)


## This week's standing for one question.
func ranking_for(question: String) -> Array:
	var key := "%s %s" % [question, GameState.data["seed"]]
	if not boards.has(key):
		boards[key] = _snapshot(question)["history_weeks"]
	return boards[key][int(GameState.data["week_cursor"])]["entries"]


func question_name(question: String) -> String:
	return {"commute": "출근길 손님", "any": "아무 데나 가는 손님", "taste": "커피 맛을 따지는 손님", "dessert": "디저트 손님"}[book["purposes"].filter(func(p): return p["question"] == question)[0]["id"]]


func asks_for(team: Dictionary) -> String:
	var r := rival(team["ask"]["rival"])
	return "%s에 '%s'을 물어봤더니 %s 얘기를 하던데, 여기도 거기처럼 %s 있어요?" % [team["ask"]["ai_name"], str(purpose(team["purpose"])["short"]), r["name_ko"], r["flavor"]]


func rooms(basket: Dictionary) -> Array:
	return super(basket) + [["디저트 진열장", case_used(basket), case_room()]]


func guest_price(id: String) -> int:
	return int(dessert(id).get("price", 0))


func dish_name_idea(d: Dictionary) -> String:
	var f: Dictionary = {"none": "", "vanilla": "바닐라 ", "citrus": "유자 ", "caramel": "캐러멜 ", "berry": "딸기 ", "regular_secret": "비법 "}
	var b := {"espresso": "커피", "cold_brew": "콜드브루", "black_tea": "홍차", "dark_roast": "진한 커피"}
	var m := {"none": "", "milk": " 라떼", "oat": " 귀리라떼", "foam": " 거품라떼"}
	return f[d["flavor"]] + b[d["base"]] + m[d["milk"]]


func matches(d: Dictionary, r: Dictionary) -> bool:
	return r["match"].keys().all(func(k): return d[k] == r["match"][k])


# === DRINKS ===
func stage() -> int:
	return int(kept().get("stage", 1))


func on_sale(list: String) -> Array:
	return book[list].filter(func(x): return int(x.get("unlock_stage", 1)) <= stage())


func menu_room() -> int:
	return int(book["menu_slots"][stage() - 1])


func fair_price(d: Dictionary) -> int:
	return roundi((3400.0 + food_cost(d) * 1.2) / 100.0) * 100


func dish_art(d: Dictionary) -> Texture2D:
	return PixelArt.get_cup_texture(str(d.get("base", "espresso")), str(d.get("milk", "none")), str(d.get("flavor", "none")))


func needs_shot(menu_id: String) -> bool:
	return bool(_find(book["bases"], str(dish(menu_id)["base"])).get("machine", true))


func dessert(id: String) -> Dictionary:
	return _find(book["desserts"], id)


## Every cup that is still to be finished, wherever it is.
func _open_cups() -> Array:
	var out := todo.duplicate()
	for m in machines.values():
		out += m["cups"]
	for who in [me, cook]:
		if who["hands"].get("kind", "") == "shots":
			out += who["hands"]["cups"]
	return out


func can_make(d: Dictionary) -> bool:
	var cups := _open_cups()
	for id in parts(d):
		var spoken := cups.filter(func(c): return parts(dish(c["menu"])).has(id) and (todo.has(c) or not id.begins_with("beans"))).size()
		if left(id) <= spoken:
			return false
	return true


func shot_times() -> Dictionary:
	return book["shot"].merged({"bitter": book["first_days"]["bitter"], "burnt": book["first_days"]["burnt"]}, true) if first_days() else book["shot"]


func shot_state(t: float) -> String:
	var s := shot_times()
	return "raw" if t < float(s["ready"]) else ("good" if t <= float(s["bitter"]) else ("bitter" if t <= float(s["burnt"]) else "burnt"))


# === THE DAY ===
func open_day() -> void:
	super()
	tally.merge({"cups": 0, "extra": 0, "case": 0, "seat": 0, "takeout": 0, "desserts": 0})
	todo = []
	machines = {}
	for o in pieces("kit_machine"):
		machines[o["id"]] = {"cups": [], "t": 0.0}
	for o in pieces("seat_outlet"):
		tables[o["id"]] = {"team": "", "dirty": false}


func teams_today() -> int:
	var n := float(book["day"]["teams"]) + (float(GameState.data["reputation"]) - 3.0) * 5.0 + GameState.regular_count() * 0.5
	n += minf(4.0, pieces("table_set").size() + pieces("seat_outlet").size() - 4.0) - (1.0 if GameState.data.get("bad_word", false) else 0.0)
	n -= float(book["first_days"]["fewer_teams"]) if first_days() else 0.0
	return clampi(roundi(n), 8, GameState.data["citizens"].size() - 2)


func _part_of_day(at: float) -> int:
	return 0 if at < 90.0 else (1 if at < 190.0 else 2)


## One of a list of {"chance"} (or plain numbers), by a roll from 0 to 1.
func _draw(chances: Array, roll: float) -> int:
	for i in range(chances.size()):
		roll -= float(chances[i])
		if roll < 0.0:
			return i
	return chances.size() - 1


func _guests() -> Array:
	var people: Array = GameState.data["citizens"].duplicate()
	people.sort_custom(func(a, b): return GameState._visit_wish(a) > GameState._visit_wish(b))
	var n := teams_today()
	var last := float(book["day"]["last_call"])
	var came: Array = people.slice(0, n)
	came.sort_custom(func(a, b): return GameState._daily_roll("hour", str(a["id"])) < GameState._daily_roll("hour", str(b["id"])))
	var out: Array = []
	for k in range(n):
		var c: Dictionary = came[k]
		var id := str(c["id"])
		# The morning is the busy part: two in five come in the first third of the day
		var x := float(k) / maxf(1.0, n - 1.0)
		var at := 3.0 + (x / 0.4 * 87.0 if x < 0.4 else 87.0 + (x - 0.4) / 0.6 * (last - 90.0))
		at = maxf(3.0, at + (GameState._daily_roll("when", id) - 0.5) * 8.0) if k > 0 else 3.0
		var part := _part_of_day(at)
		var why: Dictionary = book["purposes"][_draw(book["purposes"].map(func(p): return p["chance_by_time"][part]), GameState._daily_roll("why", id))]
		var takeout: bool = GameState._daily_roll("takeout", id) < float(book["time_of_day"][part]["takeout"]) and why["id"] != "dessert"
		var cups := 1 + _draw(book["cups"]["takeout" if takeout else "stay"], GameState._daily_roll("cups", id))
		var long := _draw(book["stay_seconds"].map(func(s): return s["chance"]), GameState._daily_roll("long", id))
		out.append({
			"id": "t-%d-%d" % [int(GameState.data["day"]), k], "at": at,
			"citizen_id": id, "citizen_name": c["name"], "archetype": c["archetype"], "kind": "eat",
			"friend": str(people[n + k % (people.size() - n)]["id"]) if not takeout and cups > 1 else "",
			"hello": greeting(c), "first": c.get("memory", {}).is_empty(), "ask": _asked(c, why), "phase": "come", "table": "", "wait": 0.0, "t": 0.0,
			"menu": "", "drink": "", "hoped": false, "refused": 0,
			"purpose": why["id"], "takeout": takeout, "want": cups, "cups": [], "scores": [], "paid_sum": 0,
			"dessert": "", "likes_dessert": why["id"] == "dessert" or GameState._daily_roll("sweet", id) < float(book["time_of_day"][part]["dessert"]),
			"stay": float(book["stay_seconds"][long]["seconds"]), "long": book["stay_seconds"][long]["id"] == "long", "sign": "", "asked_more": false,
		})
	out.sort_custom(func(a, b): return a["at"] < b["at"])
	return out


## Some asked an AI first, and asked it what they needed to know today.
func _asked(cit: Dictionary, why: Dictionary) -> Dictionary:
	var share := {"ai_devotee": 1.0, "trend_chaser": 0.7}.get(cit["archetype"], 0.35) as float
	if GameState._daily_roll("asks", str(cit["id"])) >= share:
		return {}
	var out := {"ai_name": cit["preferred_ai_name"], "rival": "", "place": 0, "question": why["question"]}
	pick_from(out, answer(str(GameState.data["active_edition_week"]), str(cit["preferred_ai"]), str(why["question"])), cit)
	return out


func _tick_kitchen(d: float) -> void:
	for m in machines.values():
		if not m["cups"].is_empty():
			var before := shot_state(m["t"])
			m["t"] += d
			if shot_state(m["t"]) != before:
				SoundFx.play_ready() if before == "raw" else SoundFx.play_too_long()
	for c in plates:
		c["t"] += d
	for who in [me, cook]:
		if who["hands"].get("kind", "") == "drinks":
			for c in who["hands"]["cups"]:
				c["t"] += d


func line() -> Array:
	return teams.filter(func(t): return t["phase"] in ["line", "choose"])


func _tick_team(team: Dictionary, d: float) -> void:
	match str(team["phase"]):
		"line":
			team["t"] += d
			if me["work"].get("team", "") != team["id"] and team["t"] > float(book["line"]["patience"]) * (float(book["first_days"]["patience"]) if first_days() else 1.0):
				tally["line"] += 1
				_go(team, "waited", "줄이 안 줄어드네요. 다음에 올게요.")
		"seat", "food", "pick":
			team["wait"] += d
			if team["phase"] == "pick" and _ready_cups(team).size() == team["cups"].size():
				var mine := _ready_cups(team)
				for c in mine:
					plates.erase(c)
					_judge(team, c)
				_leave_happy(team)
			elif team["wait"] > patience("leave"):
				tally["left"] += 1
				tally["sold"] -= 1
				tally["takeout"] -= 1 if team["takeout"] else 0
				_give_back(team, int(team["paid_sum"]))
				_go(team, "waited", "너무 오래 걸리네요. 돈은 돌려받을게요.")
		"eat":
			if team.get("again", false): # the second cup is on its way
				team["wait"] += d
				if team["wait"] > patience("very_long"):
					team["again"] = false
					team["scores"].append(20)
					_give_back(team, int(dish(team["cups"][-1]["menu"])["price"]))
					_drop_cups(team)
					team["t"] = 0.0
				return
			team["t"] -= d
			if seconds >= float(book["day"]["open_seconds"]):
				team["t"] = minf(team["t"], float(book["closing_seconds"]))
			elif team["sign"] == "" and team["t"] <= float(team["stay"]) * 0.5:
				team["sign"] = "cup" if GameState._daily_roll("sign", str(team["citizen_id"])) < 0.67 else "ear"
			if team["t"] <= 0.0 and me["work"].get("team", "") != team["id"]:
				tables[team["table"]] = {"team": "", "dirty": true}
				_leave_happy(team)


func _ready_cups(team: Dictionary) -> Array:
	return plates.filter(func(c): return c["team"] == team["id"])


func _give_back(team: Dictionary, won: int) -> void:
	GameState.data["cash"] = int(GameState.data["cash"]) - won
	tally["revenue"] -= won
	team["paid_sum"] = int(team["paid_sum"]) - won


## Their cups are no longer wanted, wherever they are.
func _drop_cups(team: Dictionary) -> void:
	var others := func(c): return c["team"] != team["id"]
	todo = todo.filter(others)
	plates = plates.filter(others)
	for m in machines.values():
		m["cups"] = m["cups"].filter(others)
	for who in [me, cook]:
		if who["hands"].has("cups"):
			who["hands"]["cups"] = who["hands"]["cups"].filter(others)
			if who["hands"]["cups"].is_empty():
				who["hands"] = {}


func _go(team: Dictionary, mood: String, words: String) -> void:
	if not team.get("paid", false):
		_drop_cups(team)
	super(team, mood, words)


func at_door(team: Dictionary) -> void:
	if team["phase"] != "come":
		return
	if line().size() >= int(book["line"]["room"]):
		tally["line"] += 1
		_go(team, "", "줄이 너무 기네요. 다음에 올게요.")
	else:
		team["phase"] = "line"
		team["t"] = 0.0


func free_seat(team: Dictionary) -> String:
	var free: Array = tables.keys().filter(func(id): return tables[id]["team"] == "" and not tables[id]["dirty"])
	if free.is_empty():
		return ""
	var outlets: Array = pieces("seat_outlet").map(func(o): return o["id"])
	for id in free:
		if (id in outlets) == (team["long"] and team["friend"] == ""):
			return id
	return free[0]


func sat_down(team: Dictionary) -> void:
	if team["phase"] == "seat":
		team["phase"] = "food"


func last_call() -> void:
	super()
	for team in teams:
		if team["phase"] == "eat":
			team["t"] = minf(team["t"], float(book["closing_seconds"]))


# === WORK ===
func tasks(who: Dictionary) -> Array:
	if not GameState.is_open or not who["work"].is_empty():
		return []
	var out: Array = []
	var h: Dictionary = who["hands"]
	var need: Dictionary = book["seconds"]
	match str(h.get("kind", "")):
		"shots":
			var n: int = h["cups"].size()
			for o in pieces("kit_make"):
				out.append(_task("finish", o["id"], "%d잔 완성하기" % n, float(need["finish"]) * n))
			if h["cups"].any(func(c): return shot_state(c["shot"]) == "burnt"):
				for o in pieces("kit_make"):
					out.append(_task("toss", o["id"], "버리고 다시 내리기", need["toss"]))
		"drinks":
			var seen := {}
			for c in h["cups"]:
				var team := _team(c["team"])
				if seen.has(c["team"]) or team.is_empty():
					continue
				seen[c["team"]] = true
				if not team["takeout"]:
					out.append(_task("serve", team["table"], "%s님께 내기" % team["citizen_name"], need["serve"], team["id"]))
			var to_go: bool = h["cups"].any(func(c): return _team(c["team"]).get("takeout", false))
			if plates.size() < pass_room():
				for o in pieces("kit_pickup"):
					out.append(_task("pickup" if to_go else "shelve", o["id"], "픽업대에 올리기" if to_go else "잠깐 내려놓기", 0.3))
		_:
			for id in machines:
				if not machines[id]["cups"].is_empty() and shot_state(machines[id]["t"]) != "raw" and not _taken("lift", id, who):
					out.append(_task("lift", id, "샷 꺼내기 (%s)" % {"good": "딱 좋아요", "bitter": "조금 써요", "burnt": "탔어요"}[shot_state(machines[id]["t"])], need["lift"]))
			for c in plates:
				var team := _team(c["team"])
				if not team.is_empty() and not team["takeout"]:
					out.append(_task("take", pieces("kit_pickup")[0]["id"], "%s님 음료 들기" % team["citizen_name"], 0.2, team["id"]))
					break
			for team in line().slice(0, 1):
				if team["phase"] == "line" and team.get("at_counter", false):
					out.append(_task("order", "counter", "주문받고 계산하기", need["order"], team["id"]))
			var shots := todo.filter(func(c): return needs_shot(c["menu"]))
			if not shots.is_empty():
				for id in machines:
					if machines[id]["cups"].is_empty() and not _taken("pull", id, who):
						out.append(_task("pull", id, "두 잔 내리기" if shots.size() > 1 else "한 잔 내리기", need["pull"]))
						break
			var cold := todo.filter(func(c): return not needs_shot(c["menu"]))
			if not cold.is_empty() and not _taken("brew", "", who):
				out.append(_task("brew", pieces("kit_make")[0]["id"], "%d잔 만들기" % mini(2, cold.size()), float(need["finish"]) * mini(2, cold.size())))
			for team in teams:
				if team["phase"] == "eat" and team["sign"] != "" and not team["asked_more"]:
					out.append(_task("offer", team["table"], "한 잔 더 권하기", need["offer"], team["id"]))
			for id in tables:
				if tables[id]["dirty"]:
					out.append(_task("clear", id, "자리 치우기", need["clear"]))
	return out


## The barista stays behind the counter: makes the drinks and puts them out.
func cook_tasks() -> Array:
	return tasks(cook).filter(func(t): return t["id"] in ["lift", "finish", "toss", "pull", "brew", "pickup", "shelve"])


func pass_room() -> int:
	return 8 * pieces("kit_pickup").size()


func to_start(menu_id: String = "") -> int:
	return todo.filter(func(c): return menu_id in ["", c["menu"]]).size()


func begin(who: Dictionary, task: Dictionary) -> void:
	super(who, task)
	if not who["work"].is_empty() and task["id"] in ["pull", "finish"]:
		SoundFx.play_box_pickup()


func _finish(who: Dictionary, task: Dictionary) -> void:
	var h: Dictionary = who["hands"]
	match str(task["id"]):
		"order":
			var team := _team(task["team"])
			if team.get("phase", "") == "line":
				_take_order(team)
		"pull":
			var m: Dictionary = machines[task["at"]]
			if m["cups"].is_empty():
				m["cups"] = _take_from_todo(true)
				m["t"] = 0.0
				for c in m["cups"]:
					_use(str(_find(book["bases"], dish(c["menu"])["base"])["uses"]))
				SoundFx.play_sizzle()
		"lift":
			var m: Dictionary = machines[task["at"]]
			if not m["cups"].is_empty():
				for c in m["cups"]:
					c["shot"] = m["t"]
				who["hands"] = {"kind": "shots", "cups": m["cups"]}
				m["cups"] = []
				SoundFx.play_box_pickup()
		"brew":
			var cups := _take_from_todo(false)
			for c in cups:
				_use(str(_find(book["bases"], dish(c["menu"])["base"])["uses"]))
			if not cups.is_empty():
				_dress_cups(who, cups)
		"finish":
			if h.has("cups"):
				_dress_cups(who, h["cups"])
		"toss":
			if h.has("cups"):
				tally["burnt"] += h["cups"].size()
				todo = h["cups"] + todo
				who["hands"] = {}
		"pickup", "shelve":
			var out: Array = h.get("cups", []).filter(func(c): return _team(c["team"]).get("takeout", false)) if is_same(who, me) and task["id"] == "pickup" else h.get("cups", [])
			plates.append_array(out)
			var rest: Array = h.get("cups", []).filter(func(c): return not out.has(c))
			who["hands"] = {} if rest.is_empty() else {"kind": "drinks", "cups": rest}
			SoundFx.play_consult_chime()
		"take":
			var mine := plates.filter(func(c): return c["team"] == task["team"])
			if not mine.is_empty():
				plates = plates.filter(func(c): return c["team"] != task["team"])
				who["hands"] = {"kind": "drinks", "cups": mine}
				SoundFx.play_box_pickup()
		"serve":
			var team := _team(task["team"])
			var mine: Array = h.get("cups", []).filter(func(c): return c["team"] == task["team"])
			if team.get("phase", "") in ["seat", "food", "eat"] and not mine.is_empty():
				var rest: Array = h["cups"].filter(func(c): return c["team"] != task["team"])
				who["hands"] = {} if rest.is_empty() else {"kind": "drinks", "cups": rest}
				_bring(team, mine)
		"offer":
			var team := _team(task["team"])
			if team.get("phase", "") == "eat":
				_offer(team)
		"clear":
			if tables.has(task["at"]):
				tables[task["at"]]["dirty"] = false
				SoundFx.play_click()


func _take_from_todo(shots: bool) -> Array:
	var out := todo.filter(func(c): return needs_shot(c["menu"]) == shots).slice(0, 2)
	todo = todo.filter(func(c): return not out.has(c))
	return out


## Milk, syrup, a lid: what turns shots into drinks.
func _dress_cups(who: Dictionary, cups: Array) -> void:
	for c in cups:
		var d := dish(c["menu"])
		for id in ["cup", str(_find(book["milks"], d["milk"])["uses"]), str(_find(book["flavors"], d["flavor"])["uses"])]:
			if id != "":
				_use(id)
		c["t"] = 0.0
	who["hands"] = {"kind": "drinks", "cups": cups}
	SoundFx.play_shelf_stock()


# === GUESTS DECIDE ===
func _take_order(team: Dictionary) -> void:
	if team["purpose"] == "dessert" and on_sale("desserts").all(func(x): return left(x["id"]) < 1):
		tally["case"] += 1
		_go(team, "left", "진열장이 비었네요. 디저트 먹으러 왔는데...")
		return
	if not team["takeout"] and free_seat(team) == "":
		if GameState._daily_roll("no seat", str(team["citizen_id"])) < 0.65:
			team["takeout"] = true
			team["no_seat"] = true
		else:
			tally["seat"] += 1
			_go(team, "", "앉을 자리가 없네요. 다음에 올게요.")
			return
	var offer := on_offer()
	if offer.is_empty():
		tally["none"] += 1
		_go(team, "sold_out", "재료가 떨어졌다고요? 아쉽네요.")
		return
	var want := rival(str(team["ask"].get("rival", "")))
	if not want.is_empty():
		var same := offer.filter(func(d): return matches(d, want))
		if same.is_empty():
			team["phase"] = "choose"
			GameState.modal_paused = true
			must_choose.emit(team)
			return
		same.sort_custom(func(a, b): return _wish(team, a) > _wish(team, b))
		team["hoped"] = true
		_order(team, same[0]["id"])
		return
	offer.sort_custom(func(a, b): return _wish(team, a) > _wish(team, b))
	_order(team, offer[0]["id"])


## People on the way to work feel the price more, people who came for the coffee less.
func _price_loss_for(team: Dictionary, d: Dictionary) -> float:
	return _price_loss(d) * float(purpose(team["purpose"]).get("price", 1.0))


func _wish(team: Dictionary, d: Dictionary) -> float:
	return suits(team["archetype"], d) - _price_loss_for(team, d) + 12.0 * GameState._daily_roll("whim", str(team["citizen_id"]) + str(d["id"]))


func suggest(team: Dictionary, menu_id: String) -> bool:
	if menu_id != "" and suits(team["archetype"], dish(menu_id)) - _price_loss_for(team, dish(menu_id)) >= 60:
		_order(team, menu_id)
		return true
	team["refused"] += 1
	if menu_id == "" or team["refused"] >= 2:
		tally["none"] += 1
		_go(team, "left" if menu_id != "" else "", "그럼 다음에 올게요.")
	return false


func likes(archetype: String) -> String:
	var like: Dictionary = book["types"][archetype]["like"]
	var words := {"bitter": ["쌉쌀하고", "쌉쌀한"], "sweet": ["달콤하고", "달콤한"], "smooth": ["부드럽고", "부드러운"], "fresh": ["상큼하고", "상큼한"]}
	var axes: Array = like.keys().filter(func(a): return int(like[a]) >= 2)
	axes.sort_custom(func(a, b): return int(like[a]) > int(like[b]))
	var last: String = axes.pop_back()
	return " ".join(axes.map(func(a): return words[a][0]) + [words[last][1]]) + " 게 좋아요."


## Everything is ordered and paid for at once: their own cup, those for the others, and something from the case.
func _order(team: Dictionary, menu_id: String) -> void:
	team["menu"] = menu_id
	var bill := _add_cup(team, menu_id, team["archetype"])
	for k in range(1, int(team["want"])):
		var who: String = GameState.ARCHETYPES[int(GameState._daily_roll("friend%d" % k, str(team["citizen_id"])) * GameState.ARCHETYPES.size())]
		var offer := on_offer()
		if offer.is_empty():
			break
		offer.sort_custom(func(a, b): return suits(who, a) > suits(who, b))
		bill += _add_cup(team, offer[0]["id"], who)
	if team["likes_dessert"]:
		var sweets := on_sale("desserts").filter(func(x): return left(x["id"]) > 0)
		if not sweets.is_empty():
			var pick: Dictionary = sweets[int(GameState._daily_roll("dessert", str(team["citizen_id"])) * sweets.size())]
			team["dessert"] = pick["id"]
			_use(pick["id"])
			tally["desserts"] += 1
			bill += int(pick["price"])
	_earn(team, bill)
	team["wait"] = 0.0
	if team["takeout"]:
		team["phase"] = "pick"
		tally["takeout"] += 1
	else:
		_seat(team, free_seat(team))
	var by_ai := str(rival(str(team["ask"].get("rival", ""))).get("name_ko", "")) if team["hoped"] else ""
	var n: int = team["cups"].size()
	var first := str(dish(menu_id)["name_ko"])
	team["words"] = ("%s %s 주세요!" % [first, "한 잔" if n == 1 else "포함해서 %d잔" % n]) if not team.get("no_seat", false) else "자리가 없네요. 포장해 주세요."
	if team["dessert"] != "":
		team["words"] = "%s 한 잔이랑 %s 주세요!" % [first, dessert(team["dessert"])["name_ko"]] if n == 1 else "%d잔이랑 %s 주세요!" % [n, dessert(team["dessert"])["name_ko"]]
	if by_ai != "":
		team["words"] = "AI가 말한 %s 느낌이네요! " % by_ai + team["words"]
	GameState._push_log("%s: \"%s\" (+₩%s)" % [team["citizen_name"], team["words"], GameState.format_won(bill)])
	if str(team["ask"].get("rival", "")) != "":
		tally["ai"] += 1
	tally["sold"] += 1
	SoundFx.play_barcode_beep()


func _add_cup(team: Dictionary, menu_id: String, who: String) -> int:
	var cup := {"n": tally["cups"], "team": team["id"], "menu": menu_id, "who": who, "shot": float(book["shot"]["ready"]), "t": 0.0}
	team["cups"].append(cup)
	todo.append(cup)
	tally["cups"] += 1
	dish(menu_id)["sold"] = int(dish(menu_id).get("sold", 0)) + 1
	return int(dish(menu_id)["price"])


func _earn(team: Dictionary, won: int) -> void:
	GameState.data["cash"] = int(GameState.data["cash"]) + won
	team["paid_sum"] = int(team["paid_sum"]) + won
	tally["revenue"] += won
	SoundFx.play_coin()
	GameState.sale_completed.emit(won)


## 0 to 100 for one cup in somebody's hand.
func _judge(team: Dictionary, cup: Dictionary) -> void:
	var d := dish(cup["menu"])
	var n := suits(cup["who"], d) - _price_loss_for(team, d)
	var fault := 0.0
	if needs_shot(cup["menu"]):
		fault = {"raw": 0.0, "good": 0.0, "bitter": float(book["shot"]["bitter_loss"]), "burnt": float(book["shot"]["burnt_loss"])}[shot_state(cup["shot"])] * float(purpose(team["purpose"]).get("shot", 1.0))
	n -= fault
	if cup["t"] > float(book["cold"]["after"]):
		n -= float(book["cold"]["loss"])
		team["cold"] = true
	if fault > 0.0:
		team["fault"] = shot_state(cup["shot"]) if team.get("fault", "") != "burnt" else "burnt"
	team["late"] = team.get("late", false) or team["wait"] > patience("very_long")
	n -= float(book["wait"]["very_long_loss"]) if team["wait"] > patience("very_long") else (float(book["wait"]["long_loss"]) if team["wait"] > patience("long") else 0.0)
	team["slow"] = team.get("slow", false) or team["wait"] > patience("long")
	n -= 10.0 if team["hoped"] and cup == team["cups"][0] else 0.0
	team["scores"].append(clampf(n, 0.0, 100.0))


func _bring(team: Dictionary, cups: Array) -> void:
	for c in cups:
		_judge(team, c)
	team["got"] = int(team.get("got", 0)) + cups.size()
	SoundFx.play_consult_chime()
	if team["phase"] == "eat":
		team["again"] = false
		team["t"] = float(book["offer"]["stays_on"])
	elif team["got"] >= team["cups"].size():
		team["phase"] = "eat"
		team["t"] = float(team["stay"])
		_add_up(team)


func _add_up(team: Dictionary) -> void:
	var decor := {}
	for o in GameState.data["layout"]["objects"]:
		if o["kind"] == "decor":
			decor[o["def_id"]] = true
	var n: float = team["scores"].reduce(func(a, b): return a + b, 0.0) / maxf(1.0, team["scores"].size())
	n += minf(5.0, decor.size() * 1.5) + (5.0 if team["dessert"] != "" else 0.0) - (float(book["offer"]["refuse_loss"]) if team.get("bothered", false) else 0.0)
	team["score"] = clampi(roundi(n), 0, 100)


## Looking around with an empty cup, or at a screen with earphones in: the sign tells how welcome the question is.
func _offer(team: Dictionary) -> void:
	team["asked_more"] = true
	var yes := GameState._daily_roll("again", str(team["citizen_id"])) < (0.8 if team["sign"] == "cup" else 0.2)
	if yes and can_make(dish(team["menu"])):
		team["again"] = true
		team["wait"] = 0.0
		_earn(team, _add_cup(team, team["menu"], team["archetype"]))
		tally["extra"] += 1
		team["say"] = "좋아요, 같은 걸로 한 잔 더요!"
	elif yes:
		team["say"] = "더 마시고 싶은데, 다 떨어졌군요."
	else:
		team["bothered"] = team["sign"] == "ear"
		_add_up(team)
		team["say"] = "...네? 괜찮아요." if team["sign"] == "ear" else "괜찮아요. 고마워요."


func _leave_happy(team: Dictionary) -> void:
	_add_up(team)
	var mood := verdict(team)
	tally["scores"].append(int(team["score"]))
	tally["late"] = int(tally.get("late", 0)) + int(team.get("late", false))
	var by_ai := str(team["ask"].get("rival", "")) != ""
	var story := ""
	if team["hoped"]:
		story = {"happy": "helped", "okay": "helped", "sad": "misfit", "meh": "misfit"}[mood]
	elif mood == "happy" or (by_ai and mood == "okay"):
		story = "found"
	GameState._keep_story(team["hoped"], str(team["menu"]).begins_with("own-") and mood == "happy", story, team, str(dish(team["menu"])["name_ko"]))
	team["paid"] = true
	_go(team, mood, "")
	GameState._push_log("%s: \"%s\"" % [team["citizen_name"], review(team)])


func review(team: Dictionary) -> String:
	var kind: Dictionary = book["types"][team["archetype"]]
	if team.get("fault", "") == "burnt":
		return "커피가 탄 맛이 나요..."
	if team["score"] < 60:
		if team.get("fault", "") == "bitter":
			return "너무 오래 내리셨어요."
		if team.get("cold", false):
			return "다 식었네요."
		if team.get("slow", false):
			return "맛보다 기다린 게 기억나요."
	var place := str(rival(str(team["ask"].get("rival", ""))).get("name_ko", ""))
	match verdict(team):
		"happy":
			return "%s랑 비슷해요. AI 말 듣길 잘했네요!" % place if team["hoped"] else _own_words(kind, "happy", team.get("first", false))
		"okay":
			return "%s, 잘 먹었어요." % dessert(team["dessert"])["name_ko"] if team["dessert"] != "" else "잘 마셨어요."
		"meh":
			return "%s만큼은 아니네요." % place if team["hoped"] else "음, 그냥 그래요."
	return _own_words(kind, "sad", team.get("first", false))


# === CLOSING, AND THE ORDER FOR TOMORROW ===
func close_day() -> Dictionary:
	var r := super()
	r.merge({"cups": tally["cups"], "extra": tally["extra"], "lost_to_case": tally["case"], "lost_to_seat": tally["seat"], "takeout": tally["takeout"], "desserts": tally["desserts"]})
	var next := stage() + 1
	for step in book["growth"]:
		if int(step["stage"]) == next and int(GameState.data["day"]) >= int(step["day"]) and GameState.regular_count() >= int(step["regulars"]):
			kept()["stage"] = next
			var fresh: Array = book["ingredients"].filter(func(x): return int(x["unlock_stage"]) == next).map(func(x): return x["name_ko"])
			r["news"].append("도매상이 새 재료를 가져와요: %s. 메뉴판도 %d줄로 늘었어요!" % [", ".join(fresh), menu_room()])
	return r


func receipt_lines(r: Dictionary) -> Array:
	var out := [
		"손님 %d팀 방문 → %d팀 주문 (포장 %d팀)" % [r["visitors"], r["sold_count"], r["takeout"]],
		"음료 %d잔%s · 디저트 %d개" % [r["cups"], " (한 잔 더 %d번)" % r["extra"] if int(r["extra"]) > 0 else "", r["desserts"]],
		"맛 평가: %s" % ("없음" if int(r["sold_count"]) == 0 else ("★".repeat(clampi(roundi(r["mean_score"] / 20.0), 1, 5)))),
	]
	for pair in [["lost_to_line", "줄이 길어 돌아간 손님: %d팀"], ["lost_to_seat", "빈자리가 없어 돌아간 손님: %d팀"], ["lost_to_wait", "음료를 기다리다 나간 손님: %d팀"], ["lost_to_menu", "맞는 메뉴가 없어 나간 손님: %d팀"], ["lost_to_case", "디저트가 없어 나간 손님: %d팀"], ["tossed", "버린 커피: %d잔"]]:
		if int(r[pair[0]]) > 0:
			out.append(pair[1] % int(r[pair[0]]))
	return out + super(r).slice(-5)


func _expected_cups() -> int:
	return ceili(teams_today() * 1.8) + 3


func advised() -> Dictionary:
	var cups := _expected_cups()
	var out := {}
	var sweets := on_sale("desserts")
	var room := case_room()
	for x in in_use():
		var id := str(x["id"])
		var need := 0.0
		if x["store"] == "case":
			need = teams_today() * 0.42 / sweets.size()
		elif id == "cup":
			need = cups
		else:
			var share := 0.0
			for d in kept()["menu"]:
				share += 1.0 / kept()["menu"].size() if parts(d).has(id) else 0.0
			need = cups * minf(1.0, share * 1.35) if share > 0.0 else 0.0
		var packs := maxi(0, ceili((need - left(id)) / float(x["pack"])))
		if x["store"] == "case":
			packs = mini(packs, maxi(0, (room - case_used(out)) / int(x["pack"])))
		out[id] = packs
	return out


func in_use() -> Array:
	return on_sale("ingredients").filter(func(x): return x["store"] == "case" or left(x["id"]) > 0 or kept()["menu"].any(func(d): return parts(d).has(x["id"])))


func fridge_used(basket: Dictionary = {}) -> int:
	var n := 0
	for x in book["ingredients"]:
		if x["store"] == "fridge":
			n += ceili((left(x["id"]) + int(basket.get(x["id"], 0)) * int(x["pack"])) / float(x["pack"])) * int(x["room"])
	return n


func case_used(basket: Dictionary = {}) -> int:
	return book["ingredients"].filter(func(x): return x["store"] == "case").reduce(func(sum, x): return sum + left(x["id"]) + int(basket.get(x["id"], 0)) * int(x["pack"]), 0)


func case_room() -> int:
	return int(book["day"]["case_room"]) * pieces("kit_case").size()


func fits(basket: Dictionary) -> bool:
	return super(basket) and case_used(basket) <= case_room()


func _good_morning() -> String:
	return "아침이에요. 원두 %d잔 분량과 디저트 %d개가 있어요." % [left("beans"), case_used()]


func runs_short() -> String:
	for x in on_sale("ingredients"):
		if x["store"] != "case" and kept()["menu"].any(func(d): return parts(d).has(x["id"])) and left(x["id"]) < teams_today() * (0.8 if x["id"] in ["cup", "beans"] else 0.3):
			return "%s 모자라요 (%d잔). 사러 가기" % [_subject(x["name_ko"]), left(x["id"])]
	return ""


## "우유가", "원두가", "바닐라 시럽이"
func _subject(word: String) -> String:
	return word + ("이" if (word.unicode_at(word.length() - 1) - 0xAC00) % 28 > 0 else "가")


func in_fridge() -> String:
	return "우유 %d잔 분량" % left("milk")


# === A DAY LEFT HALFWAY ===
func live() -> Dictionary:
	return super().merged({"todo": todo, "machines": machines})


func restore(l: Dictionary) -> void:
	todo = []
	machines = l["machines"]
	super(l)
	for t in teams:
		if t["phase"] == "choose": # ask again
			t["phase"] = "line"
		elif t["phase"] == "order":
			t["phase"] = "line"
	todo = l["todo"]
