extends Node
## Plays a first day in the chicken shop to be filmed and prints when each scene starts. scripts/cut-film.py cuts it.
## godot --path . --fixed-fps 60 --write-movie <file.avi> res://tests/film.tscn -- [--seed=17]
## (use a separate APPDATA: it overwrites the save)

const OURS := "시장통 닭강정"

var main: Node
var frames := 0
var idle := 0.0
var hold := 0.0


func _ready() -> void:
	seed(17) # its first guest asks for a taste that is not on the board
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			seed(int(a.trim_prefix("--seed=")))
	main = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	add_child(main)
	_film.call_deferred()


func _process(_d: float) -> void:
	frames += 1


func _mark(what: String) -> void:
	print("MARK %d %s" % [frames, what])


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


## Our own dish first, whatever they say to it.
func _offer_ours() -> void:
	var team: Dictionary = Diner.here.teams.filter(func(x): return x["phase"] == "choose")[0]
	var left: Array = Diner.here.on_offer().filter(func(d): return not team.get("offered", []).has(d["id"]))
	var at := left.find_custom(func(d): return d["name_ko"] == OURS)
	main.dialogue_box.suggest_keys.values()[maxi(at, 0)].call()


func _film() -> void:
	await _wait(0.2)
	main.title_screen.start_new_shop_requested.emit("chicken", "쾁쾁 치킨", "independent", false)
	await _wait(0.2)
	Diner.here.skip_setup()
	Diner.here.book["alcohol"]["on"] = false # a film anybody can watch
	await _wait(4.0)
	_mark("lab")
	var pc = main.office_pc
	pc.open_modal("lab")
	await _wait(1.0)
	Diner.here.kept()["pantry"]["coat_crispy"] = [[1, 10]]
	for step in [{"coat": "crispy"}, {"sauce": "spicy"}, {"topping": "ricecake"}]:
		pc.trial = pc.trial.merged(step, true)
		SoundFx.play_click()
		pc.refresh()
		await _wait(0.9)
	pc.tasters = Diner.here.try_out(pc.trial)
	pc.refresh()
	_mark("found")
	await _wait(2.5)
	for i in range(50): # down to the book of special dishes
		pc.scroll.scroll_vertical += 14
		await get_tree().process_frame
	await _wait(1.8)
	Diner.here.put_on_menu(pc.trial, OURS, "")
	pc.close_modal()
	await _wait(0.4)
	_mark("door")
	main.world.walk_and_do("door")
	while not GameState.is_open:
		await _wait(0.1)
	_mark("open")
	var t := 0.0
	var phases := {}
	while GameState.is_open and t < 150.0 and not phases.values().has("leave"):
		await _wait(0.1)
		t += 0.1
		for team in Diner.here.teams:
			if phases.get(team["id"], "") != team["phase"]:
				phases[team["id"]] = team["phase"]
				_mark("%s %s %s" % [team["id"], team["phase"], team.get("words", "")])
		if main.dialogue_box.visible:
			if hold == 0.0:
				_mark("ask")
			hold += 0.1
			if hold > 5.0:
				hold = 0.0
				_mark("answer")
				_offer_ours()
			continue
		if Diner.here.me["work"].is_empty() and not main.world.player.has_move_target:
			idle += 0.1
			var jobs: Array = main.world.actions()
			if idle >= 0.2 and not jobs.is_empty():
				idle = 0.0
				_mark("job %s" % jobs[0]["label"])
				main.world.do_task(jobs[0])
	Engine.time_scale = 10.0
	Diner.here.last_call()
	while GameState.is_open:
		await _wait(0.1)
		if main.dialogue_box.visible:
			main.dialogue_box.suggest_keys.values()[0].call()
		elif Diner.here.me["work"].is_empty() and not main.world.player.has_move_target and not main.world.actions().is_empty():
			main.world.do_task(main.world.actions()[0])
	Engine.time_scale = 1.0
	await _wait(0.2)
	_mark("receipt")
	await _wait(2.0)
	main.source_sheet.open("chicken", main.receipt_week)
	_mark("sources")
	await _wait(6.0)
	_mark("end")
	get_tree().quit()
