extends "res://tests/play_growth.gd"
## Opens the gaming corner and then a made-up one, to check that a corner needs nothing but data.
## Run like play_growth.


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
	_add_test_corner()
	main = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	add_child(main)
	await _wait(0.3)
	var gs := GameState
	seed(5)
	gs.start_new_shop("electronics", "코너 시험", "independent", false)
	main.title_screen.visible = false
	main.hud_container.visible = true
	gs.data["cash"] = 30000000
	_check(gs.open_corners().size() == 1, "one corner at first")
	for i in range(2):
		await _day()
	for i in range(10):
		gs.data["citizens"][i]["is_regular"] = true
		gs.data["citizens"][i]["shop_trust"] = 0.9
	_check(gs.sign_growth(), "the bigger first corner")
	await _day()
	await _wait(4.0)
	_check(not gs.sign_growth(), "a corner needs a few days in between")
	await _day()
	await _unpack()
	await _day()
	var rows: int = gs.floor_rows()
	main.office_pc.open_modal("grow")
	await _wait(0.2)
	await _shot("1_contract")
	main.office_pc.scroll.scroll_vertical = 5000
	await _wait(0.1)
	var market := _market()
	await _press("도장 찍기")
	_check(gs.data.get("growth_signed", false) and _market() == market, "signed, and today's ranking stays")
	main.office_pc.close_modal()
	await _day()
	await _wait(1.6)
	await _shot("2_morning")
	await _wait(2.6)
	_check(gs.shop_stage() == 3 and gs.open_corners().size() == 2 and gs.floor_rows() == rows + 3, "the second corner is open")
	_check(not gs.can_grow() or not gs.data.get("growth_signed", false), "nothing signed yet for the next one")
	var top := gs.get_top_trend_item("gaming")
	_check(gs.is_top(top) and gs.is_top(gs.get_top_trend_item("audio")) and int(top["rival_price"]) > 0, "each corner has its own #1: " + top["name_ko"])
	market = _market()
	gs.save_game()
	gs.load_game()
	_check(_market() == market and gs.open_corners().size() == 2, "both corners survive reopening")
	await _unpack()
	var mine: Array = gs.items_in("gaming")
	_check(mine.all(gs.is_for_sale), "the new products are for sale")
	_check(mine.all(func(it): return gs.shelves_with_item(it["id"]).all(func(o): return o.get("corner", "") == "gaming")), "they went to the shelves of their corner")
	main.world.player.follow_path(main.world.find_path(main.world.player.position, Vector2(250, 440)))
	await _wait(4.0)
	await _shot("3_corner")
	main.office_pc.open_modal("order")
	await _wait(0.2)
	await _press("게이밍 기어")
	await _wait(0.2)
	_check(main.office_pc.corner == "gaming", "the list shows the corner")
	await _shot("4_order")
	var low := gs.running_low(gs.items_in("gaming"))
	await _press("한 번에 발주")
	_check(low.size() > 1 and gs.data["delivery_boxes"].size() == low.size() and gs.running_low(low).is_empty(), "one press orders %d kinds" % low.size())
	main.office_pc.close_modal()
	await _wait(0.3)
	await _walk("box")
	_check(gs.cart.size() == 3 and gs.waiting_boxes().size() == low.size() - 4, "four boxes at a time")
	await _shot("4b_cart")
	await _walk("shelf")
	await _unpack()
	_check(low.all(func(it): return int(it["stock"]) > 1) and gs.carrying_box_id == "", "every box is unpacked")
	main.office_pc.open_modal("market")
	await _shot("5_market")
	main.office_pc.close_modal()
	main.shelf_modal.open_modal(gs.get_shelves().filter(func(o): return o.has("corner"))[0])
	await _wait(0.2)
	await _shot("6_shelf")
	main.shelf_modal.visible = false
	var asked := {}
	for c in gs.data["citizens"]:
		asked[gs.wanted_corner(c)] = int(asked.get(gs.wanted_corner(c), 0)) + 1
	_check(asked.size() == 2, "customers come for both corners: %s" % asked)
	gs.open_business_day()
	print("says: ", gs.day_timeline.map(func(e): return e["says"]))
	await _wait(10.0)
	await _shot("7_open")
	await _day()
	print("receipt: ", gs.data["receipts"][-1])
	# Every later corner, the last of them made up
	while gs.shop_stage() - 1 < Catalog.corners().size():
		var stage: int = gs.shop_stage()
		var id: String = Catalog.opened_by(stage + 1)["id"]
		for i in range(3):
			if not gs.growth_terms().all(func(term): return term[1]):
				await _day()
		main.office_pc.open_modal("grow")
		await _wait(0.2)
		await _shot("8_%s_a_contract" % id)
		main.office_pc.close_modal()
		_check(gs.sign_growth(), "the contract for %s: %s" % [id, gs.growth_terms()])
		await _day()
		await _wait(4.4)
		_check(gs.shop_stage() == stage + 1 and gs.open_corners().size() == stage, "open: " + id)
		_check(gs.items_in(id).all(gs.is_for_sale), "on the shelves: " + id)
		main.world.player.follow_path(main.world.find_path(main.world.player.position, Vector2(250, (gs.floor_rows() + 4) * 16.0)))
		await _wait(5.0)
		await _shot("8_%s_b_corner" % id)
		main.office_pc.open_modal("order")
		await _wait(0.2)
		await _press(Catalog.corner(id)["name_ko"])
		await _wait(0.2)
		_check(main.office_pc.corner == id, "the list shows " + id)
		await _shot("8_%s_c_order" % id)
		main.office_pc.open_modal("market")
		await _shot("8_%s_d_market" % id)
		main.office_pc.close_modal()
		for it in gs.data["items"]: # the older corners sold out while waiting
			it["stock"] = maxi(int(it["stock"]), 2)
		gs.open_business_day()
		print("says: ", gs.day_timeline.map(func(e): return e["says"]))
		await _wait(10.0)
		await _shot("8_%s_e_open" % id)
		await _day()
		print("receipt: ", gs.data["receipts"][-1])
	_check(not gs.can_grow(), "there is nothing left to sign")
	gs.open_business_day()
	await _day(false)
	print("receipt: ", gs.data["receipts"][-1])
	print("PLAY_GROWTH_RESULT failures=%d" % failures)
	get_tree().quit(failures)


func _unpack() -> void:
	for i in range(20):
		if GameState.data["delivery_boxes"].is_empty():
			return
		await _walk("box")
		await _walk("shelf")
	_check(false, "boxes left: %d" % GameState.data["delivery_boxes"].size())


## Its sprites are borrowed, and GenRank does not measure it.
func _add_test_corner() -> void:
	Catalog.corners()
	var goods := []
	var ids := ["sm-1", "sm-2", "sm-3", "sm-4", "ck-1", "ck-2"]
	for i in range(6):
		goods.append({
			"id": ids[i], "company": "시험", "model": "2-%d" % (i + 1), "category": "상품", "short": "시험 2-%d" % (i + 1),
			"mapped_rank": -1, "wholesale": 150000 * (i + 1), "price": 210000 * (i + 1), "quality": 0.7 + i * 0.04, "pos": "ai_mid",
			"fans": [["rational", "regular"], ["trend_chaser", "ai_devotee"], ["explorer", "taste_driven"]][i % 3], "look": "시험용 겉모습", "secret": "시험용 사연", "need": "시험용으로 쓸 것이면 돼요.",
		})
	Catalog.add_corner({"id": "test2", "name_ko": "시험 둘", "wants": "다른 시험 상품", "cost": 500000}, goods, {})
