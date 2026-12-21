extends Node
## Core Tycoon Game State & Deterministic Simulation Engine (Godot 4.7 + GDScript)
## Enforces:
## - Interior layout (6x3 floor grid: move / place / remove shelves & decor)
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

const SAVE_PATH := "user://recsoc_godot_save_v1.json"

const SECTORS := {
	"electronics": {
		"id": "electronics",
		"name_ko": "전자기기 · 가젯 전문점",
		"genrank_key": "products-electronics",
		"starting_capital": 3800000,
		"daily_rent": 140000,
		"daily_staff": 45000,
		"brands": [
			{"id": "rb-1", "name_ko": "네오프로 초경량 게이밍마우스", "mapped_rank": 1, "wholesale": 51000, "price": 78000, "quality": 0.72, "pos": "ai_top"},
			{"id": "rb-2", "name_ko": "스트림마스터 USB 방송마이크", "mapped_rank": 2, "wholesale": 64000, "price": 96000, "quality": 0.78, "pos": "ai_mid"},
			{"id": "rb-3", "name_ko": "클라우드팟 ANC 이어버드", "mapped_rank": 3, "wholesale": 55000, "price": 84000, "quality": 0.74, "pos": "ai_mid"},
			{"id": "rb-4", "name_ko": "공방 커스텀 저소음 기계식키보드", "mapped_rank": -1, "wholesale": 54000, "price": 82000, "quality": 0.92, "pos": "hidden_local"},
		],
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
	"supermarket_daiso": {
		"id": "supermarket_daiso",
		"name_ko": "생활종합점 (다이소형)",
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
	{"id": "terrazzo_cream", "name_ko": "모던 테라조 타일", "cost": 180000},
	{"id": "cyber_cyan", "name_ko": "시안 디지털 쇼룸", "cost": 220000},
	{"id": "vintage_checker", "name_ko": "빈티지 체크 타일", "cost": 200000},
]

const DECOR_CATALOG := [
	{"id": "shelf_unit", "name_ko": "추가 진열 매대", "kind": "shelf", "cost": 240000, "desc": "매장 바닥에 새 매대 1칸 추가"},
	{"id": "monstera_plant", "name_ko": "대형 몬스테라 화분", "kind": "decor", "cost": 95000, "desc": "단골 만족도·쾌적도 상승"},
	{"id": "chalk_aboard", "name_ko": "손글씨 입간판", "kind": "decor", "cost": 120000, "desc": "숨은 로컬 상품 주목도 상승"},
	{"id": "ai_holo_stand", "name_ko": "AI 홀로그램 스탠드", "kind": "decor", "cost": 160000, "desc": "AI 추천 유입 강화"},
	{"id": "warm_rug", "name_ko": "포근한 패브릭 러그", "kind": "decor", "cost": 110000, "desc": "따뜻한 매장 분위기"},
	{"id": "neon_lamp", "name_ko": "무드 플로어 스탠드", "kind": "decor", "cost": 140000, "desc": "저녁 시간대 매장 매력 상승"},
]

const CITIZEN_NAMES := ["민수", "지현", "서준", "하윤", "도윤", "수빈", "예진", "현우", "소연", "태현", "유진", "지훈"]

# Persistent Game Data Dictionary
var data: Dictionary = {}

# Live Runtime Session State
var is_open: bool = false
var clock_hour: float = 9.0
var sim_speed: int = 1
var carrying_box_id: String = ""
var build_mode: String = "none" # "none" | "move" | "place" | "remove"
var build_place_def_id: String = ""
var build_moving_obj_id: String = ""

var day_timeline: Array = []
var next_event_idx: int = 0
var checkout_queue: Array = []
var completed_checkout_ids: Array = []
var active_consult: Dictionary = {}
var consult_spawned: bool = false
var consult_ready: bool = false
var day_revenue: int = 0
var day_sold_count: int = 0
var day_ai_sales: int = 0
var day_organic_sales: int = 0
var day_visitors: int = 0
var day_reviews: Array = []
var live_logs: Array = []
var modal_paused: bool = false


func _ready() -> void:
	GenRankData.live_snapshot_received.connect(_on_live_snapshot_received)


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func start_new_shop(sector_id: String = "electronics", shop_name: String = "쾁쾁 전자 테스트점", startup_type: String = "independent", use_test_data: bool = true) -> void:
	var sec: Dictionary = SECTORS.get(sector_id, SECTORS["electronics"])
	var snap: Dictionary = GenRankData.build_test_snapshot(sec["genrank_key"])

	var items: Array = []
	for b in sec["brands"]:
		var mapped_rank: int = int(b["mapped_rank"])
		var mapped_ent_id := ""
		var ai_vis := 0.03
		if mapped_rank >= 1 and mapped_rank <= snap["entries"].size():
			var ent: Dictionary = snap["entries"][mapped_rank - 1]
			mapped_ent_id = str(ent["entity_id"])
			ai_vis = float(ent["ai_visibility"])
		items.append({
			"id": "%s-%s" % [sector_id, b["id"]],
			"brand_id": b["id"],
			"mapped_entity_id": mapped_ent_id,
			"name_ko": b["name_ko"],
			"position": b["pos"],
			"ai_visibility": ai_vis,
			"trend_momentum": 0.0,
			"wholesale_cost": int(b["wholesale"]),
			"recommended_price": int(b["price"]),
			"player_price": int(b["price"]),
			"true_quality": float(b["quality"]),
			"stock": 6,
			"word_of_mouth": 0.08 if b["pos"] == "hidden_local" else 0.04,
			"daily_sold": 0,
			"total_sold": 0,
		})

	var citizens: Array = []
	var archetypes := ["ai_devotee", "rational", "taste_driven", "trend_chaser", "regular", "explorer"]
	for i in range(CITIZEN_NAMES.size()):
		var arch: String = archetypes[i % archetypes.size()]
		var ai_surf: Dictionary = GenRankData.AI_SURFACES[i % GenRankData.AI_SURFACES.size()]
		citizens.append({
			"id": "cit-%d" % i,
			"name": CITIZEN_NAMES[i],
			"archetype": arch,
			"preferred_ai": ai_surf["id"],
			"preferred_ai_name": ai_surf["name"],
			"ai_dependency": 0.8 if arch == "ai_devotee" else (0.25 if arch == "explorer" else 0.5),
			"shop_trust": 0.55 if arch == "regular" else 0.1,
			"is_regular": arch == "regular",
			"visits": 1 if arch == "regular" else 0,
			"budget": int(sec["brands"][0]["price"]) * 2,
		})

	var initial_cash: int = int(sec["starting_capital"]) - (450000 if startup_type == "franchise" else 0)
	data = {
		"sector_id": sec["id"],
		"shop_name": shop_name.strip_edges() if shop_name.strip_edges() != "" else sec["name_ko"],
		"startup_type": startup_type,
		"use_test_data": use_test_data,
		"day": 1,
		"trend_locked_day": 1 if use_test_data else 0,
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
			"cols": 6,
			"rows": 3,
			"floor_theme": "cyber_cyan" if startup_type == "franchise" else "warm_oak",
			"unlocked_themes": ["warm_oak", "cyber_cyan"] if startup_type == "franchise" else ["warm_oak"],
			"objects": [
				{"id": "sh-1", "def_id": "shelf_unit", "kind": "shelf", "col": 0, "row": 0, "shelf_order": 0},
				{"id": "sh-2", "def_id": "shelf_unit", "kind": "shelf", "col": 1, "row": 0, "shelf_order": 1},
				{"id": "sh-3", "def_id": "shelf_unit", "kind": "shelf", "col": 2, "row": 0, "shelf_order": 2},
				{"id": "sh-4", "def_id": "shelf_unit", "kind": "shelf", "col": 0, "row": 1, "shelf_order": 3},
				{"id": "dec-1", "def_id": "monstera_plant", "kind": "decor", "col": 5, "row": 0},
				{"id": "counter-main", "def_id": "counter", "kind": "counter", "col": 5, "row": 2},
			],
		},
		"receipts": [],
	}

	_apply_historical_week(0)
	data["trend_locked_day"] = 1 if use_test_data else 0
	_reset_live_day_vars()
	save_game()
	shop_started.emit()
	state_changed.emit()
	layout_changed.emit()
	boxes_changed.emit()
	toast_emitted.emit("🏪 \"%s\" 개업! [WASD] 이동 · [E] 상호작용 · [B] 인테리어 배치" % data["shop_name"])

	if not use_test_data:
		GenRankData.fetch_live_snapshot(sec["genrank_key"])


func _on_live_snapshot_received(source_key: String, snap: Dictionary) -> void:
	if data.is_empty():
		return
	var sec: Dictionary = SECTORS.get(data["sector_id"], SECTORS["electronics"])
	if sec["genrank_key"] != source_key:
		return
	# STRICT SAME-DAY TREND LOCK: Never mutate today's trend if open or already locked!
	if is_open or int(data.get("trend_locked_day", 0)) == int(data.get("day", 1)):
		return
	data["snapshot"] = snap
	_apply_historical_week(int(data.get("week_cursor", 0)))
	data["trend_locked_day"] = int(data["day"])
	save_game()
	state_changed.emit()
	toast_emitted.emit("📡 GenRank.com 실데이터 동기화 & Day %d 트렌드 고정 완료!" % int(data["day"]))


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
	data["methodology_notice"] = "⚠️ GenRank 방법론 개편(%s) — 이전 주차와 단순 비교 주의" % hw["methodology_version"] if hw.get("is_major_break", false) else ""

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

	_recompute_meters()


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


func get_top_trend_item() -> Dictionary:
	if data.is_empty() or data["items"].is_empty():
		return {}
	var best: Dictionary = data["items"][0]
	for it in data["items"]:
		if float(it["ai_visibility"]) > float(best["ai_visibility"]):
			best = it
	return best


func save_game() -> void:
	if data.is_empty():
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data))
		f.close()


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
	if not data.has("trend_locked_day"):
		data["trend_locked_day"] = int(data.get("day", 1))
	_reset_live_day_vars()
	shop_started.emit()
	state_changed.emit()
	layout_changed.emit()
	boxes_changed.emit()
	toast_emitted.emit("🏪 \"%s\" Day %d (%s 트렌드 고정) 복귀 완료!" % [data["shop_name"], int(data["day"]), data["active_edition_week"]])
	return true


func _reset_live_day_vars() -> void:
	is_open = false
	clock_hour = 9.0
	carrying_box_id = ""
	build_mode = "none"
	build_moving_obj_id = ""
	build_place_def_id = ""
	day_timeline = []
	next_event_idx = 0
	checkout_queue = []
	completed_checkout_ids = []
	active_consult = {}
	consult_spawned = false
	consult_ready = false
	day_revenue = 0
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
	build_moving_obj_id = ""
	layout_changed.emit()
	state_changed.emit()


func handle_floor_tile_click(col: int, row: int) -> bool:
	if is_open or build_mode == "none":
		return false
	var objs: Array = data["layout"]["objects"]
	var existing: Dictionary = {}
	for o in objs:
		if int(o["col"]) == col and int(o["row"]) == row:
			existing = o
			break

	if build_mode == "move":
		if build_moving_obj_id == "":
			if existing.is_empty():
				toast_emitted.emit("이동할 매대·가구·계산대를 먼저 선택하세요!")
				return false
			build_moving_obj_id = str(existing["id"])
			SoundFx.play_click()
			layout_changed.emit()
			toast_emitted.emit("이동할 빈 초록 타일을 클릭하세요!")
			return true
		if not existing.is_empty():
			toast_emitted.emit("이미 다른 오브젝트가 있는 자리입니다.")
			return false
		for o in objs:
			if str(o["id"]) == build_moving_obj_id:
				o["col"] = col
				o["row"] = row
				break
		build_moving_obj_id = ""
		save_game()
		SoundFx.play_shelf_stock()
		layout_changed.emit()
		state_changed.emit()
		toast_emitted.emit("✅ 매대/가구 위치 이동 완료! (%d, %d)" % [col + 1, row + 1])
		return true

	if build_mode == "place" and build_place_def_id != "":
		if not existing.is_empty():
			toast_emitted.emit("빈 타일을 선택해 주세요.")
			return false
		var def := _get_decor_def(build_place_def_id)
		if def.is_empty():
			return false
		var cost: int = int(def["cost"])
		if int(data["cash"]) < cost:
			toast_emitted.emit("설치 자금(₩%s)이 부족합니다." % format_won(cost))
			return false
		data["cash"] = int(data["cash"]) - cost
		var shelf_count := 0
		for o in objs:
			if o["kind"] == "shelf":
				shelf_count += 1
		var new_obj := {
			"id": "%s-%d-%d" % [def["kind"], col, row],
			"def_id": def["id"],
			"kind": def["kind"],
			"col": col,
			"row": row,
		}
		if def["kind"] == "shelf":
			new_obj["shelf_order"] = shelf_count
		objs.append(new_obj)
		save_game()
		SoundFx.play_shelf_stock()
		layout_changed.emit()
		state_changed.emit()
		toast_emitted.emit("🛠️ %s 설치 완료! (-₩%s)" % [def["name_ko"], format_won(cost)])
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
		var def := _get_decor_def(str(existing["def_id"]))
		var refund := int(int(def.get("cost", 100000)) * 0.5)
		objs.erase(existing)
		var ord_idx := 0
		for o in objs:
			if o["kind"] == "shelf":
				o["shelf_order"] = ord_idx
				ord_idx += 1
		data["cash"] = int(data["cash"]) + refund
		save_game()
		SoundFx.play_click()
		layout_changed.emit()
		state_changed.emit()
		toast_emitted.emit("🧹 철거 완료 (+₩%s 환급)" % format_won(refund))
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
			toast_emitted.emit("🎨 바닥 테마 '%s' 적용 완료!" % th["name_ko"])
			return true
	return false


func _get_decor_def(def_id: String) -> Dictionary:
	for d in DECOR_CATALOG:
		if d["id"] == def_id:
			return d
	return {}


# === WHOLESALE ORDER -> PHYSICAL DELIVERY BOX -> STOCK ===
func order_delivery_box(item_id: String, qty: int) -> bool:
	if is_open or qty <= 0:
		return false
	var boxes: Array = data["delivery_boxes"]
	if boxes.size() >= 6:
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
		"arrived_day": int(data["day"]),
	})
	save_game()
	SoundFx.play_box_pickup()
	boxes_changed.emit()
	state_changed.emit()
	toast_emitted.emit("🚚 \"%s\" %d개 배송 박스 도착! [E]로 들고 선반에 진열하세요." % [item["name_ko"], qty])
	return true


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
	var b: Dictionary = boxes[0]
	carrying_box_id = str(b["id"])
	SoundFx.play_box_pickup()
	boxes_changed.emit()
	state_changed.emit()
	toast_emitted.emit("📦 \"%s\" 박스(%d개) 들기 완료! 선반 앞에서 [E]로 진열하세요." % [b["item_name"], int(b["quantity"])])
	return true


func stock_carried_box() -> bool:
	if carrying_box_id == "":
		return false
	var boxes: Array = data["delivery_boxes"]
	var target_idx := -1
	for i in range(boxes.size()):
		if str(boxes[i]["id"]) == carrying_box_id:
			target_idx = i
			break
	if target_idx == -1:
		carrying_box_id = ""
		return false
	var b: Dictionary = boxes[target_idx]
	var item := find_item(str(b["item_id"]))
	if item.is_empty():
		carrying_box_id = ""
		return false
	item["stock"] = int(item["stock"]) + int(b["quantity"])
	boxes.remove_at(target_idx)
	carrying_box_id = ""
	save_game()
	SoundFx.play_shelf_stock()
	boxes_changed.emit()
	layout_changed.emit()
	state_changed.emit()
	toast_emitted.emit("✅ \"%s\" +%d개 선반 진열 완료! (현재 재고 %d개)" % [item["name_ko"], int(b["quantity"]), int(item["stock"])])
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
	var fee := 320000 if role == "cashier" else 280000
	var wage := 42000 if role == "cashier" else 36000
	if int(data["cash"]) < fee:
		toast_emitted.emit("채용 계약금(₩%s)이 부족합니다." % format_won(fee))
		return false
	data["cash"] = int(data["cash"]) - fee
	data["staff"].append({
		"id": "staff-%s" % role,
		"name": "서연" if role == "cashier" else "준호",
		"role": role,
		"daily_wage": wage,
	})
	save_game()
	SoundFx.play_coin()
	state_changed.emit()
	layout_changed.emit()
	toast_emitted.emit("👥 %s 채용 완료!" % ("계산 직원 서연" if role == "cashier" else "진열 직원 준호"))
	return true


# === OPEN BUSINESS DAY (09:00 ~ 21:00) ===
func open_business_day() -> void:
	if is_open or data.is_empty():
		return
	build_mode = "none"
	build_moving_obj_id = ""
	carrying_box_id = ""
	is_open = true
	clock_hour = 9.0
	next_event_idx = 0
	checkout_queue = []
	completed_checkout_ids = []
	active_consult = {}
	consult_spawned = false
	consult_ready = false
	day_revenue = 0
	day_sold_count = 0
	day_ai_sales = 0
	day_organic_sales = 0
	day_visitors = 0
	day_reviews = []
	live_logs = ["🔔 09:00 \"%s\" 개점! (%s 트렌드 고정)" % [data["shop_name"], data["active_edition_week"]]]

	for it in data["items"]:
		it["daily_sold"] = 0

	# Build deterministic daily visitor timeline (guaranteed early buyers when shelves have stock!)
	day_timeline = _generate_day_timeline()
	SoundFx.play_doorbell()
	day_opened.emit()
	layout_changed.emit()
	state_changed.emit()


func _generate_day_timeline() -> Array:
	var events: Array = []
	var stocked_items: Array = []
	for idx in range(data["items"].size()):
		if int(data["items"][idx]["stock"]) > 0:
			stocked_items.append({"item": data["items"][idx], "shelf_idx": idx})
	if stocked_items.is_empty():
		return events

	# Sort a preference copy by ai_visibility descending
	var by_ai: Array = stocked_items.duplicate()
	by_ai.sort_custom(func(a, b): return float(a["item"]["ai_visibility"]) > float(b["item"]["ai_visibility"]))

	var day_num: int = int(data["day"])
	var citizens: Array = data["citizens"]
	var total_shoppers := mini(7, citizens.size())

	for k in range(total_shoppers):
		var cit: Dictionary = citizens[(k + day_num * 3) % citizens.size()]
		var hour := 9.25 + float(k) * 1.45
		var pick: Dictionary
		var was_ai := false
		if cit["archetype"] == "ai_devotee" or cit["archetype"] == "trend_chaser":
			pick = by_ai[0]
			was_ai = true
		elif cit["archetype"] == "explorer" or cit["archetype"] == "regular":
			pick = stocked_items[stocked_items.size() - 1]
			was_ai = false
		else:
			pick = stocked_items[(k + day_num) % stocked_items.size()]
			was_ai = float(pick["item"]["ai_visibility"]) >= 0.65

		var it: Dictionary = pick["item"]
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
			"shelf_idx": int(pick["shelf_idx"]),
			"price": int(it["player_price"]),
			"was_ai": was_ai,
			"bubble": "📡 AI 추천템!" if was_ai else ("♥ 역시 단골집!" if cit["is_regular"] else "오! 괜찮네!"),
		})
	return events


func tick_business_day(delta: float) -> void:
	if not is_open or modal_paused or not active_consult.is_empty():
		return

	var has_cashier := false
	for s in data["staff"]:
		if s["role"] == "cashier":
			has_cashier = true
			break

	clock_hour += delta * 0.34 * float(sim_speed)

	while next_event_idx < day_timeline.size() and float(day_timeline[next_event_idx]["hour"]) <= clock_hour:
		var ev: Dictionary = day_timeline[next_event_idx]
		next_event_idx += 1
		day_visitors += 1
		SoundFx.play_doorbell()
		shopper_spawned.emit(ev)
		if has_cashier:
			_process_sale_for_event(ev, false)
		else:
			_push_log("🛒 %s님이 \"%s\"을(를) 들고 계산대로 이동 중!" % [ev["citizen_name"], ev["item_name"]])

	# Resilient backup: ensure dispatched buyers step into checkout queue even if animation lags
	if not has_cashier:
		var queued_changed := false
		for i in range(next_event_idx):
			var ev: Dictionary = day_timeline[i]
			if clock_hour >= float(ev["hour"]) + 0.55 and not completed_checkout_ids.has(ev["id"]):
				if not _is_in_checkout_queue(str(ev["id"])):
					var it := find_item(str(ev["item_id"]))
					if not it.is_empty() and int(it["stock"]) > 0:
						checkout_queue.append(ev)
						queued_changed = true
		if queued_changed:
			checkout_queue_changed.emit()
			state_changed.emit()

	# Spawn Consulting Customer around 10:15!
	if not consult_spawned and clock_hour >= 10.15:
		consult_spawned = true
		consult_ready = true
		SoundFx.play_consult_chime()
		_push_log("💬 손님이 상품 상담을 요청했습니다! 다가가서 [E]를 누르세요!")
		consult_ready_changed.emit(true)
		state_changed.emit()

	# Hold at 21:00 if customers are still waiting at checkout counter!
	if clock_hour >= 21.0 and not checkout_queue.is_empty():
		clock_hour = 21.0
		state_changed.emit()
		return

	if clock_hour >= 21.6:
		close_business_day()
		return

	state_changed.emit()


func enqueue_customer_at_counter(ev: Dictionary) -> void:
	if not is_open:
		return
	var ev_id := str(ev["id"])
	if completed_checkout_ids.has(ev_id) or _is_in_checkout_queue(ev_id):
		return
	var it := find_item(str(ev["item_id"]))
	if it.is_empty() or int(it["stock"]) <= 0:
		completed_checkout_ids.append(ev_id)
		return
	checkout_queue.append(ev)
	checkout_queue_changed.emit()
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
	completed_checkout_ids.append(ev_id)

	var item := find_item(str(ev["item_id"]))
	if item.is_empty() or int(item["stock"]) <= 0:
		return {"sold": false}

	var price: int = int(ev["price"])
	var tip: int = maxi(500, int(round(price * 0.05))) if manual_bonus else 0
	var total_gain := price + tip

	# Immediate stock decrement + cash increment!
	item["stock"] = maxi(0, int(item["stock"]) - 1)
	item["daily_sold"] = int(item["daily_sold"]) + 1
	item["total_sold"] = int(item["total_sold"]) + 1
	data["cash"] = int(data["cash"]) + total_gain
	day_revenue += total_gain
	day_sold_count += 1
	if ev.get("was_ai", false):
		day_ai_sales += 1
	else:
		day_organic_sales += 1

	SoundFx.play_coin()
	_push_log("💳 결제 완료! %s → \"%s\" (재고 %d개 · +₩%s)" % [ev["citizen_name"], item["name_ko"], int(item["stock"]), format_won(total_gain)])
	day_reviews.append("%s: \"%s\" 깔끔하게 구매했어요!" % [ev["citizen_name"], item["name_ko"]])
	save_game()
	return {
		"sold": true,
		"item_id": item["id"],
		"item_name": item["name_ko"],
		"stock_after": int(item["stock"]),
		"cash_after": int(data["cash"]),
		"gain": total_gain,
	}


# === CUSTOMER CONSULTATION (DISCOUNTY-STYLE RPG DIALOGUE) ===
func trigger_consult() -> Dictionary:
	if not active_consult.is_empty() or data.is_empty():
		return active_consult
	var top_ai := get_top_trend_item()
	var hidden_alt: Dictionary = {}
	for it in data["items"]:
		if it["id"] != top_ai["id"] and int(it["stock"]) > 0:
			if hidden_alt.is_empty() or float(it["ai_visibility"]) < float(hidden_alt["ai_visibility"]):
				hidden_alt = it
	var cit: Dictionary = data["citizens"][(int(data["day"]) * 5 + 2) % data["citizens"].size()]

	active_consult = {
		"citizen_id": cit["id"],
		"citizen_name": cit["name"],
		"archetype": cit["archetype"],
		"ai_name": cit["preferred_ai_name"],
		"budget": int(cit["budget"]),
		"requested_item_id": top_ai["id"],
		"requested_item_name": top_ai["name_ko"],
		"requested_in_stock": int(top_ai["stock"]) > 0,
		"hidden_alt_id": hidden_alt.get("id", ""),
		"hidden_alt_name": hidden_alt.get("name_ko", ""),
		"purpose_revealed": false,
		"purpose_hint": "사실 스펙은 잘 모르겠고, 가격 대비 오래 쓸 수 있는 진짜 좋은 제품이면 더 좋아요!",
	}
	consult_ready = false
	consult_ready_changed.emit(false)
	SoundFx.play_consult_chime()
	consult_opened.emit(active_consult)
	state_changed.emit()
	return active_consult


func ask_consult_purpose() -> void:
	if active_consult.is_empty():
		return
	active_consult["purpose_revealed"] = true
	SoundFx.play_click()
	consult_opened.emit(active_consult)


func resolve_consult(choice: String) -> String:
	if active_consult.is_empty():
		return ""
	var c := active_consult
	active_consult = {}
	var outcome := ""

	if choice == "sell_ai":
		var ai_item := find_item(str(c["requested_item_id"]))
		if not ai_item.is_empty() and int(ai_item["stock"]) > 0:
			ai_item["stock"] = int(ai_item["stock"]) - 1
			ai_item["daily_sold"] = int(ai_item["daily_sold"]) + 1
			ai_item["total_sold"] = int(ai_item["total_sold"]) + 1
			var price := int(ai_item["player_price"])
			data["cash"] = int(data["cash"]) + price
			day_revenue += price
			day_sold_count += 1
			day_ai_sales += 1
			SoundFx.play_coin()
			outcome = "%s: \"역시 AI 1위 추천이라 바로 샀어요!\" (+₩%s)" % [c["citizen_name"], format_won(price)]
		else:
			outcome = "%s: \"재고가 없네요… 다음에 올게요.\"" % c["citizen_name"]
	elif choice == "recommend_hidden":
		var alt := find_item(str(c["hidden_alt_id"]))
		if not alt.is_empty() and int(alt["stock"]) > 0:
			alt["stock"] = int(alt["stock"]) - 1
			alt["daily_sold"] = int(alt["daily_sold"]) + 1
			alt["total_sold"] = int(alt["total_sold"]) + 1
			alt["word_of_mouth"] = minf(1.0, float(alt["word_of_mouth"]) + 0.12)
			var price := int(alt["player_price"])
			data["cash"] = int(data["cash"]) + price
			day_revenue += price
			day_sold_count += 1
			day_organic_sales += 1
			data["reputation"] = minf(5.0, float(data["reputation"]) + 0.1)
			for cit in data["citizens"]:
				if cit["id"] == c["citizen_id"]:
					cit["shop_trust"] = minf(1.0, float(cit["shop_trust"]) + 0.35)
					cit["is_regular"] = true
			_recompute_meters()
			SoundFx.play_coin()
			outcome = "%s: \"와, AI엔 안 뜨던 '%s'인데 훨씬 좋네요! 단골 할게요!\" (+₩%s)" % [c["citizen_name"], alt["name_ko"], format_won(price)]
		else:
			outcome = "%s: \"추천 상품이 품절이네요.\"" % c["citizen_name"]
	else:
		data["reserved_orders"] = int(data.get("reserved_orders", 0)) + 1
		data["reputation"] = minf(5.0, float(data["reputation"]) + 0.05)
		SoundFx.play_click()
		outcome = "%s: \"입고 예약까지 친절하게 받아주시네요! 꼭 다시 올게요.\"" % c["citizen_name"]

	_push_log("💬 " + outcome)
	day_reviews.append(outcome)
	save_game()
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
	consult_ready_changed.emit(false)

	var sec: Dictionary = SECTORS.get(data["sector_id"], SECTORS["electronics"])
	var rent_cost: int = int(sec["daily_rent"])
	var staff_wages: int = int(sec["daily_staff"])
	for s in data["staff"]:
		staff_wages += int(s["daily_wage"])
	var royalty: int = int(round(day_revenue * 0.08)) if data["startup_type"] == "franchise" else 0
	var expenses := rent_cost + staff_wages + royalty
	data["cash"] = int(data["cash"]) - expenses
	var net_profit := day_revenue - expenses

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
		"rent_cost": rent_cost,
		"staff_cost": staff_wages,
		"royalty_cost": royalty,
		"net_profit": net_profit,
		"ending_cash": int(data["cash"]),
		"reviews": day_reviews.slice(0, 3),
	}
	data["receipts"].append(receipt)

	# Advance to Day N+1! Preserves layout, remaining stock, and unstocked delivery_boxes automatically!
	data["day"] = closed_day + 1
	data["weather"] = "rainy" if (int(data["day"]) % 3 == 0) else "sunny"
	_apply_historical_week(int(data["week_cursor"]) + 1)
	data["trend_locked_day"] = int(data["day"])

	checkout_queue = []
	completed_checkout_ids = []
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
