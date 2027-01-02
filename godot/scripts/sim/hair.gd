extends "res://scripts/sim/diner.gd"
## The hairdresser's: a day is planned before the door opens. Calls are put on a board, one lane for each chair, and while
## dye or a perm works on one head there is time to cut another. What people say they want is vague, so there are two
## questions to ask, and the hair a guest leaves with is the hair they walk around the town with.
## Numbers: data/diner_hair.json, answers of the AIs: data/genrank_hair.json.
## tables: the chairs. A guest's hair and wishes: "now" {"length", "wave", "color"}, "like", "want_length", "no"
## ["wave"|"color", id], "deep", "last" (what they had and liked), "style" (what was agreed on), "steps" [id, ...], "step",
## "p": seconds the dye or the perm has been working, "loss", "off": part of the price that is let go.
## calls (kept): {"id", "citizen_id", "job", "from", "to": first and last slot that suits them, "chair", "slot": -1 = not placed}

const WORKING := ["color", "set1", "set2"] # steps that go by themselves
const LENGTHS := ["short", "bob", "mid", "long"]
## The shared office speaks of a kitchen. Longer phrases first.
const IN_OUR_WORDS := [["새 메뉴는 메뉴 개발에서", "새 머리는 새 머리 만들기에서"], ["메뉴와 재료를", "염색약과 수건을"], ["꼭 메뉴에 올려", "꼭 사진 벽에 걸어"], ["메뉴 개발", "새 머리 만들기"], ["메뉴 도감", "머리 도감"], ["특별 메뉴", "특별한 머리"],
	["메뉴판에 올리기", "사진 벽에 걸기"], ["메뉴판", "사진 벽"], ["메뉴", "머리"], ["재료를", "약을"], ["재료가", "약이"], ["재료는", "약은"], ["재료", "약"], ["한 봉", "한 상자"],
	["가게 이름과 맛은", "가게 이름과 머리는"], ["순위에 있는 맛을", "순위에 있는 머리를"], ["없는 맛", "없는 머리"], ["맛보기를", "견본을"], ["주방 시설은 주방 안에", "안쪽 시설은 안쪽에"], ["주방", "안쪽"], ["팀", "명"]]

var boards := {} # question -> the weeks' standings, worked out once


func _init() -> void:
	sector = "hair"
	store = "hr_towel"
	role = "designer"
	made_of = [["length", "lengths"], ["wave", "waves"], ["color", "colors"]]
	always = ["towel"]
	first_try = {"length": "bob", "wave": "cwave", "color": "none"}
	food_word = "머리"
	axis_words = {"neat": "단정한", "bright": "발랄한", "mood": "분위기 있는", "easy": "손질하기 쉬운"}
	words = {
		"keeps": "염색약과 펌약은 한 달까지 둘 수 있습니다.", "axes": {"neat": "단정함", "bright": "발랄함", "mood": "분위기", "easy": "간편함"}, "sold": "손님 %d명",
		"lab": "길이, 결, 색을 골라 가발에 만들어 보세요. 동네 사람 셋이 봐 줍니다.", "try": "가발에 만들어 보기", "pick": "AI가 추천한 미용실", "tossed": "머리가 상한 손님: %d명",
		"store": "수건장", "next": "내일 쓸 약과 수건 주문하기", "pack": "%d상자",
		"notes": {"happy": "%s 마음에 든다고 한다.", "okay": "%s 무난했다고 한다.", "meh": "%s 그저 그랬다고 한다.", "sad": "%s에 실망했다.", "waited": "오래 기다리다 그냥 갔다.", "sold_out": "약이 떨어져 그냥 갔다.", "left": "마음에 드는 머리가 없어서 갔다."},
		"added": " 사진을 보고 똑같이 해 달라는 손님이 올 거예요.",
		"role": "디자이너 (가온)", "does": "자르고, 머리를 감기고, 말리고, 바닥을 씁니다. 상담과 약 바르기, 계산은 사장님이 합니다. 하루 손님이 열 명을 넘으면 큰 도움이 됩니다.",
	}
	spots = {
		"hr_towel": [[0, 0], [1, 0]], "hr_basin": [[3, 0], [6, 0]], "hr_mix": [[9, 0], [8, 0]], "counter": [[8, 4]],
		"hr_chair": [[20, 0], [25, 0], [30, 0], [22, 5], [27, 5]], "hr_sofa": [[7, 7], [3, 7]], "hr_heat": [[23, 0], [28, 0]],
	}


func _ready() -> void:
	plan = {
		"kitchen": Rect2i(0, 0, 14, 4), "bar": Rect2i(0, 4, 12, 1), "gate": Rect2i(12, 4, 2, 1), "side": Rect2i(14, 0, 1, 5), "pc": Rect2i(12, 0, 2, 1),
		"on_bar": ["counter"], "floor": "salon_oak", "wall": "tile_wall_salon", "till": "prop_till_salon", "bar_tile": "tile_bar_salon",
		"racks": "prop_dye_shelf", "hood": "prop_scissor_rack", "hood_at": Vector2(150, 144),
	}
	book = Catalog._read("diner_hair.json")
	real = Catalog._read("genrank_hair.json")


func reword(text: String) -> String:
	for pair in IN_OUR_WORDS:
		text = text.replace(pair[0], pair[1])
	return text


## Everybody in town has hair.
func _townspeople() -> Array:
	return GameState.CITIZEN_NAMES + range(2, 6).reduce(func(all, k): return all + GameState.NEW_CITIZENS[k].map(func(p): return p[0]), [])


func start(shop_name: String, use_test_data: bool, _head_office: String = "", draw: int = 0) -> void:
	boards = {}
	super(shop_name, use_test_data, "", draw)
	for i in range(GameState.data["citizens"].size()):
		GameState.data["citizens"][i]["hair"] = _born_with(i)


func _born_with(i: int) -> Dictionary:
	var all: Array = book["natural"]["length"]
	return {"length": all[i % all.size()], "wave": "none", "color": "none", "day": -9}


## The three places the AIs name most stand for hair that can be done from the first day on.
func _owners(rng: RandomNumberGenerator) -> Array:
	return _early_owners(rng)


func _first_pieces() -> Array:
	return [
		_piece("towel-1", "hr_towel", 0, 0), _piece("basin-1", "hr_basin", 3, 0), _piece("mix-1", "hr_mix", 9, 0), _piece("counter-main", "counter", 8, 4),
		_piece("sofa-1", "hr_sofa", 7, 7), _piece("chair-1", "hr_chair", 20, 0), _piece("chair-2", "hr_chair", 25, 0),
	]


# === HAIR ===
func hair_of(who: String) -> Dictionary:
	var cit := GameState.find_citizen(who)
	if cit.is_empty():
		return {"length": "mid", "wave": "none", "color": "none", "day": -9}
	if not cit.has("hair"):
		cit["hair"] = _born_with(int(who.get_slice("-", 1)))
	return cit["hair"]


## The colour somebody was born with.
func natural(who: String) -> String:
	var all: Array = book["natural"]["color"]
	return all[int(who.get_slice("-", 1)) % all.size()] if who.get_slice("-", 1).is_valid_int() else "chest"


## Hair as it is today: it grows by one length every few days, and a perm goes with what is cut off.
func today(who: String) -> Dictionary:
	var h := hair_of(who)
	var days := int(GameState.data["day"]) - int(h["day"])
	var grown := clampi(days / int(book["grow_days"]), 0, 1) if int(h["day"]) > 0 else 0
	return {"length": LENGTHS[mini(LENGTHS.find(h["length"]) + grown, 3)], "wave": h["wave"] if days < 9 or int(h["day"]) < 0 else "none", "color": h["color"], "root": h["color"] != "none" and days >= int(book["root_days"])}


## How the person on screen looks right now: {"length", "wave", "color", "root", "part": 0..1 of the colour on its way}.
func look_of(who: String) -> Dictionary:
	if GameState.is_open:
		for t in teams:
			if t["citizen_id"] == who and t.has("now"):
				return t["now"]
	return today(who)


## "st:length:wave:color" stands for any hair, on the wall or not.
func style_id(s: Dictionary) -> String:
	return "st:%s:%s:%s" % [s["length"], s["wave"], s["color"]]


func dish(id: String) -> Dictionary:
	if not id.begins_with("st:"):
		return _find(kept()["menu"], id)
	var d := {"length": id.get_slice(":", 1), "wave": id.get_slice(":", 2), "color": id.get_slice(":", 3)}
	var known := same_dish(d)
	return known if not known.is_empty() else d.merged({"id": id, "name_ko": dish_name_idea(d), "price": fair_price(d)})


func fair_price(d: Dictionary) -> int:
	var stuff := parts(d).reduce(func(sum, id): return sum + (0 if id == "towel" else int(ingredient(id)["cost"])), 0) as int
	return int(book["price"]["cut"]) + roundi(stuff * float(book["price"]["times"]) / 1000.0) * 1000


func matches(d: Dictionary, r: Dictionary) -> bool:
	return r["match"].keys().all(func(k): return d.get(k, "none") == r["match"][k])


func dish_name_idea(d: Dictionary) -> String:
	if not special(d).is_empty():
		return special(d)["name_ko"]
	return " ".join([["color", "colors"], ["wave", "waves"], ["length", "lengths"]].map(func(m): return str(_find(book[m[1]], d[m[0]])["short"])).filter(func(x): return x != ""))


func dish_art(d: Dictionary) -> Texture2D:
	return PixelArt.get_wig_texture(d)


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
	return {"beauty-hair-best-general": "동네 손님", "hair-salons-coloring-perms-ko": "크게 바꾸려는 손님", "beauty-hair-best-general-2": "연예인 머리를 찾는 손님"}.get(question, "")


# === CALLS, AND THE BOARD ===
func slot_seconds() -> float:
	return float(book["day"]["slot"])


## Steps for a job, as they will be done.
func steps_for(cut: bool, wave: bool, color: bool) -> Array:
	return (["snip1", "snip2", "snip3"] if cut else []) + (["roll", "set1", "neutral", "set2"] if wave else []) + (["mix", "dye", "color"] if color else []) + (["lead", "rinse", "dry"] if wave or color else (["lead", "rinse"] if cut else [])) + ["mirror"]


## Seconds of the shopkeeper's hands in every slot the job takes, the walking included. What is left over is waiting.
func hands_for(job: String) -> Array:
	var line: Array = [[true, 4.0]]
	var waits: Dictionary = book["wait_seconds"]
	for s in steps_for(true, job in ["perm", "both"], job in ["color", "both"]):
		if s == "lead" and job == "cut": # walks over alone
			line.append([false, 4.0])
			continue
		line.append([false, float(waits[s]) * (float(book["heat"]) if not pieces("hr_heat").is_empty() else 1.0)] if s in WORKING else [true, float(book["seconds"][str(s).rstrip("123")]) + {"mix": 1.5, "lead": 2.5, "dry": 3.0}.get(s, 0.3)])
	var out: Array = []
	var at := 0.0
	for x in line:
		var rest := float(x[1])
		while rest > 0.01:
			var k := int(at / slot_seconds() + 0.0001)
			while out.size() <= k:
				out.append(0.0)
			var now := minf(rest, (k + 1) * slot_seconds() - at)
			out[k] += now if x[0] else 0.0
			at += now
			rest -= now
	return out


func calls() -> Array:
	var day := int(GameState.data["day"])
	if int(kept().get("calls_day", 0)) != day:
		kept()["calls_day"] = day
		kept()["calls"] = _ring()
	return kept()["calls"]


func calls_today() -> int:
	var n := float(book["day"]["calls"]) + (float(GameState.data["reputation"]) - 3.0) * 3.0 + GameState.regular_count() * 0.4 + 2.0 * maxi(0, pieces("hr_chair").size() - 2)
	n -= float(book["first_days"]["fewer_calls"]) if first_days() else 0.0
	n -= 1.0 if GameState.data.get("bad_word", false) else 0.0
	n += int(book["effects"]["photo"]["teams"]) if int(kept().get("photo_day", 0)) == int(GameState.data["day"]) else 0
	return clampi(roundi(n), 4, 16)


func teams_today() -> int:
	return calls_today() + int(book["day"]["walk_ins"])


## Who calls today: those who said they would come again first, then whoever has not been here for the longest time.
func _ring() -> Array:
	var day := int(GameState.data["day"])
	var people: Array = GameState.data["citizens"].filter(func(c): return day - int(hair_of(c["id"])["day"]) >= 3)
	var wish := {}
	for c in people:
		var due: bool = int(c.get("next_visit", 0)) > 0 and int(c["next_visit"]) <= day
		wish[c["id"]] = GameState._daily_roll("call", str(c["id"])) + (3.0 if due else 0.0) + (0.5 if c.has("copy") else 0.0) + 0.5 * float(c["shop_trust"])
	people.sort_custom(func(a, b): return wish[a["id"]] > wish[b["id"]])
	var out: Array = []
	var slots := int(book["day"]["slots"])
	for c in people.slice(0, calls_today()):
		var job := _job_for(c)
		var last := slots - hands_for(job).size()
		var when := int(GameState._daily_roll("part of day", str(c["id"])) * 5.0) # 0 morning, 1 afternoon, others: any time
		var from := 0 if when != 1 else mini(8, last - 2)
		var to := last if when != 0 else mini(5, last)
		out.append({"id": "c-%d-%d" % [day, out.size()], "citizen_id": c["id"], "job": job, "from": from, "to": to, "chair": "", "slot": -1, "again": wish[c["id"]] >= 3.0})
	return out


func _job_for(c: Dictionary) -> String:
	var want := rival(str(asked_ai(c).get("rival", "")))
	if not want.is_empty() and _possible(want["match"]):
		return "perm" if want["match"].has("wave") else ("color" if want["match"].has("color") else "cut")
	var now := today(c["id"])
	if c.has("copy"): # saw somebody's hair in the street
		return _job_to(now, c["copy"])
	if now["root"] and GameState._daily_roll("root", str(c["id"])) < 0.6:
		return "color"
	var roll := GameState._daily_roll("job", str(c["id"]))
	if first_days():
		return "cut" if roll < 0.6 else "color"
	for job in book["jobs"]:
		roll -= float(book["jobs"][job])
		if roll < 0.0:
			return job
	return "cut"


func _job_to(now: Dictionary, like: Dictionary) -> String:
	var wave: bool = like["wave"] != "none" and like["wave"] != now["wave"]
	var color: bool = like["color"] != "none"
	return "both" if wave and color else ("perm" if wave else ("color" if color else "cut"))


func _possible(style: Dictionary) -> bool:
	return made_of.all(func(m): return not style.has(m[0]) or int(_find(book[m[1]], style[m[0]]).get("from_day", 1)) <= int(GameState.data["day"]))


func call_words(c: Dictionary) -> String:
	var slots := int(book["day"]["slots"])
	return "오전에만 돼요" if int(c["to"]) <= 5 else ("오후에 갈게요" if int(c["from"]) > 0 else "아무 때나 좋아요")


func slot_words(slot: int) -> String:
	var hour := float(book["day"]["open_hour"]) + slot * slot_seconds() / float(book["day"]["open_seconds"]) * (float(book["day"]["close_hour"]) - float(book["day"]["open_hour"]))
	return "%d:%02d" % [int(hour), int((hour - int(hour)) * 6.0) * 10]


## "" when this call may stand there.
func board_error(c: Dictionary, chair: String, slot: int) -> String:
	if slot < int(c["from"]) or slot > int(c["to"]):
		return call_words(c)
	var n := hands_for(c["job"]).size()
	for x in calls():
		if x != c and x["chair"] == chair and int(x["slot"]) >= 0 and slot < int(x["slot"]) + hands_for(x["job"]).size() and int(x["slot"]) < slot + n:
			return "그 시간에는 다른 손님이 앉아 있어요"
	return ""


func book_in(c: Dictionary, chair: String, slot: int) -> bool:
	if board_error(c, chair, slot) != "":
		return false
	c["chair"] = chair
	c["slot"] = slot
	return true


func take_off(c: Dictionary) -> void:
	c["chair"] = ""
	c["slot"] = -1


## Seconds of work in every slot of the day, as the board stands: more than a slot has means that somebody will wait.
func load_on() -> Array:
	var out: Array = []
	out.resize(int(book["day"]["slots"]) + 8)
	out.fill(0.0)
	for c in calls():
		if int(c["slot"]) >= 0:
			var h := hands_for(c["job"])
			for k in range(h.size()):
				out[int(c["slot"]) + k] += h[k]
	return out


func hands_free() -> float:
	return slot_seconds() * (1.75 if GameState.has_staff(role) else 1.1)


## Fills the board the way a careful person would: long work first, never two pairs of hands at once.
func fill_board() -> void:
	var chairs: Array = pieces("hr_chair").map(func(o): return o["id"])
	var rest: Array = calls().filter(func(c): return int(c["slot"]) < 0)
	rest.sort_custom(func(a, b): return hands_for(a["job"]).size() * 10 - (int(a["to"]) - int(a["from"])) > hands_for(b["job"]).size() * 10 - (int(b["to"]) - int(b["from"])))
	for c in rest:
		var h := hands_for(c["job"])
		var now := load_on()
		var best := []
		for slot in range(int(c["from"]), int(c["to"]) + 1):
			for chair in chairs:
				if board_error(c, chair, slot) == "":
					var over := 0.0
					for k in range(h.size()):
						over += maxf(0.0, float(now[slot + k]) + float(h[k]) - hands_free())
					if over <= 3.0 and (best.is_empty() or over * 2.0 + slot * 0.2 < best[0]):
						best = [over * 2.0 + slot * 0.2, chair, slot]
		if not best.is_empty():
			book_in(c, best[1], best[2])


# === THE DAY ===
func _guest(id: String, cit: Dictionary, job: String, at: float) -> Dictionary:
	var who := str(cit["id"])
	var now := today(who)
	var ask := asked_ai(cit)
	var want := rival(str(ask.get("rival", "")))
	if not want.is_empty() and not _possible(want["match"]):
		ask["cannot"] = true
	var t := {
		"id": id, "at": at, "citizen_id": who, "citizen_name": cit["name"], "archetype": cit["archetype"], "kind": "hair", "friend": "", "first": cit.get("memory", {}).is_empty(), "ask": ask,
		"hello": "", "phase": "come", "table": "", "wait": 0.0, "idle": 0.0, "t": 0.0, "menu": "", "drink": "", "hoped": false, "refused": 0, "job": job, "now": now, "chair": "", "slot": -1,
		"like": {}, "want_length": "", "no": [], "deep": ["light", "normal", "normal", "dark"][int(GameState._daily_roll("deep", who) * 3.99)], "last": {}, "asked": [], "style": {}, "steps": [], "step": 0, "p": 0.0, "loss": 0, "off": 0.0,
	}
	# What they like is what their kind likes, and a little of their own
	var like: Dictionary = book["types"][cit["archetype"]]["like"].duplicate()
	var axis: String = book["axes"][int(GameState._daily_roll("own axis", str(hash(who))) * 3.99)]
	like[axis] = clampi(int(like[axis]) + (1 if GameState._daily_roll("own way", who) < 0.5 else -1), 0, 3)
	t["like"] = like
	var longest := LENGTHS.find(now["length"])
	t["want_length"] = LENGTHS[maxi(0, longest - (0 if job != "cut" and GameState._daily_roll("length", who) < 0.6 else int(GameState._daily_roll("much", who) * 2.2)))]
	var field: String = {"color": "color", "perm": "wave", "both": "color" if GameState._daily_roll("no what", who) < 0.5 else "wave"}.get(job, "")
	if field != "" and GameState._daily_roll("no", who) < 0.7:
		var all: Array = on_sale(field + "s").filter(func(x): return x["id"] != "none" and not want.get("match", {}).values().has(x["id"]))
		t["no"] = [field, all[int(GameState._daily_roll("which no", who) * (all.size() - 0.01))]["id"]] if all.size() > 1 else []
	t["words"] = _opening(t, cit)
	t["hello"] = t["words"] if ask.get("rival", "") == "" else asks_for(t)
	return t


func _opening(t: Dictionary, cit: Dictionary) -> String:
	var say: Dictionary = book["say"]
	var who := str(t["citizen_id"])
	if cit.has("copy") and _job_to(t["now"], cit["copy"]) == t["job"]:
		t["last"] = cit["copy"].duplicate()
		t["copied"] = true
		cit.erase("copy")
		return "길에서 「%s」 머리를 봤어요. 저도 그렇게 해 주세요!" % dish(style_id(t["last"]))["name_ko"]
	cit.erase("copy")
	if t["ask"].get("asks_back", false):
		return say["asked_back"][int(GameState._daily_roll("back", who) * 1.99)]
	var had: Dictionary = cit.get("liked", {})
	if not had.is_empty() and str(t["ask"].get("rival", "")) == "" and _job_to(t["now"], had) == t["job"] and GameState._daily_roll("same", who) < 0.5:
		t["last"] = had.duplicate()
		return say["same"]
	var shown: Array = kept()["menu"].filter(func(d): return _job_to(t["now"], d) == t["job"] and str(d["id"]).begins_with("own-") and reaches(t, d))
	if not shown.is_empty() and str(t["ask"].get("rival", "")) == "" and GameState._daily_roll("photo", who) < 0.6:
		var d: Dictionary = shown[int(GameState._daily_roll("which photo", who) * (shown.size() - 0.01))]
		t["last"] = {"length": d["length"], "wave": d["wave"], "color": d["color"]}
		return str(say["photo"]).replace("{name}", d["name_ko"])
	if t["now"].get("root", false) and t["job"] == "color":
		return say["root"]
	var all: Array = say["opening"][t["job"]]
	return all[int(GameState._daily_roll("opening", who) * (all.size() - 0.01))]


## Scissors cannot make hair longer.
func reaches(t: Dictionary, style: Dictionary) -> bool:
	return LENGTHS.find(style["length"]) <= LENGTHS.find(t["now"]["length"])


## What somebody asks an AI depends on why they come. Some AIs name no place at all and ask where you live instead: their
## guests come with nothing in mind.
func asked_ai(cit: Dictionary) -> Dictionary:
	var who := str(cit["id"])
	if GameState._daily_roll("asks", who) >= ({"ai_devotee": 1.0, "trend_chaser": 0.7}.get(cit["archetype"], 0.2) as float):
		return {}
	var why := GameState._daily_roll("why ask", who)
	var question: String = real["questions"][0 if why < 0.4 else (1 if why < 0.7 else 2)]["slug"]
	var out := {"ai_name": cit["preferred_ai_name"], "rival": "", "place": 0, "question": question}
	var said := answer(str(GameState.data["active_edition_week"]), str(cit["preferred_ai"]), question)
	pick_from(out, said, cit)
	if said.is_empty():
		out["asks_back"] = true
	return out


func asks_for(team: Dictionary) -> String:
	var r := rival(team["ask"]["rival"])
	return "%s에서 %s의 %s를 추천하던데, 그렇게 돼요?" % [team["ask"]["ai_name"], r["name_ko"], r["flavor"]]


## The board comes before the door: calls want a place first.
func may_open() -> bool:
	if not super():
		return false
	if int(kept().get("board_day", 0)) == int(GameState.data["day"]):
		return true
	must_choose.emit({"board": true})
	return false


func board_done() -> void:
	kept()["board_day"] = int(GameState.data["day"])
	GameState.open_business_day()


func open_day() -> void:
	super()
	for o in pieces("hr_chair"):
		tables[o["id"]] = {"team": "", "dirty": false}
	tally.merge({"ruined": 0, "refused_calls": 0 if practice else calls().filter(func(c): return int(c["slot"]) < 0).size(), "jobs": {}})


func _guests() -> Array:
	var out: Array = []
	var chairs: Array = pieces("hr_chair").map(func(o): return o["id"])
	for c in calls():
		if int(c["slot"]) >= 0 and chairs.has(c["chair"]):
			var t := _guest("t-" + str(c["id"]), GameState.find_citizen(c["citizen_id"]), c["job"], maxf(0.5, int(c["slot"]) * slot_seconds() - 5.0))
			t["chair"] = c["chair"]
			t["slot"] = c["slot"]
			out.append(t)
	var busy := {}
	for c in calls():
		busy[c["citizen_id"]] = true
	var others: Array = GameState.data["citizens"].filter(func(c): return not busy.has(c["id"]) and int(GameState.data["day"]) - int(hair_of(c["id"])["day"]) >= 3)
	others.sort_custom(func(a, b): return GameState._daily_roll("walk in", str(a["id"])) < GameState._daily_roll("walk in", str(b["id"])))
	for k in range(mini(int(book["day"]["walk_ins"]), others.size())):
		out.append(_guest("w-%d-%d" % [int(GameState.data["day"]), k], others[k], "cut", 50.0 + 90.0 * k + 40.0 * GameState._daily_roll("walk at", str(others[k]["id"]))))
	out.sort_custom(func(a, b): return a["at"] < b["at"])
	return out


func _practice_guest() -> Array:
	var cit := GameState.find_citizen("cit-next-door")
	cit["hair"] = {"length": "long", "wave": "none", "color": "none", "day": -9}
	var t := _guest("t-practice", cit, "color", 0.5)
	t.merge({"ask": {}, "want_length": "mid", "no": [], "deep": "normal", "last": {}, "words": book["setup"]["neighbour"]["hello"], "hello": book["setup"]["neighbour"]["hello"], "chair": pieces("hr_chair")[0]["id"], "slot": 0, "first": true}, true)
	return [t]


## The chair somebody may sit down on now, "" for none. Whoever walked in without a call takes one nobody is due on soon.
func chair_for(team: Dictionary) -> String:
	var open := func(id): return tables[id]["team"] == "" and not tables[id]["dirty"]
	if tables.has(team["chair"]) and open.call(team["chair"]):
		return team["chair"]
	var need := hands_for(team["job"]).size() * slot_seconds()
	for id in tables:
		if open.call(id) and not (coming + teams).any(func(t): return t != team and t["chair"] == id and t["phase"] in ["come", "line"] and float(t["at"]) < seconds + need):
			return id
	return ""


func free_table() -> String:
	for id in tables:
		if tables[id]["team"] == "" and not tables[id]["dirty"]:
			return id
	return ""


func at_door(team: Dictionary) -> void:
	if team["phase"] != "come":
		return
	var id := chair_for(team)
	if id != "":
		_seat(team, id)
	elif teams.filter(func(t): return t["phase"] == "line").size() < int(book["line"]["room"]) * maxi(1, pieces("hr_sofa").size()):
		team["phase"] = "line"
		team["t"] = 0.0
	else:
		tally["line"] += 1
		_go(team, "", "앉을 데가 없네요. 다음에 올게요.")


func step_of(team: Dictionary) -> String:
	return team["steps"][int(team["step"])] if int(team["step"]) < team["steps"].size() else ""


## Seconds the dye or the perm needs on this head.
func due(team: Dictionary) -> float:
	var s := step_of(team)
	var last: String = s if s in WORKING else ("color" if team["steps"].has("color") else "set2")
	var n := float(book["wait_seconds"][last]) * (float(book["heat"]) if not pieces("hr_heat").is_empty() else 1.0)
	return n * float(book["deep"][team["deep"]]) if last == "color" else n


## "early" (would come out pale), "good", "late" or "ruined".
func state_of(team: Dictionary) -> String:
	var slow := float(book["first_days"]["slower"]) if first_days() else 1.0
	var over := float(team["p"]) - due(team)
	if over < 0.0:
		return "good" if step_of(team) == "color" and float(team["p"]) >= due(team) * float(book["over"]["early"]) else "early"
	return "good" if over <= float(book["over"]["good"]) * slow else ("late" if over <= float(book["over"]["ruined"]) * slow or practice else "ruined")


func _tick_team(team: Dictionary, d: float) -> void:
	if practice:
		team["idle"] = 0.0
	match str(team["phase"]):
		"line":
			team["t"] += d
			team["idle"] += d
			var id := chair_for(team)
			if id != "":
				_seat(team, id)
			elif team["t"] > float(book["line"]["patience"]) * (float(book["first_days"]["patience"]) if first_days() else 1.0):
				tally["line"] += 1
				_go(team, "waited", "예약했는데 자리가 없네요..." if int(team["slot"]) >= 0 else "오래 걸리네요. 다음에 올게요.")
		"order":
			team["idle"] += d
			super(team, d)
		"food", "wash":
			var s := step_of(team)
			if s in WORKING:
				var before := state_of(team)
				team["p"] += d
				if s == "color":
					team["now"]["part"] = clampf(float(team["p"]) / maxf(1.0, due(team)), 0.0, 1.35)
				var after := state_of(team)
				if after != before:
					SoundFx.play_ready() if after == "good" else SoundFx.play_too_long()
			elif s == "lead": # only cut: walks over without being asked
				if free_basins() > _due_soon():
					_to_basin(team, free_basin())
				else:
					team["idle"] += d
			elif not [me, cook].any(func(w): return w["work"].get("team", "") == team["id"]):
				team["idle"] += d
		"eat":
			team["t"] -= d
			if team["t"] <= 0.0:
				team["phase"] = "pay"
				team["at_counter"] = false
				tables[team["table"]] = {"team": "", "dirty": team["steps"].has("snip1")}


# === TALKING ABOUT HAIR ===
func questions_left(team: Dictionary) -> int:
	return int(book["tell"]["asked_back" if team["ask"].get("asks_back", false) else "questions"]) - team["asked"].size()


## One of "length", "easy", "mood", "no". The answer, or "" when there is nothing left to ask.
func ask(team: Dictionary, what: String) -> String:
	if not team["asked"].has(what):
		if questions_left(team) <= 0:
			return ""
		team["asked"].append(what)
	return told(team, what)


func told(team: Dictionary, what: String) -> String:
	var say: Dictionary = book["say"]
	match what:
		"length":
			return say["length"][team["want_length"]]
		"easy":
			return say["easy"][int(team["like"]["easy"])]
		"mood":
			var axes := ["neat", "bright", "mood"]
			axes.sort_custom(func(a, b): return int(team["like"][a]) > int(team["like"][b]))
			return say["mood"][axes[0]]
	return say["nothing"] if team["no"].is_empty() else str(say["no"]).replace("{x}", _find(book[team["no"][0] + "s"], team["no"][1])["name_ko"])


## What can be chosen for this head: {"length": [ids], "wave": [...], "color": [...]}. stock: only what is in the cupboard.
func choices(team: Dictionary, stock: bool = true) -> Dictionary:
	var now: Dictionary = team["now"]
	var out := {"length": LENGTHS.slice(0, LENGTHS.find(now["length"]) + 1), "wave": [now["wave"]], "color": [now["color"]]}
	for pair in [["wave", ["perm", "both"]], ["color", ["color", "both"]]]:
		if team["job"] in pair[1]:
			out[pair[0]] = on_sale(pair[0] + "s").filter(func(x): return x["id"] != "none" and (not stock or left(x["uses"]) > _spoken_for(x["uses"]))).map(func(x): return x["id"])
	return out


## Dye and perm promised to somebody whose bowl is not mixed yet.
func _spoken_for(id: String) -> int:
	return teams.filter(func(t): return t["phase"] in ["food", "wash", "wash_go", "back"] and ((id == "dye_" + str(t["style"].get("color", "")) and t["steps"].find("mix") >= int(t["step"])) or (id == "perm_" + str(t["style"].get("wave", "")) and t["steps"].find("roll") >= int(t["step"])))).size()


## How near a head of hair comes to what somebody has in mind. Only differences between two styles mean anything.
func fit(team: Dictionary, style: Dictionary) -> float:
	var t := taste(style)
	var n := 0.0
	for axis in team["like"]:
		n -= 8.0 * absi(int(team["like"][axis]) - int(t[axis]))
	if not team["last"].is_empty(): # they said exactly what they want
		return n * 0.25 - 14.0 * made_of.filter(func(m): return team["last"][m[0]] != style[m[0]]).size()
	n -= float(book["length_loss"]) * absi(LENGTHS.find(team["want_length"]) - LENGTHS.find(style["length"]))
	if not team["no"].is_empty() and style[team["no"][0]] == team["no"][1]:
		n -= float(book["no_loss"])
	var want := rival(str(team["ask"].get("rival", "")))
	if not want.is_empty() and matches(style, want):
		n += float(book["ask_loss"])
	var known := special(style)
	if not known.is_empty():
		n += float(book["special_score"]["fans" if team["archetype"] in known["fans"] else "others"])
	return n


## The best this guest could hope for, with everything the wholesaler sells today.
func best_fit(team: Dictionary) -> float:
	var best := -999.0
	var all := choices(team, false)
	for l in all["length"]:
		for w in all["wave"]:
			for c in all["color"]:
				best = maxf(best, fit(team, {"length": l, "wave": w, "color": c}))
	return best


## The work on the bill: hair that stays as it was costs nothing.
func done_to(team: Dictionary) -> Dictionary:
	return {"length": team["style"]["length"], "wave": team["style"]["wave"] if team["job"] in ["perm", "both"] else "none", "color": team["style"]["color"] if team["job"] in ["color", "both"] else "none"}


## The talk is over: this is what it will be.
func agreed(team_id: String, style: Dictionary) -> bool:
	var team := _team(team_id)
	if team.get("phase", "") != "order":
		return false
	var may := choices(team)
	if not made_of.all(func(m): return may[m[0]].has(style.get(m[0], ""))):
		return false
	team["style"] = {"length": style["length"], "wave": style["wave"], "color": style["color"]}
	team["steps"] = steps_for(team["job"] == "cut" or style["length"] != team["now"]["length"], team["job"] in ["perm", "both"], team["job"] in ["color", "both"])
	team["step"] = 0
	team["menu"] = style_id(done_to(team))
	team["hoped"] = str(team["ask"].get("rival", "")) != "" and matches(style, rival(team["ask"]["rival"]))
	team["words"] = "네, 그렇게 해 주세요."
	team["phase"] = "food"
	_use("towel")
	SoundFx.play_consult_chime()
	return true


func _take_order(team: Dictionary) -> void:
	var may := choices(team)
	if left("towel") <= 0 or may["wave"].is_empty() or may["color"].is_empty():
		tally["none"] += 1
		_go(team, "sold_out", "약이 떨어졌다고요? 아쉽네요." if left("towel") > 0 else "수건이 없다고요? 아쉽네요.")
		return
	GameState.modal_paused = true
	must_choose.emit(team)


# === WORK ===
func at_basin(team: Dictionary) -> void:
	if team["phase"] == "wash_go":
		team["phase"] = "wash"


func basin_of(team: Dictionary) -> String:
	return str(team.get("basin", ""))


func free_basin() -> String:
	for o in pieces("hr_basin"):
		if not teams.any(func(t): return basin_of(t) == o["id"]):
			return o["id"]
	return ""


func free_basins() -> int:
	return pieces("hr_basin").filter(func(o): return not teams.any(func(t): return basin_of(t) == o["id"])).size()


## Heads that must be rinsed in a moment: a basin is kept for them.
func _due_soon() -> int:
	return teams.filter(func(t): return t["phase"] == "food" and step_of(t) in ["color", "set2"] and float(t["p"]) > due(t) - 10.0).size()


func _to_basin(team: Dictionary, id: String) -> void:
	team["basin"] = id
	team["step"] = team["steps"].find("rinse")
	team["phase"] = "wash_go"


func tasks(who: Dictionary) -> Array:
	if not GameState.is_open or not who["work"].is_empty():
		return []
	var out: Array = []
	var secs: Dictionary = book["seconds"]
	var add := func(rank: float, id: String, at: String, label: String, team: Dictionary = {}):
		if not _taken(id, at, who) or at == "":
			out.append([rank, _task(id, at, label, float(secs[id]), str(team.get("id", "")))])
	var h: Dictionary = who["hands"]
	if not h.is_empty(): # a bowl of dye in the hand: nothing else can be done with it
		var t := _team(h["team"])
		if t.is_empty() or step_of(t) != "dye":
			return [_task("toss", pieces("hr_mix")[0]["id"], "약 버리기", float(secs["toss"]))]
		return [_task("dye", t["table"], "%s님 머리에 약 바르기" % t["citizen_name"], float(secs["dye"]), t["id"])]
	for t in teams:
		var nm: String = t["citizen_name"]
		match str(t["phase"]):
			"order":
				add.call(4.0 - float(t["wait"]) * 0.1, "order", t["table"], "%s님과 상담하기" % nm, t)
			"pay":
				if t.get("at_counter", false):
					add.call(2.5 - float(t["wait"]) * 0.05, "pay", "counter", "%s님 계산하기" % nm, t)
			"wash":
				add.call(1.0, "rinse", basin_of(t), "%s님 머리 감기기" % nm, t)
			"food":
				var s := step_of(t)
				if s in ["set1", "set2", "color"]:
					var state := state_of(t)
					if s == "set1":
						if state != "early":
							add.call(0.0, "neutral", t["table"], "%s님 펌약 바꾸기" % nm, t)
					elif float(t["p"]) >= due(t) * 0.5 and free_basin() != "" and (s == "color" or state != "early"):
						add.call(9.0 if state == "early" else (0.5 if state == "good" else 0.0), "lead", t["table"], ("%s님 샴푸대로 (아직 색이 연해요)" if state == "early" else "%s님 샴푸대로 모시기") % nm, t)
				elif s.begins_with("snip"):
					add.call(6.0 - float(t["idle"]) * 0.05, "snip", t["table"], "%s님 %s 자르기" % [nm, {"snip1": "옆머리", "snip2": "뒷머리", "snip3": "앞머리"}[s]], t)
				elif s == "roll":
					add.call(5.0 - float(t["idle"]) * 0.05, "roll", t["table"], "%s님 머리 말기" % nm, t)
				elif s == "mix":
					add.call(5.0 - float(t["idle"]) * 0.05, "mix", pieces("hr_mix")[0]["id"], "%s님 염색약 섞기" % nm, t)
				elif s == "dry":
					add.call(3.0, "dry", t["table"], "%s님 머리 말리기" % nm, t)
				elif s == "mirror":
					add.call(2.0, "mirror", t["table"], ("%s님 머리 말리고 거울 보여 드리기" if not t["steps"].has("dry") else "%s님께 거울 보여 드리기") % nm, t)
	for id in tables:
		if tables[id]["dirty"]:
			add.call(3.5 if teams.any(func(t): return t["phase"] == "line") else 7.0, "clear", id, "머리카락 쓸기")
	out.sort_custom(func(a, b): return a[0] < b[0])
	return out.map(func(x): return x[1])


## The designer cuts, rinses, dries and sweeps, and leaves the talking and the dye to the shopkeeper.
func cook_tasks() -> Array:
	return tasks(cook).filter(func(t): return t["id"] in ["snip", "rinse", "dry", "clear"])


## Two guests may want the same thing done at the same place: the task is only the same when the guest is.
func begin(who: Dictionary, task: Dictionary) -> void:
	var now := tasks(who).filter(func(t): return t["id"] == task["id"] and t["at"] == task["at"] and t["team"] == task["team"])
	if now.is_empty():
		return
	if task["id"] == "order":
		_take_order(_team(task["team"]))
		return
	who["work"] = task.merged({"left": float(task["seconds"]), "total": float(task["seconds"])})
	match str(task["id"]):
		"snip":
			SoundFx.play_snip()
		"rinse":
			SoundFx.play_water()
		"dry", "mirror":
			if task["id"] == "dry" or not _team(task["team"])["steps"].has("dry"):
				SoundFx.play_dryer()


func _next(team: Dictionary) -> void:
	team["step"] = int(team["step"]) + 1
	if step_of(team) in WORKING:
		team["p"] = 0.0


func _finish(who: Dictionary, task: Dictionary) -> void:
	var team := _team(str(task["team"]))
	var s := step_of(team) if team.has("steps") else ""
	match str(task["id"]):
		"snip":
			if s.begins_with("snip"):
				_next(team)
				if s == "snip3":
					team["now"]["length"] = team["style"]["length"]
		"roll":
			if s == "roll":
				_use("perm_" + str(team["style"]["wave"]))
				team["now"]["rolled"] = true
				_next(team)
		"neutral":
			if s == "set1":
				_judge(team)
				_next(team)
				_next(team)
		"mix":
			if s == "mix":
				_use("dye_" + str(team["style"]["color"]))
				who["hands"] = {"kind": "dye", "team": team["id"], "color": team["style"]["color"]}
				_next(team)
				SoundFx.play_shelf_stock()
		"dye":
			if s == "dye":
				if team["now"].get("rolled", false):
					_unroll(team)
				team["now"].merge({"from": team["now"]["color"], "color": team["style"]["color"], "part": 0.0, "root": false}, true)
				who["hands"] = {}
				_next(team)
		"lead":
			var id := free_basin()
			if s in ["color", "set2"] and id != "":
				_judge(team)
				_to_basin(team, id)
		"rinse":
			if s == "rinse" and team["phase"] == "wash":
				if team["now"].get("rolled", false):
					_unroll(team)
				team["basin"] = ""
				team["phase"] = "back"
				if left("care") > 0 and GameState._daily_roll("care", str(team["citizen_id"])) < 0.35:
					_use("care")
					team["side"] = "care"
				_next(team)
		"dry":
			if s == "dry":
				_next(team)
		"mirror":
			if s == "mirror":
				_next(team)
				_serve(team, {})
		"pay":
			if team.get("phase", "") == "pay":
				_pay(team)
		"clear":
			if tables.has(task["at"]):
				tables[task["at"]]["dirty"] = false
				SoundFx.play_click()
		"toss":
			who["hands"] = {}


func _unroll(team: Dictionary) -> void:
	team["now"].erase("rolled")
	team["now"]["wave"] = team["style"]["wave"]


## The chemicals are stopped here: too early is pale, too late hurts.
func _judge(team: Dictionary) -> void:
	var over: Dictionary = book["over"]
	match state_of(team):
		"early":
			team["loss"] += int(over["early_loss"])
			team["pale"] = true
		"late":
			team["loss"] += int(over["late_loss"])
			team["off"] = maxf(team["off"], float(over["late_off"]))
			team["burnt"] = true
		"ruined":
			team["loss"] += int(over["ruined_loss"])
			team["off"] = 1.0
			team["burnt"] = true
			if not team.get("ruined", false):
				team["ruined"] = true
				tally["burnt"] += 1


func sat_down(team: Dictionary) -> void:
	if team["phase"] == "back":
		team["phase"] = "food"
		return
	super(team)


func extras(team: Dictionary) -> Array:
	return ["side", "drink"].map(func(k): return str(team.get(k, ""))).filter(func(id): return id != "")


func rate(team: Dictionary, _plate: Dictionary) -> int:
	var d := dish(team["menu"])
	var n := float(book["top"]) - (best_fit(team) - fit(team, team["style"])) - float(team["loss"]) - _price_loss(d)
	var slow := float(book["first_days"]["patience"]) if first_days() else 1.0
	team["late"] = float(team["idle"]) > float(book["wait"]["very_long"]) * slow
	n -= float(book["wait"]["very_long_loss"]) if team["late"] else (float(book["wait"]["long_loss"]) if float(team["idle"]) > float(book["wait"]["long"]) * slow else 0.0)
	n += 4.0 if team.get("side", "") == "care" else 0.0
	var decor := {}
	for o in GameState.data["layout"]["objects"]:
		if o["kind"] == "decor":
			decor[o["def_id"]] = true
	return clampi(roundi(n + minf(5.0, decor.size() * 1.5) + (float(book["effects"]["easy"]["score"]) if GameState.find_citizen(team["citizen_id"]).get("easy_hair", false) else 0.0)), 0, 100)


## The chair turns round.
func _serve(team: Dictionary, _plate: Dictionary) -> void:
	team["score"] = rate(team, {})
	team["phase"] = "eat"
	team["t"] = float(book["seconds"]["eat"])
	var known := special(team["style"])
	if not known.is_empty() and not kept().get_or_add("book", {}).has(known["id"]) and not practice:
		kept()["book"][known["id"]] = int(GameState.data["day"])
		GameState.toast_emitted.emit("특별한 머리 「%s」 발견! 도감에 적어 뒀어요." % known["name_ko"])
	SoundFx.play_consult_chime()


func bill(team: Dictionary) -> int:
	var hair := roundi(price_now(dish(team["menu"])) * (1.0 - float(team["off"])) / 100.0) * 100
	return hair + extras(team).reduce(func(sum, id): return sum + int(ingredient(id)["price"]), 0)


func review(team: Dictionary) -> String:
	var kind: Dictionary = book["types"][team["archetype"]]
	if practice:
		return book["setup"]["neighbour"]["happy" if int(team["score"]) >= 60 else "sad"]
	if team.has("tip"):
		return team["tip"]
	if team.get("ruined", false):
		return "머리끝이 다 상했어요..."
	if team.get("burnt", false):
		return "약이 좀 독했나 봐요. 끝이 뻣뻣해요."
	if team.get("pale", false):
		return "색이 생각보다 연하네요."
	if int(team["score"]) < 60 and not team["no"].is_empty() and team["style"][team["no"][0]] == team["no"][1]:
		return "%s... 이것만은 싫었는데요." % _find(book[team["no"][0] + "s"], team["no"][1])["name_ko"]
	if int(team["score"]) < 75 and LENGTHS.find(team["style"]["length"]) < LENGTHS.find(team["want_length"]):
		return "생각보다 많이 잘랐네요..."
	if float(team["idle"]) > float(book["wait"]["very_long"]):
		return "머리는 좋은데 하루가 다 갔어요."
	match verdict(team):
		"happy":
			if team["ask"].get("asks_back", false):
				return "AI는 되묻기만 했는데, 사장님은 알아들으셨네요!"
			if team["hoped"]:
				return "%s 머리랑 비슷해요. AI 말 듣길 잘했네요!" % rival(team["ask"]["rival"])["name_ko"]
			return _own_words(kind, "happy", team.get("first", false))
		"okay":
			return "괜찮네요. 마음에 들어요."
		"meh":
			return "음, 며칠 지나면 익숙해지겠죠."
	return _own_words(kind, "sad", team.get("first", false))


func _pay(team: Dictionary) -> void:
	var mood := verdict(team)
	var who := str(team["citizen_id"])
	var cit := GameState.find_citizen(who)
	if left("shampoo") > 0 and mood in ["happy", "okay"] and not practice and GameState._daily_roll("shampoo", who) < 0.3:
		_use("shampoo")
		team["drink"] = "shampoo"
	var gain := bill(team)
	GameState.data["cash"] = int(GameState.data["cash"]) + gain
	tally["revenue"] += gain
	tally["sold"] += 1
	tally["scores"].append(int(team["score"]))
	tally["late"] = int(tally.get("late", 0)) + int(team["late"])
	tally["jobs"][team["job"]] = int(tally["jobs"].get(team["job"], 0)) + 1
	tally["sides"] = int(tally.get("sides", 0)) + int(team.get("side", "") != "")
	tally["drinks"] = int(tally.get("drinks", 0)) + int(team["drink"] != "")
	var by_ai := str(team["ask"].get("rival", "")) != ""
	tally["ai"] += int(by_ai)
	var d := same_dish(done_to(team))
	if not d.is_empty():
		d["sold"] = int(d.get("sold", 0)) + 1
	var day := int(GameState.data["day"])
	cit["hair"] = team["style"].merged({"day": day})
	cit.erase("next_visit")
	cit["easy_hair"] = false
	if mood in ["happy", "okay"]:
		cit["liked"] = team["style"].duplicate()
	var effect := str(special(team["style"]).get("effect", ""))
	if mood == "happy":
		var again: Array = book["again"]
		cit["next_visit"] = day + int(again[0]) + int(GameState._daily_roll("again", who) * (int(again[1]) - int(again[0]) + 0.99))
		cit["easy_hair"] = effect == "easy"
		if effect == "photo":
			kept()["photo_day"] = day + 1
		elif effect == "kids":
			GameState.data["reputation"] = minf(5.0, float(GameState.data["reputation"]) + float(book["effects"]["kids"]["reputation"]))
		if team["ask"].get("asks_back", false):
			cit["shop_trust"] = minf(1.0, float(cit["shop_trust"]) + float(book["tell"]["asked_back_trust"]))
		if (effect == "word" or GameState._daily_roll("seen", who) < 0.15) and not practice:
			_seen_in_the_street(team)
	if not practice:
		_maybe_tip(team)
	var story := ""
	if team["hoped"]:
		story = {"happy": "helped", "okay": "helped", "sad": "misfit", "meh": "misfit"}[mood]
	elif mood == "happy" or (by_ai and mood == "okay"):
		story = "found"
	GameState._keep_story(team["hoped"], mood == "happy" and team["job"] != "cut", story, team, str(dish(style_id(team["style"]))["name_ko"]))
	SoundFx.play_coin()
	GameState.sale_completed.emit(gain)
	_go(team, mood, "")
	team["paid"] = true
	GameState._push_log("%s: \"%s\" (+₩%s)" % [team["citizen_name"], review(team), GameState.format_won(gain)])


## Somebody in town wants the same: whoever has hair long enough for it.
func _seen_in_the_street(team: Dictionary) -> void:
	var style: Dictionary = team["style"]
	if style["wave"] == "none" and style["color"] == "none":
		return
	var others: Array = GameState.data["citizens"].filter(func(c): return c["id"] != team["citizen_id"] and not c.has("copy") and LENGTHS.find(today(c["id"])["length"]) >= LENGTHS.find(style["length"]))
	if not others.is_empty():
		others[int(GameState._daily_roll("who saw", str(team["citizen_id"])) * (others.size() - 0.01))]["copy"] = style.duplicate()


func _remember(team: Dictionary, mood: String) -> void:
	if str(team["menu"]) == "":
		team["menu"] = style_id(team["now"].merged({"wave": "none", "color": "none"}, true))
	var cit := GameState.find_citizen(str(team["citizen_id"]))
	if mood == "happy" and int(cit.get("visits", 0)) > 0: # people come once in several days, so coming back says more here
		cit["shop_trust"] = clampf(float(cit["shop_trust"]) + float(book["back_trust"]), 0.0, 1.0)
	super(team, mood)


# === CLOSING, AND THE ORDER FOR TOMORROW ===
func close_day() -> Dictionary:
	var r := super()
	r.merge({"jobs": tally["jobs"], "refused_calls": tally["refused_calls"]})
	return r


func receipt_lines(r: Dictionary) -> Array:
	var out := super(r)
	out[0] = "손님 %d명 방문 → %d명 머리 완성" % [r["visitors"], r["sold_count"]]
	out[1] = str(out[1]).replace("맛 평가", "만족")
	for i in range(out.size()):
		out[i] = reword(str(out[i]).replace("함께 나간 것: 곁들임 %d개, 음료 %d잔" % [r["sides"], r["drinks"]], "머릿결 영양 %d번, 샴푸 %d병" % [r["sides"], r["drinks"]]).replace("자리가 없어 돌아간 손님: %d팀" % r["lost_to_line"], "기다리다 돌아간 손님: %d명" % r["lost_to_line"]).replace("음식을 기다리다 나간 손님: %d팀" % r["lost_to_wait"], "의자에서 기다리다 나간 손님: %d명" % r["lost_to_wait"]).replace("맞는 메뉴가 없어 나간 손님: %d팀" % r["lost_to_menu"], "약이 없어 못 받은 손님: %d명" % r["lost_to_menu"]))
	var jobs: Dictionary = r.get("jobs", {})
	if not jobs.is_empty():
		out.insert(1, ", ".join(book["job_words"].keys().filter(func(j): return jobs.has(j)).map(func(j): return "%s %d" % [book["job_words"][j], jobs[j]])))
	if int(r.get("refused_calls", 0)) > 0:
		out.insert(2, "예약표에 못 넣은 전화: %d통" % r["refused_calls"])
	return out


## How many heads this many guests make for one bottle.
func _need(x: Dictionary, guests: int) -> int:
	var id: String = x["id"]
	if id == "towel":
		return guests + 2
	if x.has("price"):
		return ceili(guests * 0.25)
	var list := "colors" if id.begins_with("dye_") else "waves"
	var share := float(book["jobs"]["both"]) + float(book["jobs"]["color" if list == "colors" else "perm"])
	return maxi(2, ceili(guests * share * 1.6 / maxf(1.0, on_sale(list).size() - 1.0)))


func in_use() -> Array:
	return on_sale("ingredients")


func _packs_for(guests: int) -> Dictionary:
	var out := {}
	for x in in_use():
		out[x["id"]] = maxi(0, ceili(float(_need(x, guests) - left(x["id"])) / int(x["pack"])))
	return out


func advised() -> Dictionary:
	var out := _packs_for(teams_today() + 1)
	while not fits(out) or basket_cost(out) > maxi(0, int(GameState.data["cash"])):
		var most := ""
		for id in out: # towels go last: nobody can be served without one
			if id != "towel" and int(out[id]) > 0 and (most == "" or left(id) + int(out[id]) * int(ingredient(id)["pack"]) > left(most) + int(out[most]) * int(ingredient(most)["pack"])):
				most = id
		if most == "":
			most = "towel"
			if int(out[most]) <= 0:
				break
		out[most] = int(out[most]) - 1
	return out


## Bottles in the cabinet. Towels have a shelf of their own, so that bottles never crowd them out.
func fridge_used(basket: Dictionary = {}) -> int:
	var n := 0
	for x in book["ingredients"]:
		if x["id"] != "towel":
			n += ceili((left(x["id"]) + int(basket.get(x["id"], 0)) * int(x["pack"])) / float(x["pack"])) * int(x["room"])
	return n


func fridge_room() -> int:
	return int(book["day"]["fridge_room"]) * pieces("hr_towel").size()


func rooms(basket: Dictionary) -> Array:
	return [["수건장", towels_used(basket), towel_room()], ["약장", fridge_used(basket), fridge_room()]]


func towels_used(basket: Dictionary = {}) -> int:
	return ceili(left("towel") / float(ingredient("towel")["pack"])) + int(basket.get("towel", 0))


func towel_room() -> int:
	return int(book["day"]["towel_room"]) * pieces("hr_towel").size()


func fits(basket: Dictionary) -> bool:
	return super(basket) and towels_used(basket) <= towel_room()


func _good_morning() -> String:
	return "아침이에요. 예약 전화가 %d통 와 있어요." % calls().size()


func _samples() -> String:
	return super().replace("도매상이 새 재료를", "도매상이 새 약을")


func runs_short() -> String:
	return "수건이 모자라요 (%d벌). 사러 가기" % left("towel") if left("towel") < calls().size() + int(book["day"]["walk_ins"]) else ""


func in_fridge() -> String:
	return "수건 %d벌" % left("towel")


# === A DAY LEFT HALFWAY ===
func restore(l: Dictionary) -> void:
	super(l)
	for t in teams:
		if t["phase"] in ["wash_go", "wash"]:
			t["phase"] = "wash"
		elif t["phase"] == "back":
			t["phase"] = "food"
