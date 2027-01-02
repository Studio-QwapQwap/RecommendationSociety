extends Node
class_name Eatery
## The restaurant: guests sit down, order, wait for what the kitchen really makes, eat, pay and leave a dirty table.
## Rules and live state only; DinerWorld shows them. Numbers come from data/diner_chicken.json, answers of the AIs
## from data/genrank_chicken.json. What lasts longer than a day is kept in GameState.data["diner"].
## This is the chicken shop, and also what every kind of restaurant shares: Cafe extends it. Whoever is not a
## restaurant asks Diner.here, the one that is running.

var order_first := false # guests order at the counter and look for a seat afterwards

signal team_came(team: Dictionary)
signal must_choose(team: Dictionary) # their AI's favourite is not on our menu: the shopkeeper suggests something
signal delivered(goods: Array) # [[ingredient id, how many]]

const SECTOR := "chicken"
const CROWD := 12 # teams a day from which a cook is a great help
const CREDIT := 300000 # what the wholesaler lets a short shop owe

var here: Eatery:
	get:
		return of(str(GameState.data["sector_id"])) if on() else get_node("/root/Diner")
var sector := SECTOR
var role := "cook" # who can be hired for the kitchen
## What a dish is put together from: its field, and the list in the book to choose from.
var made_of := [["coat", "coats"], ["sauce", "sauces"], ["topping", "toppings"]]
var always := ["chicken", "kit"] # in every dish
var first_try := {"coat": "crispy", "sauce": "none", "topping": "none"} # on the test table before anything is chosen
var food_word := "치킨"
var axis_words := {"crisp": "바삭한", "spicy": "매콤한", "sweet": "달콤한", "savory": "짭짤한"}
## What the office says about this kind of kitchen.
var words := {
	"keeps": "닭은 이틀, 소스는 이레가 지나면 버려야 합니다.", "axes": {"crisp": "바삭함", "spicy": "매콤함", "sweet": "달콤함", "savory": "짭짤함"}, "sold": "지금까지 %d마리",
	"lab": "튀김옷, 소스, 토핑을 골라 한 마리 튀겨 보세요. 동네 사람 셋이 맛을 봐 줍니다.", "try": "한 마리 튀겨서 맛보이기", "pick": "AI가 추천한 치킨집",
	"role": "주방 직원 (만수)", "does": "튀김옷부터 소스까지 맡아 음식 내는 곳에 올려 둡니다. 주문, 서빙, 계산은 사장님이 합니다. 하루 손님이 열두 팀을 넘으면 큰 도움이 됩니다.",
}
## The kitchen along the back wall, in floor tiles. The bar is the counter between cook and guests: the pass and the till
## stand in it, and the gate is its only opening. {} = this kind of restaurant has no walled-off kitchen yet.
var plan := {
	"kitchen": Rect2i(0, 0, 14, 4), "bar": Rect2i(0, 4, 12, 1), "gate": Rect2i(12, 4, 2, 1), "side": Rect2i(14, 0, 1, 5), "pc": Rect2i(12, 0, 2, 1),
	"floor": "red_oak", "till": "prop_till_chicken",
}
var book: Dictionary = {}
var real: Dictionary = {}

# The day in progress
var teams: Array = [] # inside the shop
var coming: Array = [] # still to come today
var tables := {} # table id -> {"team": id or "", "dirty": bool}
var fryers := {} # fryer id -> [{"menu", "t"}]
var plates: Array = [] # on the pass: {"menu", "cooked", "t"}
var sides_done := {} # fried side dishes waiting for their chicken: id -> how many
var me := {"hands": {}, "work": {}}
var cook := {"hands": {}, "work": {}}
var seconds := 0.0
var tally := {}


func _ready() -> void:
	book = Catalog._read("diner_chicken.json")
	real = Catalog._read("genrank_chicken.json")


## The restaurant of this kind, null for a shop.
func of(kind: String) -> Eatery:
	var place: String = {"chicken": "Diner", "coffee": "Cafe", "bakery": "Bakery", "pizza": "Pizza", "burger": "Burger", "tteok": "Tteok", "hair": "Hair", "gym": "Gym"}.get(kind, "")
	return get_node("/root/" + place) if place != "" else null


## The piece that what was ordered goes into.
var store := "kit_fridge"


## Texts of the shared screens, for a shop that sells no food.
func reword(text: String) -> String:
	return text


func on() -> bool:
	return GameState.data.has("diner")


func kept() -> Dictionary:
	return GameState.data["diner"]


# === A NEW RESTAURANT ===
## head_office: the made-up chain to sign with, "" for a shop of one's own. draw: the seed its offer was made with, see chains().
func start(shop_name: String, use_test_data: bool, head_office: String = "", draw: int = 0) -> void:
	arriving = {}
	var rng := RandomNumberGenerator.new()
	rng.seed = draw if draw != 0 else (hash(shop_name) if use_test_data else randi())
	var owners := _owners(rng)
	var names := _townspeople()
	var ais: Array = GenRankData.share_out_ais(names.size(), rng)
	var people: Array = []
	for i in range(names.size()):
		var c := GameState._new_citizen(i, names[i], ais[i], 20000)
		if c["archetype"] == "regular" and i < GameState.CITIZEN_NAMES.size():
			c["shop_trust"] = 0.55 # a neighbour, soon a regular
		people.append(c)
	var pantry := {}
	for id in book["start"]["pantry"]:
		pantry[id] = [[1, int(book["start"]["pantry"][id])]]
	GameState.data = {
		"sector_id": sector, "shop_name": shop_name, "startup_type": "independent", "use_test_data": use_test_data,
		"seed": int(rng.seed), "stage": 1, "day": 1, "trend_locked_day": 1, "week_cursor": 0,
		"active_edition_week": "", "active_methodology": "", "methodology_notice": "",
		"cash": int(book["start"]["cash"]), "reputation": 3.0, "ai_visibility_meter": 0, "beloved_meter": 18, "city_diversity": 55,
		"weather": "sunny", "delivery_boxes": [], "staff": [], "reserved_orders": 0, "items": [], "citizens": people, "receipts": [],
		"layout": {
			"cols": GameState.FLOOR_COLS, "rows": GameState.FLOOR_ROWS, "floor_theme": plan.get("floor", "warm_oak"), "unlocked_themes": ["warm_oak", plan.get("floor", "warm_oak")],
			"objects": _first_pieces(), "plan": plan.get("drawn", 2),
		},
		"diner": {
			"menu": book["menu"].duplicate(true), "pantry": pantry, "owners": owners, "evening": false, "made": 0,
		},
	}
	GameState.data["snapshot"] = _snapshot()
	GameState._apply_historical_week(0)
	if head_office != "":
		_sign_with(head_office)


## Which made-up place stands for which real brand: drawn once, kept for the whole game.
func _owners(rng: RandomNumberGenerator) -> Array:
	var owners: Array = book["rivals"].map(func(r): return r["id"])
	for i in range(owners.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var t = owners[i]
		owners[i] = owners[j]
		owners[j] = t
	return owners


## The three brands the AIs name most stand for places whose taste the first ingredients can already make. A place that is
## not in this town at all ("far") keeps the last brand to itself.
func _early_owners(rng: RandomNumberGenerator) -> Array:
	var first: Array = []
	var later: Array = []
	for r in book["rivals"]:
		if not r.has("far"):
			(first if int(r["from_day"]) == 1 else later).append(r["id"])
	_shuffle(first, rng)
	while first.size() > 3:
		later.append(first.pop_back())
	_shuffle(later, rng)
	return first + later + book["rivals"].filter(func(r): return r.has("far")).map(func(r): return r["id"])


func _shuffle(list: Array, rng: RandomNumberGenerator) -> void:
	for i in range(list.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var t = list[i]
		list[i] = list[j]
		list[j] = t


func _townspeople() -> Array:
	return GameState.CITIZEN_NAMES + GameState.NEW_CITIZENS[2].map(func(p): return p[0])


func _first_pieces() -> Array:
	return [
		_piece("fridge-1", "kit_fridge", 0, 0), _piece("prep-1", "kit_prep", 2, 0), _piece("fryer-1", "kit_fryer", 6, 0),
		_piece("pass-1", "kit_pass", 10, 4), _piece("counter-main", "counter", 4, 4),
		_piece("table-1", "table_set", 17, 2), _piece("table-2", "table_set", 24, 2),
		_piece("table-3", "table_set", 17, 6), _piece("table-4", "table_set", 24, 6),
	]


# === SETTING UP: the first pieces come in boxes and the player puts them down ===
## A meal for the shopkeeper next door before the first day. Nothing that happens in it counts.
var practice := false
var arriving := {} # bought but not yet seen coming in: ingredient id -> how many
var before_practice := {}


## Packs up everything but the till. Only a kind of restaurant with words for it in its book does this.
func begin_setup() -> void:
	if not book.has("setup"):
		return
	var there := func(o): return o["def_id"] == "counter" or o["kind"] == "decor"
	var objs: Array = GameState.data["layout"]["objects"]
	var rest: Array = objs.filter(func(o): return not there.call(o))
	var boxes: Array = []
	for id in book["setup"]["put"]: # one of each that the practice meal needs, then everything else
		var first: Dictionary = rest.filter(func(o): return o["def_id"] == id)[0]
		boxes.append(first)
		rest.erase(first)
	kept()["setup"] = {"boxes": boxes + rest, "practiced": false, "pc": false}
	GameState.data["layout"]["objects"] = objs.filter(there)
	GameState.save_game()
	next_box()
	GameState.toast_emitted.emit("개업 선물이 도착했어요! 상자를 풀어 가게를 차려 보세요.")


## "put", "practice", "pc", "door", or "" once the shop has opened for the first time.
func setup_step() -> String:
	if GameState.data.is_empty() or not kept().has("setup"):
		return ""
	var s: Dictionary = kept()["setup"]
	if not s["practiced"] and not pieces(book["setup"]["put"].keys()[-1]).is_empty():
		return "practice"
	return "put" if not s["boxes"].is_empty() else ("pc" if not s["pc"] else "door")


func setup_words() -> String:
	var step := setup_step()
	if step != "put":
		return book["setup"][step]
	var id: String = kept()["setup"]["boxes"][0]["def_id"]
	if not kept()["setup"]["practiced"]:
		return book["setup"]["put"][id]
	var n: int = kept()["setup"]["boxes"].filter(func(o): return o["def_id"] == id).size()
	return str(book["setup"]["more"].get(id, "남은 상자도 풀어요.")).replace("{n}", str(n))


## Takes the next piece in hand.
func next_box() -> void:
	if setup_step() == "put":
		GameState.set_build_mode("place", str(kept()["setup"]["boxes"][0]["def_id"]))
	else:
		GameState.set_build_mode("none")


func unpacking() -> bool:
	return Diner.on() and setup_step() == "put" and GameState.build_mode == "place" and GameState.build_place_def_id == kept()["setup"]["boxes"][0]["def_id"]


## A good place for the piece in hand, (-1, -1) if there is none.
func good_spot() -> Vector2i:
	var o: Dictionary = kept()["setup"]["boxes"][0]
	for s in [[int(o["tx"]), int(o["ty"])]] + spots.get(o["def_id"], []):
		if GameState.placement_error(o["def_id"], s[0], s[1], 0) == "":
			return Vector2i(s[0], s[1])
	for y in range(GameState.floor_rows()):
		for x in range(GameState.FLOOR_COLS):
			if GameState.placement_error(o["def_id"], x, y, 0) == "":
				return Vector2i(x, y)
	return Vector2i(-1, -1)


## The place has been checked already.
func unpack(tx: int, ty: int, rot: int) -> void:
	var o: Dictionary = kept()["setup"]["boxes"].pop_front()
	o.merge({"tx": tx, "ty": ty, "rot": rot}, true)
	GameState.data["layout"]["objects"].append(o)
	GameState.save_game()
	SoundFx.play_shelf_stock()
	if setup_step() == "practice":
		start_practice()
	else:
		next_box()


func skip_setup() -> void:
	if practice:
		end_practice()
	if setup_step() == "":
		return
	while not kept()["setup"]["boxes"].is_empty():
		var at := good_spot()
		var o: Dictionary = kept()["setup"]["boxes"].pop_front()
		if at.x < 0:
			continue
		o.merge({"tx": at.x, "ty": at.y, "rot": 0}, true)
		GameState.data["layout"]["objects"].append(o)
	kept().erase("setup")
	GameState.set_build_mode("none")
	GameState.save_game()


## Whether the door may open now. Says what is missing if not.
func may_open() -> bool:
	match setup_step():
		"put":
			GameState.toast_emitted.emit("아직 놓을 시설이 있어요. 상자부터 풀어 주세요.")
			next_box()
			return false
		"practice":
			start_practice()
			return false
	kept().erase("setup")
	return true


func start_practice() -> void:
	before_practice = GameState.data.duplicate(true)
	practice = true
	GameState.data["staff"] = [] # nobody else does the work
	for x in [["cit-next-door", "neighbour"], ["cit-across", "second"]]:
		if book["setup"].has(x[1]):
			var who: Dictionary = GameState._new_citizen(4, str(book["setup"][x[1]]["name"]), GenRankData.AI_SURFACES[0], 20000)
			who["id"] = x[0]
			GameState.data["citizens"].append(who)
	GameState.open_business_day()


func _practice_guest() -> Array:
	return [{"id": "t-practice", "at": 0.5, "citizen_id": "cit-next-door", "citizen_name": book["setup"]["neighbour"]["name"], "archetype": "regular", "kind": "eat", "friend": "",
		"hello": book["setup"]["neighbour"]["hello"], "first": true, "ask": {}, "phase": "come", "table": "", "wait": 0.0, "t": 0.0, "menu": "", "drink": "", "hoped": false, "refused": 0}]


## Everything is as it was before the meal, except that it has been practised.
func end_practice() -> void:
	practice = false
	GameState.is_open = false
	GameState.data = before_practice
	before_practice = {}
	kept()["setup"]["practiced"] = true
	teams = []
	coming = []
	plates = []
	fryers = {}
	tables = {}
	me = {"hands": {}, "work": {}}
	cook = {"hands": {}, "work": {}}
	GameState.live_logs = []
	GameState.save_game()
	next_box()
	GameState.toast_emitted.emit(book["setup"]["neighbour"]["done"])


## Where things go when nobody has chosen a place: the spots to try first, by kind of piece.
var spots := {
	"kit_fridge": [[0, 0], [1, 0]], "kit_prep": [[2, 0], [4, 0]], "kit_fryer": [[6, 0], [8, 0], [10, 0]], "kit_pass": [[10, 4], [8, 4]], "counter": [[4, 4]],
	"table_set": [[17, 2], [24, 2], [17, 6], [24, 6], [30, 2], [30, 6], [11, 7], [5, 7]],
}


## Saves from before the kitchen had walls: everything moves to its new place, and what no longer fits is paid back.
func fit_layout() -> void:
	var layout: Dictionary = GameState.data["layout"]
	if plan.is_empty() or int(layout.get("plan", 1)) >= int(plan.get("drawn", 2)):
		return
	layout["plan"] = plan.get("drawn", 2)
	if layout["floor_theme"] == "warm_oak":
		layout["floor_theme"] = plan["floor"]
	if not layout["unlocked_themes"].has(plan["floor"]):
		layout["unlocked_themes"].append(plan["floor"])
	var old: Array = layout["objects"]
	layout["objects"] = []
	for o in old:
		var tries: Array = spots.get(o["def_id"], [[int(o["tx"]), int(o["ty"])]]).duplicate()
		for y in range(GameState.floor_rows()):
			for x in range(GameState.FLOOR_COLS - 1, -1, -1): # from the far side, so that nothing lands in front of the door
				tries.append([x, y])
		var found := false
		for s in tries:
			if GameState.placement_error(str(o["def_id"]), s[0], s[1], int(o["rot"])) == "":
				o["tx"] = s[0]
				o["ty"] = s[1]
				layout["objects"].append(o)
				found = true
				break
		if not found:
			GameState.data["cash"] = int(GameState.data["cash"]) + int(FurnitureCatalog.find(str(o["def_id"])).get("cost", 0))


## "" when this piece may stand on these tiles of the restaurant.
func spot_error(def_id: String, rect: Rect2i) -> String:
	if plan.is_empty():
		return ""
	if on_bar(def_id):
		return "" if plan["bar"].encloses(rect) else reword("%s: 주방 앞 긴 카운터 위에 놓아 주세요.") % FurnitureCatalog.find(def_id)["name_ko"]
	if FurnitureCatalog.find(def_id)["kind"] == "kitchen":
		if not plan["kitchen"].encloses(rect):
			return reword("주방 시설은 주방 안에 놓아 주세요.")
		if plan.has("back") and not plan["back"].encloses(rect):
			return "벽에 붙은 작업대 위에 놓아 주세요."
		return "발주 PC가 있는 자리입니다." if plan["pc"].intersects(rect) else ""
	if ["kitchen", "bar", "gate", "side"].any(func(k): return plan[k].intersects(rect)):
		return reword("주방에는 놓을 수 없어요. 홀에 놓아 주세요.")
	return ""


## What stands in the long counter itself, between the kitchen and the guests.
func on_bar(def_id: String) -> bool:
	return def_id in plan.get("on_bar", ["kit_pass", "counter"])


## Tiles nobody can walk on although no furniture stands there.
func built_in() -> Array:
	return [] if plan.is_empty() else [plan["bar"], plan["side"], plan["pc"]]


func _piece(id: String, def_id: String, tx: int, ty: int) -> Dictionary:
	return {"id": id, "def_id": def_id, "kind": FurnitureCatalog.find(def_id)["kind"], "tx": tx, "ty": ty, "rot": 0}


func pieces(def_id: String) -> Array:
	return GameState.data["layout"]["objects"].filter(func(o): return o["def_id"] == def_id)


# === THE HEAD OFFICE (only for a shop that signed with a chain) ===
## Its food and its prices, its lorry in the morning, its share of the takings. Every number is provisional.
func _sign_with(id: String) -> void:
	var rules: Dictionary = book["franchise"]
	GameState.data["startup_type"] = "franchise"
	var menu: Array = rules["menus"][id].duplicate(true)
	for d in menu:
		d["price"] = fair_price(d)
	kept().merge({"hq": {"id": id, "load": 1, "event": true, "warned": false, "lorry_day": 1}, "menu": menu}, true)
	hq()["wage_share"] = wage_share(hq_rank())
	GameState.data["cash"] = int(GameState.data["cash"]) - joining_fee(hq_rank())
	var lent := lent_days(hq_rank())
	if lent > 0:
		GameState.data["staff"].append({"id": "staff-" + role, "name": MarketRules.STAFF[role]["name"], "role": role, "lent_until": lent})
	GameState.data["layout"]["objects"].append(_piece("table-5", "table_set", 30, 2)) # a chain fits its shops out for more guests
	for d in menu:
		for part in parts(d):
			if not kept()["pantry"].has(part):
				kept()["pantry"][part] = [[1, 10]]
	for part in kept()["pantry"].keys():
		if ingredient(part).get("price", 0) == 0 and not menu.any(func(d): return parts(d).has(part)):
			kept()["pantry"].erase(part)


## A well-known chain fills the shop from the first day, so it lends a cook for that long, at its own cost.
func lent_days(place: int) -> int:
	return int(book["franchise"]["lent_cook"][place - 1]) if place > 0 else 0


## The part of a cook's pay a well-known chain goes on paying for as long as the contract runs: its name brings more
## guests than one pair of hands can serve. Settled at signing, whatever the AIs say later.
func wage_share(place: int) -> float:
	return float(book["franchise"]["wage_share"][place - 1]) if place > 0 else 0.0


## What somebody costs this shop a day, and to hire. Whoever the chain helps to pay needs no hiring fee either.
func wage_of(who: String) -> int:
	return roundi(int(MarketRules.STAFF[who]["wage"]) * (1.0 - (float(hq().get("wage_share", 0.0)) if who == role else 0.0)))


func fee_of(who: String) -> int:
	return 0 if who == role and float(hq().get("wage_share", 0.0)) > 0.0 else int(MarketRules.STAFF[who]["fee"])


## The last day the head office's cook works here, 0 when the shop has none on loan.
func lent_until() -> int:
	for s in GameState.data["staff"]:
		if s.has("lent_until"):
			return int(s["lent_until"])
	return 0


## The better known the chain, the more it asks for its name.
func joining_fee(place: int) -> int:
	var fees: Array = book["franchise"]["fees"]
	return int(fees[place - 1] if place > 0 else fees[-1])


## What each chain offers a new shop, the best known in the first week first: [{id, place, fee}, ...]
func chains(draw: int, use_test_data: bool) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = draw
	var before := GameState.data
	GameState.data = {"use_test_data": use_test_data, "diner": {"owners": _owners(rng)}}
	var first: Array = _snapshot()["entries"]
	GameState.data = before
	var out: Array = first.map(func(e): return {"id": e["entity_id"], "place": int(e["rank"]), "fee": joining_fee(int(e["rank"])), "lent": lent_days(int(e["rank"])), "share": wage_share(int(e["rank"]))})
	for r in book["rivals"]:
		if not out.any(func(o): return o["id"] == r["id"]):
			out.append({"id": r["id"], "place": 0, "fee": joining_fee(0), "lent": lent_days(0), "share": 0.0})
	return out


## {} for a shop of one's own.
func hq() -> Dictionary:
	return kept().get("hq", {}) if on() else {}


func hq_name() -> String:
	return rival(hq()["id"])["name_ko"]


## Place of our chain in this week's answers, 0 when no AI named it.
func hq_rank() -> int:
	for e in ranking():
		if e["entity_id"] == hq()["id"]:
			return int(e["rank"])
	return 0


func signature(d: Dictionary) -> bool:
	return not hq().is_empty() and d["id"] == kept()["menu"][0]["id"]


## Every few days somebody from the head office looks at how the shop works.
func inspection_on(day: int) -> bool:
	return not hq().is_empty() and day % int(book["franchise"]["inspection"]["every"]) == 0


## The chain sells its best known dish cheaper for a day, and each shop may stay out of it.
func event_on(day: int) -> bool:
	return not hq().is_empty() and day % int(book["franchise"]["event"]["every"]) == 0


func event_now() -> bool:
	return event_on(int(GameState.data["day"])) and hq()["event"]


## [[what is looked at, fine so far, how it stands], ...]
func inspection() -> Array:
	var want: Dictionary = book["franchise"]["inspection"]
	var sad: int = tally.get("scores", []).filter(func(n): return n < 40).size()
	return [
		["버린 닭과 태운 닭", int(tally.get("burnt", 0)) + int(tally.get("dark", 0)) <= int(want["tossed"]), "%d마리" % (int(tally.get("burnt", 0)) + int(tally.get("dark", 0)))],
		["기다리다 나간 손님", int(tally.get("left", 0)) == 0, "%d팀" % int(tally.get("left", 0))],
		["실망한 손님", sad <= int(want["sad"]), "%d팀" % sad],
	]


func royalty_rate() -> float:
	return 0.0 if hq().is_empty() else float(book["franchise"]["royalty_warned" if hq()["warned"] else "royalty"])


## What the chain's name brings through the door today, on top of what the shop itself earned.
func hq_teams() -> int:
	var rules: Dictionary = book["franchise"]
	var place := hq_rank()
	var n := int(rules["name_teams"]) + int(rules["rank_teams"][place - 1] if place > 0 else rules["unranked_teams"])
	if event_on(int(GameState.data["day"])):
		n += int(rules["event"]["teams" if hq()["event"] else "skip_teams"])
	return n


## What the lorry brings tomorrow: the head office looks at what was sold last, the shop only says a little more or less.
func lorry() -> Dictionary:
	var past: Array = GameState.data["receipts"]
	var likely := teams_today() + 2 if past.is_empty() else mini(teams_today() + 2, int(past[-1]["sold_count"]) + 3 + (int(book["franchise"]["event"]["teams"]) if event_now() else 0))
	return _packs_for(ceili(likely * float(book["franchise"]["loads"][int(hq()["load"])][1])))


func _unload() -> void:
	var day := int(GameState.data["day"])
	if hq().is_empty() or int(hq()["lorry_day"]) >= day:
		return
	var load := lorry()
	kept()["evening"] = true # at the usual price
	GameState.data["cash"] = int(GameState.data["cash"]) - basket_cost(load)
	kept()["evening"] = false
	_put_away(load)
	hq()["lorry_day"] = day


# === WHAT THE AIS SAY (real answers, brands swapped for the neighbourhood's made-up shops) ===
## [[rival id or "", place], ...] of one AI in one week, best first. Empty in weeks without an answer.
func answer(week: String, ai: String, question: String = "") -> Array:
	var picks: Array = []
	if GameState.data["use_test_data"]: # an invented ranking that turns by one every week
		var turn := 0
		for i in range(real["weeks"].size()):
			turn = i if real["weeks"][i]["week_start"] == week else turn
		for i in range(5):
			picks.append([real["groups"][(i + turn + question.length()) % real["groups"].size()][0], i + 1])
	else:
		picks = _said(question).get(week, {}).get(ai, [])
	var out: Array = []
	for p in picks:
		var who := ""
		for g in range(real["groups"].size()):
			if real["groups"][g].has(p[0]):
				who = str(kept()["owners"][g])
		out.append([who, int(p[1])])
	return out


## A newer file with more weeks at its end.
func renew(fresh: Dictionary) -> void:
	real = fresh


func _said(_question: String) -> Dictionary:
	return real["answers"]


func rival(id: String) -> Dictionary:
	for r in book["rivals"]:
		if r["id"] == id:
			return r
	return {}


## Which place a guest who asked an AI wants to eat like: {} did not ask, {"rival": ""} heard nothing useful.
func asked_ai(cit: Dictionary) -> Dictionary:
	var share := {"ai_devotee": 1.0, "trend_chaser": 0.7}.get(cit["archetype"], 0.2) as float
	if GameState._daily_roll("asks", str(cit["id"])) >= share:
		return {}
	var out := {"ai_name": cit["preferred_ai_name"], "rival": "", "place": 0}
	pick_from(out, answer(str(GameState.data["active_edition_week"]), str(cit["preferred_ai"])), cit)
	return out


## The guest settles on one of the first five places their AI named.
func pick_from(out: Dictionary, listed: Array, cit: Dictionary) -> void:
	var said: Array = [] # a place an AI names twice counts once, as in the source's own weekly shares
	for p in listed:
		if p[0] == "" or not said.any(func(s): return s[0] == p[0]):
			said.append(p)
	var roll := GameState._daily_roll("which", str(cit["id"]))
	if book.get("always_picks", false): # a short list is shared out in full
		roll *= range(mini(said.size(), 5)).reduce(func(sum, k): return sum + float(book["pick_chance"][k]), 0.0)
	var i := 0
	while i < said.size(): # those on a shared place split the chances of the places they take up
		var tied := said.filter(func(s): return s[1] == said[i][1])
		var chance := 0.0
		for k in range(i, mini(i + tied.size(), 5)):
			chance += float(book["pick_chance"][k])
		if roll < chance:
			var pick: Array = tied[mini(int(roll / chance * tied.size()), tied.size() - 1)]
			out["rival"] = pick[0]
			out["place"] = pick[1]
			return
		roll -= chance
		i += tied.size()


## The week's standing of the six made-up places, worked out like the electronics shop's.
func _snapshot(question: String = "") -> Dictionary:
	var weeks: Array = []
	var before := {}
	var major := ""
	for w in real["weeks"]:
		var score := {}
		var firsts := {}
		var named := {}
		for ai in w["weights"]:
			var seen := {}
			for p in answer(str(w["week_start"]), ai, question):
				if p[0] == "" or seen.has(p[0]):
					continue
				seen[p[0]] = true
				score[p[0]] = float(score.get(p[0], 0.0)) + float(w["weights"][ai]) / float(p[1])
				named[p[0]] = int(named.get(p[0], 0)) + 1
				firsts[p[0]] = int(firsts.get(p[0], 0)) + (1 if p[1] == 1 else 0)
		var order := score.keys()
		order.sort_custom(func(a, b): return score[a] > score[b])
		var ver := str(w["methodology_version"])
		var broke := major != "" and major != ver.get_slice(".", 0)
		major = ver.get_slice(".", 0)
		var entries: Array = []
		for i in range(order.size()):
			var id: String = order[i]
			entries.append({"entity_id": id, "rank": i + 1, "score": score[id], "firsts": firsts[id], "named": named[id],
				"ai_visibility": score[id] / score[order[0]],
				"trend_momentum": 0.0 if before.is_empty() or broke else clampf((score[id] - float(before.get(id, 0.0))) / maxf(float(before.get(id, 0.0)), 0.1), -1.0, 1.0)})
		before = score
		weeks.append({"week_start": w["week_start"], "methodology_version": "v" + ver, "is_major_break": broke, "entries": entries})
	return {"source_key": "", "status": "TEST" if GameState.data["use_test_data"] else "MEASURED", "attribution": "GenRank.com",
		"week_start": weeks[0]["week_start"], "methodology_version": weeks[0]["methodology_version"], "entries": weeks[0]["entries"], "history_weeks": weeks}


func ranking_for(_question: String) -> Array:
	return ranking()


## Short name of one of the questions, for a button.
func question_name(_question: String) -> String:
	return ""


## Whether a dish is the kind a made-up place is known for.
func matches(d: Dictionary, r: Dictionary) -> bool:
	return d["sauce"] == r["sauce"] or (signature(d) and r["id"] == hq()["id"])


## How a guest asks for what their AI told them about.
func asks_for(team: Dictionary) -> String:
	var r := rival(team["ask"]["rival"])
	return "%s에서 %s의 %s 맛을 추천하던데, 여기도 비슷한 거 있어요?" % [team["ask"]["ai_name"], r["name_ko"], r["flavor"]]


func ranking() -> Array:
	return GameState.data["snapshot"]["history_weeks"][int(GameState.data["week_cursor"])]["entries"]


# === FOOD ===
func _find(list: Array, id: String) -> Dictionary:
	for x in list:
		if x["id"] == id:
			return x
	return {}


## A dish on the board, or "a+b": one bird in one batter, half of it like a and half like b.
func dish(id: String) -> Dictionary:
	if not id.contains("+"):
		return _find(kept()["menu"], id)
	var a := _find(kept()["menu"], id.get_slice("+", 0))
	var b := _find(kept()["menu"], id.get_slice("+", 1))
	return a.merged({"id": id, "halves": [a, b], "name_ko": "%s 반 %s 반" % [a["name_ko"], b["name_ko"]],
		"price": roundi((int(a["price"]) + int(b["price"])) / 2.0 / 500.0) * 500 + int(book["orders"]["half"]["price"])}, true)


## For buttons, where two names of a half and half do not fit.
func short_name(menu_id: String) -> String:
	return "반반 치킨" if menu_id.contains("+") else str(dish(menu_id)["name_ko"])


## A special dish is a certain batter, sauce and topping together, whatever name it has on the board. {} for any other.
func special(d: Dictionary) -> Dictionary:
	for s in book.get("specials", []):
		if made_of.all(func(m): return s[m[0]] == d.get(m[0], "none")):
			return s
	return {}


## Two things that do not go together: {"words"} or {}.
func odd(d: Dictionary) -> Dictionary:
	for pair in book.get("odd", {}).get("pairs", []):
		if pair.keys().all(func(k): return k == "words" or pair[k] == d.get(k, "")):
			return pair
	return {}


func has_effect(menu_id: String, effect: String) -> bool:
	var d := dish(menu_id)
	return d.get("halves", [d]).any(func(x): return special(x).get("effect", "") == effect)


func ingredient(id: String) -> Dictionary:
	return _find(book["ingredients"], id)


func coat(id: String) -> Dictionary:
	return _find(book["coats"], id)


func sauce(id: String) -> Dictionary:
	return _find(book["sauces"], id)


## {"crisp": 0..3, "spicy", "sweet", "savory"}
func taste(d: Dictionary) -> Dictionary:
	var out := {}
	for axis in book["axes"]:
		out[axis] = clampi(made_of.reduce(func(sum, m): return sum + int(_find(book[m[1]], d.get(m[0], "none"))["taste"].get(axis, 0)), 0), 0, 3)
	return out


func parts(d: Dictionary) -> Array:
	var out := always.duplicate()
	for one in d.get("halves", [d]):
		for m in made_of:
			var id := str(_find(book[m[1]], one.get(m[0], "none"))["uses"])
			if id != "" and not out.has(id):
				out.append(id)
	return out


## How much of an ingredient goes into one dish.
func amount(_d: Dictionary, _id: String) -> int:
	return 1


func food_cost(d: Dictionary) -> int:
	return parts(d).reduce(func(sum, id): return sum + int(ingredient(id)["cost"]) * amount(d, id), 0)


## The same at what this shop pays.
func own_cost(d: Dictionary) -> int:
	return parts(d).reduce(func(sum, id): return sum + cost_of(id) * amount(d, id), 0)


## What is missing to make this right now.
func missing_for(d: Dictionary) -> Array:
	return parts(d).filter(func(id): return left(id) < amount(d, id))


## What people expect such a dish to cost.
func fair_price(d: Dictionary) -> int:
	return roundi(food_cost(d) * 2.6 / 1000.0) * 1000


## 0 to 100: how well the dish itself suits this kind of guest.
func suits(archetype: String, d: Dictionary) -> int:
	if d.has("halves"):
		return roundi((suits(archetype, d["halves"][0]) + suits(archetype, d["halves"][1])) / 2.0)
	var like: Dictionary = book["types"][archetype]["like"]
	var t := taste(d)
	var off := 0
	for axis in like:
		off += absi(int(like[axis]) - int(t[axis]))
	var known := special(d)
	var more := 0
	if not known.is_empty():
		more = int(book["special_score"]["fans" if archetype in known["fans"] else "others"])
	elif not odd(d).is_empty():
		more = int(book["odd"]["score"])
	return clampi(100 - 10 * off + more, 0, 100)


## What an ingredient costs this shop.
func cost_of(id: String) -> int:
	return roundi(int(ingredient(id)["cost"]) * (1.0 if hq().is_empty() else float(book["franchise"]["supply"])))


## What a guest pays for a dish today.
func price_now(d: Dictionary) -> int:
	if d.has("halves"):
		return int(d["price"])
	return roundi(int(d["price"]) * (1.0 - float(book["franchise"]["event"]["off"])) / 100.0) * 100 if signature(d) and event_now() else int(d["price"])


func left(id: String) -> int:
	return kept()["pantry"].get(id, []).reduce(func(sum, b): return sum + int(b[1]), 0)


func _use(id: String) -> void:
	var batches: Array = kept()["pantry"].get(id, [])
	if batches.is_empty():
		return
	batches[0][1] = int(batches[0][1]) - 1
	if int(batches[0][1]) <= 0:
		batches.pop_front()
	tally["cost"] = int(tally.get("cost", 0)) + cost_of(id)


## Ordered portions nobody has started on yet.
func to_start(menu_id: String = "") -> int:
	var n := 0
	for id in _ordered():
		if menu_id in ["", id]:
			n += maxi(0, waiting_for(id) - under_way(id))
	return n


## Every dish somebody is waiting for, half and half included.
func _ordered() -> Array:
	var out: Array = kept()["menu"].map(func(m): return m["id"])
	for t in teams:
		if str(t["menu"]).contains("+") and not out.has(t["menu"]):
			out.append(t["menu"])
	return out


func waiting_for(menu_id: String) -> int:
	return teams.filter(func(t): return t["phase"] == "food" and t["menu"] == menu_id).size()


func under_way(menu_id: String) -> int:
	var n := plates.filter(func(p): return p["menu"] == menu_id).size()
	for f in fryers.values():
		n += f.filter(func(x): return x["menu"] == menu_id).size() # a side dish in the oil has no menu
	for who in [me, cook]:
		n += 1 if who["hands"].get("menu", "") == menu_id else 0
	return n


## Portions that can still be promised, given what the open orders will use up.
func can_make(d: Dictionary) -> bool:
	for id in parts(d):
		var spoken := 0
		for key in _ordered():
			if parts(dish(key)).has(id):
				spoken += to_start(key)
				if id.begins_with("sauce_") or id.begins_with("top_"): # these go on last
					spoken += under_way(key) - plates.filter(func(p): return p["menu"] == key).size() - [me, cook].filter(func(w): return w["hands"].get("kind", "") == "plate" and w["hands"]["menu"] == key).size()
		if left(id) <= spoken:
			return false
	return true


func on_offer() -> Array:
	return kept()["menu"].filter(can_make)


## The shop has just opened: fewer guests, more patience, slower oil and half the rent.
func first_days() -> bool:
	return int(GameState.data["day"]) <= int(book["first_days"]["days"])


func fry_times() -> Dictionary:
	return book["fry"].merged({"brown": book["first_days"]["brown"], "burnt": book["first_days"]["burnt"]}, true) if first_days() else book["fry"]


func patience(what: String) -> float:
	return float(book["wait"][what]) * (float(book["first_days"]["patience"]) if first_days() else 1.0)


func cook_state(t: float) -> String:
	var f := fry_times()
	return "raw" if t < f["ready"] else ("good" if t <= f["brown"] else ("brown" if t <= f["burnt"] else "burnt"))


# === THE DAY ===
func open_day() -> void:
	_unload()
	seconds = 0.0
	teams = []
	plates = []
	sides_done = {}
	tables = {}
	fryers = {}
	me = {"hands": {}, "work": {}}
	cook = {"hands": {}, "work": {}}
	tally = {"visitors": 0, "sold": 0, "revenue": 0, "cost": 0, "scores": [], "ai": 0, "line": 0, "left": 0, "none": 0, "burnt": 0}
	for o in pieces("table_set"):
		tables[o["id"]] = {"team": "", "dirty": false}
	for o in pieces("kit_fryer"):
		fryers[o["id"]] = []
	coming = _practice_guest() if practice else _guests()


func teams_today() -> int:
	var n := 8.0 + (float(GameState.data["reputation"]) - 3.0) * 4.0 + GameState.regular_count() * 0.5
	n += minf(3.0, (pieces("table_set").size() - 4) * 1.0) - (1.0 if GameState.data.get("bad_word", false) else 0.0)
	n -= float(book["first_days"]["fewer_teams"]) if first_days() else 0.0
	n += hq_teams() if not hq().is_empty() else 0
	n += int(book["effects"]["photo"]["teams"]) if int(kept().get("photo_day", 0)) == int(GameState.data["day"]) else 0
	return clampi(roundi(n), 5, GameState.data["citizens"].size() - 1)


func _guests() -> Array:
	var people: Array = GameState.data["citizens"].duplicate()
	var wish := {}
	for c in people: # who heard our chain's name from an AI wants to come here
		wish[c["id"]] = GameState._visit_wish(c) + (float(book["franchise"]["seeker_wish"]) if not hq().is_empty() and asked_ai(c).get("rival", "") == hq()["id"] else 0.0)
	people.sort_custom(func(a, b): return wish[a["id"]] > wish[b["id"]])
	var n := teams_today()
	var out: Array = []
	var last := float(book["day"]["last_call"])
	for k in range(n):
		var c: Dictionary = people[k]
		var at := 3.0 + (last - 3.0) * float(k) / maxf(1.0, n - 1.0)
		if k > 0 and k < n - 1:
			at += (GameState._daily_roll("when", str(c["id"])) - 0.5) * 14.0
		out.append({
			"id": "t-%d-%d" % [int(GameState.data["day"]), k], "at": at,
			"citizen_id": c["id"], "citizen_name": c["name"], "archetype": c["archetype"], "kind": "eat",
			"friend": "" if GameState._daily_roll("alone", str(c["id"])) < 0.4 else str(people[(n + k) % people.size()]["id"]) if n + k < people.size() else "",
			"hello": greeting(c), "first": c.get("memory", {}).is_empty(), "ask": asked_ai(c), "phase": "come", "table": "", "wait": 0.0, "t": 0.0,
			"menu": "", "drink": "", "hoped": false, "refused": 0,
		})
	out.sort_custom(func(a, b): return a["at"] < b["at"])
	return out


## Who comes along: neighbours who have no visit of their own today, then people from further away.
func _with_company(out: Array) -> Array:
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
		if str(t["hello"]).ends_with(" 자리 있나요?") and not order_first:
			t["hello"] = "여기 %s 자리 있나요?" % ["한 명", "두 명", "세 명", "네 명"][t["people"].size() - 1]
	return out


func greeting(c: Dictionary) -> String:
	var memory: Dictionary = c.get("memory", {})
	if memory.is_empty() and not hq().is_empty() and asked_ai(c).get("rival", "") == hq()["id"]:
		return "AI가 %s 추천하던데, 여기네요!" % hq_name()
	if memory.is_empty():
		return GameState.first_words(c)
	match str(memory["mood"]):
		"happy":
			return "지난번 %s, 또 생각나서 왔어요!" % memory["name"]
		"sad":
			return "지난번엔 좀 아쉬웠어요."
		"waited":
			return "오늘은 오래 안 기다리겠죠?"
	if order_first:
		return ["여기서 주문하면 되죠?", "냄새가 길까지 나던데요!", "뭐가 맛있어요?"][int(GameState._daily_roll("hello", str(c["id"])) * 2.99)]
	return "여기 %s 자리 있나요?" % ("두 명" if GameState._daily_roll("alone", str(c["id"])) >= 0.4 else "한 명")


func tick(delta: float) -> void:
	var d := delta * float(GameState.sim_speed)
	seconds += d
	var day: Dictionary = book["day"]
	GameState.clock_hour = minf(float(day["close_hour"]), float(day["open_hour"]) + seconds / float(day["open_seconds"]) * (float(day["close_hour"]) - float(day["open_hour"])))
	while not coming.is_empty() and float(coming[0]["at"]) <= seconds:
		var team: Dictionary = coming.pop_front()
		teams.append(team)
		tally["visitors"] += 1
		SoundFx.play_doorbell()
		team_came.emit(team)
	_tick_kitchen(d)
	for who in [me, cook]:
		if who["hands"].get("kind", "") == "plate":
			who["hands"]["t"] += d
		if not who["work"].is_empty():
			who["work"]["left"] -= d
			if who["work"]["left"] <= 0.0:
				var task: Dictionary = who["work"]
				who["work"] = {}
				_finish(who, task)
	for team in teams.duplicate():
		_tick_team(team, d)
	if practice:
		for team in teams: # nobody loses patience with a beginner
			team["wait"] = 0.0
			if team["phase"] == "line":
				team["t"] = 0.0
		if teams.is_empty() and coming.is_empty() and me["work"].is_empty() and not tables.values().any(func(t): return t["dirty"]):
			end_practice()
		else:
			GameState.tell_later(delta)
		return
	if seconds >= float(day["open_seconds"]) and teams.is_empty():
		GameState.close_business_day()
		return
	GameState.tell_later(delta)


func _tick_kitchen(d: float) -> void:
	for f in fryers.values():
		for x in f.duplicate():
			if x.has("side"): # its basket comes up by itself
				x["t"] += d
				if x["t"] >= float(ingredient(x["side"])["fry"]):
					f.erase(x)
					sides_done[x["side"]] = int(sides_done.get(x["side"], 0)) + 1
					SoundFx.play_ready()
				continue
			var before := cook_state(x["t"])
			x["t"] += d
			if cook_state(x["t"]) != before:
				SoundFx.play_ready() if before == "raw" else SoundFx.play_too_long()
	for p in plates:
		p["t"] += d


func _tick_team(team: Dictionary, d: float) -> void:
	match str(team["phase"]):
		"line":
			team["t"] += d
			var free := free_table()
			if free != "":
				_seat(team, free)
			elif team["t"] > float(book["line"]["patience"]) * (float(book["first_days"]["patience"]) if first_days() else 1.0):
				tally["line"] += 1
				_go(team, "waited", "자리가 안 나네요. 다음에 올게요.")
		"order", "food":
			team["wait"] += d
			if team["wait"] > patience("leave"):
				tally["left"] += 1
				_go(team, "waited", "너무 오래 걸리네요...")
		"eat":
			team["t"] -= d
			if team["t"] <= 0.0:
				team["phase"] = "pay"
				team["at_counter"] = false
				tables[team["table"]] = {"team": "", "dirty": true}


func free_table() -> String:
	for id in tables:
		if tables[id]["team"] == "" and not tables[id]["dirty"]:
			return id
	return ""


## Everybody who came together, the one who orders first.
func party(team: Dictionary) -> Array:
	return team.get("people", [team["citizen_id"]] + ([team["friend"]] if str(team["friend"]) != "" else []))


## The guests are through the door.
func at_door(team: Dictionary) -> void:
	if team["phase"] != "come":
		return
	var free := free_table()
	if free != "" and not teams.any(func(t): return t["phase"] == "line"):
		_seat(team, free)
	elif teams.filter(func(t): return t["phase"] == "line").size() < int(book["line"]["room"]):
		team["phase"] = "line"
		team["t"] = 0.0
	else:
		tally["line"] += 1
		_go(team, "", "꽉 찼네요. 다음에 올게요.")


func _seat(team: Dictionary, table: String) -> void:
	team["phase"] = "seat"
	team["table"] = table
	tables[table]["team"] = team["id"]


func sat_down(team: Dictionary) -> void:
	if team["phase"] == "seat":
		team["phase"] = "order"
		team["wait"] = 0.0


func reached_counter(team: Dictionary) -> void:
	team["at_counter"] = true


func gone(team: Dictionary) -> void:
	teams.erase(team)


func _go(team: Dictionary, mood: String, words: String) -> void:
	if team["table"] != "" and tables.has(team["table"]) and tables[team["table"]]["team"] == team["id"]:
		tables[team["table"]]["team"] = ""
	team["phase"] = "leave"
	team["words"] = words
	team["mood"] = mood
	if mood != "":
		_remember(team, mood)
	if words != "":
		GameState._push_log("%s: \"%s\"" % [team["citizen_name"], words])
	AiReport.team_left(self, team, mood)


func last_call() -> void:
	coming = []
	seconds = maxf(seconds, float(book["day"]["open_seconds"]))
	for team in teams.duplicate():
		if team["phase"] in ["come", "line"]:
			_go(team, "", "벌써 닫는군요.")
	if teams.is_empty():
		GameState.close_business_day()
		return
	GameState.toast_emitted.emit("마감 준비! 안에 있는 %d팀까지만 받고 문을 닫아요." % teams.size())


# === WORK ===
## Everything that can be done right now by somebody with these hands, most pressing first.
## {"id", "at": furniture id (or "counter"), "label", "seconds"}
func tasks(who: Dictionary) -> Array:
	if not GameState.is_open or not who["work"].is_empty():
		return []
	var out: Array = []
	var h: Dictionary = who["hands"]
	var need: Dictionary = book["seconds"]
	match str(h.get("kind", "")):
		"coated":
			for id in fryers:
				if fryers[id].size() < fryer_room():
					out.append(_task("fry", id, "튀김기에 넣기", need["fry"]))
			out.append(_task("toss", pieces("kit_prep")[0]["id"], "버리기", need["toss"]))
		"fried":
			var d := dish(h["menu"])
			var words := "접시에 담기" if d["sauce"] == "none" else "%s 묻혀 담기" % sauce(d["sauce"])["name_ko"]
			var secs: float = need["plain"] if d["sauce"] == "none" else need["sauce"]
			if d.has("halves"):
				words = "반반으로 담기"
				secs = float(need["sauce"]) + float(book["orders"]["half"]["seconds"])
			var spoiled: bool = cook_state(h["cooked"]) in ["burnt", "raw"]
			for o in pieces("kit_pass"):
				out.append(_task("sauce", o["id"], words, secs))
			var bin := _task("toss", pieces("kit_prep")[0]["id"], "버리기", need["toss"])
			if spoiled or waiting_for(h["menu"]) == 0:
				out.push_front(bin)
			else:
				out.append(bin)
		"plate":
			for t in _by_wait("food").filter(func(t): return t["menu"] == h["menu"] and side_ready(t)):
				out.append(_task("serve", t["table"], "%s 내기" % short_name(h["menu"]), float(need["serve"]) + float(book["orders"]["each_seconds"]) * extras(t).size(), t["id"]))
			if plates.size() < pass_room():
				for o in pieces("kit_pass"):
					out.append(_task("shelve", o["id"], "접시 내려놓기", 0.3))
			if waiting_for(h["menu"]) == 0:
				out.append(_task("toss", pieces("kit_prep")[0]["id"], "버리기", need["toss"]))
		_:
			for id in fryers:
				for x in fryers[id]:
					if not x.has("side") and cook_state(x["t"]) != "raw" and not _taken("lift", id, who):
						out.append(_task("lift", id, "닭 건지기 (%s)" % {"good": "딱 좋아요", "brown": "조금 탔어요", "burnt": "탔어요"}[cook_state(x["t"])], need["lift"]))
						break
			for p in plates:
				var ts := _by_wait("food").filter(func(t): return t["menu"] == p["menu"] and side_ready(t))
				if not ts.is_empty():
					out.append(_task("take", pieces("kit_pass")[0]["id"], "%s 들기" % short_name(p["menu"]), 0.2))
					break
			for t in _by_wait("order"):
				out.append(_task("order", t["table"], "주문 받기", need["order"], t["id"]))
			for t in teams:
				if t["phase"] == "pay" and t.get("at_counter", false):
					out.append(_task("pay", "counter", "%s님 계산하기" % t["citizen_name"], need["pay"], t["id"]))
					break
			for id in tables:
				if tables[id]["dirty"]:
					out.append(_task("clear", id, "식탁 치우기", need["clear"]))
			var side := side_to_fry()
			if side != "" and oil_free() > 0 and not _taken("side", "", who):
				for id in fryers:
					if fryers[id].size() < fryer_room():
						out.append(_task("side", id, "%s 튀기기" % ingredient(side)["name_ko"], need["side"]))
						break
			if to_start() > 0 and oil_free() > 0 and not _taken("coat", "", who):
				out.append(_task("coat", pieces("kit_prep")[0]["id"], "%s 튀김옷 입히기" % short_name(next_dish()), need["coat"]))
			for id in fryers: # too early, but nobody stops you
				if not fryers[id].is_empty() and fryers[id].any(func(x): return not x.has("side")) and fryers[id].all(func(x): return x.has("side") or cook_state(x["t"]) == "raw"):
					out.append(_task("lift", id, "닭 건지기 (덜 익었어요)", need["lift"]))
			# Somebody waiting at the door makes an empty table urgent
			if teams.any(func(t): return t["phase"] == "line"):
				var clears := out.filter(func(t): return t["id"] == "clear")
				out = clears + out.filter(func(t): return t["id"] != "clear")
	return out


func _task(id: String, at: String, label: String, secs: float, team: String = "") -> Dictionary:
	return {"id": id, "at": at, "label": label, "seconds": secs, "team": team}


func _taken(id: String, at: String, who: Dictionary) -> bool:
	var other := me if is_same(who, cook) else cook
	return other["work"].get("id", "") == id and at in ["", other["work"]["at"]]


## The cook's share of tasks(): the kitchen, and never a bird that is not done.
func cook_tasks() -> Array:
	return tasks(cook).filter(func(t): return t["id"] in ["fry", "sauce", "coat", "side", "toss"] or (t["id"] == "lift" and not t["label"].contains("덜 익")))


func food_art(menu_id: String) -> Texture2D:
	return dish_art(dish(menu_id))


func dish_art(d: Dictionary) -> Texture2D:
	return PixelArt.get_dish_texture(d.get("halves", [d]).map(func(x): return [x.get("coat", "thin"), x.get("sauce", "none"), x.get("topping", "none")]))


# === WHAT COMES WITH THE CHICKEN ===
## The side dish and the drinks of a team, by ingredient.
func extras(team: Dictionary) -> Array:
	return ([team["side"]] if team.get("side", "") != "" else []) + team.get("drinks", [])


## Everything somebody can order besides chicken: "side", "drink" or "alcohol".
func things(kind: String) -> Array:
	return book["ingredients"].filter(func(x): return x.get("kind", "") == kind and (kind != "alcohol" or book["alcohol"]["on"]))


func _is_fried(id: String) -> bool:
	return id != "" and float(ingredient(id).get("fry", 0)) > 0.0


## The chicken waits for the fried side dish, so that everything goes out on one tray.
func side_ready(team: Dictionary) -> bool:
	return not _is_fried(str(team.get("side", ""))) or int(sides_done.get(team["side"], 0)) > 0


## The fried side dish of the longest waiting team that is neither done nor in the oil.
func side_to_fry() -> String:
	var spare := sides_done.duplicate()
	for f in fryers.values():
		for x in f:
			if x.has("side"):
				spare[x["side"]] = int(spare.get(x["side"], 0)) + 1
	for t in _by_wait("food"):
		var id := str(t.get("side", ""))
		if _is_fried(id):
			if int(spare.get(id, 0)) <= 0:
				return id
			spare[id] -= 1
	return ""


## One of these, by how often people want it, among those still in stock.
func _pick_extra(kind: String, roll: float) -> String:
	var list := things(kind).filter(func(x): return left(x["id"]) > 0)
	var sum: float = list.reduce(func(n, x): return n + float(x["weight"]), 0.0)
	for x in list:
		roll -= float(x["weight"]) / sum
		if roll <= 0.0:
			return x["id"]
	return "" if list.is_empty() else str(list[-1]["id"])


func bill(team: Dictionary) -> int:
	return price_now(dish(team["menu"])) + extras(team).reduce(func(sum, id): return sum + int(ingredient(id)["price"]), 0)


## Places in the oil nobody is on the way to. A bird battered without one would leave its cook with full hands.
func oil_free() -> int:
	var n := fryers.size() * fryer_room()
	for f in fryers.values():
		n -= f.size()
	return n - [me, cook].filter(func(w): return w["hands"].get("kind", "") == "coated" or w["work"].get("id", "") == "coat").size()


func fryer_room() -> int:
	return 2


func pass_room() -> int:
	return 3 * pieces("kit_pass").size()


func _by_wait(phase: String) -> Array:
	var out := teams.filter(func(t): return t["phase"] == phase)
	out.sort_custom(func(a, b): return a["wait"] > b["wait"])
	return out


## The dish of the longest waiting order nobody has started on.
func next_dish() -> String:
	var spare := {}
	for t in _by_wait("food"):
		if not spare.has(t["menu"]):
			spare[t["menu"]] = under_way(t["menu"])
		if spare[t["menu"]] <= 0:
			return t["menu"]
		spare[t["menu"]] -= 1
	return ""


func begin(who: Dictionary, task: Dictionary) -> void:
	# The room may have changed while they walked over
	var now := tasks(who).filter(func(t): return t["id"] == task["id"] and t["at"] == task["at"])
	if now.is_empty():
		return
	if not now.any(func(t): return t["team"] == task["team"]): # whoever this was for has left, and the next one is there
		task = now[0]
	who["work"] = task.merged({"left": float(task["seconds"]), "total": float(task["seconds"])})
	if task["id"] == "fry":
		SoundFx.play_sizzle()
	elif task["id"] == "coat":
		SoundFx.play_box_pickup()


func _team(id: String) -> Dictionary:
	return _find(teams, id)


func _finish(who: Dictionary, task: Dictionary) -> void:
	var h: Dictionary = who["hands"]
	match str(task["id"]):
		"order":
			var team := _team(task["team"])
			if team.get("phase", "") == "order":
				_take_order(team)
		"coat":
			var id := next_dish()
			if id != "":
				for part in always + [coat(dish(id)["coat"])["uses"]]:
					_use(part)
				who["hands"] = {"kind": "coated", "menu": id}
				SoundFx.play_shelf_stock()
		"fry":
			if fryers[task["at"]].size() < fryer_room():
				fryers[task["at"]].append({"menu": h["menu"], "t": 0.0})
				who["hands"] = {}
		"side":
			var id := side_to_fry()
			if id != "" and fryers[task["at"]].size() < fryer_room():
				fryers[task["at"]].append({"side": id, "menu": "", "t": 0.0})
				SoundFx.play_sizzle()
		"lift":
			var f: Array = fryers[task["at"]]
			var birds := f.filter(func(x): return not x.has("side"))
			if not birds.is_empty():
				birds.sort_custom(func(a, b): return a["t"] > b["t"])
				var x: Dictionary = birds[0]
				f.erase(x)
				who["hands"] = {"kind": "fried", "menu": x["menu"], "cooked": x["t"]}
				SoundFx.play_box_pickup()
		"sauce":
			var d := dish(h["menu"])
			for part in parts(d):
				if not part in always and part != coat(d["coat"])["uses"]:
					_use(part)
			var plate := {"menu": h["menu"], "cooked": h["cooked"], "t": 0.0}
			# The cook leaves it on the pass; the shopkeeper can walk on with it
			if is_same(who, cook):
				plates.append(plate)
				who["hands"] = {}
			else:
				who["hands"] = plate.merged({"kind": "plate"})
			SoundFx.play_shelf_stock()
		"take":
			for p in plates:
				if teams.any(func(t): return t["phase"] == "food" and t["menu"] == p["menu"] and side_ready(t)):
					plates.erase(p)
					who["hands"] = p.merged({"kind": "plate"})
					SoundFx.play_box_pickup()
					break
		"shelve":
			plates.append({"menu": h["menu"], "cooked": h["cooked"], "t": h["t"]})
			who["hands"] = {}
		"serve":
			var team := _team(task["team"])
			if team.get("phase", "") == "food" and team["menu"] == h["menu"] and side_ready(team):
				if _is_fried(str(team.get("side", ""))):
					sides_done[team["side"]] -= 1
				_serve(team, h)
				who["hands"] = {}
		"pay":
			var team := _team(task["team"])
			if team.get("phase", "") == "pay":
				_pay(team)
		"clear":
			if tables.has(task["at"]):
				tables[task["at"]]["dirty"] = false
				SoundFx.play_click()
		"toss":
			who["hands"] = {}
			tally["burnt"] += 1
			GameState._push_log("닭 한 마리를 버렸어요.")


# === GUESTS DECIDE ===
func _take_order(team: Dictionary) -> void:
	var offer := on_offer()
	if offer.is_empty():
		tally["none"] += 1
		_go(team, "sold_out", "재료가 떨어졌다고요? 아쉽네요.")
		return
	var want := rival(str(team["ask"].get("rival", "")))
	if not want.is_empty():
		for d in offer:
			if matches(d, want):
				team["hoped"] = true
				_order(team, d["id"])
				return
		team["phase"] = "choose"
		GameState.modal_paused = true
		must_choose.emit(team)
		return
	offer.sort_custom(func(a, b): return _wish(team, a) > _wish(team, b))
	_order(team, offer[0]["id"])


## Their own taste, the price, and a bit of whim.
func _wish(team: Dictionary, d: Dictionary) -> float:
	return suits(team["archetype"], d) - _price_loss(d) + 12.0 * GameState._daily_roll("whim", str(team["citizen_id"]) + str(d["id"]))


func _price_loss(d: Dictionary) -> float:
	return maxf(0.0, float(price_now(d)) / fair_price(d) - 1.0) * 100.0


## What this kind of guest likes, in their own words.
func likes(archetype: String) -> String:
	var like: Dictionary = book["types"][archetype]["like"]
	var axes: Array = like.keys().filter(func(a): return int(like[a]) >= 2)
	axes.sort_custom(func(a, b): return int(like[a]) > int(like[b]))
	var last: String = axes.pop_back()
	return " ".join(axes.map(func(a): return str(axis_words[a]).trim_suffix("한") + "하고") + [axis_words[last]]) + " 게 좋아요."


## The shopkeeper suggests a dish. True when they take it; the second refusal sends them home.
func suggest(team: Dictionary, menu_id: String) -> bool:
	if menu_id != "" and suits(team["archetype"], dish(menu_id)) - _price_loss(dish(menu_id)) >= 60:
		team["phase"] = "food"
		_order(team, menu_id)
		return true
	team["refused"] += 1
	if menu_id == "" or team["refused"] >= 2:
		tally["none"] += 1
		_go(team, "left" if menu_id != "" else "", "그럼 다음에 올게요.")
	return false


func _order(team: Dictionary, menu_id: String) -> void:
	var who := str(team["citizen_id"])
	var two := str(team["friend"]) != ""
	var habit: Dictionary = book["orders"]["types"][team["archetype"]]
	var roll := func(what: String, at: int = 0) -> float: return GameState._daily_roll("%s%d" % [what, at], who)
	if two and roll.call("half") < float(habit["half"]):
		var others := on_offer().filter(func(d): return d["id"] != menu_id and d["coat"] == dish(menu_id)["coat"])
		others.sort_custom(func(a, b): return _wish(team, a) > _wish(team, b))
		if not others.is_empty() and suits(team["archetype"], others[0]) >= 40 and can_make(dish("%s+%s" % [menu_id, others[0]["id"]])):
			menu_id += "+" + str(others[0]["id"])
	team["menu"] = menu_id
	team["phase"] = "food"
	team["drink"] = ""
	team["side"] = ""
	team["drinks"] = []
	team["missing"] = false
	var more: Dictionary = book["effects"]
	if roll.call("side") < float(habit["side"]) * (1.0 if two else 0.5) + (float(more["share"]["p"]) if two and has_effect(menu_id, "share") else 0.0):
		team["side"] = _pick_extra("side", roll.call("which side"))
		team["missing"] = team["side"] == ""
		if team["side"] != "":
			_use(team["side"])
	var people := party(team)
	for i in range(people.size()):
		var person := GameState.find_citizen(str(people[i]))
		var likes_beer := has_effect(menu_id, "beer")
		var p := roll.call("drink", i) as float
		var kind := ""
		var pub: float = (float(habit["alcohol"]) + (float(more["beer"]["p"]) if likes_beer else 0.0)) if person.get("name", "") in book["alcohol"]["adults"] else 0.0
		if p < pub:
			kind = "alcohol" if book["alcohol"]["on"] else "drink"
		elif has_effect(menu_id, "thirst") or roll.call("soft", i) < float(habit["soft_drink"]):
			kind = "drink"
		if kind == "":
			continue
		var id := "lemonade" if p < pub and kind == "drink" and left("lemonade") > 0 else _pick_extra(kind, roll.call("which drink", i))
		if id == "":
			team["missing"] = true
		else:
			team["drinks"].append(id)
			_use(id)
	team["words"] = _order_words(team)
	GameState._push_log("%s: \"%s\"" % [team["citizen_name"], team["words"]])
	SoundFx.play_barcode_beep()


## "마늘간장 치킨 하나랑 감자튀김, 콜라 두 잔 주세요!"
func _order_words(team: Dictionary) -> String:
	var d := dish(team["menu"])
	var list: Array = []
	if team["side"] != "":
		list.append(ingredient(team["side"])["name_ko"])
	for id in team["drinks"]:
		var name: String = ingredient(id)["name_ko"]
		var n: int = team["drinks"].count(id)
		var line := "%s %s 잔" % [name, ["한", "두", "세", "네"][n - 1]]
		if not list.has(line):
			list.append(line)
	var main: String = d["name_ko"] if d.has("halves") else "%s 하나" % d["name_ko"]
	return main + (" 주세요!" if list.is_empty() else ("에 " if d.has("halves") else "랑 ") + ", ".join(list) + " 주세요!")


## 0 to 100: how well the dish itself suits whoever eats it.
func _liking(team: Dictionary, d: Dictionary) -> float:
	return suits(team["archetype"], d)


## 0 to 100 for the whole visit: taste, frying, warmth, the wait, the price and what their AI promised.
func rate(team: Dictionary, plate: Dictionary) -> int:
	var d := dish(team["menu"])
	var n := _liking(team, d) - _price_loss(d)
	n -= float(plate.get("turn", 0))
	var fry: Dictionary = book["fry"]
	n -= {"raw": fry["raw_loss"], "good": 0, "brown": fry["brown_loss"], "burnt": fry["burnt_loss"]}[cook_state(plate["cooked"])]
	n -= float(book["cold"]["loss"]) if _is_cold(team["menu"], plate) else 0.0
	n -= float(book.get("orders", {}).get("missing_loss", 0)) if team.get("missing", false) else 0.0
	n += float(book["effects"]["share"]["score"]) if str(team["friend"]) != "" and has_effect(team["menu"], "share") else 0.0
	team["late"] = team["wait"] > patience("very_long")
	n -= float(book["wait"]["very_long_loss"]) if team["wait"] > patience("very_long") else (float(book["wait"]["long_loss"]) if team["wait"] > patience("long") else 0.0)
	n -= 10.0 if team["hoped"] else 0.0
	var decor := {}
	for o in GameState.data["layout"]["objects"]:
		if o["kind"] == "decor":
			decor[o["def_id"]] = true
	return clampi(roundi(n + minf(5.0, decor.size() * 1.5)), 0, 100)


func _serve(team: Dictionary, plate: Dictionary) -> void:
	team["phase"] = "eat"
	team["t"] = float(book["seconds"]["eat"])
	team["score"] = rate(team, plate)
	team["cooked"] = plate["cooked"]
	tally["dark"] = int(tally.get("dark", 0)) + int(cook_state(plate["cooked"]) in ["raw", "burnt"])
	team["cold"] = _is_cold(team["menu"], plate)
	SoundFx.play_consult_chime()


func _is_cold(menu_id: String, plate: Dictionary) -> bool:
	return plate["t"] > float(book["cold"]["after"]) and not has_effect(menu_id, "no_cold")


func verdict(team: Dictionary) -> String:
	var n := int(team["score"])
	return "happy" if n >= 80 else ("okay" if n >= 60 else ("meh" if n >= 40 else "sad"))


## What they say about it. A clear fault in the kitchen comes before taste.
func review(team: Dictionary) -> String:
	var state := cook_state(team["cooked"])
	var kind: Dictionary = book["types"][team["archetype"]]
	var bad: bool = team["score"] < 60
	if team.has("tip"):
		return team["tip"]
	if state == "raw":
		return "속이 덜 익은 것 같아요."
	if state == "burnt":
		return "너무 탔는데요..."
	if bad and team["cold"]:
		return "다 식어서 나왔어요."
	if bad and team["wait"] > patience("long"):
		return "맛보다 기다린 게 기억나요."
	if bad and not dish(team["menu"]).has("halves") and not odd(dish(team["menu"])).is_empty():
		return odd(dish(team["menu"]))["words"]
	match verdict(team):
		"happy":
			if team["hoped"] and team["ask"]["rival"] == hq().get("id", ""):
				return "역시 %s! AI 말 듣길 잘했네요." % hq_name()
			return "%s 맛이랑 비슷해요. AI 말 듣길 잘했네요!" % rival(team["ask"]["rival"])["name_ko"] if team["hoped"] else _own_words(kind, "happy", team.get("first", false))
		"okay":
			return "맛있게 먹었어요."
		"meh":
			if team["hoped"] and team["ask"]["rival"] == hq().get("id", ""):
				return "AI가 칭찬한 만큼은 아니네요."
			return "%s만큼은 아니네요." % rival(team["ask"]["rival"])["name_ko"] if team["hoped"] else "음, 그냥 그래요."
	return _own_words(kind, "sad", team.get("first", false)).replace("{경쟁점}", "거기")


## Somebody who has never eaten here cannot say it tastes like always.
func _own_words(kind: Dictionary, mood: String, first: bool) -> String:
	return str(kind.get("first_" + mood, kind[mood]) if first else kind[mood])


func _pay(team: Dictionary) -> void:
	var gain := price_now(dish(team["menu"]))
	if gain < int(dish(team["menu"])["price"]): # the head office carries a part of the day's discount
		var help := roundi((int(dish(team["menu"])["price"]) - gain) * float(book["franchise"]["event"]["support"]))
		tally["support"] = int(tally.get("support", 0)) + help
		gain += help
	for id in extras(team):
		gain += int(ingredient(id)["price"])
		var kind := "sides" if ingredient(id)["kind"] == "side" else "drinks"
		tally[kind] = int(tally.get(kind, 0)) + 1
	GameState.data["cash"] = int(GameState.data["cash"]) + gain
	tally["revenue"] += gain
	tally["sold"] += 1
	tally["scores"].append(int(team["score"]))
	tally["late"] = int(tally.get("late", 0)) + int(team.get("late", false))
	if not str(team["ask"].get("rival", "")) == "":
		tally["ai"] += 1
	var d := dish(team["menu"])
	var counted := {}
	for one in d.get("halves", [d]):
		if not counted.has(one["id"]):
			counted[one["id"]] = true
			one["sold"] = int(one.get("sold", 0)) + 1
	if verdict(team) == "happy" and has_effect(team["menu"], "photo") and int(kept().get("photo_day", 0)) != int(GameState.data["day"]) + 1:
		kept()["photo_day"] = int(GameState.data["day"]) + 1
	_maybe_tip(team)
	var by_ai := str(team["ask"].get("rival", "")) != ""
	var story := ""
	if team["hoped"]:
		story = {"happy": "helped", "okay": "helped", "sad": "misfit", "meh": "misfit"}[verdict(team)]
	elif verdict(team) == "happy" or (by_ai and verdict(team) == "okay"): # what they came for was not here, and they liked this
		story = "found"
	GameState._keep_story(team["hoped"], (str(d["id"]).contains("own-") or not hq().is_empty()) and verdict(team) == "happy", story, team, str(d["name_ko"]))
	SoundFx.play_coin()
	GameState.sale_completed.emit(gain)
	_go(team, verdict(team), "")
	team["paid"] = true
	GameState._push_log("%s: \"%s\" (+₩%s)" % [team["citizen_name"], review(team), GameState.format_won(gain)])


## Once a day somebody who enjoyed their meal has an idea for a dish nobody here has found yet.
func _maybe_tip(team: Dictionary) -> void:
	if tally.has("tip") or not hq().is_empty() or int(team["score"]) < 60 or team.get("became_regular", false):
		return
	var known: Dictionary = kept().get_or_add("book", {})
	var hints: Array = kept().get_or_add("hints", [])
	for s in book["specials"]:
		if int(s["from_day"]) <= int(GameState.data["day"]) and not known.has(s["id"]) and not hints.has(s["id"]):
			tally["tip"] = s["id"]
			hints.append(s["id"])
			team["tip"] = s["hint"]
			GameState.toast_emitted.emit(reword("손님 이야기에서 새 메뉴 힌트를 얻었어요! 메뉴 도감에 적어 뒀어요."))
			return


const TRUST := {"happy": 0.20, "okay": 0.08, "meh": -0.02, "sad": -0.15, "waited": -0.12, "sold_out": -0.08, "left": -0.03}

func _remember(team: Dictionary, mood: String) -> void:
	var cit := GameState.find_citizen(str(team["citizen_id"]))
	cit["memory"] = {"day": int(GameState.data["day"]), "mood": mood, "item_id": team["menu"], "name": dish(team["menu"]).get("name_ko", food_word), "bought": ""}
	cit["visits"] = int(cit.get("visits", 0)) + 1
	cit["shop_trust"] = clampf(float(cit["shop_trust"]) + float(TRUST[mood]) + (float(book["effects"]["trust"]["trust"]) if mood == "happy" and has_effect(team["menu"], "trust") else 0.0), 0.0, 1.0)
	if mood in ["sad", "waited"]:
		GameState.data["grumbles"] = int(GameState.data.get("grumbles", 0)) + 1
	if not cit["is_regular"] and float(cit["shop_trust"]) >= MarketRules.REGULAR_FROM:
		cit["is_regular"] = true
		team["became_regular"] = true
		GameState.data.get_or_add("new_regulars", []).append(cit["name"])
	elif cit["is_regular"] and float(cit["shop_trust"]) < MarketRules.REGULAR_LOST:
		cit["is_regular"] = false


# === CLOSING, AND THE ORDER FOR TOMORROW ===
func costs() -> Dictionary:
	var wages := 0
	for s in GameState.data["staff"]:
		wages += 0 if s.has("lent_until") else wage_of(s["role"])
	return {"rent": roundi(int(book["start"]["rent"]) * (float(book["first_days"]["rent"]) if first_days() else 1.0)), "care": int(book["start"]["care"]), "wages": wages}


func close_day() -> Dictionary:
	var c := costs()
	var day := int(GameState.data["day"])
	var news: Array = []
	var royalty := _settle_with_hq(day, news)
	var fixed: int = c["rent"] + c["care"] + c["wages"] + royalty
	GameState.data["cash"] = int(GameState.data["cash"]) - fixed
	for nm in GameState.data.get("new_regulars", []):
		news.append("%s님이 단골이 됐어요!" % nm)
	for id in kept()["pantry"]: # past its date: out it goes
		var lost := 0
		var keep: Array = []
		for b in kept()["pantry"][id]:
			if day - int(b[0]) + 1 >= int(ingredient(id)["keep"]):
				lost += int(b[1])
			else:
				keep.append(b)
		kept()["pantry"][id] = keep
		if lost > 0:
			tally["cost"] += lost * cost_of(id)
			news.append("기한이 지난 %s %d개를 버렸어요." % [ingredient(id)["name_ko"], lost])
	var scores: Array = tally["scores"]
	var mean: float = scores.reduce(func(a, b): return a + b, 0.0) / maxf(1.0, scores.size())
	if not scores.is_empty():
		GameState.data["reputation"] = clampf(float(GameState.data["reputation"]) + clampf((mean - 58.0) / 120.0, 0.0 if first_days() else -0.2, 0.2), 1.0, 5.0)
	GameState.data["bad_word"] = int(GameState.data.get("grumbles", 0)) >= maxi(MarketRules.BAD_WORD_FROM, roundi(tally["visitors"] * 0.2)) and not first_days()
	if GameState.data["bad_word"]:
		news.append("실망한 손님 이야기가 퍼졌어요. 내일은 한 팀이 덜 와요.")
	if day == int(book["first_days"]["days"]):
		news.append("개업 할인이 끝나서 내일부터 임대료를 다 내요. 손님도 더 많이 와요.")
	GameState.data["grumbles"] = 0
	GameState.data["new_regulars"] = []
	_talk_of_help(day, news)
	GameState._settle_rent(news)
	kept()["evening"] = true
	var profit: int = tally["revenue"] - tally["cost"] - fixed
	var receipt := {
		"day": day, "edition_week": GameState.data["active_edition_week"], "visitors": tally["visitors"], "sold_count": tally["sold"],
		"gross_revenue": tally["revenue"], "goods_cost": tally["cost"], "rent_cost": c["rent"], "staff_cost": c["care"] + c["wages"],
		"net_profit": profit, "ending_cash": int(GameState.data["cash"]), "mean_score": roundi(mean), "news": news,
		"lost_to_line": tally["line"], "lost_to_wait": tally["left"], "lost_to_menu": tally["none"], "tossed": tally["burnt"], "ai_sales": tally["ai"],
		"ai_report": AiReport.today(), "late": int(tally.get("late", 0)), "royalty_cost": royalty, "support": int(tally.get("support", 0)), "sides": int(tally.get("sides", 0)), "drinks": int(tally.get("drinks", 0)),
	}
	GameState.data["receipts"].append(receipt)
	return receipt


## The chain's share, and how the inspection went. News for tomorrow is added.
func _settle_with_hq(day: int, news: Array) -> int:
	if hq().is_empty():
		return 0
	var royalty := roundi(tally["revenue"] * royalty_rate())
	if inspection_on(day):
		var failed := inspection().filter(func(i): return not i[1])
		hq()["warned"] = failed.size() >= 2
		if failed.is_empty():
			royalty = 0
			GameState.data["reputation"] = minf(5.0, float(GameState.data["reputation"]) + float(book["franchise"]["inspection"]["reputation"]))
			news.append("본사 점검을 모두 통과했어요! 오늘 로열티는 받지 않는대요.")
		elif failed.size() == 1:
			news.append("본사 점검: %s만 아쉬웠어요. 로열티는 그대로예요." % failed[0][0])
		else:
			news.append("본사 점검에서 경고를 받았어요. 다음 점검까지 로열티가 %d%%예요." % roundi(royalty_rate() * 100))
	if inspection_on(day + 1):
		news.append("내일은 본사에서 점검을 나와요.")
	if event_on(day + 1):
		hq()["event"] = true
		news.append("내일은 본사 행사 날이에요. 참여할지는 본사 소식에서 정해요.")
	return royalty


## Says when a hand in the kitchen would have been worth its pay, and when the borrowed one goes home.
func _talk_of_help(day: int, news: Array) -> void:
	var job: Dictionary = MarketRules.STAFF[role]
	var wage := wage_of(role)
	var pay := "하루 ₩%s" % GameState.format_won(wage)
	kept()["help"] = false
	if lent_until() > 0:
		if day >= lent_until():
			GameState.data["staff"] = GameState.data["staff"].filter(func(s): return not s.has("lent_until"))
			# With this many guests one pair of hands is not enough; with fewer the shopkeeper should see for themself first
			kept()["help"] = tally["visitors"] >= CROWD
			news.push_front("본사가 보내 준 %s 지원은 오늘까지예요. %s (%s%s)" % [job["title"],
				"오늘 손님이 %d팀이라 혼자서는 벅차요. 사무실 '직원 채용'에서 계속 함께하세요." % tally["visitors"] if kept()["help"] else "내일은 혼자 해 보고, 벅차면 사무실 '직원 채용'에서 고용하세요.",
				pay, ", 나머지는 본사가 내요" if wage < int(job["wage"]) else ""])
		return
	if GameState.has_staff(role):
		return
	var lost: int = tally["line"] + tally["left"]
	var past: Array = GameState.data["receipts"]
	var late := int(tally.get("late", 0))
	if past.is_empty() or not _too_much(lost, late, tally["revenue"] - tally["cost"], tally["sold"], wage):
		return
	var y: Dictionary = past[-1] # one crowded day is no reason to hire: it has to happen two days running
	if _too_much(int(y["lost_to_line"]) + int(y["lost_to_wait"]), int(y.get("late", 0)), int(y["gross_revenue"]) - int(y["goods_cost"]), int(y["sold_count"]), wage):
		kept()["help"] = true
		news.push_front("이틀째 일손이 모자라요. 오늘은 %s. 사무실 '직원 채용'에서 도와줄 사람을 구할 수 있어요. (%s, %s)" % ["%d팀을 놓쳤어요" % lost if lost > 0 else "%d팀이 너무 오래 기다렸어요" % late, job["title"], pay])


## Guests turned away are worth more than the pay, or a quarter of those who stayed waited far too long.
func _too_much(lost: int, late: int, earned: int, sold: int, wage: int) -> bool:
	return _missed(lost, earned, sold) > wage or (late >= 3 and late * 4 >= sold)


## What the teams that were turned away would have left in the till.
func _missed(lost: int, earned: int, sold: int) -> int:
	return lost * (earned / sold if sold > 0 else 12000)


func receipt_lines(r: Dictionary) -> Array:
	var out := [
		"손님 %d팀 방문 → %d팀 식사" % [r["visitors"], r["sold_count"]],
		"맛 평가: %s" % ("없음" if int(r["sold_count"]) == 0 else ("★".repeat(clampi(roundi(r["mean_score"] / 20.0), 1, 5)))),
	]
	if int(r.get("sides", 0)) + int(r.get("drinks", 0)) > 0:
		out.append("함께 나간 것: 곁들임 %d개, 음료 %d잔" % [r["sides"], r["drinks"]])
	for pair in [["lost_to_line", "자리가 없어 돌아간 손님: %d팀"], ["lost_to_wait", "음식을 기다리다 나간 손님: %d팀"], ["lost_to_menu", "맞는 메뉴가 없어 나간 손님: %d팀"], ["tossed", words.get("tossed", "버린 닭: %d마리")]]:
		if int(r[pair[0]]) > 0:
			out.append(pair[1] % int(r[pair[0]]))
	out.append_array([
		"매출: +₩%s%s" % [GameState.format_won(int(r["gross_revenue"])), " (행사 지원금 ₩%s 포함)" % GameState.format_won(int(r["support"])) if int(r.get("support", 0)) > 0 else ""],
		"쓰거나 버린 재료: -₩%s" % GameState.format_won(int(r["goods_cost"])),
		("임대료(개업 할인) + 관리비 + 급여: -₩%s" if int(r["day"]) <= int(book["first_days"]["days"]) else "임대료 + 관리비 + 급여: -₩%s") % GameState.format_won(int(r["rent_cost"]) + int(r["staff_cost"])),
		"오늘 순이익: %s₩%s" % ["+" if int(r["net_profit"]) >= 0 else "-", GameState.format_won(absi(int(r["net_profit"])))],
		"마감 잔액: ₩%s" % GameState.format_won(int(r["ending_cash"])),
	])
	if not hq().is_empty():
		out.insert(out.size() - 2, "본사 로열티: %s" % ("없음 (점검 통과)" if int(r["royalty_cost"]) == 0 and int(r["gross_revenue"]) > 0 else "-₩%s" % GameState.format_won(int(r["royalty_cost"]))))
	return out


## Ingredients the menu uses right now, drinks included.
func in_use() -> Array:
	return on_sale("ingredients").filter(func(x): return x.has("price") or left(x["id"]) > 0 or kept()["menu"].any(func(d): return parts(d).has(x["id"])))


## The part of a list in the book that can be had already.
func on_sale(list: String) -> Array:
	var all: Array = book[list].filter(func(x): return x.get("kind", "") != "alcohol" or book["alcohol"]["on"])
	if hq().is_empty():
		return all.filter(func(x): return int(x.get("from_day", 1)) <= int(GameState.data["day"]))
	return all.filter(func(x): return x.has("price") or kept()["menu"].any(func(d): return parts(d).has(x["id"]))) if list == "ingredients" else all


func price_of(id: String) -> int:
	return roundi(cost_of(id) * (1.0 if kept()["evening"] else float(book["day"]["morning_price"])) / 10.0) * 10


## Packs that bring the pantry up to tomorrow's likely need, with a little over.
func advised() -> Dictionary:
	if not hq().is_empty() and kept()["evening"]:
		return {}
	var out := _packs_for(teams_today() + 2)
	while not fits(out): # less of what there is most of already, chicken last
		var most := ""
		for id in out:
			if int(out[id]) > 0 and int(ingredient(id)["room"]) > 0 and id != "chicken" and (most == "" or left(id) + int(out[id]) * int(ingredient(id)["pack"]) > left(most) + int(out[most]) * int(ingredient(most)["pack"])):
				most = id
		if most == "":
			most = "chicken"
			if int(out[most]) <= 0:
				break
		out[most] = int(out[most]) - 1
	return out


func _packs_for(guests: int) -> Dictionary:
	var out := {}
	for x in in_use():
		var need := 0
		if x["id"] in ["chicken", "kit"]:
			need = guests
		elif x.has("price"):
			need = ceili(guests * float(x["per_team"]) * 1.3) if x.has("per_team") else ceili(guests * 0.7)
		else:
			var users: int = kept()["menu"].filter(func(d): return parts(d).has(x["id"])).size()
			need = ceili(guests * minf(1.0, float(users) / kept()["menu"].size() + 0.25)) if users > 0 else 0
		out[x["id"]] = maxi(0, ceili(float(need - left(x["id"])) / int(x["pack"])))
	return out


func basket_cost(basket: Dictionary) -> int:
	return basket.keys().reduce(func(sum, id): return sum + int(basket[id]) * int(ingredient(id)["pack"]) * price_of(id), 0)


## Where things are kept: [[name, places used with the basket added, places], ...]
func rooms(basket: Dictionary) -> Array:
	return [["냉장고", fridge_used(basket), fridge_room()]]


## What a guest pays for this very thing, 0 when it only goes into dishes.
func guest_price(id: String) -> int:
	return int(ingredient(id).get("price", 0))


func dish_name_idea(d: Dictionary) -> String:
	if not special(d).is_empty():
		return special(d)["name_ko"]
	if d.get("topping", "none") != "none":
		return "%s %s 치킨" % [_find(book["toppings"], d["topping"])["name_ko"], sauce(d["sauce"])["name_ko"] if d["sauce"] != "none" else coat(d["coat"])["name_ko"].get_slice(" ", 0)]
	return "바삭 %s 치킨" % sauce(d["sauce"])["name_ko"] if d["sauce"] != "none" else "바삭 후라이드"


## Fridge room in use, with the basket added.
func fridge_used(basket: Dictionary = {}) -> int:
	var n := 0
	for x in book["ingredients"]:
		if int(x["room"]) > 0:
			var count: int = left(x["id"]) + int(basket.get(x["id"], 0)) * int(x["pack"])
			n += count if x["id"] == "chicken" else ceili(count / 10.0) * int(x["room"])
	return n


func fridge_room() -> int:
	return int(book["day"]["fridge_room"]) * pieces("kit_fridge").size()


## Samples can fill it beyond the brim: what takes no further room can still be bought then.
func fits(basket: Dictionary) -> bool:
	return fridge_used(basket) <= maxi(fridge_room(), fridge_used())


func buy(basket: Dictionary) -> bool:
	var cost := basket_cost(basket)
	if GameState.is_open or cost <= 0 or (not hq().is_empty() and kept()["evening"]) or cost > int(GameState.data["cash"]) + CREDIT or not fits(basket):
		return false
	GameState.data["cash"] = int(GameState.data["cash"]) - cost
	_put_away(basket)
	SoundFx.play_coin()
	GameState.save_game()
	GameState.state_changed.emit()
	return true


func _put_away(basket: Dictionary) -> void:
	for id in basket:
		if int(basket[id]) > 0:
			arriving[id] = int(arriving.get(id, 0)) + int(basket[id]) * int(ingredient(id)["pack"])
			kept()["pantry"].get_or_add(id, []).append([int(GameState.data["day"]), int(basket[id]) * int(ingredient(id)["pack"])])


## Called whenever the office closes before opening time.
func morning() -> void:
	_new_morning()
	if not arriving.is_empty():
		delivered.emit(arriving.keys().map(func(id): return [id, arriving[id]]))
		arriving = {}


func _new_morning() -> void:
	if setup_step() == "pc":
		kept()["setup"]["pc"] = true
		GameState.save_game()
		GameState.state_changed.emit()
	if kept()["evening"]:
		kept()["evening"] = false
		_unload()
		var fresh := _samples()
		GameState.save_game()
		GameState.toast_emitted.emit(_good_morning() if fresh == "" else fresh)


## On some mornings the wholesaler has something new, and leaves a little of each to try. What to say about it, "" on other days.
func _samples() -> String:
	var day := int(GameState.data["day"])
	if day <= 1 or not hq().is_empty() or int(kept().get("sampled", 1)) >= day:
		return ""
	kept()["sampled"] = day
	var fresh: Array = book["ingredients"].filter(func(x): return int(x.get("from_day", 1)) == day)
	for x in fresh:
		kept()["pantry"].get_or_add(x["id"], []).append([day, sample_of(x)])
	return "" if fresh.is_empty() else "도매상이 새 재료를 들고 왔어요! %s 맛보기를 받았어요." % ", ".join(fresh.map(func(x): return x["name_ko"]))


## Enough for one dish.
func sample_of(_x: Dictionary) -> int:
	return 1


func _good_morning() -> String:
	return ("본사 트럭이 재료를 내려놓고 갔어요. 냉장고에 닭 %d마리가 있어요." if not hq().is_empty() else "아침이에요. 냉장고에 닭 %d마리가 있어요.") % left("chicken")


## What the shop will run out of today, "" when there is enough.
func runs_short() -> String:
	return "닭이 모자라요 (%d마리). 재료 사러 가기" % left("chicken") if left("chicken") < teams_today() and (hq().is_empty() or not kept()["evening"]) else ""


## Whether the last days showed that the kitchen needs somebody, and nobody has been hired yet.
func short_of_hands() -> bool:
	return kept().get("help", false) and not GameState.has_staff(role)


## What the fridge says when somebody stands at it.
func in_fridge() -> String:
	return "닭 %d마리" % left("chicken")


# === NEW DISHES ===
func set_price(menu_id: String, price: int) -> void:
	if not GameState.is_open:
		var fair := fair_price(dish(menu_id))
		var room := roundi(fair * float(book["franchise"]["price_room"]) / 500.0) * 500 if not hq().is_empty() else 0
		dish(menu_id)["price"] = clampi(price, fair - room if room > 0 else roundi(fair * 0.3 / 500.0) * 500, fair + room if room > 0 else fair * 3)
		SoundFx.play_click()
		GameState.save_game()
		GameState.state_changed.emit()


## Makes one for up to three tasters. Nobody comes when an ingredient is missing.
func try_out(d: Dictionary) -> Array:
	if GameState.is_open or not missing_for(d).is_empty():
		return []
	tally["cost"] = 0
	for id in parts(d):
		for k in range(amount(d, id)):
			_use(id)
	kept()["made"] = int(kept()["made"]) + 1
	if not special(d).is_empty():
		kept().get_or_add("book", {}).get_or_add(special(d)["id"], int(GameState.data["day"]))
	var people: Array = GameState.data["citizens"].duplicate()
	people.sort_custom(func(a, b): return GameState._daily_roll("taster%d" % kept()["made"], str(a["id"])) < GameState._daily_roll("taster%d" % kept()["made"], str(b["id"])))
	var out: Array = []
	for c in people:
		if out.size() < 3 and not out.any(func(o): return o["archetype"] == c["archetype"]):
			var n := suits(c["archetype"], d)
			var kind: Dictionary = book["types"][c["archetype"]]
			out.append({"citizen_id": c["id"], "name": c["name"], "archetype": c["archetype"], "mood": "happy" if n >= 80 else ("okay" if n >= 60 else "sad"),
				"words": _own_words(kind, "happy", true) if n >= 80 and c["archetype"] != "ai_devotee" else (reword("와, 이건 꼭 메뉴에 올려 주세요!") if n >= 80 else ("나쁘지 않아요." if n >= 60 else ("음, 저는 잘 모르겠어요." if n >= 40 else _own_words(kind, "sad", true))))})
	GameState.save_game()
	GameState.state_changed.emit()
	return out


func same_dish(like: Dictionary) -> Dictionary:
	for d in kept()["menu"]:
		if made_of.all(func(m): return d.get(m[0], "none") == like.get(m[0], "none")):
			return d
	return {}


## How many different dishes the board has room for.
func menu_room() -> int:
	var n := 3
	for step in book["menu_room"]:
		n = int(step[1]) if int(GameState.data["day"]) >= int(step[0]) else n
	return n


const NAME_LONG := 14

## "" when a dish may be called this, otherwise what is wrong with it.
func name_error(dish_name: String, menu_id: String = "") -> String:
	var clean := dish_name.strip_edges()
	if clean == "":
		return "이름을 먼저 지어 주세요."
	if clean.length() > NAME_LONG:
		return "이름은 %d자까지 쓸 수 있어요." % NAME_LONG
	for i in range(clean.length()):
		if not UiStyle.can_draw(clean[i]):
			return reword("「%s」 글자는 메뉴판에 쓸 수 없어요.") % clean[i]
	return reword("같은 이름의 메뉴가 있어요.") if kept()["menu"].any(func(d): return d["id"] != menu_id and d["name_ko"] == clean) else ""


## The board, the orders and the log all read the name from the dish. A chain's dishes keep the names they came with.
func rename_dish(menu_id: String, dish_name: String) -> bool:
	if GameState.is_open or not hq().is_empty() or dish(menu_id).is_empty() or name_error(dish_name, menu_id) != "":
		return false
	dish(menu_id)["name_ko"] = dish_name.strip_edges()
	SoundFx.play_click()
	GameState.save_game()
	GameState.state_changed.emit()
	return true


## instead_of: the dish that comes off the board, "" to use an empty line.
func put_on_menu(like: Dictionary, dish_name: String, instead_of: String) -> bool:
	var menu: Array = kept()["menu"]
	var at := menu.size() if instead_of == "" and menu.size() < menu_room() else menu.find(dish(instead_of))
	if GameState.is_open or at < 0 or not same_dish(like).is_empty() or name_error(dish_name, instead_of) != "":
		return false
	kept()["dishes"] = int(kept().get("dishes", 0)) + 1
	var d := {"id": "own-%d" % kept()["dishes"], "name_ko": dish_name.strip_edges(), "memo": "직접 만든 메뉴"}
	for m in made_of:
		d[m[0]] = like.get(m[0], "none")
	d["price"] = fair_price(d)
	if at == menu.size():
		menu.append(d)
	else:
		menu[at] = d
	SoundFx.play_consult_chime()
	GameState.save_game()
	GameState.state_changed.emit()
	return true


# === A DAY LEFT HALFWAY ===
func live() -> Dictionary:
	return {"teams": teams, "coming": coming, "tables": tables, "fryers": fryers, "plates": plates, "sides": sides_done, "seconds": seconds, "tally": tally,
		"hands": me["hands"], "cook_hands": cook["hands"]}


func restore(l: Dictionary) -> void:
	teams = l["teams"]
	coming = l["coming"]
	tables = l["tables"]
	fryers = l["fryers"]
	plates = l["plates"]
	sides_done = l.get("sides", {})
	seconds = float(l["seconds"])
	tally = l["tally"]
	me = {"hands": l["hands"], "work": {}}
	cook = {"hands": l["cook_hands"], "work": {}}
	for t in teams.duplicate():
		if t["phase"] == "leave":
			teams.erase(t)
		elif t["phase"] == "choose": # ask again
			t["phase"] = "order"
