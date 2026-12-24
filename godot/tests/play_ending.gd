extends Node
## Works a whole first week, sees the night it ends on, goes on with the same shop, then runs out of money and tries again.
## Run: godot --path . --fixed-fps 60 res://tests/play_ending.tscn -- --out=<dir> [--sector=chicken|coffee]  (use a separate APPDATA: it overwrites the save)

var main: Node
var out := ""
var sector := "electronics"
var chain := false
var failures := 0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
		elif a == "--chain":
			chain = true
		elif a.begins_with("--sector="):
			sector = a.trim_prefix("--sector=")
	main = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	add_child(main)
	await _wait(0.3)
	var gs := GameState
	seed(5)
	main.title_screen.start_new_shop_requested.emit(sector, "결말 시험", "franchise:rv-2:77" if chain else "independent", false)
	await _wait(0.3)
	if Diner.on():
		Diner.here.skip_setup()
	for day in range(1, 8):
		_check(not gs.data.has("ending"), "no ending before day %d is over" % day)
		if sector == "electronics":
			for it in gs.data["items"]:
				it["stock"] = maxi(5, int(it["stock"]))
		await _day()
		_check(main.receipt_overlay.visible, "receipt of day %d" % day)
		if day < 7:
			main.receipt_next_btn.pressed.emit()
			await _wait(0.2)
			main.office_pc.close_modal()
			await _wait(0.1)
	var way := str(gs.data["ending"]["way"])
	print("WAY ", way, " ", gs.way_scores(), " ", gs.data.get("week", {}))
	_check(main.receipt_next_btn.text == "일주일을 돌아보기", "the receipt leads to the look back")
	await _wait(0.2)
	await _shot("1_receipt")
	await _night("2")
	_check(int(gs.data["day"]) == 8 and gs.ending_waits(), "the shop is already on day 8")
	for other in ["trend", "expert", "trust", "mixed"]:
		gs.data["ending"]["way"] = other
		main.ending_screen.show_card()
		await _wait(0.5)
		await _shot("3_" + other)
	gs.data["ending"]["way"] = way

	# Leaving here and coming back shows the card again
	gs.save_game()
	main.title_screen.show_title()
	main.ending_screen.visible = false
	await _wait(0.2)
	main.title_screen.continue_shop_requested.emit()
	await _wait(0.5)
	_check(main.ending_screen.card.is_visible_in_tree(), "the card waits after reopening")
	var cash := int(gs.data["cash"])
	await _press("이 가게 계속하기")
	await _wait(0.4)
	_check(not gs.ending_waits() and int(gs.data["cash"]) == cash and int(gs.data["day"]) == 8, "the same shop goes on")
	_check(main.office_pc.visible == (sector != "electronics"), "back to the usual evening")
	main.office_pc.close_modal()
	await _wait(0.6)
	await _shot("4_day8")
	_check(main.world.last_night == null and not main.world.celebrating, "it is day again")

	# Two empty nights in a row
	gs.data["cash"] = -5000000
	await _day()
	_check(not gs.is_closed_down() and gs.data.has("last_chance"), "one bad night is forgiven")
	await _wait(0.2)
	await _shot("5_warning")
	main.receipt_next_btn.pressed.emit()
	await _wait(0.2)
	main.office_pc.close_modal()
	await _wait(0.1)
	var morning := int(gs.data["cash"])
	await _day()
	_check(gs.is_closed_down() and int(gs.data["day"]) == 9, "the second closes the shop")
	_check(main.receipt_next_btn.text == "가게 불 끄기", "the receipt says so")
	await _night("6")
	await _shot("7_closed")
	await _press("어제 아침부터 다시")
	await _wait(0.5)
	_check(not gs.is_closed_down() and int(gs.data["day"]) == 9 and (chain or int(gs.data["cash"]) == morning) and not gs.is_open, "back to the morning after the warning")
	gs.data["cash"] = 1000000
	await _day()
	_check(not gs.data.has("ending") or not gs.is_closed_down(), "saved")
	_check(not gs.data.has("last_chance") and int(gs.data["day"]) == 10 and main.receipt_next_btn.text != "일주일을 돌아보기", "the shop lives on, and the week is not looked back on twice")
	print("PLAY_ENDING_RESULT %s failures=%d" % [sector, failures])
	get_tree().quit(failures)


func _night(nm: String) -> void:
	main.receipt_next_btn.pressed.emit()
	await _wait(2.4)
	await _shot(nm + "a_come")
	for i in range(8):
		if main.ending_screen.card.visible:
			break
		await _wait(0.4)
		await _shot("%sb_voice%d" % [nm, i])
		main.ending_screen.skip = true
		await _wait(0.1)
	await _wait(0.6)
	_check(main.ending_screen.card.is_visible_in_tree(), "the card comes after the voices")
	await _shot(nm + "c_card")


func _day() -> void:
	var gs := GameState
	gs.open_business_day()
	_check(gs.is_open, "day %d opens" % int(gs.data["day"]))
	if sector == "coffee":
		var people: Array = gs.data["citizens"]
		for i in range(6):
			var team := {"citizen_id": people[i]["id"], "citizen_name": people[i]["name"], "archetype": people[i]["archetype"], "ask": {"rival": "cv-1"} if i % 3 == 0 else {}, "hoped": i % 3 == 0, "menu": Cafe.kept()["menu"][i % 3]["id"], "dessert": "", "paid_sum": 0, "scores": [[85.0, 45.0, 90.0][i % 3]], "phase": "eat", "table": "", "id": "x%d" % i}
			Cafe._earn(team, 9000)
			Cafe._leave_happy(team)
		gs.close_business_day()
	if sector == "chicken": # the kitchen itself is played in play_diner
		var people: Array = gs.data["citizens"]
		for i in range(6):
			var team := {"citizen_id": people[i]["id"], "citizen_name": people[i]["name"], "archetype": people[i]["archetype"], "ask": {"rival": "rv-1"} if i % 3 == 0 else {}, "hoped": i % 3 == 0, "menu": Diner.here.kept()["menu"][i % 3]["id"], "drink": "", "score": [85, 45, 90][i % 3], "cooked": 12.0, "cold": false, "wait": 10.0, "phase": "pay", "t": 0.0, "table": "", "id": "x%d" % i}
			Diner.here._pay(team)
		gs.close_business_day()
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
	_check(not gs.is_open, "the day ends")
	await _wait(0.2)


func _press(text: String) -> void:
	for b in main.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and b.text.contains(text) and not b.disabled:
			var r: Rect2 = b.get_global_rect()
			_check(get_viewport().get_visible_rect().grow(1).encloses(r), "on the screen: " + b.text)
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
