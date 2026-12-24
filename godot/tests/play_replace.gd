extends Node
## A new shop never wipes the saved one without asking. Real clicks on the real menus.
## Run: godot --path . --fixed-fps 60 res://tests/play_replace.tscn -- --out=<dir>   (use a separate APPDATA: it deletes the save)

var main: Node
var out := ""
var failures := 0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GameState.SAVE_PATH))
	main = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	add_child(main)
	await _wait(0.3)
	var title: TitleScreen = main.title_screen
	await _click("새 가게 열기")
	await _click("치킨 전문점")
	await _click("계약 날인")
	_check(not title.visible and GameState.has_save(), "without a save the first shop opens at once")
	GameState.data["shop_name"] = "지킬 가게"
	GameState.data["cash"] = 1234567
	GameState.save_game()
	var kept := _saved()
	title.show_title()
	await _wait(0.2)
	await _click("새 가게 열기")
	await _click("계약 날인")
	_check(title.replace_layer.visible and "지킬 가게" in title.replace_lbl.text, "it asks and names the shop: %s" % title.replace_lbl.text)
	_check(_saved() == kept, "nothing is written before the answer")
	await _shot("1_ask")
	await _click("돌아가기")
	_check(title.deed_layer.visible and not title.replace_layer.visible and _saved() == kept, "back to the contract, save untouched")
	await _click("계약 날인")
	await _click("하던 가게 이어하기")
	_check(not title.visible and GameState.data["shop_name"] == "지킬 가게" and int(GameState.data["cash"]) == 1234567, "the old shop goes on")
	title.show_title()
	await _wait(0.2)
	await _click("새 가게 열기")
	await _click("계약 날인")
	await _click("지우고 새 가게 열기")
	_check(not title.visible and GameState.data["shop_name"] != "지킬 가게" and _saved() != kept, "only then the new shop takes its place")
	print("PLAY_REPLACE_RESULT failures=%d" % failures)
	get_tree().quit(failures)


func _saved() -> String:
	return FileAccess.get_file_as_string(GameState.SAVE_PATH)


func _find(n: Node, text: String) -> Button:
	if n is Button and n.is_visible_in_tree() and not n.disabled and text in n.text:
		return n
	for c in n.get_children():
		var r := _find(c, text)
		if r:
			return r
	return null


func _click(text: String) -> void:
	var b := _find(main, text)
	_check(b != null, "button '%s'" % text)
	if b == null:
		return
	var at := b.get_global_transform_with_canvas() * (b.size * 0.5)
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.position = at
		e.global_position = at
		e.pressed = down
		get_viewport().push_input(e, true)
		await _wait(0.05)
	await _wait(0.3)


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout


func _check(ok: bool, what: String) -> void:
	failures += 0 if ok else 1
	print("%s: %s" % ["PASS" if ok else "FAIL", what])


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join(shot_name + ".png"))
