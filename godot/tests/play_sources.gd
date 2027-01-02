extends Node
## Opens the window with the AIs' real answers on every corner and lets the game take a newer week from a local page.
## -- --out=<folder> [--site=http://127.0.0.1:8793/data/], a copy of res://data with one more week in every genrank_*.json

var main: Node
var fails := 0


func _ready() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	add_child(main)
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print("%s: %s" % ["PASS" if ok else "FAIL", what])
	fails += 0 if ok else 1


func _arg(key: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % key):
			return a.trim_prefix("--%s=" % key)
	return ""


func _shot(id: String) -> void:
	for i in range(4):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_arg("out") + "/%s.png" % id)


func _run() -> void:
	var gen := get_node("/root/GenRankData")
	var gs := get_node("/root/GameState")
	await get_tree().create_timer(0.5).timeout
	await _shot("1_title")
	var sheet = main.source_sheet
	sheet.open()
	await _shot("2_sheet")
	var words := 0
	var packed: String = gen.latest_week()
	var had: int = gen.measured()["weeks"].size() # weeks inside the game before the page is asked
	for c in range(gen.names()["corners"].size()):
		sheet.corner = c
		for q in range(gen.names()["corners"][c]["questions"].size()):
			sheet.question = q
			sheet.refresh()
			words += sheet.list.get_child_count()
	_check(words == 47 * 6, "every question shows six AIs")
	await _shot("3_sheet_last")
	sheet.close()
	main.title_screen.open_deed_for("pizza")
	await _shot("4_deed")
	_check(main.title_screen.selected_sector_id == "pizza", "a link opens the contract for its shop")
	main.title_screen.open_deed_for("supermarket_daiso")
	_check(main.title_screen.selected_sector_id == "pizza", "an unfinished shop cannot be linked to")
	if _arg("site") != "":
		for sector in ["electronics", "coffee", "chicken"]:
			main._use_world(sector)
			gs.start_new_shop(sector, "주차 시험", "independent", false)
			var before: Dictionary = gs.data["snapshot"].duplicate(true)
			var week: String = gs.data["active_edition_week"]
			var items := JSON.stringify(gs.data["items"])
			if sector == "electronics":
				await gen.look_for_new_weeks("http://127.0.0.1:1/")
				_check(gen.late and gen.latest_week() == packed, "without the page the packed weeks stay")
				await _shot("5_late")
				gen.late = false
				await gen.look_for_new_weeks(_arg("site"))
				_check(not gen.late and gen.latest_week() > packed, "a newer week is taken")
			var after: Array = gs.data["snapshot"]["history_weeks"]
			_check(after.size() == had + 1 and JSON.stringify(after.slice(0, had)) == JSON.stringify(before["history_weeks"].slice(0, had)), "%s: the earlier weeks are the same" % sector)
			_check(gs.data["active_edition_week"] == week and JSON.stringify(gs.data["items"]) == items, "%s: today is the same" % sector)
			# a save from before the new week
			gs.data["snapshot"]["history_weeks"] = after.slice(0, had)
			gs.save_game()
			gs.load_game()
			_check(gs.data["snapshot"]["history_weeks"].size() == had + 1 and gs.data["active_edition_week"] == week, "%s: an older save gets the week too" % sector)
	print("PLAY_SOURCES_RESULT failures=%d" % fails)
	get_tree().quit(fails)
