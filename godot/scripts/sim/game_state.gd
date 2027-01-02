extends Node
## Core Tycoon Game State & Deterministic Simulation Engine (Godot 4.7 + GDScript)
## Enforces:
## - Interior layout (free floor tiles: move / place / remove shelves & decor)
## - Physical wholesale delivery boxes -> pickup -> stock onto shelf
## - Live 09:00-21:00 open hours with Consulting Customer & Manual Barcode POS Checkout
## - Immediate stock decrement & cash increment upon checkout
## - Carryover of layout, remaining stock, and unstocked delivery boxes into Day N+1
## - Strict Same-Day GenRank Trend Lock (never mutates mid-day or on same-day reload!)

signal state_changed
signal shop_started
signal layout_changed
signal boxes_changed
signal toast_emitted(text: String)
signal consult_ready_changed(is_ready: bool)
signal consult_opened(prompt: Dictionary)
signal checkout_queue_changed
signal day_opened
signal day_closed(receipt: Dictionary)
signal shopper_spawned(ev: Dictionary)
signal sale_completed(gain: int)

const SAVE_PATH := "user://recsoc_godot_save_v1.json"

const SECTORS := {
	"electronics": {
		"id": "electronics",
		"name_ko": "전자기기 · 가젯 전문점",
		"genrank_key": "products-electronics",
		"starting_capital": 3800000,
		"daily_rent": 140000,
		"daily_staff": 25000,
		"brands": [], # names, stories and numbers: data/corners.json
	},
	"chicken": {
		"id": "chicken",
		"name_ko": "치킨 전문점",
		"genrank_key": "services-restaurant-brands",
		"starting_capital": 2400000,
		"daily_rent": 110000,
		"daily_staff": 40000,
		"brands": [
			{"id": "ck-1", "name_ko": "크런치킹 후라이드 치킨", "mapped_rank": 1, "wholesale": 11500, "price": 21000, "quality": 0.71, "pos": "ai_top"},
			{"id": "ck-2", "name_ko": "불꽃마라 양념치킨", "mapped_rank": 2, "wholesale": 12500, "price": 23000, "quality": 0.76, "pos": "ai_mid"},
			{"id": "ck-3", "name_ko": "허니버터 바삭윙", "mapped_rank": 3, "wholesale": 12000, "price": 22000, "quality": 0.75, "pos": "ai_mid"},
			{"id": "ck-4", "name_ko": "우리동네 비밀마늘간장치킨", "mapped_rank": -1, "wholesale": 11000, "price": 22000, "quality": 0.93, "pos": "hidden_local"},
		],
	},
	"coffee": {
		"id": "coffee",
		"name_ko": "커피 · 로스터리 카페",
		"genrank_key": "places-cafes",
		"starting_capital": 2600000,
		"daily_rent": 120000,
		"daily_staff": 38000,
		"brands": [
			{"id": "cf-1", "name_ko": "메가블렌드 빅아메리카노", "mapped_rank": 1, "wholesale": 1600, "price": 4500, "quality": 0.68, "pos": "ai_top"},
			{"id": "cf-2", "name_ko": "클라우드 솔티드 크림라떼", "mapped_rank": 2, "wholesale": 2400, "price": 6200, "quality": 0.77, "pos": "ai_mid"},
			{"id": "cf-3", "name_ko": "시그니처 바닐라 콜드브루", "mapped_rank": 3, "wholesale": 2200, "price": 5800, "quality": 0.76, "pos": "ai_mid"},
			{"id": "cf-4", "name_ko": "골목 싱글오리진 핸드드립", "mapped_rank": -1, "wholesale": 2600, "price": 6800, "quality": 0.94, "pos": "hidden_local"},
		],
	},
	"bakery": {"id": "bakery", "name_ko": "동네 빵집", "brands": []},
	"pizza": {"id": "pizza", "name_ko": "화덕 피자집", "brands": []},
	"burger": {"id": "burger", "name_ko": "수제 버거집", "brands": []},
	"tteok": {"id": "tteok", "name_ko": "골목 떡볶이집", "brands": []},
	"hair": {"id": "hair", "name_ko": "동네 미용실", "brands": []},
	"gym": {"id": "gym", "name_ko": "동네 헬스장", "brands": []},
	"supermarket_daiso": {
		"id": "supermarket_daiso",
		"name_ko": "생활용품점",
		"genrank_key": "products-home",
		"starting_capital": 3000000,
		"daily_rent": 130000,
		"daily_staff": 42000,
		"brands": [
			{"id": "sm-1", "name_ko": "바이럴 실리콘 만능정리함", "mapped_rank": 1, "wholesale": 2100, "price": 5000, "quality": 0.70, "pos": "ai_top"},
			{"id": "sm-2", "name_ko": "초강력 나노 매직테이프", "mapped_rank": 2, "wholesale": 1400, "price": 3000, "quality": 0.76, "pos": "ai_mid"},
			{"id": "sm-3", "name_ko": "접이식 캠핑 텀블러", "mapped_rank": 3, "wholesale": 3200, "price": 6000, "quality": 0.74, "pos": "ai_mid"},
			{"id": "sm-4", "name_ko": "장인 옻칠 대나무 칫솔세트", "mapped_rank": -1, "wholesale": 2500, "price": 5000, "quality": 0.92, "pos": "hidden_local"},
		],
	},
}

const FLOOR_THEMES := [
	{"id": "warm_oak", "name_ko": "따뜻한 원목 마루", "cost": 0},
	{"id": "red_oak", "name_ko": "붉은 나무 마루", "cost": 0, "sector": "chicken"},
	{"id": "bakery_stone", "name_ko": "베이지 돌 바닥", "cost": 0, "sector": "bakery"},
	{"id": "brick_red", "name_ko": "붉은 벽돌 바닥", "cost": 0, "sector": "pizza"},
	{"id": "diner_check", "name_ko": "흑백 바둑판 타일", "cost": 0, "sector": "burger"},
	{"id": "school_green", "name_ko": "옛날 초록 타일", "cost": 0, "sector": "tteok"},
	{"id": "salon_oak", "name_ko": "물 빠진 회갈색 마루", "cost": 0, "sector": "hair"},
	{"id": "gym_rubber", "name_ko": "점박이 고무 바닥", "cost": 0, "sector": "gym"},
	{"id": "cafe_oak", "name_ko": "밝은 나무 마루", "cost": 0, "sector": "coffee"},
	{"id": "tech_tile", "name_ko": "밝은 회색 타일", "cost": 0, "sector": "electronics"},
	{"id": "terrazzo_cream", "name_ko": "모던 테라조 타일", "cost": 180000},
	{"id": "cyber_cyan", "name_ko": "시안 디지털 쇼룸", "cost": 220000},
	{"id": "vintage_checker", "name_ko": "빈티지 체크 타일", "cost": 200000},
]

# Floor tiles (16x16 world px). Furniture stands on its own footprint anywhere on the floor.
const FLOOR_COLS := 35
const FLOOR_ROWS := 10 # a bigger shop has more, see floor_rows()

const CITIZEN_NAMES := ["민수", "지현", "서준", "하윤", "도윤", "수빈", "예진", "현우", "소연", "태현", "유진", "지훈"]
## Customers who only come once the shop has grown, by the stage that brings them. wallet: how much more than others they can spend.
const NEW_CITIZENS := {2: [["나래", 1.0], ["성호", 1.0], ["다온", 1.5], ["보람", 1.0], ["은주", 1.0], ["마루", 1.2]],
	3: [["준서", 1.0], ["아름", 1.2], ["태오", 1.0], ["미소", 1.0], ["규리", 1.4], ["한별", 1.0]],
	4: [["해인", 1.2], ["도경", 1.4], ["찬미", 1.0], ["우진", 1.0], ["세라", 1.2]],
	5: [["복순", 1.0], ["기태", 1.2], ["라온", 1.0], ["정호", 1.0], ["은별", 1.0]]}
const ARCHETYPES := ["ai_devotee", "rational", "taste_driven", "trend_chaser", "regular", "explorer"]

# Persistent Game Data Dictionary
var data: Dictionary = {}

# Live Runtime Session State
var is_open: bool = false
var clock_hour: float = 9.0
var sim_speed: int = 1
var carrying_box_id: String = ""
var cart: Array = [] # ids of the boxes piled on the carried one, once the shop has a corner far from the door
var stocker_box_id: String = "" # box in the hired stocker's hands
var build_mode: String = "none" # "none" | "move" | "place" | "remove"
var build_place_def_id: String = ""
var build_moving_obj_id: String = ""
var build_rot: int = 0

var day_timeline: Array = []
var next_event_idx: int = 0
var checkout_queue: Array = []
var completed_checkout_ids: Array = []
var active_visits: Array = [] # shoppers inside the shop who have not paid or left yet
var active_consult: Dictionary = {}
var consult_spawned: bool = false
var consult_ready: bool = false
var day_revenue: int = 0
var day_goods_cost: int = 0
var day_lost_to_rival: int = 0
var day_lost_to_price: int = 0
var day_lost_to_budget: int = 0
var day_lost_to_wait: int = 0
var cashier_timer: float = 0.0
var day_sold_count: int = 0
var day_ai_sales: int = 0
var day_organic_sales: int = 0
var day_visitors: int = 0
var day_reviews: Array = []
var live_logs: Array = []
var modal_paused: bool = false
var untold := 0.0 # seconds since state_changed


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func start_new_shop(sector_id: String = "electronics", shop_name: String = "쾁쾁 전자 테스트점", startup_type: String = "independent", use_test_data: bool = true) -> void:
	if Diner.of(sector_id) != null:
		# a chain is signed as "franchise:<head office>:<draw>"
		Diner.of(sector_id).start(shop_name.strip_edges() if shop_name.strip_edges() != "" else SECTORS[sector_id]["name_ko"], use_test_data, startup_type.get_slice(":", 1) if startup_type.contains(":") else "", int(startup_type.get_slice(":", 2)))
		_reset_live_day_vars()
		save_game()
		shop_started.emit()
		state_changed.emit()
		layout_changed.emit()
		toast_emitted.emit((Diner.here.reword("\"%s\" 개업! 메뉴와 재료를 살펴보고, 문에서 영업을 시작하세요.") if Diner.on() else "\"%s\" 개업! 메뉴와 재료를 살펴보고, 문에서 영업을 시작하세요.") % data["shop_name"])
		return
	var sec: Dictionary = SECTORS.get(sector_id, SECTORS["electronics"])
	var is_real := not use_test_data and GenRankData.has_measured(str(sec["id"]))
	var rng := RandomNumberGenerator.new()
	rng.seed = randi() if is_real else hash(shop_name.strip_edges())
	var shop_seed := int(rng.seed)
	var mapping: Dictionary = GenRankData.draw_mapping(rng) if is_real else {}
	var snap: Dictionary = GenRankData.build_measured_snapshot(mapping) if is_real else GenRankData.build_test_snapshot(sec["genrank_key"])
	var brands := brands_of(str(sec["id"])).filter(func(b): return int(b.get("stage", 1)) == 1)

	var items: Array = []
	for b in brands:
		items.append(_new_item(str(sec["id"]), b, mapping, snap))

	var shelf_goods := [[], [], [], []]
	for i in range(items.size()):
		shelf_goods[i % shelf_goods.size()].append(items[i]["id"])
	var citizens: Array = []
	var asked_ais: Array = GenRankData.share_out_ais(CITIZEN_NAMES.size(), rng) if is_real else []
	for i in range(CITIZEN_NAMES.size()):
		var ai_surf: Dictionary = asked_ais[i] if is_real else GenRankData.AI_SURFACES[i % GenRankData.AI_SURFACES.size()]
		var c := _new_citizen(i, CITIZEN_NAMES[i], ai_surf, int(brands[0]["price"]))
		if c["archetype"] == "regular": # the neighbours: quick to become regulars
			c["shop_trust"] = 0.55
		citizens.append(c)

	var initial_cash: int = int(sec["starting_capital"]) - (450000 if startup_type == "franchise" else 0)
	data = {
		"sector_id": sec["id"],
		"shop_name": shop_name.strip_edges() if shop_name.strip_edges() != "" else sec["name_ko"],
		"startup_type": startup_type,
		"use_test_data": use_test_data,
		"seed": shop_seed,
		"stage": 1,
		"day": 1,
		"trend_locked_day": 1 if use_test_data or is_real else 0,
		"week_cursor": 0,
		"active_edition_week": snap["week_start"],
		"active_methodology": snap["methodology_version"],
		"methodology_notice": "",
		"cash": initial_cash,
		"reputation": 3.4 if startup_type == "franchise" else 3.0,
		"ai_visibility_meter": 68 if startup_type == "franchise" else 56,
		"beloved_meter": 18,
		"city_diversity": 55,
		"weather": "sunny",
		"snapshot": snap,
		"delivery_boxes": [],
		"staff": [],
		"reserved_orders": 0,
		"items": items,
		"citizens": citizens,
		"layout": {
			"cols": FLOOR_COLS,
			"rows": FLOOR_ROWS,
			"floor_theme": "cyber_cyan" if startup_type == "franchise" else ("tech_tile" if sector_id == "electronics" else "warm_oak"),
			"unlocked_themes": ["warm_oak", "cyber_cyan"] if startup_type == "franchise" else (["warm_oak", "tech_tile"] if sector_id == "electronics" else ["warm_oak"]),
			"objects": [
				{"id": "sh-1", "def_id": "shelf_unit", "kind": "shelf", "tx": 3, "ty": 1, "rot": 0, "items": shelf_goods[0]},
				{"id": "sh-2", "def_id": "shelf_unit", "kind": "shelf", "tx": 8, "ty": 1, "rot": 0, "items": shelf_goods[1]},
				{"id": "sh-3", "def_id": "shelf_unit", "kind": "shelf", "tx": 13, "ty": 1, "rot": 0, "items": shelf_goods[2]},
				{"id": "sh-4", "def_id": "shelf_unit", "kind": "shelf", "tx": 3, "ty": 4, "rot": 0, "items": shelf_goods[3]},
				{"id": "dec-1", "def_id": "listening_stand" if sector_id == "electronics" else "monstera_plant", "kind": "decor", "tx": 29, "ty": 1, "rot": 0},
				{"id": "counter-main", "def_id": "counter", "kind": "counter", "tx": 28, "ty": 7, "rot": 0},
			],
		},
		"receipts": [],
	}

	_apply_historical_week(0)
	data["trend_locked_day"] = 1 if use_test_data or is_real else 0
	_reset_live_day_vars()
	save_game()
	shop_started.emit()
	state_changed.emit()
	layout_changed.emit()
	boxes_changed.emit()
	toast_emitted.emit("\"%s\" 개업! [WASD] 이동 · [E] 상호작용 · [B] 인테리어 배치" % data["shop_name"])



## A product as the shop keeps it. mapping: its real counterpart in this playthrough ({} on test data).
func _new_item(sector_id: String, b: Dictionary, mapping: Dictionary, snap: Dictionary) -> Dictionary:
	var mapped_rank: int = int(b["mapped_rank"])
	var mapped_ent_id := ""
	var ai_vis := 0.03
	if mapping.has(b["id"]):
		mapped_ent_id = "real:" + str(b["id"])
	elif str(snap["status"]) != "MEASURED" and mapped_rank >= 1 and mapped_rank <= snap["entries"].size():
		var ent: Dictionary = snap["entries"][mapped_rank - 1]
		mapped_ent_id = str(ent["entity_id"])
		ai_vis = float(ent["ai_visibility"])
	return {
		"id": "%s-%s" % [sector_id, b["id"]],
		"brand_id": b["id"],
		"mapped_entity_id": mapped_ent_id,
		"real_entities": mapping.get(b["id"], {}).get("entities", []), # drawn for this playthrough, never shown in the shop
		"real_questions": mapping.get(b["id"], {}).get("questions", []),
		"name_ko": product_name(b),
		"position": b["pos"],
		"ai_visibility": ai_vis,
		"trend_momentum": 0.0,
		"wholesale_cost": int(b["wholesale"]),
		"wholesale_base": int(b["wholesale"]),
		"avg_cost": int(b["wholesale"]),
		"rival_price": 0,
		"recommended_price": int(b["price"]),
		"player_price": int(b["price"]),
		"true_quality": float(b["quality"]),
		"stock": 6,
		"word_of_mouth": 0.08 if b["pos"] == "hidden_local" else 0.04,
		"daily_sold": 0,
		"total_sold": 0,
	}


func _new_citizen(i: int, person: String, ai_surf: Dictionary, base_price: int, wallet: float = 1.0) -> Dictionary:
	var arch: String = ARCHETYPES[i % ARCHETYPES.size()]
	return {
		"id": "cit-%d" % i,
		"name": person,
		"archetype": arch,
		"preferred_ai": ai_surf["id"],
		"preferred_ai_name": ai_surf["name"],
		"ai_dependency": 0.8 if arch == "ai_devotee" else (0.25 if arch == "explorer" else 0.5),
		"shop_trust": 0.1,
		"is_regular": false,
		"visits": 0,
		"budget": base_price * 2,
		"wallet": wallet,
	}


## Weeks measured since this shop's rankings were worked out join at the end. The week of today keeps its place.
func take_new_weeks() -> void:
	if data.is_empty() or data["use_test_data"]:
		return
	var had: int = data["snapshot"].get("history_weeks", []).size()
	if Diner.on():
		if had < Diner.here.real["weeks"].size():
			data["snapshot"] = Diner.here._snapshot()
	elif is_measured_shop() and had < GenRankData.measured()["weeks"].size():
		var mapping := {}
		for it in data["items"]:
			if is_measured(it):
				mapping[it["brand_id"]] = {"entities": it["real_entities"], "questions": it["real_questions"]}
		data["snapshot"] = GenRankData.build_measured_snapshot(mapping, shop_stage())


## The week the next day is played in. A shop opened from the street's news stays in the newest measured week until
## a newer one is measured; any other shop goes on through the weeks and then round again from the first.
func _next_week() -> int:
	var weeks: int = data["snapshot"].get("history_weeks", []).size()
	var next := int(data["week_cursor"]) + 1
	return mini(next, maxi(0, weeks - 1)) if data.get("newest_week", false) else next % maxi(1, weeks)


func _week_words() -> Array:
	var weeks: Array = data["snapshot"].get("history_weeks", [])
	if weeks.size() < 2 or int(data["week_cursor"]) + 1 < weeks.size():
		return []
	if data.get("newest_week", false):
		return ["내일도 가장 최근에 잰 %s 주차 순위로 장사해요. 새 주차가 나오면 그 순위로 넘어가요." % weeks[-1]["week_start"]]
	return ["준비된 순위 기록이 끝나서, 내일은 첫 주차부터 다시 돌아요."]


## A shop that has not opened yet starts in the last measured week and stays with the newest.
func begin_in_newest_week() -> void:
	if data.is_empty() or int(data["day"]) != 1 or is_open:
		return
	data["newest_week"] = true
	_apply_historical_week(data["snapshot"]["history_weeks"].size() - 1)
	save_game()
	state_changed.emit()


func _apply_historical_week(cursor: int) -> void:
	var snap: Dictionary = data["snapshot"]
	var weeks: Array = snap.get("history_weeks", [])
	if weeks.is_empty():
		return
	var idx := clampi(cursor, 0, weeks.size() - 1)
	var hw: Dictionary = weeks[idx]
	data["week_cursor"] = idx
	data["active_edition_week"] = hw["week_start"]
	data["active_methodology"] = hw["methodology_version"]
	data["methodology_notice"] = "GenRank 방법론 개편(%s) — 이전 주차와 단순 비교 주의" % hw["methodology_version"] if hw.get("is_major_break", false) else ""

	var entries: Array = hw["entries"]
	for item in data["items"]:
		var ent_id: String = str(item.get("mapped_entity_id", ""))
		if ent_id == "":
			continue
		var found: Dictionary = {}
		for e in entries:
			if str(e["entity_id"]) == ent_id:
				found = e
				break
		if found.is_empty():
			item["ai_visibility"] = 0.08
			item["trend_momentum"] = -0.35
		else:
			item["ai_visibility"] = float(found["ai_visibility"])
			item["trend_momentum"] = float(found["trend_momentum"])

	_apply_market_prices()
	_recompute_meters()


## The week's #1 gets dearer to buy, and the neighbour starts selling it below the usual price.
func _apply_market_prices() -> void:
	for item in data["items"]:
		var is_top := is_top(item)
		var base: int = int(item["wholesale_base"])
		item["wholesale_cost"] = roundi(base * (1.0 + MarketRules.TOP_WHOLESALE_RISE) / 100.0) * 100 if is_top else base
		item["rival_price"] = roundi(int(item["recommended_price"]) * (1.0 - MarketRules.RIVAL_CUT) / 500.0) * 500 if is_top else 0


## Products GenRank does not ask about have no rank at all, which is not the same as a low one.
func is_measured(item: Dictionary) -> bool:
	return str(item.get("mapped_entity_id", "")) != ""


## Fixed texts of a product ({} for products that are no longer in the catalogue).
func get_brand(item: Dictionary) -> Dictionary:
	for b in brands_of(str(data["sector_id"])):
		if b["id"] == item.get("brand_id", ""):
			return b
	return {}


## Every product a kind of shop can sell, in all stages.
static func brands_of(sector_id: String) -> Array:
	return Catalog.products() if sector_id == "electronics" else SECTORS[sector_id]["brands"]


## Full name on the shelf: company, model and kind of product.
static func product_name(b: Dictionary) -> String:
	return "%s %s %s" % [b["company"], b["model"], b["category"]] if b.has("company") else str(b["name_ko"])


# === SHOP STAGE: the player signs a contract, the builders come overnight ===
func shop_stage() -> int:
	return int(data.get("stage", 1))


## Everything about the shop at a stage ({} when there is no such stage). Stage 2 is the bigger first corner,
## every later stage opens another corner; rent_more and staff_more are totals on top of the first shop.
func stage_rules(stage: int) -> Dictionary:
	if stage == 1:
		return {"rows": FLOOR_ROWS, "shoppers": MarketRules.DAILY_SHOPPERS, "boxes": 6, "kinds": MarketRules.KINDS_WANTED, "rent_more": 0, "staff_more": 0}
	var bigger: Dictionary = MarketRules.GROWTH.get(str(data.get("sector_id", "")), {})
	if stage == 2 or bigger.is_empty():
		return bigger if stage == 2 else {}
	var corner := Catalog.opened_by(stage)
	if corner.is_empty():
		return {}
	var add: Dictionary = MarketRules.CORNER.merged(corner, true)
	var rules := stage_rules(stage - 1).duplicate()
	for k in ["rows", "shoppers", "boxes", "kinds", "rent_more", "staff_more", "regulars"]:
		rules[k] = int(rules[k]) + int(add[k])
	rules["day"] = int(data.get("grown_day", 0)) + int(add["days"])
	rules["first_stock"] = int(add["first_stock"])
	rules["cost"] = int(add["cost"])
	for b in new_goods(stage):
		rules["cost"] += int(b["wholesale"]) * int(add["first_stock"])
	return rules


## What the next contract brings ({} when the shop cannot grow any further).
func growth() -> Dictionary:
	return stage_rules(shop_stage() + 1)


## Products that come with a stage.
func new_goods(stage: int) -> Array:
	return brands_of(str(data["sector_id"])).filter(func(b): return int(b.get("stage", 1)) == stage)


func floor_rows() -> int:
	return stage_rules(shop_stage())["rows"]


## How many kinds of goods people expect to choose from.
func kinds_wanted() -> int:
	return mini(stage_rules(shop_stage())["kinds"], data["items"].size() - 1)


func box_limit() -> int:
	return stage_rules(shop_stage())["boxes"]


## Pieces in one delivery box of a product.
func box_size(item: Dictionary) -> int:
	for s in MarketRules.BOX_SIZES:
		if float(item["wholesale_base"]) <= s[0]:
			return s[1]
	return 1


# === CORNERS: each has its own customers, ranking and prices ===
func corner_of(item: Dictionary) -> String:
	return Catalog.corner_of(str(item.get("brand_id", "")))


## Corners that are open now, in order: [{id, name_ko, ...}]. Shops without corners have none.
func open_corners() -> Array:
	return Catalog.corners().filter(func(c): return data["items"].any(func(it): return corner_of(it) == c["id"]))


func items_in(corner: String) -> Array:
	return data["items"].filter(func(it): return corner_of(it) == corner)


## What this customer comes in for today, whatever is on the shelves.
func wanted_corner(cit: Dictionary) -> String:
	var open := open_corners()
	return "" if open.is_empty() else str(open[int(_daily_roll("corner", str(cit["id"])) * open.size())]["id"])


func is_top(item: Dictionary) -> bool:
	return is_measured(item) and item == get_top_trend_item(corner_of(item))


func fixed_costs(stage: int) -> Dictionary:
	var sec: Dictionary = SECTORS[data["sector_id"]]
	var rules := stage_rules(stage)
	return {"rent": int(sec["daily_rent"]) + int(rules["rent_more"]), "staff": int(sec["daily_staff"]) + int(rules["staff_more"])}


func can_grow() -> bool:
	return not growth().is_empty()


## What is still missing before the bigger shop can be signed for: [[text, done], ...].
func growth_terms() -> Array:
	var s2 := growth()
	return [
		["%d일차부터" % s2["day"], int(data["day"]) >= int(s2["day"])],
		["단골 %d명 (지금 %d명)" % [s2["regulars"], regular_count()], regular_count() >= int(s2["regulars"])],
		["공사비 ₩%s" % format_won(int(s2["cost"])), int(data["cash"]) >= int(s2["cost"])],
	]


func sign_growth() -> bool:
	if is_open or not can_grow() or data.get("growth_signed", false) or not growth_terms().all(func(t): return t[1]):
		return false
	data["cash"] = int(data["cash"]) - int(growth()["cost"])
	data["growth_signed"] = true
	save_game()
	SoundFx.play_coin()
	state_changed.emit()
	toast_emitted.emit("계약 완료! 오늘 영업이 끝나면 밤새 공사를 하고, 내일 아침 넓어진 가게가 문을 엽니다.")
	return true


## Runs between two days, so the ranking of the day that was signed on never changes.
func _grow_shop() -> void:
	var rules := growth()
	var stage := shop_stage() + 1
	var old_rows := floor_rows()
	data.erase("growth_signed")
	data.erase("growth_offered")
	data["stage"] = stage
	data["grown_day"] = int(data["day"])
	data["just_grown"] = true
	data["layout"]["rows"] = floor_rows()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([int(data["seed"]), "stage%d" % stage])
	var mapping := {}
	if is_measured_shop():
		for it in data["items"]:
			if is_measured(it):
				mapping[it["brand_id"]] = {"entities": it["real_entities"], "questions": it["real_questions"]}
		mapping.merge(GenRankData.draw_mapping(rng, stage, mapping))
		data["snapshot"] = GenRankData.build_measured_snapshot(mapping, stage)
	for b in new_goods(stage):
		var it := _new_item(str(data["sector_id"]), b, mapping, data["snapshot"])
		it["stock"] = 0
		data["items"].append(it)
		if stage > 2: # the builders put a new corner's first goods on its shelves
			it["stock"] = int(rules["first_stock"])
			continue
		data["delivery_boxes"].append({
			"id": "box-new-%s" % b["id"], "item_id": it["id"], "item_name": it["name_ko"],
			"quantity": int(rules["first_stock"]), "unit_cost": it["wholesale_cost"], "arrived_day": int(data["day"]),
		})
	if stage > 2: # a new corner comes with its own shelves, on the new part of the floor
		var ids: Array = new_goods(stage).map(func(b): return "%s-%s" % [data["sector_id"], b["id"]])
		for i in range(ceili(ids.size() / 4.0)):
			data["layout"]["objects"].append({"id": "sh-c%d-%d" % [stage, i], "def_id": "shelf_unit", "kind": "shelf", "tx": (4 if stage % 2 == 1 else 19) + i * 5, "ty": old_rows, "rot": 0, "items": ids.slice(i * 4, i * 4 + 4), "corner": Catalog.opened_by(stage)["id"]})
	var people: Array = NEW_CITIZENS.get(stage, [])
	if people.is_empty():
		return
	var ais: Array = GenRankData.share_out_ais(people.size(), rng) if is_measured_shop() else GenRankData.AI_SURFACES
	for i in range(people.size()):
		data["citizens"].append(_new_citizen(data["citizens"].size(), people[i][0], ais[i], int(data["items"][0]["recommended_price"]), people[i][1]))


func is_measured_shop() -> bool:
	return str(data["snapshot"].get("status", "")) == "MEASURED"


func data_label() -> String:
	return "실제 데이터" if str(data["snapshot"].get("status", "")) in ["MEASURED", "LIVE"] else "테스트 데이터"


## This week's standing of a product in the shop's snapshot ({} if no AI named it).
func week_entry(item: Dictionary) -> Dictionary:
	var weeks: Array = data["snapshot"]["history_weeks"]
	for e in weeks[int(data["week_cursor"])]["entries"]:
		if str(e["entity_id"]) == str(item["mapped_entity_id"]):
			return e
	return {}


## What this customer's own AI really answered this week, and the first of our products in it.
## place: 1 = named first, 2 to 5 = named lower, 0 = nothing we have. {} when the shop runs on test data.
func get_ai_ask(cit: Dictionary, for_sale_only: bool = true) -> Dictionary:
	if not is_measured_shop():
		return {}
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([int(data["seed"]), int(data["day"]), str(cit["id"])])
	var corner := wanted_corner(cit)
	var questions: Array = GenRankData.questions_for(shop_stage(), corner)
	if questions.is_empty(): # GenRank does not measure this corner: nobody's AI has an answer
		return {"question": "", "ai_name": cit["preferred_ai_name"], "item_id": "", "place": 0}
	var q: Dictionary = questions[rng.randi() % questions.size()]
	var ask := {"question": q["text"], "ai_name": cit["preferred_ai_name"], "item_id": "", "place": 0}
	var ids := GenRankData.answer(str(data["active_edition_week"]), q["slug"], str(cit["preferred_ai"]), corner)
	for i in range(ids.size()):
		for item in items_in(corner):
			var asked_here: bool = item["real_questions"].is_empty() or item["real_questions"].has(q["slug"])
			if asked_here and item["real_entities"].has(ids[i]) and (not for_sale_only or is_for_sale(item)):
				ask["item_id"] = item["id"]
				ask["place"] = i + 1
				return ask
	return ask


func short_name(item: Dictionary) -> String:
	return str(get_brand(item).get("short", item["name_ko"]))


## What the shop knows about a product: its look, and its story once learned.
func item_story(item: Dictionary) -> String:
	var b := get_brand(item)
	return str(b.get("secret" if item.get("story_known", false) else "look", ""))


func _recompute_meters() -> void:
	var max_vis := 0.0
	for item in data["items"]:
		max_vis = maxf(max_vis, float(item["ai_visibility"]))
	var reg_count := 0
	var avg_trust := 0.0
	for c in data["citizens"]:
		if c["is_regular"]:
			reg_count += 1
		avg_trust += maxf(0.0, float(c["shop_trust"]))
	avg_trust /= maxf(1.0, float(data["citizens"].size()))
	data["ai_visibility_meter"] = clampi(int(round(max_vis * 66.0)) + (12 if data["startup_type"] == "franchise" else 0), 5, 100)
	data["beloved_meter"] = clampi(int(round(avg_trust * 90.0 + reg_count * 5.0)), 5, 100)


## This week's #1 of a corner; without one, of the first corner that is open.
func get_top_trend_item(corner: String = "") -> Dictionary:
	if data.is_empty() or data["items"].is_empty():
		return {}
	var pool := items_in(corner if corner != "" else corner_of(data["items"][0]))
	if pool.is_empty():
		return {}
	var best: Dictionary = pool[0]
	for it in pool:
		if float(it["ai_visibility"]) > float(best["ai_visibility"]):
			best = it
	return best


func save_game() -> void:
	if data.is_empty() or (Diner.on() and Diner.here.practice): # what is on disk stays from before the practice meal
		return
	if is_open:
		data["live"] = _capture_live_day()
	else:
		data.erase("live")
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data))
		f.close()


## Whether the saved shop is a restaurant: it needs another floor before it can be opened.
## The kind of shop in the save, "" without one.
func saved_sector() -> String:
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ) if has_save() else null
	var parsed = JSON.parse_string(f.get_as_text()) if f else null
	return str(parsed.get("sector_id", "")) if parsed is Dictionary else ""


func load_game() -> bool:
	if not has_save():
		return false
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if not f:
		return false
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY or not parsed.has("items"):
		return false
	# IMPORTANT: Reloading on the same day preserves locked active_edition_week & item ai_visibility!
	data = parsed
	if Diner.on():
		Diner.here.practice = false
	_migrate_layout()
	if Diner.on():
		Diner.here.fit_layout()
	elif data["sector_id"] == "electronics" and not data["layout"]["unlocked_themes"].has("tech_tile"): # saves from before this shop had a look of its own
		data["layout"]["unlocked_themes"].append("tech_tile")
		if data["layout"]["floor_theme"] == "warm_oak":
			data["layout"]["floor_theme"] = "tech_tile"
	_migrate_shelf_items()
	for c in data["citizens"]: # older saves had regulars who had never been here
		if c["is_regular"] and c.get("memory", {}).is_empty():
			c["is_regular"] = false
	for item in data["items"]:
		if not get_brand(item).is_empty():
			item["name_ko"] = product_name(get_brand(item))
		if not item.has("wholesale_base"): # saves from before market prices: they start with the next day
			item["wholesale_base"] = item["wholesale_cost"]
			item["avg_cost"] = item["wholesale_cost"]
			item["rival_price"] = 0
	if not data.has("trend_locked_day"):
		data["trend_locked_day"] = int(data.get("day", 1))
	take_new_weeks()
	_reset_live_day_vars()
	if data.has("live"):
		_restore_live_day(data["live"])
	shop_started.emit()
	state_changed.emit()
	layout_changed.emit()
	boxes_changed.emit()
	consult_ready_changed.emit(consult_ready)
	# Shoppers who were inside when the game was left walk back in
	for ev in active_visits:
		shopper_spawned.emit(ev)
	if is_open and Diner.on():
		for team in Diner.here.teams:
			Diner.here.team_came.emit(team)
	toast_emitted.emit("다시 오셨네요! %d일차부터 이어서 할게요." % int(data["day"]))
	return true


## Business hours survive leaving the game, so a day can never be replayed for extra sales.
func _capture_live_day() -> Dictionary:
	if Diner.on():
		return {"diner": Diner.here.live(), "live_logs": live_logs}
	return {
		"clock_hour": clock_hour,
		"day_timeline": day_timeline,
		"next_event_idx": next_event_idx,
		"completed_checkout_ids": completed_checkout_ids,
		"active_visits": active_visits,
		"consult_spawned": consult_spawned,
		"consult_ready": consult_ready or not active_consult.is_empty(),
		"day_revenue": day_revenue,
		"day_goods_cost": day_goods_cost,
		"day_lost_to_rival": day_lost_to_rival,
		"day_lost_to_price": day_lost_to_price,
		"day_lost_to_budget": day_lost_to_budget,
		"day_lost_to_wait": day_lost_to_wait,
		"day_sold_count": day_sold_count,
		"day_ai_sales": day_ai_sales,
		"day_organic_sales": day_organic_sales,
		"day_visitors": day_visitors,
		"day_reviews": day_reviews,
		"live_logs": live_logs,
	}


func _restore_live_day(live: Dictionary) -> void:
	is_open = true
	if live.has("diner"):
		live_logs = live["live_logs"]
		Diner.here.restore(live["diner"])
		return
	clock_hour = float(live["clock_hour"])
	day_timeline = live["day_timeline"]
	next_event_idx = int(live["next_event_idx"])
	completed_checkout_ids = live["completed_checkout_ids"]
	active_visits = live["active_visits"]
	consult_spawned = bool(live["consult_spawned"])
	consult_ready = bool(live["consult_ready"])
	day_revenue = int(live["day_revenue"])
	day_goods_cost = int(live.get("day_goods_cost", 0))
	day_lost_to_rival = int(live.get("day_lost_to_rival", 0))
	day_lost_to_price = int(live.get("day_lost_to_price", 0))
	day_lost_to_budget = int(live.get("day_lost_to_budget", 0))
	day_lost_to_wait = int(live.get("day_lost_to_wait", 0))
	day_sold_count = int(live["day_sold_count"])
	day_ai_sales = int(live["day_ai_sales"])
	day_organic_sales = int(live["day_organic_sales"])
	day_visitors = int(live["day_visitors"])
	day_reviews = live["day_reviews"]
	live_logs = live["live_logs"]


func _reset_live_day_vars() -> void:
	is_open = false
	clock_hour = 9.0
	carrying_box_id = ""
	cart = []
	stocker_box_id = ""
	build_mode = "none"
	build_moving_obj_id = ""
	build_place_def_id = ""
	day_timeline = []
	next_event_idx = 0
	checkout_queue = []
	completed_checkout_ids = []
	active_visits = []
	active_consult = {}
	consult_spawned = false
	consult_ready = false
	day_revenue = 0
	day_goods_cost = 0
	day_lost_to_rival = 0
	day_lost_to_price = 0
	day_lost_to_budget = 0
	day_lost_to_wait = 0
	cashier_timer = 0.0
	day_sold_count = 0
	day_ai_sales = 0
	day_organic_sales = 0
	day_visitors = 0
	day_reviews = []
	live_logs = []
	modal_paused = false


# === INTERIOR LAYOUT (6x3 FLOOR GRID) ===
func set_build_mode(mode: String, def_id: String = "") -> void:
	if is_open:
		return
	build_mode = mode
	build_place_def_id = def_id
	build_rot = 0
	build_moving_obj_id = ""
	layout_changed.emit()
	state_changed.emit()


## Saves from the old 6x3 slot layout: same arrangement, expressed in floor tiles.
func _migrate_layout() -> void:
	var layout: Dictionary = data["layout"]
	if int(layout.get("rows", 3)) >= FLOOR_ROWS:
		return
	for o in layout["objects"]:
		var c := int(o["col"])
		var r := int(o["row"])
		o["tx"] = 3 + c * 5 + (1 if o["kind"] == "decor" and o["def_id"] != "warm_rug" else 0)
		o["ty"] = 1 + r * 3
		o["rot"] = 0
		o.erase("col")
		o.erase("row")
	layout["cols"] = FLOOR_COLS
	layout["rows"] = FLOOR_ROWS


static func footprint(def_id: String, tx: int, ty: int, rot: int) -> Rect2i:
	var size: Vector2i = FurnitureCatalog.find(def_id).get("size", Vector2i(2, 1))
	if rot % 2 == 1 and FurnitureCatalog.turns(def_id):
		size = Vector2i(size.y, size.x)
	return Rect2i(tx, ty, size.x, size.y)


static func object_footprint(o: Dictionary) -> Rect2i:
	return footprint(str(o["def_id"]), int(o["tx"]), int(o["ty"]), int(o["rot"]))


func furniture_at(tile: Vector2i) -> Dictionary:
	var rug := {}
	for o in data["layout"]["objects"]:
		if object_footprint(o).has_point(tile):
			if o["def_id"] != "warm_rug":
				return o
			rug = o
	return rug


## Older saves tied shelf N to product N; write that down as the shelf's own list.
func _migrate_shelf_items() -> void:
	var shelves := get_shelves()
	if shelves.is_empty() or shelves.any(func(o): return o.has("items")):
		return
	shelves.sort_custom(func(a, b): return int(a.get("shelf_order", 0)) < int(b.get("shelf_order", 0)))
	for o in shelves:
		o["items"] = []
		o.erase("shelf_order")
	for i in range(data["items"].size()):
		shelves[i % shelves.size()]["items"].append(data["items"][i]["id"])


# === WHAT EACH SHELF DISPLAYS ===
func get_shelves() -> Array:
	return data["layout"]["objects"].filter(func(o): return o["kind"] == "shelf")


func shelf_slots(shelf: Dictionary) -> int:
	return int(FurnitureCatalog.find(str(shelf["def_id"])).get("slots", 1))


func shelves_with_item(item_id: String) -> Array:
	return get_shelves().filter(func(o): return o["items"].has(item_id))


## Shelves a delivered box can go to: already showing the product, or with a free slot.
func shelf_accepts(shelf: Dictionary, item_id: String) -> bool:
	return shelf["items"].has(item_id) or shelf["items"].size() < shelf_slots(shelf)


## Customers only buy what stands on a shelf.
func is_for_sale(item: Dictionary) -> bool:
	return int(item["stock"]) > 0 and not shelves_with_item(str(item["id"])).is_empty()


func toggle_shelf_item(shelf: Dictionary, item_id: String) -> bool:
	if is_open:
		return false
	if shelf["items"].has(item_id):
		shelf["items"].erase(item_id)
	elif shelf["items"].size() < shelf_slots(shelf):
		shelf["items"].append(item_id)
	else:
		toast_emitted.emit("진열 칸이 가득 찼습니다. 다른 상품을 먼저 빼 주세요.")
		return false
	save_game()
	SoundFx.play_shelf_stock()
	layout_changed.emit()
	state_changed.emit()
	return true


## The object being placed or moved right now ({} when nothing is held).
func get_build_held() -> Dictionary:
	if build_mode == "place" and build_place_def_id != "":
		return {"id": "", "def_id": build_place_def_id, "kind": FurnitureCatalog.find(build_place_def_id).get("kind", "decor")}
	if build_mode == "move":
		for o in data["layout"]["objects"]:
			if str(o["id"]) == build_moving_obj_id:
				return o
	return {}


## "" when the piece fits there, otherwise the reason to show.
func placement_error(def_id: String, tx: int, ty: int, rot: int, moving_id: String = "") -> String:
	var rect := footprint(def_id, tx, ty, rot)
	if not Rect2i(0, 0, FLOOR_COLS, floor_rows()).encloses(rect):
		return "매장 바닥 안쪽에 놓아 주세요."
	var spot_error := _special_spot_error(def_id, rect)
	if spot_error == "" and Diner.on():
		spot_error = Diner.here.spot_error(def_id, rect)
	if spot_error != "":
		return spot_error
	var solid := {}
	var walls: Array = Diner.here.built_in() if Diner.on() else []
	for w in walls:
		_fill_tiles(solid, w)
	var must_reach: Array = []
	for o in data["layout"]["objects"]:
		if str(o["id"]) == moving_id:
			continue
		var r := object_footprint(o)
		if (o["def_id"] == "warm_rug") == (def_id == "warm_rug") and r.intersects(rect):
			return "이미 다른 가구가 있는 자리입니다."
		if o["def_id"] != "warm_rug":
			_fill_tiles(solid, r)
			must_reach.append([str(o["def_id"]), r])
	if def_id == "warm_rug":
		return ""
	_fill_tiles(solid, rect)
	must_reach.append([def_id, rect])

	# Walk the free tiles from the strip along the back wall, where the door is
	var reached := {}
	var open: Array[Vector2i] = []
	for x in range(0 if walls.is_empty() else Diner.here.plan["side"].end.x, FLOOR_COLS): # the kitchen hides its part of the wall
		reached[Vector2i(x, -1)] = true
		open.append(Vector2i(x, -1))
	while not open.is_empty():
		var t: Vector2i = open.pop_back()
		for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var n: Vector2i = t + d
			if n.x < 0 or n.y < 0 or n.x >= FLOOR_COLS or n.y >= floor_rows() or reached.has(n) or solid.has(n):
				continue
			reached[n] = true
			open.append(n)
	for m in must_reach:
		var r: Rect2i = m[1]
		if m[0] == "counter":
			# Customers queue behind it, the shopkeeper serves from the front
			for x in [r.position.x + 1, r.position.x + 2]:
				if not reached.has(Vector2i(x, r.position.y - 1)) or not reached.has(Vector2i(x, r.end.y)):
					return "계산대 앞뒤로 설 자리를 비워 주세요."
		elif FurnitureCatalog.find(m[0]).get("kind", "") in ["shelf", "kitchen", "table"] and not _touches(r, reached):
			return "%s까지 걸어갈 길이 막힙니다." % ("진열대" if FurnitureCatalog.find(m[0])["kind"] == "shelf" else FurnitureCatalog.find(m[0])["name_ko"])
	return ""


func _special_spot_error(def_id: String, rect: Rect2i) -> String:
	match str(FurnitureCatalog.find(def_id).get("place", "")):
		"wall":
			var upright := rect.size.y > rect.size.x
			if not ((not upright and rect.position.y == 0) or (upright and (rect.position.x == 0 or rect.end.x == FLOOR_COLS))):
				return "벽 선반은 맨 윗줄에 놓거나, 세로로 돌려 양옆 벽에 붙여 주세요."
		"window":
			if rect.position.y != 0 or rect.size.y > rect.size.x:
				return "창가 진열대는 창문 쪽 맨 윗줄에 가로로 놓아 주세요."
		"counter":
			for o in data["layout"]["objects"]:
				if o["kind"] == "counter":
					var c := object_footprint(o)
					if rect.position.y != c.position.y or (rect.end.x != c.position.x and rect.position.x != c.end.x):
						return "걸이는 계산대 바로 옆 칸에 놓아 주세요."
	return ""


func _fill_tiles(into: Dictionary, r: Rect2i) -> void:
	for x in range(r.position.x, r.end.x):
		for y in range(r.position.y, r.end.y):
			into[Vector2i(x, y)] = true


## Same standing spots as ShopWorld uses: middle of each side.
func _touches(r: Rect2i, reached: Dictionary) -> bool:
	var mid := r.position + r.size / 2
	return reached.has(Vector2i(mid.x, r.end.y)) or reached.has(Vector2i(mid.x, r.position.y - 1)) \
		or reached.has(Vector2i(r.position.x - 1, mid.y)) or reached.has(Vector2i(r.end.x, mid.y))


## Turns the held piece, or the one under the cursor when nothing is held.
func rotate_build(tile: Vector2i) -> void:
	if is_open or build_mode == "none" or build_mode == "remove":
		return
	if not get_build_held().is_empty():
		build_rot = 1 - build_rot
		SoundFx.play_click()
		return
	var o := furniture_at(tile)
	if o.is_empty():
		return
	if o["def_id"] == "counter":
		toast_emitted.emit("계산대는 돌릴 수 없습니다 (이동만 가능).")
		return
	var rot := 1 - int(o["rot"])
	var err := placement_error(str(o["def_id"]), int(o["tx"]), int(o["ty"]), rot, str(o["id"]))
	if err != "":
		toast_emitted.emit(err)
		return
	o["rot"] = rot
	save_game()
	SoundFx.play_shelf_stock()
	layout_changed.emit()


## With a held piece the tile is its top-left corner; otherwise it is the tile that was clicked.
func handle_floor_tile_click(col: int, row: int) -> bool:
	if is_open or build_mode == "none":
		return false
	var objs: Array = data["layout"]["objects"]
	var existing := furniture_at(Vector2i(col, row))

	if build_mode == "move":
		if build_moving_obj_id == "":
			if existing.is_empty():
				toast_emitted.emit("옮길 가구를 먼저 선택하세요!")
				return false
			build_moving_obj_id = str(existing["id"])
			build_rot = int(existing["rot"])
			SoundFx.play_click()
			layout_changed.emit()
			return true
		var held := get_build_held()
		var rot := 0 if held["def_id"] == "counter" else build_rot
		var err := placement_error(str(held["def_id"]), col, row, rot, build_moving_obj_id)
		if err != "":
			toast_emitted.emit(err)
			return false
		held["tx"] = col
		held["ty"] = row
		held["rot"] = rot
		build_moving_obj_id = ""
		save_game()
		SoundFx.play_shelf_stock()
		layout_changed.emit()
		state_changed.emit()
		return true

	if build_mode == "place" and build_place_def_id != "":
		var def := FurnitureCatalog.find(build_place_def_id)
		if def.is_empty():
			return false
		var err := placement_error(build_place_def_id, col, row, build_rot)
		if err != "":
			toast_emitted.emit(err)
			return false
		if Diner.on() and Diner.here.unpacking():
			Diner.here.unpack(col, row, build_rot)
			return true
		var cost: int = int(def["cost"])
		if int(data["cash"]) < cost:
			toast_emitted.emit("설치 자금(₩%s)이 부족합니다." % format_won(cost))
			return false
		data["cash"] = int(data["cash"]) - cost
		var serial := 1
		for o in objs:
			serial = maxi(serial, str(o["id"]).get_slice("#", 1).to_int() + 1)
		var new_obj := {
			"id": "%s#%d" % [def["id"], serial],
			"def_id": def["id"],
			"kind": def["kind"],
			"tx": col,
			"ty": row,
			"rot": build_rot,
		}
		if def["kind"] == "shelf":
			new_obj["items"] = []
		objs.append(new_obj)
		save_game()
		SoundFx.play_shelf_stock()
		layout_changed.emit()
		state_changed.emit()
		toast_emitted.emit("%s 설치 완료! (-₩%s)%s" % [def["name_ko"], format_won(cost), " 배치를 마치고 매대 앞에서 [E]로 상품을 고르세요." if def["kind"] == "shelf" else ""])
		return true

	if build_mode == "remove":
		if existing.is_empty():
			return false
		if existing["kind"] == "counter":
			toast_emitted.emit("계산대는 철거할 수 없습니다 (이동만 가능).")
			return false
		var shelf_cnt := 0
		for o in objs:
			if o["kind"] == "shelf":
				shelf_cnt += 1
		if existing["kind"] == "shelf" and shelf_cnt <= 2:
			toast_emitted.emit("최소 2개 이상의 진열대는 유지해야 합니다.")
			return false
		if existing["kind"] in ["kitchen", "table"] and objs.filter(func(o): return o["def_id"] == existing["def_id"]).size() <= 1:
			toast_emitted.emit("하나 남은 것은 철거할 수 없습니다. 이동만 할 수 있어요.")
			return false
		var def := FurnitureCatalog.find(str(existing["def_id"]))
		var refund := int(int(def.get("cost", 100000)) * 0.5)
		objs.erase(existing)
		# Products that stood only here move to free slots elsewhere
		var homeless := []
		for item_id in existing.get("items", []):
			if shelves_with_item(item_id).is_empty():
				var free := get_shelves().filter(func(o): return shelf_accepts(o, item_id))
				if free.is_empty():
					homeless.append(find_item(item_id)["name_ko"])
				else:
					free[0]["items"].append(item_id)
		data["cash"] = int(data["cash"]) + refund
		save_game()
		SoundFx.play_click()
		layout_changed.emit()
		state_changed.emit()
		toast_emitted.emit(("철거 완료 (+₩%s 환급)" % format_won(refund)) + ("" if homeless.is_empty() else " 놓을 칸이 없어 진열에서 빠진 상품: " + ", ".join(homeless)))
		return true

	return false


func apply_floor_theme(theme_id: String) -> bool:
	if is_open:
		return false
	for th in FLOOR_THEMES:
		if th["id"] == theme_id:
			var unlocked: Array = data["layout"]["unlocked_themes"]
			if not unlocked.has(theme_id):
				var cost: int = int(th["cost"])
				if int(data["cash"]) < cost:
					toast_emitted.emit("바닥 시공 자금이 부족합니다.")
					return false
				data["cash"] = int(data["cash"]) - cost
				unlocked.append(theme_id)
			data["layout"]["floor_theme"] = theme_id
			save_game()
			SoundFx.play_shelf_stock()
			layout_changed.emit()
			state_changed.emit()
			toast_emitted.emit("바닥 테마 '%s' 적용 완료!" % th["name_ko"])
			return true
	return false


## Goods with one piece or none left, counting the boxes on their way, that still fit in the delivery area.
func running_low(items: Array) -> Array:
	var coming := {}
	for b in data["delivery_boxes"]:
		coming[b["item_id"]] = int(coming.get(b["item_id"], 0)) + int(b["quantity"])
	return items.filter(func(it): return int(it["stock"]) + int(coming.get(it["id"], 0)) <= 1).slice(0, maxi(0, box_limit() - data["delivery_boxes"].size()))


func box_cost(item: Dictionary) -> int:
	return int(item["wholesale_cost"]) * box_size(item)


## One box of each, as far as the money goes.
func order_boxes(items: Array) -> void:
	for it in items:
		if box_cost(it) <= int(data["cash"]):
			order_delivery_box(it["id"], box_size(it))


func order_delivery_box(item_id: String, qty: int) -> bool:
	if (is_open and not has_staff("stocker")) or qty <= 0: # during opening hours somebody has to unpack it
		return false
	var boxes: Array = data["delivery_boxes"]
	if boxes.size() >= box_limit():
		toast_emitted.emit("배송 구역이 가득 찼습니다! 먼저 박스를 입고해 주세요.")
		return false
	var item := find_item(item_id)
	if item.is_empty():
		return false
	var total_cost: int = int(item["wholesale_cost"]) * qty
	if int(data["cash"]) < total_cost:
		toast_emitted.emit("발주 자금이 부족합니다.")
		return false
	data["cash"] = int(data["cash"]) - total_cost
	boxes.append({
		"id": "box-%d-%d" % [int(data["day"]), Time.get_ticks_msec() + boxes.size()],
		"item_id": item["id"],
		"item_name": item["name_ko"],
		"quantity": qty,
		"unit_cost": int(item["wholesale_cost"]),
		"arrived_day": int(data["day"]),
	})
	save_game()
	SoundFx.play_box_pickup()
	boxes_changed.emit()
	state_changed.emit()
	toast_emitted.emit("\"%s\" %d개 배송 박스 도착! %s" % [item["name_ko"], qty, "준호가 진열합니다." if has_staff("stocker") else "[E]로 들고 선반에 진열하세요."])
	return true


## Boxes in the delivery zone that nobody is carrying.
func waiting_boxes() -> Array:
	return data.get("delivery_boxes", []).filter(func(b): return not str(b["id"]) in [carrying_box_id, stocker_box_id] and not cart.has(str(b["id"])))


const CART_BOXES := 4


## From the third stage on the shopkeeper takes several boxes for one corner at a time.
func pickup_delivery_box() -> bool:
	if is_open:
		return false
	if carrying_box_id != "":
		toast_emitted.emit("이미 박스를 들고 있습니다! 선반 앞에서 [E]로 먼저 진열하세요.")
		return false
	var boxes: Array = data["delivery_boxes"]
	if boxes.is_empty():
		toast_emitted.emit("배송 구역에 박스가 없습니다. 사무실 PC에서 발주하세요!")
		return false
	var waiting := waiting_boxes()
	if waiting.is_empty():
		toast_emitted.emit("준호가 마지막 박스를 옮기고 있습니다.")
		return false
	var b: Dictionary = waiting[0]
	carrying_box_id = str(b["id"])
	if shop_stage() > 2:
		var corner := corner_of(find_item(str(b["item_id"])))
		cart = waiting_boxes().filter(func(x): return corner_of(find_item(str(x["item_id"]))) == corner).slice(0, CART_BOXES - 1).map(func(x): return str(x["id"]))
	SoundFx.play_box_pickup()
	boxes_changed.emit()
	state_changed.emit()
	if not cart.is_empty():
		toast_emitted.emit("같은 코너의 박스 %d개를 한 번에 들었어요! 매대 앞에서 [E]로 진열하세요." % (cart.size() + 1))
		return true
	toast_emitted.emit("\"%s\" 박스(%d개) 들기 완료! 선반 앞에서 [E]로 진열하세요." % [b["item_name"], int(b["quantity"])])
	return true


func get_carried_item() -> Dictionary:
	return get_box_item(carrying_box_id)


func get_box_item(box_id: String) -> Dictionary:
	for b in data.get("delivery_boxes", []):
		if str(b["id"]) == box_id:
			return find_item(str(b["item_id"]))
	return {}


## Without a shelf the box goes to the first one that takes it.
func stock_carried_box(shelf: Dictionary = {}) -> bool:
	if carrying_box_id == "":
		return false
	var box_id := carrying_box_id
	if get_box_item(box_id).is_empty():
		_next_in_cart()
		return false
	if not _unpack_box(box_id, shelf):
		return false
	# Whatever else goes on this shelf is unpacked in the same go
	for id in cart.duplicate():
		if not shelf.is_empty() and shelf_accepts(shelf, str(get_box_item(id).get("id", ""))) and _unpack_box(id, shelf):
			cart.erase(id)
	_next_in_cart()
	return true


func _next_in_cart() -> void:
	carrying_box_id = "" if cart.is_empty() else str(cart.pop_front())
	boxes_changed.emit()
	state_changed.emit()


## The first waiting box that some shelf can take ({} when there is nothing to do).
func next_stocker_box() -> Dictionary:
	for b in data.get("delivery_boxes", []):
		if str(b["id"]) != carrying_box_id and not cart.has(str(b["id"])) and get_shelves().any(func(o): return shelf_accepts(o, str(b["item_id"]))):
			return b
	return {}


func stocker_pick_up() -> void:
	stocker_box_id = str(next_stocker_box().get("id", ""))
	boxes_changed.emit()
	state_changed.emit()


func stocker_put_down() -> void:
	stocker_box_id = ""
	boxes_changed.emit()


func stocker_unpack(shelf: Dictionary) -> void:
	var box_id := stocker_box_id
	stocker_box_id = ""
	if not _unpack_box(box_id, shelf):
		boxes_changed.emit()


func _unpack_box(box_id: String, shelf: Dictionary) -> bool:
	var boxes: Array = data["delivery_boxes"]
	var target_idx := -1
	for i in range(boxes.size()):
		if str(boxes[i]["id"]) == box_id:
			target_idx = i
			break
	if target_idx == -1:
		return false
	var b: Dictionary = boxes[target_idx]
	var item := find_item(str(b["item_id"]))
	if item.is_empty():
		return false
	var item_id := str(item["id"])
	if shelf.is_empty():
		var takers := shelves_with_item(item_id)
		takers.append_array(get_shelves().filter(func(o): return shelf_accepts(o, item_id)))
		if not takers.is_empty():
			shelf = takers[0]
	if shelf.is_empty() or not shelf_accepts(shelf, item_id):
		toast_emitted.emit("이 매대에는 빈 진열 칸이 없습니다.")
		return false
	if not shelf["items"].has(item_id):
		shelf["items"].append(item_id)
	var had := int(item["stock"])
	var got := int(b["quantity"])
	item["avg_cost"] = roundi((had * float(item["avg_cost"]) + got * float(b.get("unit_cost", item["wholesale_base"]))) / (had + got))
	item["stock"] = had + got
	var learned: bool = not item.get("story_known", false) and get_brand(item).has("secret")
	if learned:
		item["story_known"] = true
	boxes.remove_at(target_idx)
	if carrying_box_id == box_id:
		carrying_box_id = ""
	save_game()
	SoundFx.play_shelf_stock()
	boxes_changed.emit()
	layout_changed.emit()
	state_changed.emit()
	toast_emitted.emit("\"%s\" +%d개 선반 진열 완료! (현재 재고 %d개)" % [item["name_ko"], int(b["quantity"]), int(item["stock"])] + ("\n알게 된 사연: " + item_story(item) if learned else ""))
	return true


func set_item_price(item_id: String, new_price: int) -> void:
	if is_open:
		return
	var item := find_item(item_id)
	if item.is_empty():
		return
	var rec: int = int(item["recommended_price"])
	item["player_price"] = clampi(int(round(float(new_price) / 500.0)) * 500, int(rec * 0.6), int(rec * 1.8))
	save_game()
	state_changed.emit()


func hire_staff(role: String) -> bool:
	if is_open:
		return false
	for s in data["staff"]:
		if s["role"] == role:
			toast_emitted.emit("이미 해당 직원이 근무 중입니다.")
			return false
	var fee := Diner.here.fee_of(role) if Diner.on() else int(MarketRules.STAFF[role]["fee"])
	if int(data["cash"]) < fee:
		toast_emitted.emit("채용 계약금(₩%s)이 부족합니다." % format_won(fee))
		return false
	data["cash"] = int(data["cash"]) - fee
	data["staff"].append({
		"id": "staff-%s" % role,
		"name": MarketRules.STAFF[role]["name"],
		"role": role,
	})
	save_game()
	SoundFx.play_coin()
	state_changed.emit()
	layout_changed.emit()
	toast_emitted.emit("%s %s 채용 완료!" % [MarketRules.STAFF[role]["title"], MarketRules.STAFF[role]["name"]])
	return true


# === OPEN BUSINESS DAY (09:00 ~ 21:00) ===
func open_business_day() -> void:
	if is_open or data.is_empty() or is_closed_down():
		return
	if Diner.on() and not Diner.here.practice and not Diner.here.may_open():
		return
	build_mode = "none"
	build_moving_obj_id = ""
	carrying_box_id = ""
	cart = []
	is_open = true
	data["trend_locked_day"] = int(data["day"])
	clock_hour = 9.0
	next_event_idx = 0
	checkout_queue = []
	completed_checkout_ids = []
	active_visits = []
	active_consult = {}
	consult_spawned = false
	consult_ready = false
	day_revenue = 0
	day_goods_cost = 0
	day_lost_to_rival = 0
	day_lost_to_price = 0
	day_lost_to_budget = 0
	day_lost_to_wait = 0
	cashier_timer = 0.0
	day_sold_count = 0
	day_ai_sales = 0
	day_organic_sales = 0
	day_visitors = 0
	day_reviews = []
	live_logs = ["09:00 \"%s\" 문을 열었어요!" % data["shop_name"]]
	data["ai_day"] = AiReport.fresh()
	if Diner.on():
		Diner.here.kept()["evening"] = false
		live_logs = ["\"%s\" 문을 열었어요!" % data["shop_name"]]
		clock_hour = float(Diner.here.book["day"]["open_hour"])
		Diner.here.open_day()
		save_game()
		SoundFx.play_doorbell()
		day_opened.emit()
		layout_changed.emit()
		state_changed.emit()
		return

	for it in data["items"]:
		it["daily_sold"] = 0

	# Build deterministic daily visitor timeline (guaranteed early buyers when shelves have stock!)
	day_timeline = _generate_day_timeline()
	var kinds: int = data["items"].filter(is_for_sale).size()
	data["few_kinds"] = kinds if kinds < kinds_wanted() else 0
	if kinds < kinds_wanted():
		toast_emitted.emit("살 수 있는 상품이 %d종뿐이라 손님이 덜 와요. %d종은 있어야 해요." % [kinds, kinds_wanted()])
	save_game()
	SoundFx.play_doorbell()
	day_opened.emit()
	layout_changed.emit()
	state_changed.emit()


func _generate_day_timeline() -> Array:
	var events: Array = []
	var stocked_items: Array = []
	for idx in range(data["items"].size()):
		if is_for_sale(data["items"][idx]):
			stocked_items.append({"item": data["items"][idx]})
	if stocked_items.is_empty():
		return events

	var day_num: int = int(data["day"])
	var citizens: Array = data["citizens"]
	var total_shoppers := mini(stage_rules(shop_stage())["shoppers"], citizens.size() - 1)
	var consult_id := str(get_consult_citizen()["id"])
	var visitors: Array = []
	for c in citizens: # the consulting customer and whoever comes for a promise are not also ordinary shoppers
		if str(c["id"]) != consult_id and not _promised_today(c):
			visitors.append(c)
	visitors.sort_custom(func(a, b): return _visit_wish(a) > _visit_wish(b))
	if data.get("bad_word", false):
		total_shoppers -= 1
	total_shoppers = mini(roundi(total_shoppers * minf(1.0, float(stocked_items.size()) / kinds_wanted())), visitors.size())

	for k in range(total_shoppers):
		var cit: Dictionary = visitors[k]
		var hour := 9.25 + float(k) * 8.7 / maxf(1.0, total_shoppers - 1.0)
		var arch := str(cit["archetype"])
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([int(data.get("seed", 0)), day_num, k])
		var follows_ai: bool = arch == "ai_devotee" or arch == "trend_chaser"
		var corner := wanted_corner(cit)
		var here := stocked_items.filter(func(s): return corner_of(s["item"]) == corner)
		var missing := here.is_empty()
		if missing:
			here = stocked_items
		var by_ai: Array = here.duplicate()
		by_ai.sort_custom(func(a, b): return float(a["item"]["ai_visibility"]) > float(b["item"]["ai_visibility"]))
		var memory: Dictionary = cit.get("memory", {})
		var fresh := here.filter(func(s): return s["item"]["id"] != memory.get("bought", "")) # nobody needs the same thing twice in a row
		if fresh.is_empty():
			fresh = here
		var it: Dictionary = by_ai[0]["item"] if follows_ai else _pick_for(arch, fresh, rng)
		var was_ai := follows_ai or float(it["ai_visibility"]) >= 0.65
		var ask := get_ai_ask(cit)
		var says := ""
		if not ask.is_empty():
			var named := find_item(str(ask["item_id"]))
			var rest := here.filter(func(s): return s["item"] != named)
			was_ai = int(ask["place"]) == 1 or (int(ask["place"]) > 1 and (rest.is_empty() or rng.randf() < MarketRules.HESITATE_TAKES))
			var rest_fresh := rest.filter(func(s): return s["item"]["id"] != memory.get("bought", ""))
			it = named if was_ai else _pick_for(arch, rest if rest_fresh.is_empty() else rest_fresh, rng)
			if int(ask["place"]) == 1:
				says = "%s에서 %s 1위래요." % [ask["ai_name"], short_name(named)]
			elif int(ask["place"]) > 1:
				says = "%s도 추천받긴 했어요." % short_name(named)
			elif missing:
				says = "%s 보러 왔는데 없네요. 다른 거라도 볼게요." % Catalog.corner(corner)["wants"]
			elif str(ask["question"]) == "":
				says = "%s 좀 보러 왔어요." % Catalog.corner(corner)["wants"]
			else:
				says = NOT_NAMED_WORDS[(k + day_num) % NOT_NAMED_WORDS.size()] % str(Catalog.corner(corner).get("wants", "물건"))
		if memory.get("mood", "") == "sold_out" and is_for_sale(find_item(str(memory["item_id"]))):
			it = find_item(str(memory["item_id"]))
			was_ai = false
			says = "%s, 이제 있네요!" % short_name(it)

		# Too dear, or cheaper next door: they look at something else once, and leave if that is no better
		var put_back := {}
		var why := _refusal(str(cit["id"]), arch, it)
		if why != "":
			var others := here.filter(func(s): return s["item"] != it and _refusal(str(cit["id"]), arch, s["item"]) != "budget")
			var second: Dictionary = {}
			if not others.is_empty() and not (was_ai and arch in MarketRules.LEAVES_WITHOUT_TOP):
				var low := others.filter(func(s): return stands_on(str(s["item"]["id"]), "shelf_low"))
				second = _pick_for(arch, others if low.is_empty() else low, rng)
			if second.is_empty() or _refusal(str(cit["id"]), arch, second) != "":
				events.append({
					"id": "ev-%d-%d" % [day_num, k],
					"hour": hour,
					"kind": "too_expensive",
					"why": why,
					"citizen_id": cit["id"],
					"citizen_name": cit["name"],
					"archetype": arch,
					"is_regular": cit["is_regular"],
					"item_id": it["id"] if second.is_empty() else second["id"],
					"item_name": it["name_ko"],
					"put_back_id": "" if second.is_empty() else it["id"],
					"says": says,
					"hello": greeting(cit),
					"ask_place": int(ask.get("place", 1)),
				})
				continue
			put_back = it
			it = second
			was_ai = false
		events.append({
			"id": "ev-%d-%d" % [day_num, k],
			"hour": hour,
			"kind": "buy",
			"citizen_id": cit["id"],
			"citizen_name": cit["name"],
			"archetype": cit["archetype"],
			"is_regular": cit["is_regular"],
			"item_id": it["id"],
			"item_name": it["name_ko"],
			"price": int(it["player_price"]),
			"was_ai": was_ai,
			"put_back_id": put_back.get("id", ""), # looked at first, too dear
			"says": says,
			"hello": greeting(cit),
			"ask_place": int(ask.get("place", 1)),
			"bubble": "AI 추천템!" if was_ai else ("♥ 역시 단골집!" if cit["is_regular"] else "오! 괜찮네!"),
		})
	for ev in events:
		ev.merge(_heard_from_ai(find_citizen(str(ev["citizen_id"]))))
	events.append_array(_extra_visits(stocked_items, visitors.slice(total_shoppers)))
	events.sort_custom(func(a, b): return a["hour"] < b["hour"])
	return events


## Which AI sent this customer, and for which of our products, in stock or not.
func _heard_from_ai(cit: Dictionary) -> Dictionary:
	var ask := get_ai_ask(cit, false)
	if ask.is_empty(): # an invented ranking: its followers want the first of the list
		var top := asked_for(str(cit["id"]))
		return {} if top == "" else {"ai_name": cit["preferred_ai_name"], "ai_item": top, "ai_sold_out": not is_for_sale(find_item(top))}
	if str(ask["question"]) == "":
		return {}
	return {"ai_name": ask["ai_name"], "ai_item": ask["item_id"], "ai_sold_out": ask["item_id"] != "" and not is_for_sale(find_item(str(ask["item_id"])))}


func _pick_for(archetype: String, stocked: Array, rng: RandomNumberGenerator) -> Dictionary:
	var made_for := stocked.filter(func(s): return archetype in get_brand(s["item"]).get("fans", []))
	var pool: Array = (made_for if not made_for.is_empty() and rng.randf() < MarketRules.FAN_SHARE else stocked).duplicate()
	for s in pool.duplicate():
		if stands_on(str(s["item"]["id"]), "shelf_round"):
			for i in range(MarketRules.ROUND_PULL - 1):
				pool.append(s)
	return pool[rng.randi() % pool.size()]["item"]


func stands_on(item_id: String, def_id: String) -> bool:
	return shelves_with_item(item_id).any(func(o): return o["def_id"] == def_id)


## Why this customer does not pay today's price ("" when they do).
func _refusal(cit_id: String, archetype: String, item: Dictionary, advised: bool = false) -> String:
	var trust := MarketRules.ADVICE_TRUST if advised else 0.0
	if find_citizen(cit_id).get("is_regular", false):
		trust += MarketRules.REGULAR_PRICE_TRUST
	if stands_on(str(item["id"]), "shelf_glass"):
		trust += MarketRules.GLASS_TRUST
	var money := float(budget_of(cit_id, archetype, corner_of(item)))
	if str(item["id"]) == asked_for(cit_id): # they looked it up before coming, so they know what it costs
		money = maxf(money, float(item["recommended_price"]) * MarketRules.KNOWS_PRICE)
	var budget := money * (1.0 + (MarketRules.BUDGET_STRETCH if advised else 0.0))
	return MarketRules.refused_because(archetype, item, _daily_roll("price", cit_id), trust, budget)


## The product this customer's AI sent them for ("" when it named nothing we sell).
func asked_for(cit_id: String) -> String:
	var cit := find_citizen(cit_id)
	if cit.is_empty():
		return ""
	if is_measured_shop():
		return str(get_ai_ask(cit)["item_id"])
	return str(get_top_trend_item(wanted_corner(cit)).get("id", "")) if cit["archetype"] in ["ai_devotee", "trend_chaser"] else ""


func find_citizen(cit_id: String) -> Dictionary:
	for c in data["citizens"]:
		if str(c["id"]) == cit_id:
			return c
	return {}


func _promised_today(cit: Dictionary) -> bool:
	return int(cit.get("promise", {}).get("day", 0)) == int(data["day"])


## Who feels like coming today: trust brings people back, a bad memory keeps them away for a while.
func _visit_wish(cit: Dictionary) -> float:
	var wish := _daily_roll("visit", str(cit["id"])) + float(cit["shop_trust"]) * MarketRules.TRUST_VISITS
	var memory: Dictionary = cit.get("memory", {})
	if memory.get("mood", "") in ["sad", "waited"] and int(data["day"]) - int(memory["day"]) <= MarketRules.GRUDGE_DAYS:
		wish -= MarketRules.GRUDGE
	return wish


## The neighbours say hello on their first visit; the others just come in.
func first_words(cit: Dictionary) -> String:
	if cit["archetype"] != "regular":
		return ""
	return ["여기 새로 생겼네요? 구경 왔어요.", "안녕하세요, 이 동네 살아요. 처음 와 봐요.", "개업하셨네요! 한번 들러 봤어요."][absi(str(cit["id"]).hash()) % 3]


## What a returning customer says at the door.
func greeting(cit: Dictionary) -> String:
	var memory: Dictionary = cit.get("memory", {})
	if memory.is_empty():
		return first_words(cit)
	var what := short_name(find_item(str(memory["item_id"])))
	match str(memory["mood"]):
		"happy":
			return "지난번 %s, 정말 잘 쓰고 있어요!" % what
		"sad":
			return "지난번 %s, 솔직히 좀 아쉬웠어요." % what
		"waited":
			return "오늘은 줄이 안 길겠죠?"
		"sold_out":
			return "지난번에 못 산 %s, 들어왔나요?" % what
		"left":
			return "오늘은 값이 좀 괜찮나요?"
	return "또 구경하러 왔어요."


## 0 to 1: how pleased somebody is with what they bought.
func satisfaction(archetype: String, item: Dictionary, price: int, was_ai: bool) -> float:
	var over := float(price) / float(item["recommended_price"]) - 1.0
	var kinds := {}
	for o in data["layout"]["objects"]:
		if o["kind"] == "decor":
			kinds[o["def_id"]] = true
	var joy := MarketRules.JOY_QUALITY * float(item["true_quality"])
	joy += MarketRules.JOY_TASTE * (1.0 if archetype in get_brand(item).get("fans", []) else 0.4)
	joy += MarketRules.JOY_PRICE * clampf(0.7 - over * 2.0, 0.0, 1.0)
	joy += MarketRules.JOY_DECOR * minf(1.0, kinds.size() / 4.0)
	if was_ai and archetype in ["ai_devotee", "trend_chaser"] and float(item["true_quality"]) < MarketRules.HYPE_QUALITY:
		joy -= MarketRules.JOY_HYPE
	return clampf(joy, 0.0, 1.0)


## Every visit leaves a memory: it changes trust, the next greeting and what people tell each other.
func _remember(ev: Dictionary, mood: String, item: Dictionary, extra: float = 0.0) -> void:
	var cit := find_citizen(str(ev["citizen_id"]))
	if cit.is_empty():
		return
	var bought := str(cit.get("memory", {}).get("bought", ""))
	cit["memory"] = {
		"day": int(data["day"]), "mood": mood, "item_id": item.get("id", ""),
		"bought": item["id"] if mood in ["happy", "okay", "sad"] else bought,
	}
	cit["visits"] = int(cit.get("visits", 0)) + 1
	cit["shop_trust"] = clampf(float(cit["shop_trust"]) + float(MarketRules.TRUST[mood]) + extra, 0.0, 1.0)
	if mood == "happy" and _daily_roll("tells", str(ev["id"])) < MarketRules.TELLS_FRIENDS:
		data.get_or_add("talk", []).append({"from": cit["name"], "item_id": item["id"]})
	elif mood in ["sad", "waited"]:
		data["grumbles"] = int(data.get("grumbles", 0)) + 1
	if not cit["is_regular"] and float(cit["shop_trust"]) >= MarketRules.REGULAR_FROM:
		cit["is_regular"] = true
		ev["became_regular"] = true
		data.get_or_add("new_regulars", []).append(cit["name"])
	elif cit["is_regular"] and float(cit["shop_trust"]) < MarketRules.REGULAR_LOST:
		cit["is_regular"] = false
		_push_log("%s님의 발길이 뜸해질 것 같습니다." % cit["name"])
	AiReport.shopper_left(ev, mood)
	_recompute_meters()


## A regular who is in the shop right now and may talk this undecided shopper round ("" = nobody).
func vouching_regular(ev: Dictionary) -> String:
	if _daily_roll("vouch", str(ev["id"])) >= MarketRules.VOUCH_SHARE:
		return ""
	for v in active_visits:
		if v["citizen_id"] != ev["citizen_id"] and find_citizen(str(v["citizen_id"])).get("is_regular", false) and v["kind"] == "buy":
			return str(v["citizen_id"])
	return ""


func regular_count() -> int:
	return data["citizens"].filter(func(c): return c["is_regular"]).size()


## What this customer has to spend today.
func budget_of(cit_id: String, archetype: String, corner: String) -> int:
	var sum := 0.0
	var goods := items_in(corner)
	for it in goods:
		sum += float(it["recommended_price"])
	var spread := 1.0 + MarketRules.BUDGET_SPREAD * (2.0 * _daily_roll("budget", cit_id) - 1.0)
	return roundi(sum / maxi(1, goods.size()) * float(MarketRules.BUDGET.get(archetype, 2.0)) * float(find_citizen(cit_id).get("wallet", 1.0)) * spread / 1000.0) * 1000


## 0 to 1, the same all day for the same question about the same thing.
func _daily_roll(what: String, id: String) -> float:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([what, int(data.get("seed", 0)), int(data["day"]), id])
	return rng.randf()


## How far below the usual price (or the neighbour's, if lower) the product is sold.
func bargain_cut(item: Dictionary) -> float:
	var usual := float(item["recommended_price"])
	if int(item.get("rival_price", 0)) > 0:
		usual = minf(usual, float(item["rival_price"]))
	return 1.0 - float(item["player_price"]) / usual


## Chance that today's low price brings one more shopper in for this product.
func bargain_chance(item: Dictionary) -> float:
	var cut := bargain_cut(item)
	return minf(1.0, cut / MarketRules.BARGAIN_SURE) if cut >= MarketRules.BARGAIN_FROM else 0.0


## Shoppers who only come in because of a low price or a window display.
func _extra_visits(stocked: Array, free_citizens: Array) -> Array:
	var out := []
	for c in data["citizens"]:
		if _promised_today(c) and is_for_sale(find_item(str(c["promise"]["item_id"]))):
			var it := find_item(str(c["promise"]["item_id"]))
			out.append({
				"id": "ev-%d-p" % int(data["day"]), "hour": 9.6, "kind": "buy",
				"citizen_id": c["id"], "citizen_name": c["name"], "archetype": c["archetype"], "is_regular": c["is_regular"],
				"item_id": it["id"], "item_name": it["name_ko"], "price": int(it["player_price"]),
				"was_ai": false, "put_back_id": "", "promised": true,
				"says": "약속한 %s, 들어왔죠?" % short_name(it), "ask_place": 1,
			})
	var reasons := []
	for r in data.get("rumors", []):
		var talked := find_item(str(r["item_id"]))
		if is_for_sale(talked):
			reasons.append([talked, "%s님이 %s 좋다고 해서 왔어요." % [r["from"], short_name(talked)], -1.0 + _daily_roll("order", str(r["from"]))])
	for s in stocked:
		var it: Dictionary = s["item"]
		if _daily_roll("bargain", str(it["id"])) < bargain_chance(it):
			reasons.append([it, "%s, 여기가 싸다면서요?" % short_name(it), _daily_roll("order", str(it["id"]))])
		elif stands_on(str(it["id"]), "shelf_window") and _daily_roll("window", str(it["id"])) < MarketRules.WINDOW_DRAW:
			reasons.append([it, "창가에 있는 %s 보고 들어왔어요." % short_name(it), _daily_roll("order", str(it["id"]))])
	reasons.sort_custom(func(a, b): return a[2] < b[2])
	for i in range(mini(mini(reasons.size(), free_citizens.size()), MarketRules.MAX_EXTRA_SHOPPERS)):
		var cit: Dictionary = free_citizens[i]
		var it: Dictionary = reasons[i][0]
		var others := stocked.filter(func(s): return s["item"] != it and corner_of(s["item"]) == corner_of(it))
		if bargain_chance(it) > 0.0 and not others.is_empty() and reasons[i][2] >= 0.0 and _daily_roll("looks_on", str(it["id"])) < MarketRules.BARGAIN_LOOKS_ON:
			var rng := RandomNumberGenerator.new()
			rng.seed = hash([int(data.get("seed", 0)), int(data["day"]), str(it["id"])])
			it = _pick_for(str(cit["archetype"]), others, rng)
		var why := _refusal(str(cit["id"]), str(cit["archetype"]), it)
		out.append({
			"id": "ev-%d-x%d" % [int(data["day"]), i],
			"hour": 9.8 + 9.0 * fposmod(float(reasons[i][2]), 1.0),
			"kind": "buy" if why == "" else "too_expensive",
			"why": why,
			"citizen_id": cit["id"],
			"citizen_name": cit["name"],
			"archetype": cit["archetype"],
			"is_regular": cit["is_regular"],
			"item_id": it["id"],
			"item_name": it["name_ko"],
			"price": int(it["player_price"]),
			"was_ai": false,
			"put_back_id": "",
			"says": reasons[i][1],
			"hello": greeting(cit),
			"ask_place": 1,
		})
	return out


## A shopper put the first product back because of its price and walks on to another.
func note_put_back(ev: Dictionary) -> void:
	var item := find_item(str(ev["put_back_id"]))
	_push_log("%s: \"%s, 생각보다 비싸네요. 다른 것도 볼게요.\"" % [ev["citizen_name"], short_name(item)])
	state_changed.emit()


## A shopper saw the price and walked out without buying.
func leave_over_price(ev: Dictionary) -> void:
	if completed_checkout_ids.has(str(ev["id"])):
		return
	_finish_visit(str(ev["id"]))
	var why := str(ev.get("why", "rival"))
	_count_lost(why)
	var first := find_item(str(ev["put_back_id"]) if str(ev.get("put_back_id", "")) != "" else str(ev["item_id"]))
	var said := "%s: \"%s\"" % [ev["citizen_name"], "%s, %s" % [short_name(first), REFUSAL_WORDS[why]]]
	_push_log(said)
	day_reviews.append(said)
	_remember(ev, "left", first)
	save_game()
	state_changed.emit()


const NOT_NAMED_WORDS := [
	"%s 보러 왔어요. 제 AI가 말한 건 없네요.",
	"%s, 여기서 직접 보고 고를래요.",
	"AI가 말한 건 없어도 %s 많네요.",
	"%s 뭐가 있나 둘러볼게요.",
	"AI 말고 제 눈으로 %s 골라 볼게요.",
]
const REFUSAL_WORDS := {"rival": "옆 가게가 더 싸네요.", "budget": "오늘 가진 돈으로는 안 되겠어요.", "price": "저한테는 비싸네요."}


func _count_lost(why: String) -> void:
	match why:
		"rival":
			day_lost_to_rival += 1
		"budget":
			day_lost_to_budget += 1
		_:
			day_lost_to_price += 1


## The shopkeeper talks to somebody about to leave over the price: match the neighbour's price, explain
## the product, or point to another one that suits them. False when nothing helps.
func advise_shopper(ev: Dictionary) -> bool:
	if ev["kind"] != "too_expensive" or ev.get("advised", false):
		return false
	ev["advised"] = true
	var id := str(ev["citizen_id"])
	var arch := str(ev["archetype"])
	var wanted := find_item(str(ev["item_id"]))
	var pick := {}
	var price := 0
	var said := ""
	if is_for_sale(wanted):
		var why := _refusal(id, arch, wanted, true)
		price = int(wanted["player_price"])
		if int(wanted.get("rival_price", 0)) > 0 and price > int(wanted["rival_price"]) and int(wanted["rival_price"]) <= budget_of(id, arch, corner_of(wanted)):
			pick = wanted
			price = int(wanted["rival_price"])
			said = "옆 가게 값에 맞춰 주신다고요? 그럼 살게요!"
		elif why == "":
			pick = wanted
			said = "설명을 들으니 살 만하네요!"
	if pick.is_empty() and not (arch in MarketRules.LEAVES_WITHOUT_TOP):
		for it in items_in(corner_of(wanted)):
			if it != wanted and is_for_sale(it) and _refusal(id, arch, it, true) == "" and (pick.is_empty() or _suits(arch, it) > _suits(arch, pick)):
				pick = it
		if not pick.is_empty():
			price = int(pick["player_price"])
			said = "%s요? 그것도 좋네요!" % short_name(pick)
	if pick.is_empty():
		_push_log("%s: \"말씀은 고맙지만, 다음에 올게요.\"" % ev["citizen_name"])
		return false
	ev["kind"] = "buy"
	ev["item_id"] = pick["id"]
	ev["item_name"] = pick["name_ko"]
	ev["price"] = price
	ev["was_ai"] = false
	ev["put_back_id"] = ""
	ev["from_advice"] = true
	_push_log("%s: \"%s\"" % [ev["citizen_name"], said])
	save_game()
	state_changed.emit()
	return true


func _suits(archetype: String, item: Dictionary) -> float:
	return float(item["true_quality"]) + (1.0 if archetype in get_brand(item).get("fans", []) else 0.0)


## Nobody came to the register in time.
func leave_queue(ev: Dictionary) -> void:
	if not checkout_queue.has(ev):
		return
	checkout_queue.erase(ev)
	ev["gave_up"] = true
	_finish_visit(str(ev["id"]))
	day_lost_to_wait += 1
	_remember(ev, "waited", find_item(str(ev["item_id"])))
	var said := "%s: \"줄이 너무 기네요. 다음에 올게요.\"" % ev["citizen_name"]
	_push_log(said)
	day_reviews.append(said)
	save_game()
	checkout_queue_changed.emit()
	state_changed.emit()


## With real answers, someone whose AI named nothing we carry asks for advice. Stock does not matter here,
## so it stays the same person all day.
func get_consult_citizen() -> Dictionary:
	var citizens: Array = data["citizens"]
	var first := int(data["day"]) * 5 + 2
	if is_measured_shop():
		for i in range(citizens.size()):
			var c: Dictionary = citizens[(first + i) % citizens.size()]
			if int(get_ai_ask(c, false)["place"]) == 0 and not _promised_today(c):
				return c
	for i in range(citizens.size()):
		var c: Dictionary = citizens[(first + i) % citizens.size()]
		if not _promised_today(c):
			return c
	return citizens[first % citizens.size()]


func has_cashier() -> bool:
	return has_staff("cashier")


func has_staff(role: String) -> bool:
	for s in data.get("staff", []):
		if s["role"] == role:
			return true
	return false


func tick_business_day(delta: float) -> void:
	if not is_open or modal_paused or not active_consult.is_empty():
		return
	if Diner.on():
		Diner.here.tick(delta)
		return

	clock_hour += delta * 0.34 * float(sim_speed)
	if has_cashier() and not checkout_queue.is_empty():
		cashier_timer += delta * float(sim_speed)
		if cashier_timer >= MarketRules.CASHIER_SECONDS:
			cashier_timer = 0.0
			complete_checkout_head(false)

	while next_event_idx < day_timeline.size() and float(day_timeline[next_event_idx]["hour"]) <= clock_hour:
		var ev: Dictionary = day_timeline[next_event_idx]
		next_event_idx += 1
		day_visitors += 1
		SoundFx.play_doorbell()
		active_visits.append(ev)
		_push_log("%s님이 가게에 들어옵니다." % ev["citizen_name"] if str(ev.get("says", "")) == "" else "%s: \"%s\"" % [ev["citizen_name"], ev["says"]])
		shopper_spawned.emit(ev)

	# Spawn Consulting Customer around 10:15!
	if not consult_spawned and clock_hour >= 10.15:
		consult_spawned = true
		consult_ready = true
		day_visitors += 1
		SoundFx.play_consult_chime()
		_push_log("손님이 상품 상담을 요청했습니다! 다가가서 [E]를 누르세요!")
		consult_ready_changed.emit(true)
		state_changed.emit()

	# Hold at 21:00 until every customer still in the shop has paid!
	if clock_hour >= 21.0 and not active_visits.is_empty():
		clock_hour = 21.0
		state_changed.emit()
		return

	if clock_hour >= 21.6:
		close_business_day()
		return

	tell_later(delta)


## While the shop is open something changes every frame. The signs and buttons follow ten times a second, so the walking stays smooth.
func tell_later(delta: float) -> void:
	untold += delta
	if untold >= 0.1:
		untold = 0.0
		state_changed.emit()


func enqueue_customer_at_counter(ev: Dictionary) -> void:
	if not is_open:
		return
	var ev_id := str(ev["id"])
	if completed_checkout_ids.has(ev_id) or _is_in_checkout_queue(ev_id):
		return
	var it := find_item(str(ev["item_id"]))
	if it.is_empty() or int(it["stock"]) <= _held_in_queue(str(ev["item_id"])):
		ev["sold_out"] = true
		_remember(ev, "sold_out", it)
		_finish_visit(ev_id)
		_push_log("%s님이 찾던 \"%s\" 상품이 품절입니다." % [ev["citizen_name"], ev["item_name"]])
		state_changed.emit()
		return
	checkout_queue.append(ev)
	checkout_queue_changed.emit()
	state_changed.emit()


func _held_in_queue(item_id: String) -> int:
	return checkout_queue.filter(func(q): return str(q["item_id"]) == item_id).size()


func _finish_visit(ev_id: String) -> void:
	completed_checkout_ids.append(ev_id)
	for v in active_visits:
		if str(v["id"]) == ev_id:
			active_visits.erase(v)
			break


## Last call: nobody new comes in, customers already inside are still served.
func request_close() -> void:
	if not is_open:
		return
	if Diner.on():
		if Diner.here.practice:
			Diner.here.end_practice()
			return
		Diner.here.last_call()
		return
	if active_visits.is_empty():
		close_business_day()
		return
	next_event_idx = day_timeline.size()
	consult_spawned = true
	if consult_ready:
		consult_ready = false
		consult_ready_changed.emit(false)
	clock_hour = maxf(clock_hour, 21.0)
	toast_emitted.emit("마감 준비! 가게 안 손님 %d명의 계산을 마치면 문을 닫습니다." % active_visits.size())
	state_changed.emit()


func _is_in_checkout_queue(ev_id: String) -> bool:
	for q in checkout_queue:
		if str(q["id"]) == ev_id:
			return true
	return false


## Manual Barcode Checkout Completion -> IMMEDIATELY decreases item stock & increases cash balance!
func complete_checkout_head(manual_bonus: bool = true) -> Dictionary:
	if checkout_queue.is_empty():
		return {}
	var head: Dictionary = checkout_queue.pop_front()
	var res := _process_sale_for_event(head, manual_bonus)
	checkout_queue_changed.emit()
	layout_changed.emit()
	state_changed.emit()
	return res


func _process_sale_for_event(ev: Dictionary, manual_bonus: bool) -> Dictionary:
	var ev_id := str(ev["id"])
	if completed_checkout_ids.has(ev_id):
		return {}
	_finish_visit(ev_id)

	var item := find_item(str(ev["item_id"]))
	if item.is_empty() or int(item["stock"]) <= 0:
		return {"sold": false}

	var price: int = int(ev["price"])
	var tip: int = maxi(500, roundi(price * MarketRules.TIP_SELF)) if manual_bonus else roundi(price * MarketRules.TIP_CASHIER)
	var total_gain := price + tip

	_book_sale(item, total_gain)
	if ev.get("was_ai", false):
		day_ai_sales += 1
	else:
		day_organic_sales += 1

	var joy := satisfaction(str(ev["archetype"]), item, price, ev.get("was_ai", false))
	var mood := "happy" if joy >= MarketRules.HAPPY_FROM or ev.get("promised", false) else ("sad" if joy < MarketRules.SAD_BELOW else "okay")
	var extra := 0.0
	if ev.get("from_hidden_pick", false):
		extra += float(MarketRules.TRUST["hidden"])
		data["reputation"] = minf(5.0, float(data["reputation"]) + 0.1)
	if ev.get("from_advice", false):
		extra += float(MarketRules.TRUST["advice"])
	if ev.get("promised", false):
		extra += float(MarketRules.TRUST["promise"])
		find_citizen(str(ev["citizen_id"]))["promise"]["kept"] = true
	ev["mood"] = mood
	_remember(ev, mood, item, extra)

	SoundFx.play_coin()
	sale_completed.emit(total_gain)
	_sell_from_hooks(ev, item)
	_push_log("결제 완료! %s → \"%s\" (재고 %d개 · +₩%s)" % [ev["citizen_name"], item["name_ko"], int(item["stock"]), format_won(total_gain)])
	var by_ai: bool = ev.get("was_ai", false)
	var kind := ""
	if by_ai:
		kind = {"happy": "helped", "sad": "misfit"}.get(mood, "")
	elif ev.get("from_hidden_pick", false) and mood != "sad":
		kind = "found"
	var by_trend: bool = by_ai or item["id"] == get_top_trend_item()["id"]
	_keep_story(by_trend, not by_trend and mood == "happy", kind, ev, short_name(item))
	day_reviews.append("%s: \"%s, %s\"" % [ev["citizen_name"], short_name(item), {"happy": "마음에 쏙 들어요!", "okay": "잘 쓸게요.", "sad": "생각보다 별로네요."}[mood]])
	save_game()
	return {
		"sold": true,
		"item_id": item["id"],
		"item_name": item["name_ko"],
		"stock_after": int(item["stock"]),
		"cash_after": int(data["cash"]),
		"gain": total_gain,
	}


## The look back at the end of the week needs to know why people bought, and who was glad or sorry.
## proud: a very pleased buyer of something this shop chose or made itself. kind: "helped" by an AI, "misfit" because of one, "found" something no AI names, "" for an ordinary sale.
func _keep_story(by_trend: bool, proud: bool, kind: String, who: Dictionary, what: String) -> void:
	if data.has("ending"):
		return
	var week: Dictionary = data.get_or_add("week", {"sales": 0, "trend": 0, "proud": 0, "stories": {}})
	week["sales"] = int(week["sales"]) + 1
	week["trend"] = int(week["trend"]) + int(by_trend)
	week["proud"] = int(week["proud"]) + int(proud)
	if kind != "":
		week["stories"][kind] = {"citizen_id": who["citizen_id"], "name": who["citizen_name"], "what": what}


## How strongly the shop went each way, 1 = clearly.
func way_scores() -> Dictionary:
	var goal: Dictionary = MarketRules.WAYS[("chicken_hq" if not Diner.here.hq().is_empty() else Diner.here.sector) if Diner.on() else "electronics"]
	var week: Dictionary = data.get("week", {})
	var sales := maxf(1.0, float(week.get("sales", 0)))
	return {
		"trend": float(week.get("trend", 0)) / sales / float(goal["trend"]),
		"trust": float(regular_count()) / data["citizens"].size() / float(goal["trust"]),
		"expert": float(week.get("proud", 0)) / sales / float(goal["expert"]),
	}


func way_of_the_shop() -> String:
	var scores := way_scores()
	var best := "mixed"
	for way in scores:
		if scores[way] >= 1.0 and (best == "mixed" or scores[way] > scores[best]):
			best = way
	return best


## One bad night is forgiven: the owner of the building waits a day, and the morning after it is kept to try again.
func _settle_rent(news: Array) -> void:
	if int(data["cash"]) >= 0:
		data.erase("warned")
		data.erase("last_chance")
	elif data.get("warned", false):
		data["ending"] = {"way": "closed", "day": int(data["day"]), "seen": false}
		return
	else:
		data["warned"] = true
		news.append("통장이 비었어요. 건물 주인이 하루만 더 기다려 주겠대요.")
		news.append("내일 마감 때도 통장이 비어 있으면 가게를 닫아야 해요.")
	if int(data["day"]) == MarketRules.ENDING_DAY - 1:
		news.append("내일이면 문을 연 지 일주일이에요.")


## After the receipt of the day. True when the shop has to close for good.
func _look_back() -> bool:
	if int(data["day"]) >= MarketRules.ENDING_DAY and not data.has("ending"):
		data["ending"] = {"way": way_of_the_shop(), "day": int(data["day"]), "seen": false, "scores": way_scores()}
	return is_closed_down()


func _keep_morning() -> void:
	if data.get("warned", false) and not data.has("last_chance"):
		data["last_chance"] = data.duplicate(true)


func is_closed_down() -> bool:
	return str(data.get("ending", {}).get("way", "")) == "closed"


func ending_waits() -> bool:
	return data.has("ending") and not data["ending"].get("seen", false)


## The shop goes on after its first week.
func carry_on() -> void:
	data["ending"]["seen"] = true
	save_game()
	toast_emitted.emit("이제부터는 마음 가는 대로 장사해요. 가게는 그대로예요.")


## Back to the morning after the warning.
func try_last_day_again() -> bool:
	if not is_closed_down() or not data.has("last_chance"):
		return false
	var morning: Dictionary = data["last_chance"]
	data = morning
	data["last_chance"] = morning.duplicate(true)
	save_game()
	return load_game()


func _book_sale(item: Dictionary, gain: int) -> void:
	item["stock"] = maxi(0, int(item["stock"]) - 1)
	item["daily_sold"] = int(item["daily_sold"]) + 1
	item["total_sold"] = int(item["total_sold"]) + 1
	data["cash"] = int(data["cash"]) + gain
	day_revenue += gain
	day_goods_cost += int(item["avg_cost"])
	day_sold_count += 1


## Small things hanging by the counter sometimes go along with the purchase.
func _sell_from_hooks(ev: Dictionary, bought: Dictionary) -> void:
	if _daily_roll("hook", str(ev["id"])) >= MarketRules.HOOK_SHARE:
		return
	for it in data["items"]:
		if it != bought and int(it["player_price"]) <= MarketRules.HOOK_MAX_PRICE and int(it["stock"]) > _held_in_queue(str(it["id"])) and stands_on(str(it["id"]), "shelf_hook"):
			_book_sale(it, int(it["player_price"]))
			day_organic_sales += 1
			sale_completed.emit(int(it["player_price"]))
			_push_log("%s: \"%s도 하나 주세요.\"" % [ev["citizen_name"], short_name(it)])
			return


## Somebody who asked for wireless is not offered a wire, however good it sounds.
func _answers(item: Dictionary, ask: Dictionary) -> bool:
	return not get_brand(item).get("not_for", []).any(func(w): return str(ask.get("question", "")).contains(w))


# === CUSTOMER CONSULTATION (DISCOUNTY-STYLE RPG DIALOGUE) ===
func trigger_consult() -> Dictionary:
	if not active_consult.is_empty() or data.is_empty():
		return active_consult
	var cit := get_consult_citizen()
	var ask := get_ai_ask(cit)
	var corner := wanted_corner(cit)
	if not items_in(corner).any(is_for_sale): # nothing left there: talk about what the shop does have
		for it in data["items"]:
			if is_for_sale(it):
				corner = corner_of(it)
				break
	var top_ai := get_top_trend_item(corner) if ask.is_empty() else find_item(str(ask["item_id"]))
	var top_id := str(top_ai.get("id", ""))
	var hidden_alt: Dictionary = {}
	for it in items_in(corner):
		if it["id"] != top_id and is_for_sale(it) and _answers(it, ask):
			if hidden_alt.is_empty() or float(it["ai_visibility"]) < float(hidden_alt["ai_visibility"]):
				hidden_alt = it
	# Where products have a story, a different one is the right answer every day
	var storied: Array = items_in(corner).filter(func(it): return it["id"] != top_id and is_for_sale(it) and _answers(it, ask) and get_brand(it).has("need"))
	if not storied.is_empty():
		var step := 3 if storied.size() % 3 != 0 else (5 if storied.size() % 5 != 0 else 7)
		hidden_alt = storied[(int(data["day"]) * step) % storied.size()]

	active_consult = {
		"citizen_id": cit["id"],
		"citizen_name": cit["name"],
		"archetype": cit["archetype"],
		"ai_name": cit["preferred_ai_name"],
		"budget": budget_of(str(cit["id"]), str(cit["archetype"]), corner),
		"requested_item_id": top_id,
		"requested_item_name": top_ai.get("name_ko", ""),
		"requested_in_stock": top_id != "" and is_for_sale(top_ai),
		"ask": ask,
		"hidden_alt_id": hidden_alt.get("id", ""),
		"hidden_alt_name": hidden_alt.get("name_ko", ""),
		"purpose_revealed": false,
		"promise_item_id": top_id if top_id != "" and not is_for_sale(top_ai) or hidden_alt.is_empty() else hidden_alt["id"],
		"purpose_hint": get_brand(hidden_alt).get("need", "사실 스펙은 잘 모르겠고, 가격 대비 오래 쓸 수 있는 진짜 좋은 제품이면 더 좋아요!"),
	}
	if str(active_consult["promise_item_id"]) == "":
		active_consult["promise_item_id"] = items_in(corner)[0]["id"]
	consult_ready = false
	consult_ready_changed.emit(false)
	SoundFx.play_consult_chime()
	consult_opened.emit(active_consult)
	state_changed.emit()
	return active_consult


## Nothing was decided: the same customer with the same question can be talked to again.
func put_off_consult() -> void:
	if active_consult.is_empty():
		return
	active_consult = {}
	consult_ready = true
	consult_ready_changed.emit(true)
	state_changed.emit()


func ask_consult_purpose() -> void:
	if active_consult.is_empty():
		return
	active_consult["purpose_revealed"] = true
	SoundFx.play_click()
	consult_opened.emit(active_consult)


## The dialogue only decides what the customer wants. They then fetch it from the shelf and pay at the counter.
func resolve_consult(choice: String) -> String:
	if active_consult.is_empty():
		return ""
	var c := active_consult
	active_consult = {}
	consult_ready_changed.emit(false)
	var outcome := ""
	var picked := {}

	if choice == "sell_ai":
		picked = find_item(str(c["requested_item_id"]))
		outcome = "%s: \"%s 계산대로 가져갈게요.\"" % [c["citizen_name"], "역시 AI 1위 추천!" if int(c.get("ask", {}).get("place", 1)) == 1 else "추천받은 상품이니 믿어 볼게요."]
	elif choice == "recommend_hidden":
		picked = find_item(str(c["hidden_alt_id"]))
		if get_brand(picked).has("secret"):
			picked["story_known"] = true
		outcome = "%s: \"AI가 말한 건 아니지만, 사장님 말씀 믿고 '%s' 사 볼게요!\"" % [c["citizen_name"], c["hidden_alt_name"]]
	else:
		SoundFx.play_click()
		find_citizen(str(c["citizen_id"]))["promise"] = {"item_id": c["promise_item_id"], "day": int(data["day"]) + 1}
		outcome = "%s: \"그럼 내일 %s 사러 다시 올게요. 꼭 챙겨 두세요!\"" % [c["citizen_name"], short_name(find_item(str(c["promise_item_id"])))]

	var ev := {
		"id": "consult-%d" % int(data["day"]),
		"kind": "leave",
		"from_consult": true,
		"citizen_id": c["citizen_id"],
		"citizen_name": c["citizen_name"],
		"archetype": c["archetype"],
		"is_regular": false,
	}
	ev.merge(_heard_from_ai(find_citizen(str(c["citizen_id"]))))
	if not picked.is_empty():
		var why := _refusal(str(c["citizen_id"]), str(c["archetype"]), picked, true)
		if is_for_sale(picked) and why != "":
			outcome = "%s: \"%s, 마음에는 드는데 %s\"" % [c["citizen_name"], short_name(picked), REFUSAL_WORDS[why]]
			_count_lost(why)
		elif is_for_sale(picked):
			ev.merge({
				"kind": "buy",
				"from_hidden_pick": choice == "recommend_hidden",
				"item_id": picked["id"],
				"item_name": picked["name_ko"],
				"price": int(picked["player_price"]),
				"was_ai": choice == "sell_ai",
				"bubble": "♥ 단골 할게요!" if choice == "recommend_hidden" else "AI 추천템!",
			}, true)
			active_visits.append(ev)
		else:
			outcome = "%s: \"재고가 없네요… 다음에 올게요.\"" % c["citizen_name"]

	_push_log("" + outcome)
	day_reviews.append(outcome)
	save_game()
	if ev["kind"] == "leave":
		AiReport.shopper_left(ev.merged({"item_id": ""}), "left")
	shopper_spawned.emit(ev)
	layout_changed.emit()
	state_changed.emit()
	toast_emitted.emit(outcome)
	return outcome


# === CLOSE BUSINESS DAY -> CARRYOVER TO NEXT DAY + ADVANCE GENRANK WEEK ===
func close_business_day() -> Dictionary:
	if not is_open:
		return {}
	is_open = false
	active_consult = {}
	consult_ready = false
	if Diner.on():
		var slip := Diner.here.close_day()
		if _look_back():
			save_game()
			day_closed.emit(slip)
			layout_changed.emit()
			state_changed.emit()
			return slip
		slip["news"].append_array(_week_words())
		data["day"] = int(data["day"]) + 1
		data["weather"] = "rainy" if (int(data["day"]) % 3 == 0) else "sunny"
		_apply_historical_week(_next_week())
		data["trend_locked_day"] = int(data["day"])
		_keep_morning()
		save_game()
		day_closed.emit(slip)
		layout_changed.emit()
		state_changed.emit()
		return slip
	consult_ready_changed.emit(false)

	var fixed := fixed_costs(shop_stage())
	var rent_cost: int = fixed["rent"]
	var staff_wages: int = fixed["staff"]
	for s in data["staff"]:
		staff_wages += int(MarketRules.STAFF[s["role"]]["wage"])
	var royalty: int = int(round(day_revenue * 0.08)) if data["startup_type"] == "franchise" else 0
	var expenses := rent_cost + staff_wages + royalty
	data["cash"] = int(data["cash"]) - expenses
	var net_profit := day_revenue - day_goods_cost - expenses

	# What today's customers tell each other decides who comes tomorrow
	var news := []
	for nm in data.get("new_regulars", []):
		news.append("%s님이 단골이 됐어요!" % nm)
	for c in data["citizens"]:
		if _promised_today(c) and not c["promise"].get("kept", false):
			c["shop_trust"] = maxf(0.0, float(c["shop_trust"]) + float(MarketRules.TRUST["broken"]))
			news.append("%s님과의 약속을 지키지 못했어요." % c["name"])
		if int(c.get("promise", {}).get("day", 0)) == int(data["day"]) + 1:
			news.append("%s님이 내일 %s 사러 옵니다." % [c["name"], short_name(find_item(str(c["promise"]["item_id"])))])
	data["rumors"] = []
	for r in data.get("talk", []):
		if data["rumors"].size() < MarketRules.MAX_RUMORS and not data["rumors"].any(func(o): return o["item_id"] == r["item_id"]):
			data["rumors"].append(r)
			news.append("%s님이 친구에게 %s 자랑을 했어요." % [r["from"], short_name(find_item(str(r["item_id"])))])
	data["bad_word"] = int(data.get("grumbles", 0)) >= MarketRules.BAD_WORD_FROM
	if data["bad_word"]:
		news.append("실망한 손님 이야기가 퍼졌어요. 내일은 손님이 한 명 줄어요.")
	data["talk"] = []
	data["new_regulars"] = []
	data["grumbles"] = 0
	if int(data.get("few_kinds", 0)) > 0:
		news.append("고를 상품이 %d종뿐이라 손님이 덜 왔어요." % int(data["few_kinds"]))
	if data.get("growth_signed", false):
		news.append("밤새 공사를 해요. 내일 아침 가게가 넓어집니다!")
	elif can_grow() and not data.get("growth_offered", false) and int(data["day"]) + 1 >= int(growth()["day"]) and growth_terms().slice(1).all(func(t): return t[1]):
		data["growth_offered"] = true
		news.append("건물 주인이 가게를 넓혀 보겠냐고 물어요. 사무실 PC에 계약서가 있어요.")
	news.append_array(_week_words())
	_settle_rent(news)
	_recompute_meters()

	var closed_day: int = int(data["day"])
	var closed_week: String = str(data["active_edition_week"])

	var receipt := {
		"day": closed_day,
		"edition_week": closed_week,
		"visitors": day_visitors,
		"sold_count": day_sold_count,
		"ai_sales": day_ai_sales,
		"organic_sales": day_organic_sales,
		"gross_revenue": day_revenue,
		"goods_cost": day_goods_cost,
		"lost_to_rival": day_lost_to_rival,
		"lost_to_price": day_lost_to_price,
		"lost_to_budget": day_lost_to_budget,
		"lost_to_wait": day_lost_to_wait,
		"rent_cost": rent_cost,
		"staff_cost": staff_wages,
		"royalty_cost": royalty,
		"net_profit": net_profit,
		"ending_cash": int(data["cash"]),
		"ai_report": AiReport.today(),
		"reviews": day_reviews.slice(0, 3),
		"news": news,
	}
	data["receipts"].append(receipt)
	if _look_back(): # the shop stays as it was that night
		checkout_queue = []
		completed_checkout_ids = []
		active_visits = []
		save_game()
		day_closed.emit(receipt)
		layout_changed.emit()
		state_changed.emit()
		return receipt

	# Advance to Day N+1! Preserves layout, remaining stock, and unstocked delivery_boxes automatically!
	data["day"] = closed_day + 1
	data["weather"] = "rainy" if (int(data["day"]) % 3 == 0) else "sunny"
	data.erase("just_grown")
	if data.get("growth_signed", false):
		_grow_shop()
	_apply_historical_week(_next_week())
	data["trend_locked_day"] = int(data["day"])

	checkout_queue = []
	completed_checkout_ids = []
	active_visits = []
	_keep_morning()
	save_game()
	day_closed.emit(receipt)
	layout_changed.emit()
	boxes_changed.emit()
	state_changed.emit()
	return receipt


func find_item(item_id: String) -> Dictionary:
	if data.is_empty():
		return {}
	for it in data["items"]:
		if str(it["id"]) == item_id:
			return it
	return {}


func _push_log(msg: String) -> void:
	live_logs.push_front(msg)
	if live_logs.size() > 4:
		live_logs.resize(4)


static func format_won(amount: int) -> String:
	var neg := amount < 0
	var s := str(absi(amount))
	var out := ""
	var count := 0
	for i in range(s.length() - 1, -1, -1):
		if count > 0 and count % 3 == 0:
			out = "," + out
		out = s[i] + out
		count += 1
	return ("-" if neg else "") + out
