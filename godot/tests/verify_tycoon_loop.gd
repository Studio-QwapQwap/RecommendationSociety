extends SceneTree
## Headless Verification Suite for Recommendation Society (Godot 4.7 + GDScript)
## Run with: Godot_v4.7-stable_win64.exe --headless --path godot --script res://tests/verify_tycoon_loop.gd


var failed := false


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		push_error("ASSERT FAILED: " + msg)
		failed = true


func _initialize() -> void:
	var gs: Node = root.get_node_or_null("GameState")
	if gs == null:
		# Instantiate autoloads directly if --script bypassed autoload tree
		var pa: Node = (load("res://scripts/art/pixel_art.gd") as GDScript).new()
		pa.name = "PixelArt"
		root.add_child(pa)
		var sf: Node = (load("res://scripts/audio/sound_fx.gd") as GDScript).new()
		sf.name = "SoundFx"
		root.add_child(sf)
		var gr: Node = (load("res://scripts/sim/genrank_data.gd") as GDScript).new()
		gr.name = "GenRankData"
		root.add_child(gr)
		gs = (load("res://scripts/sim/game_state.gd") as GDScript).new()
		gs.name = "GameState"
		root.add_child(gs)
	_assert(gs != null, "GameState autoload missing")

	# 1. Start Electronics shop in TEST mode
	gs.start_new_shop("electronics", "헤드리스 검증점", "independent", true)
	var d1_week: String = gs.data["active_edition_week"]
	var d1_top: Dictionary = gs.get_top_trend_item()
	_assert(int(gs.data["day"]) == 1, "Day must start at 1")
	_assert(int(gs.data["trend_locked_day"]) == 1, "Day 1 trend must be locked")

	# 2. Move shelf sh-1 from (0,0) -> (4,1)
	gs.set_build_mode("move")
	_assert(gs.handle_floor_tile_click(4, 1), "Select shelf by any of its tiles")
	_assert(not gs.handle_floor_tile_click(8, 1), "Refuse a spot taken by another shelf")
	_assert(not gs.handle_floor_tile_click(33, 1), "Refuse a spot past the wall")
	_assert(not gs.handle_floor_tile_click(28, 8), "Refuse blocking the front of the counter")
	_assert(gs.handle_floor_tile_click(23, 4), "Move shelf to (23,4)")
	gs.rotate_build(Vector2i(24, 4))
	_assert(gs.object_footprint(gs.furniture_at(Vector2i(23, 7))) == Rect2i(23, 4, 1, 4), "Rotated shelf covers 1x4 tiles")
	gs.rotate_build(Vector2i(23, 7))
	# A fully boxed-in shelf must be refused
	gs.data["layout"]["objects"].append({"id": "t1", "def_id": "shelf_unit", "kind": "shelf", "items": [], "tx": 0, "ty": 8, "rot": 0})
	_assert(gs.placement_error("shelf_unit", 4, 9, 0) == "", "Neighbouring shelves are fine")
	gs.data["layout"]["objects"].append({"id": "t2", "def_id": "neon_lamp", "kind": "decor", "tx": 4, "ty": 9, "rot": 0})
	_assert(gs.placement_error("shelf_unit", 0, 9, 0) != "", "Refuse a shelf nobody can reach")
	gs.data["layout"]["objects"].resize(gs.data["layout"]["objects"].size() - 2)
	# Old 6x3 saves keep their arrangement
	var tiles: Dictionary = gs.data["layout"].duplicate(true)
	gs.data["layout"] = {"cols": 6, "rows": 3, "floor_theme": "warm_oak", "unlocked_themes": ["warm_oak"], "objects": []}
	for r in range(3):
		for c in range(6):
			gs.data["layout"]["objects"].append({"id": "o%d%d" % [c, r], "def_id": "shelf_unit", "kind": "shelf", "col": c, "row": r, "shelf_order": r * 6 + c})
	gs._migrate_layout()
	gs._migrate_shelf_items()
	_assert(gs.data["layout"]["objects"][1]["items"].size() == 1 and gs.data["layout"]["objects"][17]["items"].is_empty(), "Old saves keep product N on shelf N")
	for o in gs.data["layout"]["objects"]:
		_assert(gs.placement_error("shelf_unit", o["tx"], o["ty"], 0, o["id"]) == "", "Migrated slot %s is valid" % o["id"])
	gs.data["layout"] = tiles
	# Every shelf type: legal somewhere, special spots enforced, slots respected, sprites present
	var spots := {"shelf_wall": [0, 3, 1, 5, 6], "shelf_low": [17, 6, 0, -1, 0], "shelf_double": [17, 6, 0, 33, 6], "shelf_round": [17, 6, 0, 34, 6], "shelf_glass": [17, 6, 1, -1, 6], "shelf_window": [18, 0, 0, 18, 5], "shelf_hook": [27, 7, 0, 20, 7]}
	for id in spots:
		var p: Array = spots[id]
		_assert(gs.placement_error(id, p[0], p[1], p[2]) == "", "%s fits: %s" % [id, gs.placement_error(id, p[0], p[1], p[2])])
		_assert(gs.placement_error(id, p[3], p[4], p[2]) != "", "%s refused at a wrong spot" % id)
	for d in FurnitureCatalog.PIECES:
		for rot in [0, 1]:
			var fp: Rect2i = gs.footprint(d["id"], 0, 0, rot)
			var t: Texture2D = root.get_node("PixelArt").get_furniture_texture(d["id"], rot)
			_assert(t != null and t.get_width() <= fp.size.x * 16 + 4, "%s rot %d sprite fits its tiles" % [d["id"], rot])
			if d.has("slots"):
				var art: String = d["id"] + "_side" if rot == 1 and PixelArt.SHELF_SPOTS.has(d["id"] + "_side") else d["id"]
				_assert(PixelArt.SHELF_SPOTS[art][1] * PixelArt.SHELF_SPOTS[art][2] >= d["slots"], "%s shows every slot" % art)
	var sh: Dictionary = gs.get_shelves()[0]
	var first: String = gs.data["items"][0]["id"]
	_assert(gs.toggle_shelf_item(sh, first) and not gs.is_for_sale(gs.data["items"][0]), "Product off every shelf is not for sale")
	_assert(gs.toggle_shelf_item(sh, first) and gs.is_for_sale(gs.data["items"][0]), "Product back on the shelf")
	gs.set_build_mode("none")

	# 3. Order 2 boxes -> pick up & stock 1 box -> leave 1 box for Day 2
	var item0_id: String = gs.data["items"][0]["id"]
	var s0: int = int(gs.data["items"][0]["stock"])
	_assert(gs.order_delivery_box(item0_id, 5), "Order box 1")
	_assert(gs.order_delivery_box(item0_id, 5), "Order box 2")
	_assert(gs.data["delivery_boxes"].size() == 2, "2 delivery boxes queued")
	_assert(gs.pickup_delivery_box(), "Pick up box 1")
	_assert(gs.stock_carried_box(), "Stock box 1")
	_assert(int(gs.data["items"][0]["stock"]) == s0 + 5, "Stock increased by 5")
	_assert(gs.data["delivery_boxes"].size() == 1, "1 box remains for Day 2")

	# 4. Reload on Day 1 -> verify same-day trend lock & shelf move persistence
	_assert(gs.load_game(), "Reload saved Day 1")
	_assert(gs.data["active_edition_week"] == d1_week, "Same-day reload must NOT change edition week")
	_assert(gs.get_top_trend_item()["id"] == d1_top["id"], "Same-day reload must NOT change #1 trend")

	# 5. Open Day 1 -> Consult customer -> Manual checkout (stock decreases & cash increases!)
	gs.shopper_spawned.connect(func(ev: Dictionary):
		if ev["kind"] == "buy":
			gs.enqueue_customer_at_counter(ev)
		elif ev["kind"] == "too_expensive":
			gs.leave_over_price(ev)
	)
	gs.open_business_day()
	gs.trigger_consult()
	gs.ask_consult_purpose()
	var c_out: String = gs.resolve_consult("recommend_hidden")
	_assert(c_out.length() > 0, "Consult resolved")

	# Advance business day briefly to dispatch first customer into checkout queue
	for _i in range(40):
		gs.tick_business_day(0.1)
		if not gs.checkout_queue.is_empty():
			break
	_assert(not gs.checkout_queue.is_empty(), "Checkout queue received customer")

	var head_id: String = gs.checkout_queue[0]["item_id"]
	var st_before: int = int(gs.find_item(head_id)["stock"])
	var cash_before: int = int(gs.data["cash"])
	var chk: Dictionary = gs.complete_checkout_head(true)
	_assert(bool(chk.get("sold", false)), "Checkout succeeded")
	_assert(int(gs.find_item(head_id)["stock"]) == st_before - 1, "Stock MUST decrease by 1 after checkout")
	_assert(int(gs.data["cash"]) > cash_before, "Cash MUST increase after checkout")
	_assert(gs.data["active_edition_week"] == d1_week, "Mid-day trend MUST stay locked")

	# Market: only the measured #1 is dearer to buy and undercut next door
	var top_item: Dictionary = gs.get_top_trend_item()
	for it in gs.data["items"]:
		_assert((int(it["wholesale_cost"]) > int(it["wholesale_base"])) == (it == top_item) and (int(it["rival_price"]) > 0) == (it == top_item), "Market prices of %s" % it["name_ko"])
	var rec: int = int(top_item["recommended_price"])
	top_item["player_price"] = rec
	var kinds := func() -> Array: return gs._generate_day_timeline().map(func(e): return e["kind"])
	_assert(kinds.call().has("too_expensive"), "Keeping the usual price sends someone next door")
	top_item["player_price"] = top_item["rival_price"]
	_assert(not kinds.call().has("too_expensive"), "Matching the neighbour keeps everyone")
	# Price: the dearer everything is, the fewer buy; the recommended price loses nobody
	var buyers: Array = []
	for step in [1.0, 1.1, 1.3, 1.6, 1.8]:
		var n_buy := 0
		for it in gs.data["items"]:
			it["player_price"] = int(int(it["recommended_price"]) * step) if it != top_item else int(it["rival_price"])
		for d in range(1, 13):
			gs.data["day"] = d
			n_buy += kinds.call().count("buy")
		buyers.append(n_buy)
	gs.data["day"] = 1
	for i in range(1, buyers.size()):
		_assert(buyers[i] <= buyers[i - 1] + 5, "Dearer does not sell more, apart from chance: %s" % [buyers])
	_assert(buyers[0] == 84 and buyers[-1] < buyers[0] * 0.6, "Recommended price keeps all; at 1.8x little sells but the #1 left at the neighbour's price: %s" % [buyers])
	# Bargains bring more shoppers in
	for it in gs.data["items"]:
		it["player_price"] = int(int(it["recommended_price"]) * 0.8)
	var crowd: int = kinds.call().size()
	for it in gs.data["items"]:
		it["player_price"] = int(it["recommended_price"])
	_assert(crowd > kinds.call().size(), "Low prices draw more shoppers: %d" % crowd)

	# 6. Close Day 1 -> Day 2 carryover & distinct trend verification
	gs.close_business_day()
	_assert(int(gs.data["day"]) == 2, "Advanced to Day 2")
	_assert(gs.data["delivery_boxes"].size() == 1, "Unstocked Day 1 box carried over to Day 2")
	var d2_week: String = gs.data["active_edition_week"]
	var d2_top: Dictionary = gs.get_top_trend_item()
	_assert(d2_week != d1_week, "Day 2 edition week must differ from Day 1")
	_assert(d2_top["id"] != d1_top["id"], "Day 2 #1 trend must differ from Day 1")

	var sh1_ok := false
	for o in gs.data["layout"]["objects"]:
		if o["id"] == "sh-1" and int(o["tx"]) == 23 and int(o["ty"]) == 4:
			sh1_ok = true
	_assert(sh1_ok, "Moved shelf (23,4) carried over to Day 2")

	var st_after := int(gs.find_item(head_id)["stock"])
	var cash_after := int(gs.data["cash"])

	# 7. Real weeks: one counterpart per product for the whole playthrough, no product used twice
	for n in range(40):
		seed(n)
		gs.start_new_shop("electronics", "실제 데이터 검증점", "independent", false)
		_assert(gs.is_measured_shop() and gs.data["active_edition_week"] == "2026-10-25", "Real shop starts at the first measured week")
		var seen := {}
		var before: Array = []
		for it in gs.data["items"]:
			before.append(it["real_entities"].duplicate())
			_assert(it["real_entities"].is_empty() == (it["brand_id"] in ["au-wire", "au-tip"]), "Counterparts of %s" % it["name_ko"])
			for e in it["real_entities"]:
				_assert(not seen.has(e), "Real product used twice")
				seen[e] = true
		var asks := func() -> Array: return gs.data["citizens"].map(func(c): return gs.get_ai_ask(c))
		var asks_before: Array = asks.call()
		var top_before := str(gs.get_top_trend_item()["id"])
		gs.save_game()
		_assert(gs.load_game(), "Reload real shop")
		_assert(asks.call() == asks_before and str(gs.get_top_trend_item()["id"]) == top_before, "Reload keeps the day's answers and #1")
		for d in range(10):
			for it in gs.data["items"]:
				if not gs.is_measured(it):
					_assert(int(it["wholesale_cost"]) == int(it["wholesale_base"]) and int(it["rival_price"]) == 0, "Unmeasured product has no market changes")
			for ev in gs._generate_day_timeline():
				_assert(not ev.get("was_ai", false) or gs.is_measured(gs.find_item(ev["item_id"])), "No AI customer for an unmeasured product")
			gs.open_business_day()
			gs.close_business_day()
		var weeks: Array = gs.data["snapshot"]["history_weeks"]
		_assert(weeks.size() == 9 and gs.data["active_edition_week"] == weeks[10 % 9]["week_start"], "After the last measured week the first one comes round again")
		_assert(gs.data["items"].map(func(it): return it["real_entities"]) == before, "Counterparts stay for the playthrough")

	if failed:
		quit(1)
		return
	print("GODOT_HEADLESS_VERIFY_OK: Day1=%s(%s) -> Day2=%s(%s), stock %d->%d, cash %d->%d" % [
		d1_week, d1_top["name_ko"], d2_week, d2_top["name_ko"], st_before, st_after, cash_before, cash_after
	])
	quit(0)
