extends Node
## Looks at the little scenes around opening time: the delivery van, the box going to the fridge, lights on, the sign turning.
## Run: godot --path . --fixed-fps 60 res://tests/play_scenes.tscn -- --out=<dir> [--cafe] [--chain]   (use a separate APPDATA)

var main: Node
var out := ""
var failures := 0
var watch := preload("res://tests/walk_watch.gd").new()


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
	var cafe := args.has("--cafe")
	main = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	add_child(main)
	await _wait(0.3)
	seed(5)
	main.title_screen.start_new_shop_requested.emit("coffee" if cafe else "chicken", "쾁쾁 가게", "independent" if not args.has("--chain") else "franchise:%s:77" % Diner.chains(77, false)[0]["id"], false)
	await _wait(0.3)
	var shop: Eatery = Diner.here
	shop.skip_setup()
	add_child(watch)
	watch.world = main.world
	await _wait(1.0)
	var basket: Dictionary = shop.advised()
	if shop.basket_cost(basket) <= 0:
		basket = {shop.book["ingredients"][0]["id"]: 1}
	main.office_pc.open_modal("food")
	_check(shop.buy(basket), "something is ordered")
	_check(_courier() == null, "nobody comes while the screen is still open")
	main.office_pc.close_modal()
	var came := false
	var i := 0
	while i < 40 and (i < 3 or _courier() != null):
		came = came or _courier() != null
		await _shot("a%02d" % i)
		await _wait(0.5)
		i += 1
	_check(came and _courier() == null, "the courier came and went (%.1f s)" % (i * 0.5))
	_check(shop.arriving.is_empty(), "nothing is brought twice")
	await _wait(2.5)
	_check(main.world.door_status_lbl.text == "준비 중" and main.world.room_dark[0].color.a > 0.1, "dim and not open yet")
	GameState.open_business_day()
	for n in range(12):
		await _shot("b%02d" % n)
		await _wait(0.12)
	_check(main.world.door_status_lbl.text == "영업 중" and main.world.room_dark[2].color.a == 0.0, "lights on, sign turned")
	print(watch.report())
	_check(watch.in_wall.is_empty() and watch.jumps.is_empty(), "everybody comes through the door, step by step")
	print("PLAY_SCENES_RESULT failures=%d" % failures)
	get_tree().quit(failures)


func _courier() -> Node:
	for ch in main.world.ysort_layer.get_children():
		if ch is Courier and not ch.is_queued_for_deletion():
			return ch
	return null


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout


func _check(ok: bool, what: String) -> void:
	failures += 0 if ok else 1
	print("%s: %s" % ["PASS" if ok else "FAIL", what])


func _shot(shot_name: String) -> void:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join(shot_name + ".png"))
