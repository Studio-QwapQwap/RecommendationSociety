extends "res://scripts/sim/diner.gd"
## The gym: members walk a course of three machines, and queue where somebody else is still busy. What the shopkeeper does is
## place the machines, wipe them, put the dumb-bells back, steady whoever wobbles, and talk with people who are new.
## A pass is paid for a week ahead, so a crowded evening is paid for a week later.
## Numbers: data/diner_gym.json, answers of the AIs: data/genrank_gym.json.
## tables: the machines. A guest: "stops" [[exercise id, kind of machine], ...], "stop", "machine", "queued", "skipped",
## "wobble": seconds into the exercise at which help is wanted (-1 = never), "helped", "member", "due": the pass ends today.
## members (kept): citizen id -> {"until": last day of the pass, "course": dish id, "score", "lesson": day of the last one}

const BODY := ["sweat", "power", "flex"]
## The shared office speaks of a kitchen. Longer phrases first.
const IN_OUR_WORDS := [["재료값 ₩0  ·  ", ""], ["메뉴와 재료를", "운동 코스와 수건을"], ["새 메뉴는 메뉴 개발에서", "새 코스는 코스 짜기에서"], ["꼭 메뉴에 올려", "꼭 코스로 만들어"], ["메뉴 개발", "코스 짜기"], ["메뉴 도감", "코스 도감"], ["특별 메뉴", "특별 코스"], ["메뉴판", "코스 안내판"], ["메뉴", "코스"],
	["없는 맛", "없는 운동"], ["가게 이름과 맛은", "가게 이름과 운동은"], ["순위에 있는 맛을", "순위에 있는 운동을"], ["재료를", "물건을"], ["재료가", "물건이"], ["재료는", "물건은"], ["재료", "물건"], ["한 봉", "한 상자"], ["값이 비싸면 손님 만족이 떨어집니다.", "일주일 회원권 값이에요. 비싸면 등록과 재등록이 줄어듭니다."], ["손님이 생각하는 값", "회원이 생각하는 회원권 값"], ["팀", "명"]]

var boards := {} # question -> the weeks' standings, worked out once


func _init() -> void:
	sector = "gym"
	store = "gy_towel"
	role = "trainer"
	made_of = [["warm", "warms"], ["main", "mains"], ["finish", "finishes"]]
	always = []
	first_try = {"warm": "mat", "main": "pull", "finish": "stretch"}
	food_word = "운동"
	words = {
		"keeps": "음료는 한 달까지 둘 수 있습니다.", "axes": {"sweat": "땀", "power": "힘", "flex": "유연", "fun": "재미"}, "sold": "운동한 횟수 %d번",
		"lab": "몸풀기, 주운동, 마무리를 골라 코스를 짜 보세요. 동네 사람 셋이 해 봅니다.", "try": "코스 해 보기", "pick": "AI가 추천한 헬스장", "tossed": "버린 물건: %d개",
		"store": "수건 통", "next": "내일 쓸 수건과 음료 주문하기", "pack": "%d상자", "added": " 필요한 기구가 다 있어야 권할 수 있어요.",
		"notes": {"happy": "%s 하고 개운했다고 한다.", "okay": "%s 무난했다고 한다.", "meh": "%s 그저 그랬다고 한다.", "sad": "%s 하다가 실망했다.", "waited": "기다리다 그냥 갔다.", "sold_out": "할 수 있는 운동이 없었다.", "left": "조금 더 생각해 보기로 했다."},
		"role": "트레이너 (든든)", "does": "기구를 닦고, 아령을 꽂고, 계산을 합니다. 상담과 자세 봐주기는 사장님이 하는 대신, 하루에 1:1은 2번, 자세 봐주기는 3번 더 할 수 있습니다.",
	}
	axis_words = {"sweat": "땀나는", "power": "힘이 붙는", "flex": "몸이 풀리는", "fun": "재미있는"}
	spots = {
		"counter": [[9, 3]], "gy_towel": [[14, 3], [7, 3]], "gy_tread": [[22, 1], [26, 1], [30, 1]], "gy_bike": [[33, 4], [33, 7], [30, 4]],
		"gy_dumb": [[1, 1], [3, 1]], "gy_press": [[1, 4], [17, 3]], "gy_squat": [[5, 5], [13, 7]], "gy_pull": [[6, 0], [21, 3]],
		"gy_mat": [[17, 6], [21, 6], [25, 6]], "gy_bar": [[28, 4]], "gy_bell": [[25, 4]], "gy_bag": [[30, 7]], "gy_mirror": [[18, 0]],
	}


func _ready() -> void:
	plan = {"side": Rect2i(0, 0, 0, 0), "pc": Rect2i(10, 0, 3, 1), "floor": "gym_rubber", "wall": "tile_wall_gym", "till": "prop_till_gym", "drawn": 2}
	book = Catalog._read("diner_gym.json")
	real = Catalog._read("genrank_gym.json")


func reword(text: String) -> String:
	for pair in IN_OUR_WORDS:
		text = text.replace(pair[0], pair[1])
	return text


func built_in() -> Array:
	return [plan["pc"]]


## One open room: machines go anywhere but where the shopkeeper's desk stands.
func spot_error(_def_id: String, rect: Rect2i) -> String:
	return "안내대 뒤 발주 PC가 있는 자리입니다." if plan["pc"].intersects(rect) else ""


func on_bar(_def_id: String) -> bool:
	return false


func fit_layout() -> void:
	pass


func _townspeople() -> Array:
	return GameState.CITIZEN_NAMES + range(2, 6).reduce(func(all, k): return all + GameState.NEW_CITIZENS[k].map(func(p): return p[0]), [])


func _first_pieces() -> Array:
	return [
		_piece("counter-main", "counter", 9, 3), _piece("towel-1", "gy_towel", 14, 3), _piece("tread-1", "gy_tread", 22, 1), _piece("tread-2", "gy_tread", 26, 1), _piece("bike-1", "gy_bike", 33, 4), _piece("bike-2", "gy_bike", 33, 7),
		_piece("dumb-1", "gy_dumb", 1, 1), _piece("press-1", "gy_press", 1, 4), _piece("squat-1", "gy_squat", 5, 5), _piece("pull-1", "gy_pull", 6, 0), _piece("mat-1", "gy_mat", 17, 6),
	]


## A handful of neighbours have signed up before the first day, and their passes run out on different days.
func start(shop_name: String, use_test_data: bool, _head_office: String = "", draw: int = 0) -> void:
	boards = {}
	super(shop_name, use_test_data, "", draw)
	var people: Array = GameState.data["citizens"]
	for i in range(int(book["start"]["members"])):
		var cit: Dictionary = people[(i * 2 + 1) % people.size()]
		var best: Dictionary = kept()["menu"].reduce(func(a, b): return b if suits(cit["archetype"], b) > suits(cit["archetype"], a) else a)
		members()[cit["id"]] = {"until": 2 + i % 6, "course": best["id"], "score": 70}


func _owners(rng: RandomNumberGenerator) -> Array:
	return _early_owners(rng)


# === COURSES ===
func fair_price(d: Dictionary) -> int:
	return int(book["pass"]["price"]) + 1000 * made_of.filter(func(m): return int(_find(book[m[1]], d[m[0]]).get("from_day", 1)) > 1).size()


func matches(d: Dictionary, r: Dictionary) -> bool:
	return r["match"].keys().all(func(k): return d.get(k, "") == r["match"][k])


func dish_name_idea(d: Dictionary) -> String:
	return special(d)["name_ko"] if not special(d).is_empty() else "%s와 %s" % [_find(book["mains"], d["main"])["name_ko"], _find(book["finishes"], d["finish"])["name_ko"]] if _find(book["mains"], d["main"])["name_ko"].ends_with("기") else "%s, %s" % [_find(book["mains"], d["main"])["name_ko"], _find(book["finishes"], d["finish"])["name_ko"]]


func dish_art(d: Dictionary) -> Texture2D:
	return PixelArt.tex("gym_icon_" + str(_find(book["mains"], d["main"])["needs"]))


# === WHAT THE AIS SAY ===
var with_makers := false


func renew(fresh: Dictionary) -> void:
	super(fresh)
	boards = {}


func _said(question: String) -> Dictionary:
	return real["answers"].get(question if question != "" else str(real["questions"][0]["slug"]), {})


func ranking_for(question: String) -> Array:
	var key := "%s %s" % [question, GameState.data["seed"]]
	if not boards.has(key):
		boards[key] = _snapshot(question)["history_weeks"]
	return boards[key][int(GameState.data["week_cursor"])]["entries"]


func question_name(question: String) -> String:
	return {"gym-chains-overall-ko": "처음 다니는 사람", "fitness-gyms-best-twenty-four-hours": "늦게 일하는 사람", "fitness-gyms-best-facilities-2": "기구를 보고 고르는 사람", "fitness-gyms-best-personal-training": "배우고 싶은 사람"}.get(question, "")


## Asked for a gym with good machines, some AIs name the firms that build them. Whoever heard that takes the machine for the gym.
func answer(week: String, ai: String, question: String = "") -> Array:
	var out := super(week, ai, question)
	if with_makers and not GameState.data["use_test_data"]:
		var said: Array = _said(question).get(week, {}).get(ai, [])
		for i in range(said.size()):
			if real.get("makers", []).has(said[i][0]):
				out[i][0] = "maker"
	return out


func asked_ai(cit: Dictionary) -> Dictionary:
	var who := str(cit["id"])
	if GameState._daily_roll("asks", who) >= ({"ai_devotee": 1.0, "trend_chaser": 0.7}.get(cit["archetype"], 0.2) as float):
		return {}
	var question: String = real["questions"][mini(3, int(GameState._daily_roll("why ask", who) * 4.0))]["slug"]
	var out := {"ai_name": cit["preferred_ai_name"], "rival": "", "place": 0, "question": question}
	with_makers = true
	pick_from(out, answer(str(GameState.data["active_edition_week"]), str(cit["preferred_ai"]), question), cit)
	with_makers = false
	if out["rival"] == "maker":
		out["rival"] = ""
		out["maker"] = true
	return out


func asks_for(team: Dictionary) -> String:
	var r := rival(team["ask"]["rival"])
	return "%s에서 %s의 %s 추천하던데, 여기서도 돼요?" % [team["ask"]["ai_name"], r["name_ko"], r["flavor"] + ("을" if (r["flavor"].unicode_at(r["flavor"].length() - 1) - 0xAC00) % 28 > 0 else "를")]


func greeting(c: Dictionary) -> String:
	if not member(c["id"]).is_empty():
		return ["안녕하세요!", "오늘도 왔어요.", "수건 한 장 가져갈게요."][int(GameState._daily_roll("hello", str(c["id"])) * 2.99)]
	var ask := asked_ai(c)
	return book["maker"]["line"] if ask.get("maker", false) else (asks_for({"ask": ask}) if str(ask.get("rival", "")) != "" else "구경 좀 해도 돼요?")


# === MEMBERS ===
func members() -> Dictionary:
	return kept().get_or_add("members", {})


func member(who: String) -> Dictionary:
	var m: Dictionary = members().get(who, {})
	return m if not m.is_empty() and int(m["until"]) >= int(GameState.data["day"]) else {}


func member_count() -> int:
	return members().keys().filter(func(id): return not member(id).is_empty()).size()


## 0 to 3: how far somebody has come on one of the three ways. The figure on the floor and in the street is drawn from it.
func stage(who: String, axis: String) -> int:
	var had := float(GameState.find_citizen(who).get("body", {}).get(axis, 0.0))
	return book["body_stages"].filter(func(n): return had >= float(n)).size()


func kinds_here() -> Dictionary:
	var out := {}
	for o in GameState.data["layout"]["objects"]:
		var kind := str(FurnitureCatalog.find(o["def_id"]).get("machine", ""))
		if kind != "":
			out.get_or_add(kind, []).append(o["id"])
	return out


func _practice_guest() -> Array:
	var t := _guest("t-practice", GameState.find_citizen("cit-next-door"), 0.5)
	t.merge({"ask": {}, "hello": book["setup"]["neighbour"]["hello"], "first": true}, true)
	return [t]


func needs(d: Dictionary) -> Array:
	return made_of.map(func(m): return _find(book[m[1]], d[m[0]])["needs"])


## A course runs only where each of its machines stands.
func can_make(d: Dictionary) -> bool:
	if practice:
		return true
	var here := kinds_here()
	return needs(d).all(func(k): return here.has(k))


# === THE DAY ===
func open_day() -> void:
	super()
	tables = {}
	for ids in kinds_here().values():
		for id in ids:
			tables[id] = {"team": "", "dirty": false}
	kept()["heat"] = {}
	tally.merge({"skipped": 0, "helped": 0, "joined": 0, "renewed": 0, "quit": 0, "lessons": 0, "spots": int(book["care"]["spot_per_day"]) + (int(book["care"]["with_trainer"]) if GameState.has_staff(role) else 0)})


func _guest(id: String, cit: Dictionary, at: float) -> Dictionary:
	var who := str(cit["id"])
	var m := member(who)
	return {
		"id": id, "at": at, "citizen_id": who, "citizen_name": cit["name"], "archetype": cit["archetype"], "kind": "gym", "friend": "", "first": cit.get("memory", {}).is_empty(),
		"ask": asked_ai(cit) if m.is_empty() else {}, "hello": greeting(cit), "phase": "come", "table": "", "wait": 0.0, "t": 0.0, "menu": str(m.get("course", "")), "drink": "", "hoped": false, "refused": 0,
		"member": not m.is_empty(), "due": not m.is_empty() and int(m["until"]) == int(GameState.data["day"]), "stops": [], "stop": 0, "machine": "", "queued": 0.0, "skipped": 0, "dirty": 0, "wobble": -1.0, "helped": false, "towel": true, "pass": "",
	}


## Members come on most days, and mostly in the evening. A few people walk in to have a look.
func _guests() -> Array:
	var out: Array = []
	var day: Dictionary = book["day"]
	var k := 0
	for who in members():
		var cit := GameState.find_citizen(who)
		if member(who).is_empty() or cit.is_empty():
			continue
		var due := int(member(who)["until"]) == int(GameState.data["day"])
		if not due and GameState._daily_roll("gym today", who) >= float(book["pass"]["visit_chance"]) * (float(book["first_days"]["fewer_visits"]) if first_days() else 1.0):
			continue
		var roll := GameState._daily_roll("gym when", who)
		var rush: Array = day["evening_rush"]
		var at := lerpf(float(rush[0]), float(rush[1]), roll / 0.6) if roll < 0.6 else lerpf(4.0, float(rush[0]), (roll - 0.6) / 0.4)
		out.append(_guest("m-%d-%d" % [int(GameState.data["day"]), k], cit, minf(at, float(day["last_entry"]))))
		k += 1
	var others: Array = GameState.data["citizens"].filter(func(c): return member(c["id"]).is_empty())
	others.sort_custom(func(a, b): return GameState._daily_roll("look in", str(a["id"])) < GameState._daily_roll("look in", str(b["id"])))
	for i in range(mini(newcomers(), others.size())):
		out.append(_guest("n-%d-%d" % [int(GameState.data["day"]), i], others[i], lerpf(8.0, float(day["last_entry"]) - 20.0, (i + GameState._daily_roll("look at", str(others[i]["id"]))) / newcomers())))
	out.sort_custom(func(a, b): return a["at"] < b["at"])
	return out


func newcomers() -> int:
	var n := float(book["day"]["newcomers"]) + (float(GameState.data["reputation"]) - 3.0) * 1.5
	n += 1.0 if int(kept().get("photo_day", 0)) == int(GameState.data["day"]) else 0.0
	return clampi(roundi(n - (1.0 if GameState.data.get("bad_word", false) else 0.0)), 1, 8)


## Everybody still inside finishes their course: only whoever is on the way turns back.
func last_call() -> void:
	coming = []
	seconds = maxf(seconds, float(book["day"]["open_seconds"]))
	for team in teams.duplicate():
		if team["phase"] == "come":
			_go(team, "", "벌써 닫는군요.")
	if teams.is_empty():
		GameState.close_business_day()
	else:
		GameState.toast_emitted.emit("마감 준비! 안에 있는 %d명까지만 운동하고 문을 닫아요." % teams.size())


func at_door(team: Dictionary) -> void:
	if team["phase"] != "come":
		return
	team["towel"] = left("towel") > 0
	if team["towel"]:
		_use("towel")
	if team["member"]:
		_start_course(team)
	else:
		team["phase"] = "order"


func _start_course(team: Dictionary) -> void:
	if dish(team["menu"]).is_empty(): # their course came off the board: the one that suits them best now
		team["menu"] = kept()["menu"].reduce(func(a, b): return b if suits(team["archetype"], b) > suits(team["archetype"], a) else a)["id"]
		if not members().get(team["citizen_id"], {}).is_empty():
			members()[team["citizen_id"]]["course"] = team["menu"]
	var d := dish(team["menu"])
	team["stops"] = made_of.map(func(m): return [d[m[0]], _find(book[m[1]], d[m[0]])["needs"]])
	team["stop"] = 0
	_line_up(team)


func queue_at(id: String) -> Array:
	var out := teams.filter(func(t): return t["phase"] == "line" and t["machine"] == id)
	out.sort_custom(func(a, b): return a["t"] > b["t"])
	return out


## Goes for the machine of the right kind with the fewest people at it.
func _line_up(team: Dictionary) -> void:
	if int(team["stop"]) >= team["stops"].size():
		_done(team)
		return
	var best := ""
	var least := 99
	for id in kinds_here().get(team["stops"][int(team["stop"])][1], []):
		var n: int = queue_at(id).size() + int(tables[id]["team"] != "")
		if n < least:
			least = n
			best = id
	if best == "" and practice: # only a few machines stand there yet
		team["stop"] = int(team["stop"]) + 1
		_line_up(team)
		return
	if best == "": # it was sold while the course was still running
		_skip(team)
		return
	team["machine"] = best
	team["phase"] = "line"
	team["t"] = 0.0


func _skip(team: Dictionary) -> void:
	team["skipped"] += 1
	tally["skipped"] += 1
	team["stop"] = int(team["stop"]) + 1
	team["machine"] = ""
	_line_up(team)


## Standing at the machine.
func at_machine(team: Dictionary) -> void:
	if team["phase"] != "seat":
		return
	team["phase"] = "use"
	team["t"] = 0.0
	team["dirty"] += int(tables[team["machine"]]["dirty"])
	var steady := 0.5 if near_mirror(team["machine"]) else 1.0
	if practice: # everybody learns once how to help
		team["wobble"] = 3.0 if int(team["stop"]) == 1 else -1.0
		return
	team["wobble"] = 4.0 if GameState._daily_roll("wobble %d" % int(team["stop"]), str(team["citizen_id"])) < float(book["care"]["wobble"]) * steady else -1.0


func near_mirror(id: String) -> bool:
	var o := _find(GameState.data["layout"]["objects"], id)
	return pieces("gy_mirror").any(func(g): return absi(int(g["tx"]) - int(o["tx"])) <= 3 and absi(int(g["ty"]) - int(o["ty"])) <= 2)


func wobbling(team: Dictionary) -> bool:
	return team["phase"] == "use" and float(team["wobble"]) >= 0.0 and float(team["t"]) >= float(team["wobble"]) and not team["helped"]


func _tick_team(team: Dictionary, d: float) -> void:
	match str(team["phase"]):
		"line":
			team["t"] += d
			team["queued"] += d
			var id: String = team["machine"]
			kept()["heat"][id] = float(kept()["heat"].get(id, 0.0)) + d
			if tables[id]["team"] == "" and is_same(queue_at(id)[0], team):
				tables[id]["team"] = team["id"]
				team["phase"] = "seat"
			elif team["t"] > float(book["routine"]["wait_limit"]) and not practice:
				_skip(team)
		"use":
			team["t"] += d
			if team["t"] >= float(book["routine"]["use_seconds"]):
				tables[team["machine"]] = {"team": "", "dirty": true}
				_grow(team)
				team["stop"] = int(team["stop"]) + 1
				_line_up(team)
		"order":
			team["wait"] += d
			if team["wait"] > patience("leave"):
				tally["left"] += 1
				_go(team, "waited", "아무도 안 계신가 봐요...")
		"pay":
			team["wait"] += d


## What was done today stays in the body.
func _grow(team: Dictionary) -> void:
	if practice:
		return
	var m: Array = made_of[int(team["stop"])]
	var taste_of: Dictionary = _find(book[m[1]], team["stops"][int(team["stop"])][0])["taste"]
	var body: Dictionary = GameState.find_citizen(team["citizen_id"]).get_or_add("body", {})
	for axis in BODY:
		var before := stage(team["citizen_id"], axis)
		body[axis] = float(body.get(axis, 0.0)) + float(taste_of.get(axis, 0)) * (1.5 if team["helped"] else 1.0)
		if stage(team["citizen_id"], axis) > before:
			team["grew"] = axis


func rate(team: Dictionary, _plate: Dictionary) -> int:
	var s: Dictionary = book["satisfaction"]
	var n := float(s["start"]) + float(s["per_skipped"]) * int(team["skipped"]) + float(s["per_wait_second"]) * maxf(0.0, float(team["queued"]) - float(s["free_wait"]))
	n += (float(s["helped"]) if team["helped"] else 0.0) + float(s["dirty"]) * mini(2, int(team["dirty"])) - (0.0 if team["towel"] else 5.0)
	n += (_liking(team, dish(team["menu"])) - 70.0) * 0.3
	return clampi(roundi(n), 0, 100)


## The course is over: a word at the desk, or straight home.
func _done(team: Dictionary) -> void:
	team["machine"] = ""
	team["score"] = rate(team, {})
	var m: Dictionary = members().get(team["citizen_id"], {})
	if not m.is_empty():
		m["score"] = roundi(float(m.get("score", team["score"])) * 0.6 + int(team["score"]) * 0.4)
	for x in on_sale("ingredients"):
		if x.has("price") and left(x["id"]) > 0 and team["drink"] == "" and GameState._daily_roll("thirst " + x["id"], team["citizen_id"]) < (0.6 if has_effect(team["menu"], "sweat") else 0.15):
			team["drink"] = x["id"]
	team["renews"] = team["due"] and GameState._daily_roll("renew", team["citizen_id"]) < renew_chance(team)
	team["wait"] = 0.0
	team["at_counter"] = false
	if team["drink"] != "" or team["renews"]:
		team["phase"] = "pay"
	else:
		_leave(team)


func renew_chance(team: Dictionary) -> float:
	var score := float(members().get(team["citizen_id"], {}).get("score", team["score"]))
	return clampf((score - 35.0 - _price_loss(dish(team["menu"]))) / 50.0 + (0.1 if has_effect(team["menu"], "trust") else 0.0), 0.0, 0.96)


func review(team: Dictionary) -> String:
	if practice:
		return book["setup"]["neighbour"]["happy" if int(team["score"]) >= 60 else "sad"]
	if team.has("tip"):
		return team["tip"]
	if team["due"] and not team["renews"]:
		return "회원권은 오늘까지네요. 좀 쉬었다 올게요."
	if team.has("grew"):
		return {"sweat": "이제 계단이 안 무서워요!", "power": "장바구니가 가벼워졌어요!", "flex": "등이 쭉 펴진 것 같아요!"}[team["grew"]]
	if int(team["skipped"]) > 0:
		return "줄이 길어서 %s 못 했어요." % ("하나는" if int(team["skipped"]) == 1 else "두 개나" if int(team["skipped"]) == 2 else "거의")
	if team["helped"]:
		return "마지막 하나, 덕분에 해냈어요!"
	if int(team["dirty"]) > 0 and int(team["score"]) < 75:
		return "기구에 땀이 남아 있던데요."
	if not team["towel"]:
		return "수건이 없어서 소매로 닦았어요."
	if team["hoped"] and int(team["score"]) >= 60:
		return "%s 부럽지 않네요. AI 말 듣길 잘했어요!" % rival(team["ask"]["rival"])["name_ko"]
	var kind: Dictionary = book["types"][team["archetype"]]
	return {"happy": _own_words(kind, "happy", team["first"]), "okay": "잘하고 가요.", "meh": "음, 오늘은 그냥 그랬어요.", "sad": _own_words(kind, "sad", team["first"])}[verdict(team)]


func _remember(team: Dictionary, mood: String) -> void:
	if practice:
		return
	super(team, mood)


func _leave(team: Dictionary) -> void:
	tally["scores"].append(int(team["score"]))
	tally["sold"] += 1
	var course := dish(team["menu"])
	if not practice and not course.is_empty():
		course["sold"] = int(course.get("sold", 0)) + 1
		_maybe_tip(team)
		if verdict(team) == "happy" and (has_effect(team["menu"], "photo") or has_effect(team["menu"], "friend")):
			kept()["photo_day"] = int(GameState.data["day"]) + 1
		var story := ""
		if str(team["ask"].get("rival", "")) != "":
			tally["ai"] += 1
		if team["hoped"]:
			story = "helped" if verdict(team) in ["happy", "okay"] else "misfit"
		elif verdict(team) == "happy":
			story = "found"
		GameState._keep_story(team["hoped"], verdict(team) == "happy", story, team, str(course["name_ko"]))
	if team["due"] and not team["renews"] and not practice:
		members().erase(team["citizen_id"])
		tally["quit"] += 1
	_go(team, verdict(team), "")
	team["paid"] = true
	GameState._push_log("%s: \"%s\"" % [team["citizen_name"], review(team)])


# === THE TALK AT THE DESK ===
func _take_order(team: Dictionary) -> void:
	if on_offer().is_empty():
		tally["none"] += 1
		_go(team, "sold_out", "할 수 있는 운동이 없네요.")
		return
	GameState.modal_paused = true
	must_choose.emit(team)


func pass_price(menu_id: String, pass_id: String) -> int:
	return price_now(dish(menu_id)) if pass_id == "week" else int(book["pass"][pass_id]["price"])


func lessons_left() -> int:
	return maxi(0, int(book["pass"]["lesson"]["a_day"]) + (int(book["pass"]["lesson"]["with_trainer"]) if GameState.has_staff(role) else 0) - int(tally.get("lessons", 0)))


func joins(team: Dictionary, menu_id: String, pass_id: String) -> bool:
	var need: float = {"week": 0.62, "lesson": 0.72, "day": 0.35}[pass_id]
	return (_liking(team, dish(menu_id)) - (_price_loss(dish(menu_id)) if pass_id == "week" else 0.0)) / 100.0 + 0.25 * GameState._daily_roll("joins", team["citizen_id"]) >= need


## The talk is over. Whoever does not want a week may still try one day.
func agreed(team_id: String, menu_id: String, pass_id: String) -> bool:
	var team := _team(team_id)
	if team.get("phase", "") != "order" or not can_make(dish(menu_id)) or (pass_id == "lesson" and lessons_left() <= 0):
		return false
	var got := pass_id if joins(team, menu_id, pass_id) else ("day" if joins(team, menu_id, "day") else "")
	if got == "":
		tally["none"] += 1
		_go(team, "left", "조금 더 생각해 볼게요.")
		return true
	if got != pass_id:
		GameState.toast_emitted.emit("%s님은 오늘 하루만 먼저 해 보기로 했어요." % team["citizen_name"])
	team["menu"] = menu_id
	team["pass"] = got
	team["hoped"] = str(team["ask"].get("rival", "")) != "" and matches(dish(menu_id), rival(team["ask"]["rival"]))
	_take(pass_price(menu_id, got))
	if got == "week" and not practice:
		members()[team["citizen_id"]] = {"until": int(GameState.data["day"]) + int(book["pass"]["week"]["days"]) - 1, "course": menu_id, "score": 70}
		tally["joined"] += 1
	elif got == "lesson":
		tally["lessons"] += 1
		team["helped"] = true
	_start_course(team)
	return true


func _take(gain: int) -> void:
	GameState.data["cash"] = int(GameState.data["cash"]) + gain
	tally["revenue"] += gain
	SoundFx.play_coin()
	GameState.sale_completed.emit(gain)


# === WORK ===
func tasks(who: Dictionary) -> Array:
	if not GameState.is_open or not who["work"].is_empty():
		return []
	var out: Array = []
	var add := func(rank: float, id: String, at: String, label: String, team: Dictionary = {}):
		if not _taken(id, at, who):
			out.append([rank, _task(id, at, label, float(book["seconds"][id]), str(team.get("id", "")))])
	for t in teams:
		if wobbling(t) and int(tally["spots"]) > 0:
			add.call(0.0, "spot", t["machine"], "%s님 자세 봐주기" % t["citizen_name"], t)
		elif t["phase"] == "order" and t.get("at_counter", false):
			add.call(2.0 - float(t["wait"]) * 0.1, "order", "counter", "%s님과 상담하기" % t["citizen_name"], t)
		elif t["phase"] == "pay" and t.get("at_counter", false):
			add.call(3.0 - float(t["wait"]) * 0.05, "pay", "counter", "%s님 계산하기" % t["citizen_name"], t)
	for id in tables:
		if tables[id]["dirty"] and tables[id]["team"] == "":
			add.call(4.0 - 0.5 * queue_at(id).size(), "clear", id, "아령 제자리에 꽂기" if kinds_here().get("dumb", []).has(id) else "기구 닦기")
	out.sort_custom(func(a, b): return a[0] < b[0])
	return out.map(func(x): return x[1])


## The trainer wipes and takes the money. Talking and steadying stay with the shopkeeper, who has time for more of both.
func cook_tasks() -> Array:
	return tasks(cook).filter(func(t): return t["id"] in ["clear", "pay"])


func begin(who: Dictionary, task: Dictionary) -> void:
	var now := tasks(who).filter(func(t): return t["id"] == task["id"] and t["at"] == task["at"] and t["team"] == task["team"])
	if now.is_empty():
		return
	match str(task["id"]):
		"order":
			_take_order(_team(task["team"]))
		"spot":
			GameState.modal_paused = true
			must_choose.emit({"spot": _team(task["team"])})
		_:
			who["work"] = task.merged({"left": float(task["seconds"]), "total": float(task["seconds"])})


## How many of the five beats were met. Three are enough to help.
func steadied(team_id: String, beats: int) -> void:
	var team := _team(team_id)
	if team.is_empty() or not wobbling(team):
		return
	tally["spots"] -= 1
	team["wobble"] = -1.0
	if beats >= 3:
		team["helped"] = true
		tally["helped"] += 1
		SoundFx.play_consult_chime()


func _finish(who: Dictionary, task: Dictionary) -> void:
	match str(task["id"]):
		"clear":
			if tables.has(task["at"]):
				tables[task["at"]]["dirty"] = false
				SoundFx.play_click()
		"pay":
			var team := _team(task["team"])
			if team.get("phase", "") == "pay":
				_pay(team)


func _pay(team: Dictionary) -> void:
	var gain := 0
	if team["drink"] != "" and left(team["drink"]) > 0:
		_use(team["drink"])
		gain += int(ingredient(team["drink"])["price"])
		tally["drinks"] = int(tally.get("drinks", 0)) + 1
	if team["renews"]:
		gain += pass_price(team["menu"], "week")
		members()[team["citizen_id"]]["until"] = int(GameState.data["day"]) + int(book["pass"]["week"]["days"])
		tally["renewed"] += 1
	_take(gain)
	_leave(team)


# === CLOSING ===
## Passes that ran out while nobody was looking are gone as well.
func close_day() -> Dictionary:
	for who in members().keys():
		if int(members()[who]["until"]) <= int(GameState.data["day"]):
			members().erase(who)
			tally["quit"] += 1
	var r := super()
	r.merge({"members": members().size(), "joined": tally["joined"], "renewed": tally["renewed"], "quit": tally["quit"], "skipped": tally["skipped"], "helped": tally["helped"], "heat": kept()["heat"].duplicate()})
	return r


func receipt_lines(r: Dictionary) -> Array:
	var out := super(r)
	out[0] = "운동한 사람 %d명  ·  회원 %d명" % [r["sold_count"], int(r.get("members", 0))]
	out[1] = str(out[1]).replace("맛 평가", "운동 만족")
	out.insert(2, "새 회원 %d명, 재등록 %d명, 그만둔 회원 %d명" % [r["joined"], r["renewed"], r["quit"]])
	for i in range(out.size()):
		if str(out[i]).begins_with("함께 나간 것"):
			out[i] = "함께 사 간 음료와 장갑: %d개" % r["drinks"]
	if int(r["skipped"]) > 0:
		out.insert(3, "줄이 길어 건너뛴 운동: %d번 (붉은 자리에 기구를 늘려 보세요)" % r["skipped"])
	return out.map(func(l): return reword(str(l)).replace("쓰거나 버린 물건", "수건과 음료"))


func _need(x: Dictionary, guests: int) -> int:
	return ceili(guests * (1.5 if x["id"] == "towel" else 0.25))


func in_use() -> Array:
	return on_sale("ingredients")


func teams_today() -> int:
	return roundi(member_count() * float(book["pass"]["visit_chance"])) + newcomers()


func _packs_for(guests: int) -> Dictionary:
	var out := {}
	for x in in_use():
		out[x["id"]] = maxi(0, ceili(float(_need(x, guests) - left(x["id"])) / int(x["pack"])))
	return out


func fridge_used(basket: Dictionary = {}) -> int:
	return book["ingredients"].reduce(func(n, x): return n + ceili((left(x["id"]) + int(basket.get(x["id"], 0)) * int(x["pack"])) / float(x["pack"])), 0)


func fridge_room() -> int:
	return int(book["day"]["fridge_room"]) * maxi(1, pieces("gy_towel").size())


func rooms(basket: Dictionary) -> Array:
	return [["수건 통과 음료 칸", fridge_used(basket), fridge_room()]]


func advised() -> Dictionary:
	var out := _packs_for(teams_today() + 2)
	while (not fits(out) or basket_cost(out) > maxi(0, int(GameState.data["cash"]))) and out.values().any(func(n): return n > 0):
		var most: String = out.keys().filter(func(id): return int(out[id]) > 0)[-1]
		out[most] = int(out[most]) - 1
	return out


func _good_morning() -> String:
	return "아침이에요. 지금 회원은 %d명이에요." % member_count()


func runs_short() -> String:
	return "수건이 모자라요 (%d장). 사러 가기" % left("towel") if left("towel") < teams_today() else ""


func in_fridge() -> String:
	return "수건 %d장" % left("towel")


# === A DAY LEFT HALFWAY ===
func restore(l: Dictionary) -> void:
	super(l)
	for t in teams:
		if t["phase"] in ["order", "pay"]:
			t["at_counter"] = false
