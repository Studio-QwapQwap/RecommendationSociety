extends Node
## Signs the contract for the bigger shop with real clicks, wakes up in it, and works a day there.
## Run: godot --path . --fixed-fps 60 res://tests/play_growth.tscn -- --out=<dir>  (use a separate APPDATA: it overwrites the save)

var main: Node
var out := ""
var failures := 0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
	main = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	add_child(main)
	await _wait(0.3)
	var gs := GameState
	seed(5)
	gs.start_new_shop("electronics", "넓히기 시험", "independent", false)
	main.title_screen.visible = false
	main.hud_container.visible = true
	_check(not gs.sign_growth(), "not on the first day")
	for i in range(2):
		await _day()
	gs.data["citizens"][0]["is_regular"] = true # the third regular, whatever the dice said
	await _wait(0.3)

	main.office_pc.open_modal("grow")
	await _wait(0.2)
	await _shot("1_contract")
	main.office_pc.scroll.scroll_vertical = 5000
	await _wait(0.1)
	await _shot("2_contract_foot")
	var market := _market()
	var cash := int(gs.data["cash"])
	await _press("도장 찍기")
	_check(gs.data.get("growth_signed", false), "signed by clicking the stamp")
	_check(int(gs.data["cash"]) == cash - int(gs.growth()["cost"]), "building costs paid once")
	_check(_market() == market and gs.data["items"].size() == 6, "today's ranking and goods stay as they were")
	await _shot("3_signed")
	main.office_pc.close_modal()
	gs.save_game()
	gs.load_game()
	_check(gs.data.get("growth_signed", false) and gs.shop_stage() == 1, "the contract survives reopening")
	await _day(false)
	await _shot("4_receipt")
	await _press("일차 출근하기")
	await _wait(1.6)
	await _shot("5_morning")
	await _wait(2.6)
	_check(gs.shop_stage() == 2 and gs.data["items"].size() == 12 and gs.data["citizens"].size() == 18, "12 products and 18 customers")
	_check(gs.data["items"].filter(gs.is_measured).size() == 7, "7 products are paired with real answers")
	var used := []
	for it in gs.data["items"]:
		used.append_array(it["real_entities"])
	_check(used.all(func(e): return used.count(e) == 1), "no real product stands for two of ours")
	market = _market()
	gs.save_game()
	gs.load_game()
	_check(_market() == market and gs.floor_rows() == 14, "the bigger shop and its ranking survive reopening")
	await _shot("6_boxes")

	# Unpack everything by walking
	for it in gs.data["items"].slice(0, 6):
		it["stock"] = maxi(6, int(it["stock"]))
	for i in range(6):
		await _walk("box")
		_check(gs.carrying_box_id != "", "carrying box %d" % (i + 1))
		await _walk("shelf")
	_check(gs.data["delivery_boxes"].is_empty() and gs.data["items"].all(gs.is_for_sale), "all 12 products are for sale")

	# Use the new floor
	gs.set_build_mode("place", "shelf_double")
	await _wait(0.1)
	_check(gs.handle_floor_tile_click(9, 11), "a shelf fits on the new floor")
	gs.set_build_mode("none")
	main.world.player.follow_path(main.world.find_path(main.world.player.position, Vector2(330, 396)))
	await _until(func(): return main.world.player.position.y > 385.0, 12.0)
	_check(main.world.player.position.y > 385.0, "the shopkeeper reaches the new floor")
	await _wait(1.2)
	await _shot("7_new_floor")
	main.office_pc.open_modal("order")
	await _shot("8_order")
	main.office_pc.open_modal("market")
	await _shot("9_market")
	main.office_pc.close_modal()
	main.shelf_modal.open_modal(gs.get_shelves()[0])
	await _wait(0.2)
	await _shot("a_shelf")
	main.shelf_modal.visible = false
	market = _market()
	gs.open_business_day()
	_check(gs.day_timeline.size() >= 9, "%d shoppers on the way" % gs.day_timeline.size())
	await _wait(9.0)
	await _shot("b_open")
	_check(_market() == market, "the ranking holds during the day")
	await _day(false)
	print("receipt: ", gs.data["receipts"][-1])
	_check(int(gs.data["receipts"][-1]["rent_cost"]) == 195000, "the higher rent is charged")
	print("PLAY_GROWTH_RESULT failures=%d" % failures)
	get_tree().quit(failures)


func _market() -> String:
	return str(GameState.data["items"].map(func(i): return [i["id"], snappedf(i["ai_visibility"], 0.0001), int(i["wholesale_cost"]), int(i["rival_price"])]))


func _day(close: bool = true) -> void:
	var gs := GameState
	if not gs.is_open:
		gs.open_business_day()
	var guard := 0
	while gs.is_open and guard < 4000:
		guard += 1
		if gs.consult_ready:
			gs.trigger_consult()
			gs.resolve_consult("recommend_hidden")
			main.dialogue_box.visible = false
		while not gs.checkout_queue.is_empty():
			gs.complete_checkout_head(true)
		await _wait(0.05)
	_check(not gs.is_open, "the day ends by itself")
	await _wait(0.3)
	if close and GameState.ending_waits(): # the first week is over
		await _press("일주일을 돌아보기")
		while not main.ending_screen.card.visible:
			main.ending_screen.skip = true
			await _wait(0.1)
		await _wait(0.5)
		await _press("이 가게 계속하기")
	elif close:
		await _press("일차 출근하기")


func _walk(spot: String) -> void:
	var before := GameState.carrying_box_id
	main.world.walk_and_do(spot)
	await _until(func(): return GameState.carrying_box_id != before, 15.0)
	await _wait(0.05)


func _until(done: Callable, sec: float) -> void:
	while sec > 0.0 and not done.call():
		await _wait(0.05)
		sec -= 0.05


## Clicks the visible button with this text where it stands on the screen.
func _press(text: String) -> void:
	for b in main.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and b.text.contains(text) and not b.disabled:
			var r: Rect2 = b.get_global_rect()
			_check(Rect2(Vector2.ZERO, get_viewport().get_visible_rect().size).grow(1).encloses(r), "on the screen: " + b.text)
			for down in [true, false]:
				var e := InputEventMouseButton.new()
				e.button_index = MOUSE_BUTTON_LEFT
				e.pressed = down
				e.position = get_viewport().get_screen_transform() * r.get_center()
				e.global_position = e.position
				Input.parse_input_event(e)
				await _wait(0.05)
			await _wait(0.1)
			return
	_check(false, "no button: " + text)


func _check(ok: bool, what: String) -> void:
	print("PASS " if ok else "FAIL ", what)
	failures += 0 if ok else 1


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout


func _shot(nm: String) -> void:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	if out != "":
		get_viewport().get_texture().get_image().save_png(out.path_join(nm + ".png"))
