extends Node
## Plays several days with the hired cashier and checks that customers remember, become regulars, keep promises and talk.
## Run: godot --path . --fixed-fps 60 res://tests/play_people.tscn -- --out=<dir>  (use a separate APPDATA: it overwrites the save)

var main: Node
var out := ""
var failures := 0
var watch := preload("res://tests/walk_watch.gd").new()
var seen := {}


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
	main = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	add_child(main)
	add_child(watch)
	await _wait(0.3)
	var gs := GameState
	seed(5)
	gs.start_new_shop("electronics", "단골 시험", "independent", false)
	main.title_screen.visible = false
	main.hud_container.visible = true
	gs.hire_staff("cashier")
	var kept := false
	for day in range(1, 6):
		for it in gs.data["items"]:
			it["stock"] = 12
			gs.set_item_price(it["id"], int(it["recommended_price"] * (1.0 if day < 4 else 1.25)))
		var regulars0 := gs.regular_count()
		watch.world = main.world
		gs.open_business_day()
		var guard := 0
		while gs.is_open and guard < 3000:
			guard += 1
			if gs.consult_ready:
				gs.trigger_consult()
				if day == 1:
					await _shot("1_promise")
				gs.resolve_consult("take_reservation" if day == 1 else "recommend_hidden")
				main.dialogue_box.visible = false
			for n in main.world.ysort_layer.get_children():
				if n is ShopperNpc and n.speech != null and n.speech_left < 2.2:
					var line: String = n.speech.get_child(0).text
					if day > 1 and line == str(n.event_data.get("hello", "")):
						await _once("2_greeting")
					elif n.event_data.get("promised", false):
						await _once("3_promise_kept")
					elif line.begins_with("이 집"):
						await _once("4_vouch")
					elif line.contains("좋다고 해서"):
						await _once("5_rumor")
			if main.world.camera.zoom.x > 2.95:
				await _once("6_regular")
			await _wait(0.05)
		var r: Dictionary = gs.data["receipts"][-1]
		print("DAY %d regulars %d -> %d  sold %d  net %d  %s" % [day, regulars0, gs.regular_count(), r["sold_count"], r["net_profit"], r["news"]])
		if day == 2:
			kept = gs.data["citizens"].any(func(c): return c.get("promise", {}).get("kept", false))
			await _wait(0.4)
			await _shot("7_receipt")
		main.receipt_overlay.visible = false
		gs.modal_paused = false
		await _wait(1.0)
		_check(main.world.camera.zoom == Vector2(2, 2), "camera is back to normal")
	_check(kept, "the promised customer came and bought")
	_check(gs.regular_count() > 2, "%d regulars" % gs.regular_count())
	_check(gs.data["citizens"].any(func(c): return c.has("memory")), "customers remember")
	for s in ["2_greeting", "3_promise_kept", "6_regular"]:
		_check(seen.has(s), "seen on screen: %s" % s)
	print("seen: ", seen.keys())
	main.office_pc.open_modal("people")
	await _shot("8_notes")
	# Memories survive leaving the game
	var before := str(gs.data["citizens"].map(func(c): return [c["shop_trust"], c.get("memory", {}).get("mood", "")]))
	gs.save_game()
	gs.load_game()
	_check(str(gs.data["citizens"].map(func(c): return [c["shop_trust"], c.get("memory", {}).get("mood", "")])) == before, "memories survive reopening")
	print(watch.report())
	_check(watch.in_wall.is_empty() and watch.jumps.is_empty(), "everybody comes through the door, step by step")
	print("PLAY_PEOPLE_RESULT failures=%d" % failures)
	get_tree().quit(failures)


func _once(nm: String) -> void:
	if not seen.has(nm):
		seen[nm] = true
		await _shot(nm)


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
