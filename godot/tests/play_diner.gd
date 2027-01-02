extends Node
## Plays the chicken shop (or with --cafe the café) for real: walks to every job on screen, day after day, saves and reopens halfway.
## Run: godot --path . --fixed-fps 60 res://tests/play_diner.tscn -- --out=<dir> [--days=3] [--react=0.4] [--cook] [--new] [--seed=5] [--cafe] [--bakery] [--stop=order]
## --new: somebody who has never played: slow, and takes any of the jobs on offer, not the most pressing one
## (use a separate APPDATA: it overwrites the save)

var main: Node
var out := ""
var days := 3
var react := 0.4 # seconds a person needs to see the next job and press it
var with_cook := false
var setup := false
var cafe := false
var bakery := false
var pizza := false
var burger := false
var tteok := false
var hair := false
var gym := false
var chain := "" # signs with the chain on this place of the list
var grow := false # spends on a second machine, a table and new drinks when there is money for it
var beginner := false
var start_seed := 5
var failures := 0
var reload := false
var reloads := 0
var reload_every := 70
var watch := preload("res://tests/walk_watch.gd").new()
var seen := {}


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
		elif a.begins_with("--days="):
			days = int(a.trim_prefix("--days="))
		elif a.begins_with("--react="):
			react = float(a.trim_prefix("--react="))
		elif a == "--new":
			beginner = true
		elif a.begins_with("--seed="):
			start_seed = int(a.trim_prefix("--seed="))
		elif a == "--grow":
			grow = true
		elif a.begins_with("--chain="):
			chain = a.trim_prefix("--chain=")
		elif a == "--reload": # the page is loaded again many times a day
			reload = true
		elif a.begins_with("--every="):
			reload_every = int(a.trim_prefix("--every="))
		elif a == "--setup":
			setup = true
		elif a == "--bakery":
			bakery = true
		elif a == "--burger":
			burger = true
		elif a == "--gym":
			gym = true
		elif a == "--hair":
			hair = true
		elif a == "--tteok":
			tteok = true
		elif a == "--pizza":
			pizza = true
		elif a == "--cafe":
			cafe = true
		elif a == "--cook":
			with_cook = true
	main = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	add_child(main)
	await _wait(0.3)
	var gs := GameState
	seed(start_seed)
	main.title_screen.start_new_shop_requested.emit("gym" if gym else "hair" if hair else "tteok" if tteok else "burger" if burger else "pizza" if pizza else ("bakery" if bakery else ("coffee" if cafe else "chicken")), "쾁쾁 헬스장" if gym else "쾁쾁 미용실" if hair else "쾁쾁 분식" if tteok else "쾁쾁 버거" if burger else "쾁쾁 피자" if pizza else "쾁쾁 빵집" if bakery else ("쾁쾁 커피" if cafe else "쾁쾁 치킨"), "independent" if chain == "" else "franchise:%s:77" % Diner.chains(77, false)[int(chain) - 1]["id"], false)
	if "--newest" in OS.get_cmdline_user_args(): # as from the street's news on the front page
		gs.begin_in_newest_week()
	await _wait(0.3)
	if setup:
		await _set_up()
	Diner.here.skip_setup()
	add_child(watch)
	watch.world = main.world
	_check(main.world is GymWorld if gym else main.world is HairWorld if hair else main.world is TteokWorld if tteok else main.world is BurgerWorld if burger else main.world is PizzaWorld if pizza else main.world is BakeryWorld if bakery else (main.world is CafeWorld if cafe else main.world is DinerWorld), "the restaurant has its own floor")
	await _shot("00_morning")
	for tab in ["hq", "dough", "food", "menu", "lab", "market", "people", "staff", "decor"]:
		main.office_pc.open_modal(tab)
		await _shot("0_" + tab)
	if not beginner and chain == "":
		await _new_dish()
	main.office_pc.close_modal()
	await _wait(0.2)
	if with_cook:
		gs.hire_staff(Diner.here.role)
	for day in range(1, days + 1):
		await _day(day)
	# the till at closing time: what was paid since then is food for tomorrow
	_check(int(gs.data["receipts"][-1]["ending_cash"]) > (300000 if grow or chain != "" else 1000000) - (150000 if with_cook else 0), "the shop makes money")
	print(watch.report())
	_check(reload or watch.in_wall.is_empty() and watch.jumps.is_empty(), "everybody comes through the door, step by step")
	print("reloads %d" % reloads)
	print("PLAY_DINER_RESULT failures=%d seen=%s" % [failures, seen.keys()])
	get_tree().quit(failures)


## Unpacks the boxes on the glowing spots, cooks for the neighbour and looks at the order PC.
func _set_up() -> void:
	var gs := GameState
	var cash := int(gs.data["cash"])
	var stock := str(Diner.here.kept()["pantry"])
	_check(Diner.here.setup_step() == "put" and gs.build_mode == "place", "the fridge is in hand")
	await _shot("s0_first")
	gs.open_business_day()
	_check(not gs.is_open, "the door stays shut while there are boxes")
	var n := 0
	var before: int = Diner.here.book["setup"]["put"].size()
	while Diner.here.setup_step() == "put" and n < 14:
		var at: Vector2i = main.build_overlay.good
		_check(at.x >= 0 and gs.handle_floor_tile_click(at.x, at.y), "box %d goes on the glowing spot" % n)
		n += 1
		await _wait(0.2)
		await _shot("s1_box%d" % n)
		if Diner.here.practice:
			_check(n == before and gs.is_open, "the neighbour comes once there is a place for a guest")
			gs.save_game()
			var guard := 0
			while gs.is_open and guard < 3000:
				guard += 1
				await _wait(0.1)
				if main.pie_picker.visible:
					await _shot("s2_pie")
					main.pie_picker._on_tip()
					await _shot("s2_pie2")
					main.pie_picker._on_ok()
				if main.stack_picker.visible:
					await _stack("s2_")
				await _tteok("s2_")
				await _hair("s2_")
				await _gym("s2_")
				if main.guide_panel.visible:
					await _once("s2_" + str(main.world.guide_step().get("id", "")))
				if Diner.here.me["work"].is_empty() and not main.world.player.has_move_target:
					var jobs: Array = main.world.actions()
					if not jobs.is_empty():
						main.world.do_task(jobs[0])
			_check((burger or tteok or hair or gym or gs.data["layout"]["objects"].size() < 9) and Diner.here.kept()["setup"]["practiced"], "the practice meal ends by itself")
			_check(int(gs.data["cash"]) == cash and str(Diner.here.kept()["pantry"]) == stock and gs.find_citizen("cit-next-door").is_empty(), "practice costs and earns nothing")
			await _shot("s3_after")
	_check(Diner.here.setup_step() == "pc", "the order PC is next")
	_check(gs.data["layout"]["objects"].size() == Diner.here._first_pieces().size() + int(chain != ""), "everything is unpacked")
	await _wait(0.4)
	await _shot("s4_pc")
	main.title_screen.continue_shop_requested.emit()
	await _wait(0.3)
	_check(Diner.here.setup_step() == "pc", "a saved game goes on at the same step")
	main.world.walk_and_do("pc")
	var guard := 0
	while not main.office_pc.visible and guard < 100:
		guard += 1
		await _wait(0.1)
	main.office_pc.close_modal()
	await _wait(0.3)
	_check(Diner.here.setup_step() == "door", "the door is last")
	await _shot("s5_door")


func _new_dish() -> void:
	main.office_pc.open_modal("lab")
	if bakery:
		var like := {"dough": "butter", "filling": "redbean"}
		Bakery.buy({"dough_butter": 1, "redbean": 1})
		main.office_pc.tasters = Bakery.try_out(like)
		main.office_pc.refresh()
		_check(main.office_pc.tasters.size() == 3, "three people taste the new bread")
		await _shot("0_lab2")
		_check(Bakery.put_on_menu(like, "앙버터빵", ""), "a new bread takes the empty line")
		return
	if burger:
		var like := {"bun": "sesame", "patty": "beef", "sauce": "chili", "topping": "cheese"}
		var had: int = Burger.warm("patty_beef") + Burger.left("patty_beef")
		main.office_pc.trial = like
		main.office_pc.tasters = Burger.try_out(like)
		main.office_pc.refresh()
		_check(main.office_pc.tasters.size() == 3 and Burger.left("patty_beef") == had - 1, "three people taste a new burger")
		await _shot("0_lab2")
		_check(Burger.put_on_menu(like, "매콤 치즈버거", ""), "a new burger takes the empty line")
		return
	if gym:
		var like := {"warm": "mat", "main": "pull", "finish": "stretch"}
		main.office_pc.trial = like
		main.office_pc.tasters = Gym.try_out(like)
		main.office_pc.refresh()
		_check(main.office_pc.tasters.size() == 3, "three people try a new course")
		await _shot("0_lab2")
		_check(Gym.put_on_menu(like, "등 펴는 날", ""), "a new course goes on the board")
		return
	if hair:
		var like := {"length": "bob", "wave": "cwave", "color": "ash"}
		var had: int = Hair.left("dye_ash")
		main.office_pc.trial = like
		main.office_pc.tasters = Hair.try_out(like)
		main.office_pc.refresh()
		_check(main.office_pc.tasters.size() == 3 and Hair.left("dye_ash") == had - 1, "three people look at a new head of hair")
		await _shot("0_lab2")
		_check(Hair.put_on_menu(like, "재빛 단발", ""), "a new picture hangs on the wall")
		return
	if tteok:
		var like := {"rice": "rice", "sauce": "fire", "topping": "ramyeon"}
		var had: int = Tteok.left("tsauce_fire")
		main.office_pc.trial = like
		main.office_pc.tasters = Tteok.try_out(like)
		main.office_pc.refresh()
		_check(main.office_pc.tasters.size() == 3 and Tteok.left("tsauce_fire") == had - 1, "three people taste a new tteokbokki")
		await _shot("0_lab2")
		_check(Tteok.put_on_menu(like, "매운 라볶이", "" if Tteok.kept()["menu"].size() < Tteok.menu_room() else "soy"), "a new tteokbokki gets a line on the board")
		return
	if pizza:
		var like := {"dough": "thin", "sauce": "tomato", "topping": "mushroom"}
		var had: int = Pizza.left("sauce_tomato")
		main.office_pc.trial = like
		main.office_pc.tasters = Pizza.try_out(like)
		main.office_pc.refresh()
		_check(main.office_pc.tasters.size() == 3 and Pizza.left("sauce_tomato") == had - 4, "three people taste a whole new pizza")
		await _shot("0_lab2")
		_check(Pizza.put_on_menu(like, "버섯 듬뿍 피자", ""), "a new pizza takes the empty line")
		return
	if cafe:
		main.office_pc.tasters = Cafe.try_out({"base": "espresso", "milk": "none", "flavor": "citrus"})
		main.office_pc.refresh()
		_check(main.office_pc.tasters.size() == 3, "three people taste the new drink")
		await _shot("0_lab2")
		_check(Cafe.put_on_menu({"base": "espresso", "milk": "none", "flavor": "citrus"}, "유자 커피", ""), "a new drink takes the empty line")
		return
	Diner.here.kept()["pantry"]["coat_crispy"] = [[1, 10]]
	main.office_pc.tasters = Diner.here.try_out({"coat": "crispy", "sauce": "spicy", "topping": "ricecake"})
	main.office_pc.trial = {"coat": "crispy", "sauce": "spicy", "topping": "ricecake"}
	main.office_pc.refresh()
	_check(main.office_pc.tasters.size() == 3, "three people taste the new dish")
	await _shot("0_lab2")
	_check(Diner.here.kept()["book"].has("sp-3"), "the special dish is in the book")
	_check(Diner.here.put_on_menu(main.office_pc.trial, "시장통 닭강정", ""), "a new dish goes on the menu")
	_check(not Diner.here.rename_dish("fried", " ") and not Diner.here.rename_dish("fried", "시장통 닭강정") and not Diner.here.rename_dish("fried", "치킨🍗"), "empty, taken and unprintable names are refused")
	_check(Diner.here.rename_dish("fried", "우리 첫 치킨 최고야요"), "a dish on the board gets another name")
	main.office_pc.renaming = "spicy"
	main.office_pc.open_modal("menu")
	await _shot("0_rename")


## The talk at the desk and the five beats. Somebody new takes any course and presses whenever.
func _gym(name: String) -> bool:
	if main.gym_picker.visible:
		var pick: GymPicker = main.gym_picker
		await _once(name + ("talk_maker" if pick.team["ask"].get("maker", false) else "talk_ai" if str(pick.team["ask"].get("rival", "")) != "" else "talk"))
		await _wait(react)
		var can: Array = Gym.on_offer()
		if beginner:
			pick._choose(can.pick_random()["id"])
			pick._on_pass(["week", "day", "week"].pick_random())
		else:
			can.sort_custom(func(a, b): return Gym.suits(pick.team["archetype"], a) > Gym.suits(pick.team["archetype"], b))
			pick._choose(can[0]["id"])
			pick._on_pass("lesson" if Gym.lessons_left() > 0 and randf() < 0.2 else "week")
		_check(not pick.visible, "the talk ends with a pass") if pick.visible else null
		return true
	if main.spotter.visible:
		var s: Spotter = main.spotter
		var guard := 0
		while s.visible and guard < 1200:
			guard += 1
			await get_tree().process_frame
			if (s.on_beat() and randf() < 0.4) or (beginner and randf() < 0.01):
				s.press()
				await _once(name + "spot")
			if s.done > 0.5:
				await _once(name + "spot_" + ("good" if s._good() else "bad"))
		_check(not s.visible, "the five beats come to an end") if s.visible else null
		return true
	return false


## The talk in front of the mirror, and the board of calls. Somebody new asks little and picks anything.
func _hair(name: String) -> bool:
	if main.booking_board.visible:
		await _once(name + "board")
		if beginner:
			for c in Hair.calls():
				for k in range(12):
					if Hair.book_in(c, Hair.pieces("hr_chair").pick_random()["id"], randi_range(0, 15)):
						break
		else:
			main.booking_board._on_fill()
		main.booking_board._fill()
		await _once(name + "board2")
		print("     calls %d placed %d load %s" % [Hair.calls().size(), Hair.calls().filter(func(c): return int(c["slot"]) >= 0).size(), Hair.load_on().map(func(x): return roundi(x))])
		await _wait(react)
		main.booking_board._on_open()
		return true
	if main.hair_picker.visible:
		var pick: HairPicker = main.hair_picker
		var team: Dictionary = pick.team
		await _once(name + "talk_" + str(team["job"]))
		await _wait(react)
		var may: Dictionary = Hair.choices(team)
		if beginner:
			if randf() < 0.5:
				pick._ask(HairPicker.ASK.pick_random())
			for f in may:
				pick._choose(f, may[f].pick_random())
		else: # hears two answers and guesses the rest: near the best, not always the best
			pick._ask("length")
			pick._ask("mood")
			await _once(name + "talk2_" + str(team["job"]))
			var best := -999.0
			var like := {}
			for l in may["length"]:
				for w in may["wave"]:
					for c in may["color"]:
						var n: float = Hair.fit(team, {"length": l, "wave": w, "color": c}) + randf_range(-9.0, 9.0)
						if n > best:
							best = n
							like = {"length": l, "wave": w, "color": c}
			for f in like:
				pick._choose(f, like[f])
		pick._on_ok()
		_check(not pick.visible, "the talk ends with a choice") if pick.visible else null
		return true
	return false


## The two windows of the tteokbokki shop. A beginner fills any pan with anything and miscounts now and then.
func _tteok(name: String) -> bool:
	if main.pan_picker.visible:
		var pick: PanPicker = main.pan_picker
		await _once(name + "pan")
		await _wait(react * 0.5)
		if pick.choices.is_empty():
			pick.close()
			return true
		var can: Array = range(pick.choices.size()).filter(func(i): return pick.choices[i][2])
		if can.is_empty():
			pick.close()
			return true
		var best: int = can.pick_random()
		if not beginner: # what is waited for, or else what is in no pan; much of it before school is out
			var gain := -99.0
			for i in can:
				var base: String = pick.choices[i][0]
				var late: bool = Tteok.seconds > 190.0
				var worth := 5.0 * (Tteok.needed(base) - Tteok.in_pans(base)) + (3.0 if Tteok.in_pans(base) == 0 else 0.0) + (1.0 if base == Tteok.meant(pick.pan) else 0.0) + (0.5 if (pick.choices[i][1] > 6) != late else 0.0)
				if worth > gain:
					gain = worth
					best = i
		pick._pick(best)
		_check(not pick.visible, "the pan is filled")
		return true
	if main.stick_counter.visible:
		var n := int(Tteok._team(main.stick_counter.team_id)["sticks"])
		await _once(name + "sticks%d" % n)
		await _wait(react)
		main.stick_counter._say(maxi(1, n + ([-1, 1].pick_random() if beginner and randf() < 0.3 else 0)))
		return true
	return false


## A burger in the window: as the slip says, one tap after the other. A beginner forgets something now and then.
func _stack(name: String) -> void:
	var pick: StackPicker = main.stack_picker
	var b: Dictionary = pick._burger()
	await _once(name + "stack")
	if not b["changes"].is_empty():
		await _once(name + "stack_" + str(b["changes"][0]["kind"]))
	if pick._far():
		await _once(name + "stack_far")
	if pick.heart_btn.visible and b["changes"].is_empty():
		await _once(name + "heart")
		pick._on_heart()
	var guard := 0
	while pick.visible and pick.next_layer() != "" and guard < 14:
		guard += 1
		if beginner and randf() < 0.06:
			break
		pick._put(pick.next_layer())
		await _wait(react * 0.5)
	if not pick.visible:
		return
	if pick._want()["aside"] and not (beginner and randf() < 0.2):
		pick._on_aside()
	await _once(name + "stack_done")
	await _wait(react * 0.5)
	pick._on_ok()
	if pick.visible:
		pick.close()


## What is left to the shopkeeper when somebody is hired.
func _mine(jobs: Array) -> Array:
	if not with_cook or bakery: # the baker's help packs and takes the money, the oven stays with the shopkeeper
		return jobs
	return jobs.filter(func(j): return not j["id"] in (["clear", "pay"] if gym else ["snip", "rinse", "dry", "clear"] if hair else ["take", "serve", "clear"] if tteok else ["coat", "lift", "side", "pull", "brew", "stretch", "top", "bake", "turn", "wood", "cut", "smash", "flip", "fries", "stack"]) or j["label"].contains("직접"))


func _day(day: int) -> void:
	var gs := GameState
	var world: DinerWorld = main.world
	world.walk_and_do("door")
	var guard := 0
	while not gs.is_open and guard < 100:
		guard += 1
		await _wait(0.1)
		await _hair("4_")
		await _gym("4_")
	_check(gs.is_open, "day %d opens by walking to the door" % day)
	guard = 0
	var idle := 0.0
	var still := 0.0
	var reopened := false
	while gs.is_open and guard < 5000:
		guard += 1
		if burger and guard % 150 == 0 and "--debug" in OS.get_cmdline_user_args():
			print("DBG d%d t%d paused %s stacking %s pick %s move %s jobs %s line %s open %s stock %s drawer %s menu %d" % [day, Diner.here.seconds, gs.modal_paused, Burger.stacking, main.stack_picker.visible, world.player.has_move_target, world.actions().map(func(j): return j["id"]), Burger.line().map(func(t): return [t["phase"], t.get("at_counter", false), int(t["t"])]), Burger._open_burgers().map(func(b): return [b["menu"], b["state"]]), Burger.book["ingredients"].map(func(x): return [x["id"], Burger.left(x["id"])]).filter(func(x): return x[1] > 0), Burger.drawer.size(), gs.data.get("today", {}).get("lost_to_menu", -1)])
		if guard % 1000 == 0:
			print("  .. %d s, day clock %d, me %s, cook %s" % [guard / 10, Diner.here.seconds, Diner.here.me, Diner.here.cook])
		await _wait(0.1)
		if reload and guard % reload_every == 0 and gs.is_open:
			await _load_again()
			continue
		if main.dialogue_box.visible:
			await _once("4_suggest")
			var keys: Array = main.dialogue_box.suggest_keys.keys()
			main.dialogue_box.suggest_keys[keys[0] if not beginner else keys.pick_random()].call()
			continue
		if main.pie_picker.visible:
			var pick: PiePicker = main.pie_picker
			await _once("4_pie%d" % pick.team["people"].size())
			if beginner: # no idea yet: any dish, whole or in halves
				pick._cut([1, 2].pick_random())
				for i in range(2):
					pick._put(Pizza.on_offer().pick_random()["id"])
				if pick.ok_btn.disabled:
					pick._cut(1)
					pick._put(Pizza.on_offer()[0]["id"])
			else:
				pick._on_tip()
			await _once("4_pie%d_%d" % [pick.team["people"].size(), pick.cells.size()])
			_check(not pick.ok_btn.disabled, "a pizza can be ordered: %s" % [pick.cells]) if pick.ok_btn.disabled else null
			pick._on_ok()
			if pick.visible: # nothing else to do for the test
				pick.cells = Pizza.best_split(pick.team)
				pick.refresh()
				pick._on_ok()
			continue
		if main.stack_picker.visible:
			await _stack("4_")
			continue
		if await _tteok("4_") or await _hair("4_") or await _gym("4_"):
			continue
		if gym:
			for x in Gym.teams:
				if x["phase"] == "use" and float(x["t"]) > 2.0:
					await _once("6_" + str(x["stops"][int(x["stop"])][0]))
				if Gym.wobbling(x):
					await _once("6_wobble")
			if Gym.teams.filter(func(x): return x["phase"] == "line").size() > 3:
				await _once("8_queues")
		if hair:
			var wet: Dictionary = Hair.me["work"]
			if wet.get("id", "") == "rinse" and float(wet["left"]) < float(wet["total"]) * 0.55:
				await _once("6_foam" if float(wet["left"]) > float(wet["total"]) * 0.35 else "6_foam2")
			for x in Hair.teams:
				if x["phase"] == "food":
					await _once("6_" + Hair.step_of(x))
					if Hair.step_of(x) in Hair.WORKING:
						await _once("6_%s_%s" % [Hair.step_of(x), Hair.state_of(x)])
		if tteok:
			for p in Tteok.pans.values():
				if int(p["n"]) > 0:
					await _once("6_" + Tteok.pan_state(p))
			for kind in ["tray", "cups", "broth"]:
				if Tteok.me["hands"].get("kind", "") == kind:
					await _once("7_" + kind)
			if Tteok.pupils_waiting().size() > 2:
				await _once("8_pupils")
			if Tteok.teams.any(func(x): return x["phase"] == "eat" and float(x.get("hot", 0.0)) > 0.0 and float(x["t"]) < 20.0):
				await _once("5_hot")
			if Tteok.teams.any(func(x): return x["phase"] == "eat" and x["people"].size() == 3):
				await _once("5_eat3")
		if burger:
			if Burger.grills.values().any(func(g): return g.any(func(p): return Burger.patty_state(p) == "flip")):
				await _once("6_flip")
			if Burger.grills.values().any(func(g): return g.any(func(p): return Burger.patty_state(p) == "good")):
				await _once("6_good")
			if Burger.line().size() > 2:
				await _once("8_line")
			if Burger.returned > 3:
				await _once("8_trays")
			if Burger.teams.any(func(x): return x.get("carries", false)):
				await _once("8_carry")
			if Burger.me["hands"].has("team"):
				await _once("7_tray")
			if Burger.teams.any(func(x): return x["phase"] == "eat" and x["people"].size() == 3):
				await _once("5_eat3")
		if pizza:
			if Pizza.fryers.values().any(func(f): return f.any(func(x): return x["turn"] < 0 and x["t"] > 7.0)):
				await _once("6_turn")
			if Pizza.fires.keys().any(func(k): return Pizza.low_fire(k)):
				await _once("6_low")
			if Pizza.fryers.values().any(func(f): return f.size() > 1):
				await _once("6_two")
			if Pizza.teams.any(func(x): return x["phase"] == "eat" and x["people"].size() == 4):
				await _once("5_eat4")
			if Pizza.teams.any(func(x): return x["phase"] == "pay" and x.get("at_counter", false) and x["people"].size() > 2):
				await _once("5_pay4")
		for t in Diner.here.teams:
			await _once("5_" + str(t["phase"]))
			if cafe and str(t["sign"]) != "":
				await _once("5_sign_" + str(t["sign"]))
		if cafe and Cafe.machines.values().any(func(m): return not m["cups"].is_empty() and Cafe.shot_state(m["t"]) == "good"):
			await _once("6_shot")
		if bakery:
			if Bakery.ovens.values().any(func(o): return o.has("menu") and Bakery.cook_state(o["t"]) == "good"):
				await _once("6_oven")
			if Bakery.tally["sale"] and Bakery.seconds > 245.0:
				await _once("8_sale")
			if Bakery.me["hands"].has("menu"):
				await _once("7_bread")
			if Bakery.line().size() > 1:
				await _once("8_line")
		if cafe and Cafe.plates.size() > 1:
			await _once("7_pickup")
		if not burger and not tteok and not hair and not gym and Diner.here.fryers.values().any(func(f): return f.any(func(b): return Diner.here.cook_state(b["t"]) == "good")):
			await _once("6_golden")
		if str(Diner.here.me["hands"].get("kind", "")) == "plate":
			await _once("7_plate")
		if Diner.here.inspection_on(day) and Diner.here.seconds > 90.0:
			await _once("8_inspection")
		if Diner.here.teams.size() >= 4:
			await _once("8_busy")
		if world.camera.zoom.x > 2.95:
			await _once("9_regular")
		if day == 2 and not reopened and Diner.here.seconds > 120.0 and Diner.here.me["work"].is_empty():
			reopened = true
			await _reopen()
			world = main.world
			watch.world = world
		still = 0.0 if not Diner.here.me["work"].is_empty() or _mine(world.actions()).is_empty() else still + 0.1
		if still > 15.0: # there is work and nothing gets done
			still = -9999.0
			_check(false, "the shopkeeper never stands still")
			print("STILL me %s at %s moving %s jobs %s paused %s kept %s" % [Diner.here.me, world.player.position, world.player.has_move_target, world.actions(), gs.modal_paused, Burger.stacking])
			await _shot("98_still%d" % day)
		if Diner.here.me["work"].is_empty() and not world.player.has_move_target:
			idle += 0.1
			var jobs := _mine(world.actions())
			if idle >= react and not jobs.is_empty():
				idle = 0.0
				world.do_task(jobs.pick_random() if beginner else jobs[0])
	_check(not gs.is_open, "day %d comes to an end" % day)
	if gs.is_open:
		print("STUCK ", Diner.here.teams, Diner.here.tables, Diner.here.me, Diner.here.tasks(Diner.here.me), " paused ", gs.modal_paused, " npcs ", world.ysort_layer.get_children().filter(func(n): return n is DinerGuest).map(func(n): return [n.team["id"], n.lead, n.position, n.phase, n.sitting, n.path_goal]))
		await _shot("99_stuck")
		get_tree().quit(1)
		return
	var r: Dictionary = gs.data["receipts"][-1]
	var ai: Dictionary = r["ai_report"]
	_check(int(ai["guests"]) == int(r["visitors"]) and int(ai["heard"]) == int(ai["got"]) + int(ai["swayed"]) + AiReport.lost(ai), "the report counts every guest once: %s of %s" % [ai["guests"], r["visitors"]])
	print("     REPORT ", ai, " | ", AiReport.advice(ai))
	if chain != "":
		print("HQ rank after %d %s royalty %d support %d checks %s" % [Diner.hq_rank(), Diner.hq(), r["royalty_cost"], r["support"], Diner.inspection()])
	print("DAY %d  teams %d  ate %d  score %d  line %d wait %d menu %d tossed %d  net %d  cash %d  rep %.2f  regulars %d  seconds %d  %s" % [day, r["visitors"], r["sold_count"], r["mean_score"], r["lost_to_line"], r["lost_to_wait"], r["lost_to_menu"], r["tossed"], r["net_profit"], r["ending_cash"], gs.data["reputation"], gs.regular_count(), Diner.here.seconds, r["news"]])
	if bakery:
		print("     buns %d over %d unbaked %d soldout %d missed %d bell %d bargain %d ai %d revenue %d goods %d by %s" % [r["buns"], r["over"], r["unbaked"], r["sold_out"], r["missed"], r["bell"], r["bargain"], r["ai_sales"], r["gross_revenue"], r["goods_cost"], Bakery.kept()["past"]])
	if burger:
		print("     burgers %d exact %d sides %d drinks %d ai %d revenue %d goods %d" % [r["burgers"], r["exact"], r["sides"], r["drinks"], r["ai_sales"], r["gross_revenue"], r["goods_cost"]])
	if gym:
		print("     members %d joined %d renewed %d quit %d skipped %d helped %d lessons %d drinks %s revenue %d goods %d heat %s" % [r["members"], r["joined"], r["renewed"], r["quit"], r["skipped"], r["helped"], Gym.tally["lessons"], r.get("drinks"), r["gross_revenue"], r["goods_cost"], r["heat"].keys().map(func(k): return "%s %d" % [k, r["heat"][k]])])
	if hair:
		print("     jobs %s refused %d care %s shampoo %s ai %d revenue %d goods %d" % [r.get("jobs"), r["refused_calls"], r.get("sides"), r.get("drinks"), r["ai_sales"], r["gross_revenue"], r["goods_cost"]])
	if tteok:
		print("     cups %d skewers %d missed %d left over %d sides %s drinks %s ai %d revenue %d goods %d" % [r["cups"], r["skewers"], r["missed"], r["leftover"], r.get("sides"), r.get("drinks"), r["ai_sales"], r["gross_revenue"], r["goods_cost"]])
	if cafe:
		print("     cups %d extra %d takeout %d desserts %d case/seat %d ai %d revenue %d goods %d" % [r["cups"], r["extra"], r["takeout"], r["desserts"], r["lost_to_case"] + r["lost_to_seat"], r["ai_sales"], r["gross_revenue"], r["goods_cost"]])
	await _wait(0.5)
	for q in Diner.here.real["questions"]:
		print("     NEWS ", StreetNews.lines(StreetNews.of(q["slug"])))
	await _once("91_receipt")
	if day > 1:
		await _once("91_receipt%d" % day)
	main.receipt_next_btn.pressed.emit()
	await _wait(0.2)
	if main.ending_screen.visible: # the week is over
		print("ENDING ", gs.data["ending"])
		while not main.ending_screen.card.visible:
			await _wait(0.5)
			main.ending_screen.skip = true
		await _once("94_ending")
		main.ending_screen.main_btn.pressed.emit()
		await _wait(0.3)
	_check(main.office_pc.visible and Diner.here.kept()["evening"], "the order for tomorrow comes after the receipt")
	await _once("92_order")
	if chain != "":
		await _once("92_evening%d" % day)
	if bakery: # follows the advice while there is one, then looks at what was sold
		for d in Bakery.kept()["menu"]:
			var by: Dictionary = Bakery.kept()["past"].get(d["id"], {})
			var sold := int(by.get("sold", 8))
			Bakery.set_trays(d["id"], clampi(ceili(sold / 8.0) + int(float(by.get("out", -1.0)) >= 0.0), 1, 4))
		print("     dough for tomorrow ", Bakery.kept()["dough"], " advice ", Bakery.good_trays())
		main.office_pc.refresh()
		main.office_pc.basket = Bakery.advised()
	var basket: Dictionary = main.office_pc.basket
	if Diner.here.basket_cost(basket) > 0:
		_check(Diner.here.buy(basket), "the advised order fits the purse and the fridge")
	if grow:
		_grow()
	main.office_pc.close_modal()
	await _wait(0.2)
	_check(not Diner.here.kept()["evening"], "it is morning again")
	if Diner.here.short_of_hands() and Diner.here.lent_until() == 0:
		await _find_help()


## The morning after the kitchen fell short: a button leads straight to where people are hired.
func _find_help() -> void:
	await _wait(0.5)
	await _once("95_help")
	var b: Array = main.quick_actions_v.get_children().filter(func(n): return n is Button and n.text.contains("직원 구하러"))
	_check(b.size() == 1, "a button says that a hand is missing")
	if b.is_empty():
		return
	b[0].pressed.emit()
	for i in range(60):
		await _wait(0.1)
		if main.office_pc.visible:
			break
	_check(main.office_pc.visible and main.office_pc.active_tab == "staff", "it opens the page for hiring")
	await _once("96_staff")
	var before := int(GameState.data["cash"])
	var fee := Diner.here.fee_of(Diner.here.role)
	_check(GameState.hire_staff(Diner.here.role) and int(GameState.data["cash"]) == before - fee, "the fee is what the page says")
	print("HIRED fee %d wage %d" % [fee, Diner.here.costs()["wages"]])
	with_cook = true
	if chain != "":
		main.office_pc.open_modal("hq")
		await _once("97_hq")
	main.office_pc.close_modal()
	await _wait(0.4)
	_check(not Diner.here.short_of_hands(), "the reminder is gone")


func _grow() -> void:
	var data := GameState.data
	for want in [["kit_machine", 7, 3], ["table_set", 6, 7], ["seat_outlet", 26, 3]] if cafe else ([["gy_tread", 30, 1], ["gy_mat", 21, 6], ["gy_squat", 13, 7], ["gy_dumb", 4, 1]] if gym else [["hr_chair", 30, 0], ["hr_basin", 6, 0], ["hr_heat", 23, 0]] if hair else [["kit_tteokpan", 9, 0], ["table_set", 11, 7], ["table_set", 5, 7]] if tteok else [["kit_drawer", 7, 0], ["table_set", 6, 7], ["table_set", 11, 7]]):
		var cost := int(FurnitureCatalog.find(want[0])["cost"])
		if int(data["cash"]) > cost + 350000 and not data["layout"]["objects"].any(func(o): return o["tx"] == want[1] and o["ty"] == want[2]):
			data["cash"] = int(data["cash"]) - cost
			data["layout"]["objects"].append(Diner.here._piece("more-%d" % want[1], want[0], want[1], want[2]))
			GameState.layout_changed.emit()
			print("BOUGHT ", want[0])
			break
	if not cafe:
		return
	# The drink the least pleased kind of guest would like best
	while Cafe.kept()["menu"].size() < Cafe.menu_room():
		var best := {}
		var gain := 0.0
		for b in Cafe.on_sale("bases"):
			for m in Cafe.on_sale("milks"):
				for f in Cafe.on_sale("flavors"):
					var d := {"base": b["id"], "milk": m["id"], "flavor": f["id"]}
					var more := 0.0
					for a in GameState.ARCHETYPES:
						more += maxf(0.0, Cafe.suits(a, d) - Cafe.kept()["menu"].reduce(func(top, x): return maxf(top, Cafe.suits(a, x)), 0.0))
					if more > gain:
						gain = more
						best = d
		if best.is_empty():
			break
		Cafe.put_on_menu(best, Cafe.dish_name_idea(best), "")
		print("NEW ", Cafe.dish_name_idea(best))
		Cafe.buy(Cafe.advised())


## Leaves in the middle of the day and comes back: the same guests, orders and birds.
func _reopen() -> void:
	var gs := GameState
	var now := func(): return str([Diner.here.teams.filter(func(t): return t["phase"] != "leave").map(func(t): return [t["id"], t["table"], t["menu"]]), Diner.here.coming.size(), int(Diner.here.seconds), int(gs.data["cash"])])
	var before: String = now.call()
	gs.save_game()
	main.title_screen.show_title()
	await _wait(0.2)
	main.title_screen.continue_shop_requested.emit()
	_check(now.call() == before, "a day left halfway goes on where it was\n%s\n%s" % [before, now.call()])
	await _wait(0.6)
	await _shot("93_reopened")


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _once(shot_name: String) -> void:
	if not seen.has(shot_name):
		seen[shot_name] = true
		await _shot(shot_name)


func _check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
	print("%s: %s" % ["PASS" if ok else "FAIL", what])


func _shot(shot_name: String) -> void:
	await get_tree().process_frame
	_board_is_free(shot_name)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join(shot_name + ".png"))


## What is on disk without anybody having asked for it, read back the way the title screen does.
func _load_again() -> void:
	var day: int = int(GameState.data["day"])
	var at: float = Diner.here.seconds
	var cash := int(GameState.data["cash"])
	var inside: int = Diner.here.teams.size()
	for box in [main.dialogue_box, main.pie_picker, main.stack_picker, main.pan_picker, main.stick_counter, main.hair_picker, main.booking_board, main.gym_picker, main.spotter, main.checkout_pos]:
		box.visible = false # a new page has none of them open
	main.title_screen.continue_shop_requested.emit()
	reloads += 1
	var back: float = at - Diner.here.seconds
	if not GameState.is_open or int(GameState.data["day"]) != day or back < -0.1 or back > 7.0 * GameState.sim_speed:
		_check(false, "day %d goes on where it was: open %s, %.1f s back, cash %d -> %d, teams %d -> %d" % [day, GameState.is_open, back, cash, int(GameState.data["cash"]), inside, Diner.here.teams.size()])
	await _wait(0.1)


## The real ranking stays readable: nothing of the HUD lies on the billboard.
func _board_is_free(shot_name: String) -> void:
	if main.title_screen.visible or not main.hud_container.visible:
		return
	var board: Rect2 = main.world.bg_layer.get_global_transform_with_canvas() * Rect2(207, 24, 226, 38)
	for panel in [main.guide_panel, main.build_bar, main.toast_panel]:
		if panel.is_visible_in_tree() and panel.get_global_rect().intersects(board):
			_check(false, "%s: something lies on the billboard: %s %s" % [shot_name, panel.get_global_rect(), board])
