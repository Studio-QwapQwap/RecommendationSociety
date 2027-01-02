class_name AiReport
## What the AIs' answers did to one business day, counted from what really happened in the shop:
## every guest who leaves is noted once. Kept in GameState.data["ai_day"], so a page loaded again goes on counting.

const ATE := ["happy", "okay", "meh", "sad"]
const LOST := ["stock", "menu", "wait", "price", "other"]


static func fresh() -> Dictionary:
	return {"guests": 0, "heard": 0, "empty": 0, "got": 0, "swayed": 0, "lost": {"stock": 0, "menu": 0, "wait": 0, "price": 0, "other": 0},
		"regulars": 0, "own_regulars": 0, "wants": {}, "ais": {}}


static func today() -> Dictionary:
	return GameState.data.get_or_add("ai_day", fresh())


static func _add(to: Dictionary, key: String, n: int = 1) -> void:
	to[key] = int(to.get(key, 0)) + n


## how: "got" what their AI named, "swayed" to something else, or why they left with nothing (LOST). what: the made-up name they came for.
static func _heard(day: Dictionary, ai: String, what: String, flavor: String, how: String) -> void:
	_add(day, "heard")
	_add(day["ais"], ai)
	var w: Dictionary = day["wants"].get_or_add(what, {"flavor": flavor, "n": 0, "lost": 0})
	_add(w, "n")
	if how in LOST:
		_add(day["lost"], how)
		_add(w, "lost")
	else:
		_add(day, how)


## A party leaves the restaurant, the salon or the gym.
static func team_left(at: Eatery, team: Dictionary, mood: String) -> void:
	if at.practice or team.get("noted", false):
		return
	team["noted"] = true
	var day := today()
	_add(day, "guests")
	if team.get("became_regular", false):
		_add(day, "regulars")
		_add(day, "own_regulars", int(str(team["menu"]).contains("own-")))
	var ask: Dictionary = team.get("ask", {})
	if ask.is_empty():
		return
	var want := at.rival(str(ask.get("rival", "")))
	if want.is_empty():
		_add(day, "empty")
		return
	_heard(day, str(ask["ai_name"]), str(want["name_ko"]), str(want["flavor"]), _how(at, team, mood, want))


static func _how(at: Eatery, team: Dictionary, mood: String, want: Dictionary) -> String:
	if mood in ATE:
		return "got" if team.get("hoped", false) or (want.has("far") and str(team["menu"]).begins_with("far")) else "swayed"
	if mood == "waited":
		return "wait"
	if mood == "sold_out":
		return "stock"
	if int(team.get("refused", 0)) == 0 and mood != "left": # never got as far as ordering
		return "other"
	if want.has("far"):
		return "menu"
	var ours: Array = at.kept()["menu"].filter(func(d): return at.matches(d, want))
	if ours.is_empty():
		return "menu"
	return "other" if at.on_offer().any(func(d): return at.matches(d, want)) else "stock"


## A shopper leaves the electronics shop. wanted: the product their AI named, {} when it named nothing we deal in.
static func shopper_left(ev: Dictionary, mood: String) -> void:
	if ev.get("noted", false):
		return
	ev["noted"] = true
	var day := today()
	_add(day, "guests")
	if ev.get("became_regular", false):
		_add(day, "regulars")
		_add(day, "own_regulars", int(not ev.get("was_ai", false)))
	if not ev.has("ai_name"):
		return
	var wanted := GameState.find_item(str(ev.get("ai_item", "")))
	if wanted.is_empty():
		_add(day, "empty")
		return
	var how := "got" if str(ev["item_id"]) == str(wanted["id"]) else "swayed"
	if not mood in ATE:
		how = {"waited": "wait", "sold_out": "stock"}.get(mood, "stock" if ev.get("ai_sold_out", false) else "price")
	_heard(day, str(ev["ai_name"]), GameState.short_name(wanted), "", how)


static func lost(r: Dictionary) -> int:
	return LOST.reduce(func(sum, k): return sum + int(r["lost"].get(k, 0)), 0)


## [name, {"flavor", "n", "lost"}] most asked for first.
static func wants(r: Dictionary) -> Array:
	var out: Array = r["wants"].keys().map(func(k): return [k, r["wants"][k]])
	out.sort_custom(func(a, b): return int(a[1]["n"]) > int(b[1]["n"]) if int(a[1]["n"]) != int(b[1]["n"]) else int(a[1]["lost"]) > int(b[1]["lost"]))
	return out


static func unit() -> String:
	return "팀" if Diner.on() and not Diner.here.sector in ["hair", "gym"] else "명"


static func why_lost(r: Dictionary) -> String:
	var words := {"stock": "다 떨어져서" if Diner.on() else "재고가 없어서", "menu": "그 메뉴가 없어서", "wait": "오래 기다려서", "price": "값이 맞지 않아서", "other": "자리가 없거나 마음이 바뀌어서"}
	return ", ".join(LOST.filter(func(k): return int(r["lost"].get(k, 0)) > 0).map(func(k): return "%s %d%s" % [words[k], int(r["lost"][k]), unit()]))


## One thing to do about it, from today's counts alone.
static func advice(r: Dictionary) -> String:
	if int(r["heard"]) == 0:
		return "오늘은 AI가 말한 이름을 찾는 손님이 없었어요."
	var missed := wants(r).filter(func(w): return int(w[1]["lost"]) > 0)
	missed.sort_custom(func(a, b): return int(a[1]["lost"]) > int(b[1]["lost"]))
	var what := "" if missed.is_empty() else (str(missed[0][1]["flavor"]) if str(missed[0][1]["flavor"]) != "" else str(missed[0][0]))
	if int(r["lost"]["menu"]) > 0:
		return "찾는 메뉴가 없어 그냥 간 손님이 있어요. 메뉴에 넣어 볼까요? 가장 많이 놓친 것: %s" % what
	if int(r["lost"]["stock"]) > 0:
		return "'%s'을(를) 찾은 손님을 놓쳤어요. 내일은 넉넉히 준비해 두세요.".replace("을(를)", _object(what)) % what
	if int(r["lost"]["wait"]) > 0:
		return "기다리다 간 손님이 있어요. 미리 준비하거나 일손을 늘려 보세요."
	if int(r["swayed"]) >= int(r["got"]):
		return "AI가 말한 것과 다른 것을 고르고도 그냥 가지 않은 손님이 많았어요. 우리 가게만의 메뉴도 통해요!" if Diner.on() else "AI가 말한 것 말고 다른 상품을 고른 손님이 많았어요."
	return "AI 말을 듣고 온 손님이 대부분 찾던 것을 만났어요!"


static func _object(word: String) -> String:
	var c := word.unicode_at(word.length() - 1)
	return "을" if c >= 0xAC00 and c <= 0xD7A3 and (c - 0xAC00) % 28 != 0 else "를"
