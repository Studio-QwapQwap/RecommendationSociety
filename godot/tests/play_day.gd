extends Node
## Input-driven playthrough: plays Day 1 -> Day 2 with real key presses and mouse clicks only.
## GameState is read for assertions but never mutated from here.
## Run (point APPDATA at a scratch folder first, or the real save is overwritten):
##   Godot_v4.7-stable_win64.exe --path godot res://tests/play_day.tscn -- --allow-save-overwrite --out=<abs dir>

var main: Node
var out_dir := ""
var failures := 0
var walked_through := {}
var use_real := false # --real: play on the measured GenRank weeks instead of the test trend


func _ready() -> void:
	var allowed := false
	for a in OS.get_cmdline_user_args():
		if a == "--allow-save-overwrite":
			allowed = true
		elif a == "--real":
			use_real = true
			seed(7) # same draw of real counterparts every run
		elif a.begins_with("--out="):
			out_dir = a.trim_prefix("--out=")
	if not allowed:
		push_error("play_day overwrites the save in user://. Pass --allow-save-overwrite with an isolated APPDATA.")
		get_tree().quit(2)
		return
	main = (load("res://scenes/Main.tscn") as PackedScene).instantiate()
	add_child(main)
	get_tree().create_timer(400.0).timeout.connect(func():
		_check(false, "playthrough finished before the 400s limit")
		get_tree().quit(1)
	)
	await _wait(0.6)
	await _play()
	print("PLAY_DAY_RESULT failures=%d" % failures)
	get_tree().quit(1 if failures > 0 else 0)


func _play() -> void:
	var gs := GameState
	# --- Title -> new shop through the real menus
	await _click_button("새 가게 열기")
	if not use_real:
		await _click_button("테스트 스냅샷")
	await _shot("00_deed")
	await _click_button("계약 날인")
	if main.title_screen.replace_layer.visible:
		await _click_button("지우고 새 가게 열기")
	_check(gs.is_measured_shop() == use_real, "shop runs on %s" % gs.data_label())
	_check(int(gs.data.get("day", 0)) == 1, "new shop starts on Day 1")
	var d1_week := str(gs.data["active_edition_week"])
	var d1_top := str(gs.get_top_trend_item()["id"])
	var d1_trend := _trend()

	# --- Interior: move the first shelf (0,0) -> (4,1)
	await _tap(KEY_B)
	await _click(_tile_px(Vector2i(4, 1)))
	await _hover(_tile_px(Vector2i(24, 4)))
	await _shot("00_build")
	await _click(_tile_px(Vector2i(24, 4)))
	# Turn the second shelf upright through the bar's hotkey
	await _hover(_tile_px(Vector2i(9, 1)))
	await _tap(KEY_R)
	_check(gs.object_footprint(gs.furniture_at(Vector2i(8, 4))) == Rect2i(8, 1, 1, 4), "R turns the shelf under the cursor")
	await _tap(KEY_B)
	_check(_shelf_at("sh-1") == Vector2i(23, 4), "shelf moved to (23,4)")
	# Buy a low table through the PC, then choose what stands on it
	await _walk(main.world.pc_pos + Vector2(-12, 20))
	await _tap(KEY_E)
	await _click_button("인테리어")
	await _shot("00_catalog")
	await _click_button("낮은 매대 놓기")
	_check(gs.build_mode == "place", "catalog hands the low table over")
	await _hover(_tile_px(Vector2i(17, 5)))
	await _click(_tile_px(Vector2i(17, 5)))
	await _tap(KEY_ESCAPE)
	var low: Dictionary = gs.get_shelves()[-1]
	_check(low["def_id"] == "shelf_low" and low["items"].is_empty(), "low table placed empty")
	await _walk(main.world.shelf_stands[-1]["pos"])
	await _tap(KEY_E)
	_check(main.shelf_modal.visible, "E at a shelf opens its product list")
	await _click_button("%s 올리기" % gs.data["items"][1]["name_ko"])
	await _click_button("%s 올리기" % gs.data["items"][2]["name_ko"])
	await _shot("00_shelf")
	_check(low["items"].size() == 2, "two products on the low table")
	await _tap(KEY_ESCAPE)
	await _walk(Vector2(320, 172))

	# --- Order two boxes on the office PC
	await _walk(main.world.pc_pos + Vector2(-12, 20))
	_check(main.world.player.position.distance_to(main.world.pc_pos) < 46.0, "player walked to the office PC")
	await _tap(KEY_E)
	_check(main.office_pc.visible, "E opens the office PC")
	var cash0 := int(gs.data["cash"])
	var stock0 := int(gs.data["items"][0]["stock"])
	await _click_button("5개 발주")
	await _click_button("5개 발주")
	await _shot("01_order")
	_check(gs.data["delivery_boxes"].size() == 2, "two boxes ordered")
	_check(int(gs.data["cash"]) == cash0 - 10 * int(gs.data["items"][0]["wholesale_cost"]), "wholesale cost deducted")
	_check(int(gs.data["items"][0]["stock"]) == stock0, "ordering alone does not change shelf stock")
	await _tap(KEY_ESCAPE)

	# --- Carry one box to the moved shelf, leave the other one
	await _walk(Vector2(110, 184))
	await _tap(KEY_E)
	_check(gs.carrying_box_id != "", "picked up a box")
	await _tap(KEY_E)
	_check(gs.carrying_box_id != "", "box cannot be stocked away from its shelf")
	await _walk(main.world._carried_shelf_pos())
	await _shot("02_carry")
	await _tap(KEY_E)
	_check(int(gs.data["items"][0]["stock"]) == stock0 + 5, "box stocked at the moved shelf")

	# --- Reopen on the same day before opening
	await _reopen()
	_check(_trend() == d1_trend and str(gs.data["active_edition_week"]) == d1_week, "trend unchanged after reopening before opening hours")
	_check(_shelf_at("sh-1") == Vector2i(23, 4), "moved shelf survives reopening")

	# --- Open through the front door
	await _walk(Vector2(320, 172))
	await _tap(KEY_E)
	_check(gs.is_open, "E at the door opens the shop")

	# --- Serve customers, answering the consultation when it appears
	var consulted := false
	var reopened := false
	var sales := 0
	var shot_day := false
	while gs.is_open:
		if main.receipt_overlay.visible:
			break
		if not consulted and gs.consult_ready:
			await _walk(main.world.consult_pos + Vector2(0, 12))
			await _tap(KEY_E)
			_check(main.dialogue_box.visible, "E starts the consultation")
			var alt_id := str(gs.active_consult.get("hidden_alt_id", ""))
			var alt_stock := int(gs.find_item(alt_id)["stock"])
			var alt_cash := int(gs.data["cash"])
			await _tap(KEY_ESCAPE)
			await _wait(0.1)
			_check(not main.dialogue_box.visible and gs.consult_ready and gs.active_consult.is_empty(), "the consultation can wait")
			await _walk(main.world.consult_pos + Vector2(40, 50))
			await _tap(KEY_E)
			var guard := 0
			while not main.dialogue_box.visible and guard < 60:
				guard += 1
				await _wait(0.1)
			_check(main.dialogue_box.visible and str(gs.active_consult.get("hidden_alt_id", "")) == alt_id, "E from afar goes back to the same customer")
			await _tap(KEY_1)
			await _wait(0.3)
			await _shot("03_consult")
			await _tap(KEY_3 if str(gs.active_consult["requested_item_name"]) != "" else KEY_2)
			consulted = true
			_check(int(gs.find_item(alt_id)["stock"]) == alt_stock and int(gs.data["cash"]) == alt_cash, "consulted customer pays at the counter, not in the dialogue")
			continue
		if not gs.checkout_queue.is_empty():
			var head: Dictionary = gs.checkout_queue[0]
			var gap := _npc_gap(str(head["id"]))
			_check(gap >= 0.0 and gap < 60.0, "queued customer %s is at the counter (distance %.0f)" % [head["citizen_name"], gap])
			if sales % 2 == 0:
				await _walk(main.world.counter_world_pos + Vector2(0, 28))
				await _tap(KEY_E)
				_check(main.checkout_pos.visible, "E opens the register")
			else:
				# HUD shortcut: must respond to a real click and must walk there, not act at a distance
				await _click_button("바코드 계산대")
				_check(not main.checkout_pos.visible or main.world.player.position.distance_to(main.world.counter_world_pos) < 52.0, "register shortcut does not act at a distance")
				for i in range(60):
					if main.checkout_pos.visible:
						break
					await _wait(0.1)
				_check(main.checkout_pos.visible, "register shortcut walks over and opens it")
			if not main.checkout_pos.visible:
				break
			await _tap(KEY_SPACE)
			if main.checkout_pos.is_cash:
				await _give_change()
			if sales == 0:
				await _shot("04_checkout")
			var st := int(gs.find_item(str(head["item_id"]))["stock"])
			var cash := int(gs.data["cash"])
			await _click_button("결제 완료" if main.checkout_pos.is_cash else "단말기 승인")
			sales += 1
			_check(int(gs.find_item(str(head["item_id"]))["stock"]) == st - 1, "sale %d: stock %d -> %d" % [sales, st, int(gs.find_item(str(head["item_id"]))["stock"])])
			_check(int(gs.data["cash"]) >= cash + int(head["price"]), "sale %d: cash %d -> %d" % [sales, cash, int(gs.data["cash"])])
			_check(_trend() == d1_trend, "trend locked during opening hours")
			await _tap(KEY_ESCAPE)
			if sales == 1:
				await _shot("04_paid")
			if sales == 2 and not reopened:
				reopened = true
				var c := int(gs.data["cash"])
				var sold: int = gs.day_sold_count
				var hour: float = gs.clock_hour
				await _reopen()
				_check(_trend() == d1_trend, "trend unchanged after reopening mid-day")
				_check(int(gs.data["cash"]) == c, "cash unchanged after reopening mid-day")
				_check(gs.is_open and gs.day_sold_count == sold and absf(gs.clock_hour - hour) < 1.0, "business day resumes where it stopped (%.1fh -> %.1fh, sold %d)" % [hour, gs.clock_hour, gs.day_sold_count])
				if not gs.is_open:
					await _walk(Vector2(320, 172))
					await _tap(KEY_E)
			continue
		if not shot_day and gs.clock_hour > 12.0:
			shot_day = true
			await _shot("05_open")
		await _wait(0.1)

	_check(walked_through.is_empty(), "no shopper walks through furniture %s" % [walked_through.keys()])
	_check(consulted, "one consultation happened")
	_check(sales >= 2, "%d manual checkouts" % sales)
	await _wait(0.9)
	_check(main.receipt_overlay.visible, "closing receipt shown")
	await _shot("06_receipt")
	var end_stock := []
	for it in gs.data["items"]:
		end_stock.append(int(it["stock"]))
	var end_cash := int(gs.data["cash"])
	print("DAY1 receipt: ", gs.data["receipts"][-1])
	var r: Dictionary = gs.data["receipts"][-1]
	var ai: Dictionary = r["ai_report"]
	_check(int(ai["guests"]) == int(r["visitors"]) and int(ai["heard"]) == int(ai["got"]) + int(ai["swayed"]) + AiReport.lost(ai), "the report counts every guest once: %s of %s" % [ai["guests"], r["visitors"]])
	print("     REPORT ", ai, " | ", AiReport.advice(ai))
	_check(int(gs.data["receipts"][-1]["sold_count"]) == sales, "receipt lists the %d checkouts" % sales)

	# --- Day 2
	await _click_button("출근하기")
	_check(int(gs.data["day"]) == 2 and not main.receipt_overlay.visible, "Day 2 begins")
	_check(gs.data["delivery_boxes"].size() == 1, "yesterday's unopened box is still waiting")
	_check(str(gs.data["active_edition_week"]) != d1_week and (use_real or str(gs.get_top_trend_item()["id"]) != d1_top), "Day 2 trend differs (%s -> %s)" % [d1_top, gs.get_top_trend_item()["id"]])
	_check(_shelf_at("sh-1") == Vector2i(23, 4), "layout carried over")
	var d2 := _trend()
	await _shot("07_day2")
	await _reopen()
	var now_stock := []
	for it in gs.data["items"]:
		now_stock.append(int(it["stock"]))
	_check(now_stock == end_stock and int(gs.data["cash"]) == end_cash, "stock and cash carried over %s" % [now_stock])
	_check(_trend() == d2, "Day 2 trend unchanged after reopening")
	await _walk(Vector2(110, 184))
	await _tap(KEY_E)
	await _walk(main.world._carried_shelf_pos())
	await _tap(KEY_E)
	_check(int(gs.data["items"][0]["stock"]) == int(end_stock[0]) + 5, "yesterday's box stocked on Day 2")
	await _walk(Vector2(320, 172))
	await _tap(KEY_E)
	_check(gs.is_open and _trend() == d2, "Day 2 opens with its own trend")
	await _wait(1.0)


func _physics_process(_d: float) -> void:
	if main == null or not GameState.is_open:
		return
	for n in main.world.ysort_layer.get_children():
		if n is ShopperNpc and n.position.y > 165.0:
			for o in GameState.data["layout"]["objects"]:
				if o["def_id"] == "warm_rug":
					continue
				if main.world._body_rect(main.world.tile_rect(GameState.object_footprint(o))).grow(-1.0).has_point(n.position):
					walked_through[n.event_data["citizen_name"] + " / " + o["id"]] = true


func _trend() -> Array:
	var r := []
	for it in GameState.data["items"]:
		r.append([it["id"], snappedf(float(it["ai_visibility"]), 0.001), snappedf(float(it["trend_momentum"]), 0.001)])
	return r


func _shelf_at(id: String) -> Vector2i:
	for o in GameState.data["layout"]["objects"]:
		if o["id"] == id:
			return Vector2i(int(o["tx"]), int(o["ty"]))
	return Vector2i(-1, -1)


func _npc_gap(ev_id: String) -> float:
	for n in main.world.ysort_layer.get_children():
		if n is ShopperNpc and str(n.event_data["id"]) == ev_id:
			return n.position.distance_to(main.world.counter_world_pos)
	return -1.0


func _reopen() -> void:
	await _click_button("처음 화면으로")
	await _click_button("이어하기")
	await _wait(0.2)


func _give_change() -> void:
	var left: int = main.checkout_pos.required_change
	for v in [10000, 5000, 1000, 500, 100]:
		while left >= v:
			await _click_button("+₩%s" % GameState.format_won(v))
			left -= v


# --- Input helpers -----------------------------------------------------------
func _wait(t: float) -> void:
	await get_tree().create_timer(t).timeout


func _key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = down
	Input.parse_input_event(e)


func _tap(code: Key) -> void:
	_key(code, true)
	await _wait(0.06)
	_key(code, false)
	await _wait(0.12)


func _tile_px(t: Vector2i) -> Vector2:
	return main.world.tile_rect(Rect2i(t, Vector2i.ONE)).get_center() * 2.0


func _hover(canvas_pos: Vector2) -> void:
	var m := InputEventMouseMotion.new()
	m.position = get_viewport().get_final_transform() * canvas_pos
	m.global_position = m.position
	Input.parse_input_event(m)
	await _wait(0.1)


func _click(canvas_pos: Vector2) -> void:
	var p: Vector2 = get_viewport().get_final_transform() * canvas_pos
	var m := InputEventMouseMotion.new()
	m.position = p
	m.global_position = p
	Input.parse_input_event(m)
	await _wait(0.04)
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.position = p
		e.global_position = p
		e.pressed = down
		Input.parse_input_event(e)
		await _wait(0.04)
	await _wait(0.1)


func _click_button(text: String) -> void:
	for i in range(20):
		var b := _find_button(main, text)
		if b:
			await _click(b.get_global_rect().get_center())
			return
		await _wait(0.1)
	_check(false, "button '%s' is on screen and enabled" % text)


func _find_button(n: Node, text: String) -> Button:
	if n is Button and n.is_visible_in_tree() and not n.disabled and not n.is_queued_for_deletion() and (text in n.text or text in n.tooltip_text):
		return n
	for c in n.get_children():
		var r := _find_button(c, text)
		if r:
			return r
	return null


## Walks with WASD along the route the game itself finds, one straight leg at a time.
func _walk(target: Vector2) -> void:
	var w: ShopWorld = main.world
	var pts := w.nav.get_point_path(w._nearest_free_cell(w.player.position), w._nearest_free_cell(target)) # cell by cell: the keys only know four directions
	if pts[-1].distance_to(target) < ShopWorld.NAV_CELL.y:
		pts[-1] = target
	for i in range(pts.size()):
		var last := i == pts.size() - 1
		if not last and i > 0 and (pts[i + 1] - pts[i]).normalized().is_equal_approx((pts[i] - pts[i - 1]).normalized()) \
				and (is_equal_approx(pts[i].x, pts[i + 1].x) or is_equal_approx(pts[i].y, pts[i + 1].y)):
			continue
		await _axis(true, pts[i].x)
		await _axis(false, pts[i].y)
	await _wait(0.08)
	var p: Vector2 = main.world.player.position
	if p.distance_to(target) > 14.0:
		_check(false, "player reached %s (stopped at %s)" % [target, p])


func _axis(horizontal: bool, goal: float) -> void:
	var p: Vector2 = main.world.player.position
	var d: float = goal - (p.x if horizontal else p.y)
	if absf(d) < 3.0:
		return
	var key: Key = (KEY_D if d > 0.0 else KEY_A) if horizontal else (KEY_S if d > 0.0 else KEY_W)
	_key(key, true)
	var t := 0.0
	while t < 8.0:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		p = main.world.player.position
		var left: float = goal - (p.x if horizontal else p.y)
		if left * signf(d) <= 1.5:
			break
	_key(key, false)
	await get_tree().physics_frame
	await get_tree().physics_frame


func _check(ok: bool, msg: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + msg)
	if not ok:
		failures += 1


func _shot(shot_name: String) -> void:
	if out_dir == "":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir.path_join(shot_name + ".png"))
