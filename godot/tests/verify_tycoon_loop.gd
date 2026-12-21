extends SceneTree
## Headless Verification Suite for Recommendation Society (Godot 4.7 + GDScript)
## Run with: Godot_v4.7-stable_win64.exe --headless --path godot --script res://tests/verify_tycoon_loop.gd


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		push_error("ASSERT FAILED: " + msg)
		quit(1)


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
	_assert(gs.handle_floor_tile_click(0, 0), "Select shelf at (0,0)")
	_assert(gs.handle_floor_tile_click(4, 1), "Move shelf to (4,1)")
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
		if o["id"] == "sh-1" and int(o["col"]) == 4 and int(o["row"]) == 1:
			sh1_ok = true
	_assert(sh1_ok, "Moved shelf (4,1) carried over to Day 2")

	print("GODOT_HEADLESS_VERIFY_OK: Day1=%s(%s) -> Day2=%s(%s), stock %d->%d, cash %d->%d" % [
		d1_week, d1_top["name_ko"], d2_week, d2_top["name_ko"], st_before, int(gs.find_item(head_id)["stock"]), cash_before, int(gs.data["cash"])
	])
	quit(0)
