extends Node
## Plays days with impatient queues, undecided shoppers and hired staff in the real scene.
## Run: godot --path . --fixed-fps 60 res://tests/play_staff.tscn -- --out=<dir>  (use a separate APPDATA: it overwrites the save)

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
	gs.start_new_shop("electronics", "직원 시험", "independent", true)
	main.title_screen.visible = false
	main.hud_container.visible = true

	# Day 1: nobody works the register, dear prices, the shopkeeper talks to those who hesitate
	for it in gs.data["items"]:
		gs.set_item_price(it["id"], int(it["recommended_price"] * 1.45))
	gs.open_business_day()
	var talks := 0
	var line := 0
	var guard := 0
	while gs.is_open and guard < 3000:
		guard += 1
		if gs.consult_ready:
			gs.trigger_consult()
			gs.resolve_consult("reserve")
			main.dialogue_box.visible = false
		line = maxi(line, gs.checkout_queue.size())
		var who: ShopperNpc = main.world.deciding_shopper()
		if who != null:
			if talks == 0:
				await _shot("1_deciding")
			main.world.walk_and_do("advise")
			for i in range(60):
				await _wait(0.1)
				if not is_instance_valid(who) or not who.deciding:
					break
			if is_instance_valid(who) and who.event_data.get("advised", false):
				talks += 1
				if talks == 1:
					await _wait(0.3)
					await _shot("2_advised")
		await _wait(0.1)
	var r: Dictionary = gs.data["receipts"][-1]
	_check(talks > 0, "%d shoppers were reached before they left" % talks)
	_check(int(r["lost_to_wait"]) > 0, "%d customers gave up waiting" % int(r["lost_to_wait"]))
	_check(int(r["sold_count"]) == 0, "nobody pays without a register clerk")
	await _wait(0.3)
	await _shot("3_receipt")
	main.receipt_overlay.visible = false
	gs.modal_paused = false

	# Day 2: both hired, low prices, special shelves, an order in the middle of the day
	for it in gs.data["items"]:
		gs.set_item_price(it["id"], int(it["recommended_price"] * 0.85))
	gs.hire_staff("stocker")
	gs.hire_staff("cashier")
	for d in [["shelf_hook", 27, 7], ["shelf_window", 18, 0], ["shelf_round", 19, 5]]:
		gs.set_build_mode("place", d[0])
		_check(gs.handle_floor_tile_click(d[1], d[2]), "%s placed" % d[0])
		gs.set_build_mode("none")
	var shelves: Array = gs.get_shelves()
	gs.toggle_shelf_item(shelves[-3], gs.data["items"][5]["id"])
	gs.toggle_shelf_item(shelves[-2], gs.data["items"][1]["id"])
	gs.toggle_shelf_item(shelves[-1], gs.data["items"][2]["id"])
	var id := str(gs.data["items"][0]["id"])
	gs.order_delivery_box(id, 5)
	var carried := false
	for i in range(200):
		await _wait(0.1)
		if gs.stocker_box_id != "" and not carried and i > 12:
			carried = true
			await _shot("4_stocker")
		if gs.data["delivery_boxes"].is_empty():
			break
	_check(gs.data["delivery_boxes"].is_empty() and carried, "the stocker unpacked the box before opening")
	main.world.request_open_shelf.emit(shelves[-2])
	await _shot("5_shelf")
	main.shelf_modal.visible = false
	main.office_pc.open_modal("staff")
	await _shot("6_staff")
	main.office_pc.open_modal("price")
	await _shot("7_price")
	main.office_pc.close_modal()
	gs.open_business_day()
	var ordered := false
	var shot := false
	guard = 0
	while gs.is_open and guard < 3000:
		guard += 1
		if gs.consult_ready:
			gs.trigger_consult()
			gs.resolve_consult("recommend_hidden")
			main.dialogue_box.visible = false
		if gs.clock_hour > 11.0 and not ordered:
			ordered = true
			_check(gs.order_delivery_box(id, 5), "ordering works during opening hours")
		if gs.checkout_queue.size() >= 2 and not shot:
			shot = true
			await _shot("8_queue")
		await _wait(0.1)
	r = gs.data["receipts"][-1]
	print("DAY2 ", r)
	_check(gs.data["delivery_boxes"].is_empty(), "the stocker unpacked it during the day")
	_check(int(r["visitors"]) > 8, "low prices drew %d visitors" % int(r["visitors"]))
	_check(int(r["sold_count"]) > 5 and int(r["lost_to_wait"]) == 0, "the cashier served %d sales alone" % int(r["sold_count"]))
	print("PLAY_STAFF_RESULT failures=%d" % failures)
	get_tree().quit(failures)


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
