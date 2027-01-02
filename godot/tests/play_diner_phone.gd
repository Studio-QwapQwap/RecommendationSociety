extends "res://tests/play_phone.gd"
## Plays the first two days of a chicken shop (or with --cafe a café, with --bakery a bakery) on a phone-sized screen with finger taps only.
## Run: godot --path . --fixed-fps 60 --resolution 390x844 res://tests/play_diner_phone.tscn -- --out=<dir>
## (use a separate APPDATA: it overwrites the save)


var off_screen := 0
var cafe := "--cafe" in OS.get_cmdline_user_args()
var bakery := "--bakery" in OS.get_cmdline_user_args()
var pizza := "--pizza" in OS.get_cmdline_user_args()
var burger := "--burger" in OS.get_cmdline_user_args()
var gym := "--gym" in OS.get_cmdline_user_args()
var hair := "--hair" in OS.get_cmdline_user_args()
var tteok := "--tteok" in OS.get_cmdline_user_args()
var chain := "--chain" in OS.get_cmdline_user_args()


func _init() -> void:
	limit = 1000.0


func _play() -> void:
	var gs := GameState
	_check(UiStyle.compact, "phone layout is on (%s)" % UiStyle.screen())
	await _press("새 가게 열기")
	await _press(gs.SECTORS["gym" if gym else "hair" if hair else "tteok" if tteok else "burger" if burger else "pizza" if pizza else "bakery" if bakery else ("coffee" if cafe else "chicken")]["name_ko"])
	if chain:
		await _press("프랜차이즈 가맹")
		await _shot("00_chains")
		await _press(" · 3위")
	await _shot("01_deed")
	await _press("계약 날인")
	if main.title_screen.replace_layer.visible:
		await _shot("02_replace")
		await _press("지우고 새 가게 열기")
	await _wait(0.4)
	_check(Diner.on() and Diner.here == (Gym if gym else Hair if hair else Tteok if tteok else Burger if burger else Pizza if pizza else Bakery if bakery else (Cafe if cafe else Diner)), "the shop opened")
	await _shot("02_shop")
	if Diner.here.setup_step() != "":
		await _set_up()
	for day in [1, 2]:
		await _day(day)


## Every box where it glows, the meal for the neighbour, the order PC.
func _set_up() -> void:
	var n := 0
	while Diner.here.setup_step() == "put" and n < 14:
		n += 1
		await _shot("03_box%d" % n)
		_check(not main.guide_panel.get_global_rect().intersects(main.btn_put.get_global_rect()), "the words do not cover the button")
		await _press("여기에 놓기")
		await _wait(0.3)
		if Diner.here.practice:
			await _serve_until_closed()
	_check(Diner.here.setup_step() == "pc", "every box is unpacked with a finger")
	await _wait(0.4)
	await _shot("04_pc")
	await _press("발주 PC 켜기")
	await _until(func(): return main.office_pc.visible)
	await _press("전원 끄기")
	await _wait(0.4)
	_check(Diner.here.setup_step() == "door", "only the door is left")
	await _shot("05_door")


func _serve_until_closed() -> void:
	var gs := GameState
	var guard := 0
	while gs.is_open and guard < 4000:
		guard += 1
		await _wait(0.1)
		if main.dialogue_box.visible:
			await _once("08_suggest")
			await _wait(0.2) # the choices change size after a refusal
			await _press("」 권하기" if _find("」 권하기") != null else "솔직하게")
			continue
		if main.pie_picker.visible:
			var pick: PiePicker = main.pie_picker
			var n: int = pick.team["people"].size()
			await _wait(0.1)
			await _once("08_pie%d" % n)
			if not Rect2(Vector2.ZERO, UiStyle.screen()).grow(1.0).encloses(pick.frame.get_global_rect()):
				_check(false, "the pizza window fits: %s" % pick.frame.get_global_rect())
			await _press("반반")
			for d in Pizza.on_offer().filter(func(d): return d["dough"] == Pizza.on_offer()[0]["dough"]).slice(0, 2):
				await _press(d["name_ko"])
			await _once("08_pie%d_half" % n)
			if pick.ok_btn.disabled:
				await _press("통판")
			await _press("이렇게 구울게요")
			continue
		if main.stack_picker.visible:
			var pick: StackPicker = main.stack_picker
			await _wait(0.1)
			await _once("08_stack")
			if not Rect2(Vector2.ZERO, UiStyle.screen()).grow(1.0).encloses(pick.frame.get_global_rect()):
				_check(false, "the stacking window fits: %s" % pick.frame.get_global_rect())
			var n := 0
			while pick.visible and pick.next_layer() != "" and n < 14:
				n += 1
				await _press(pick._short(pick.next_layer()))
			if pick.visible and pick._want()["aside"]:
				await _press("소스 따로")
			await _once("08_stack_done")
			if pick.visible:
				await _press("뚜껑 덮기")
			continue
		if main.gym_picker.visible:
			await _wait(0.1)
			await _once("08_talk")
			if not _whole(main.gym_picker.body):
				_check(false, "the talk fits: %s" % main.gym_picker.body.get_global_rect())
			await _press("일주일 회원권")
			continue
		if main.spotter.visible:
			await _once("08_spot")
			if not _whole(main.spotter.frame):
				_check(false, "the beats fit: %s" % main.spotter.frame.get_global_rect())
			if main.spotter.on_beat():
				await _tap(main.spotter.btn.get_global_rect().get_center())
			continue
		if main.hair_picker.visible:
			await _wait(0.1)
			await _once("08_talk")
			await _press("길이는요?")
			await _press("싫은 게")
			await _wait(0.1)
			await _once("08_talk2")
			if not _whole(main.hair_picker.body):
				_check(false, "the talk fits: %s" % main.hair_picker.body.get_global_rect())
			await _press("이렇게 할게요")
			continue
		if main.pan_picker.visible or main.stick_counter.visible:
			var pick: Control = main.pan_picker if main.pan_picker.visible else main.stick_counter
			await _wait(0.1)
			await _once("08_pan" if pick == main.pan_picker else "08_sticks")
			if not Rect2(Vector2.ZERO, UiStyle.screen()).grow(1.0).encloses(pick.frame.get_global_rect()):
				_check(false, "the window fits: %s" % pick.frame.get_global_rect())
			if pick == main.stick_counter:
				await _press("%d개" % int(Tteok._team(pick.team_id)["sticks"]))
			else:
				var want: Array = pick.choices.filter(func(c): return c[2])
				var many: Array = pick.frame.find_children("*", "Button", true, false).filter(func(b): return b.text.contains("인분") and not b.disabled)
				if want.is_empty():
					await _press("나중에")
				else:
					await _tap(many[0].get_global_rect().get_center())
			await _wait(0.1)
			continue
		if main.guide_panel.visible:
			var step: Dictionary = main.world.guide_step()
			if step.get("id", "") != "":
				await _once("1_%s" % step["id"])
			var inside := Rect2(Vector2.ZERO, UiStyle.screen()).grow(1.0).encloses(main.guide_panel.get_global_rect())
			off_screen = 0 if inside else off_screen + 1
			if off_screen == 3: # for one frame it still has the size of the words before
				_check(false, "the kitchen steps fit on the screen: %s %s" % [main.guide_panel.get_global_rect(), main.guide_lbl.text])
		if not Diner.here.me["work"].is_empty() or main.world.player.has_move_target:
			continue
		for b in main.quick_actions_v.get_children():
			if b is Button and not b.is_queued_for_deletion() and b.is_visible_in_tree():
				var r: Rect2 = b.get_global_rect()
				if r.size.y < 40.0 or not Rect2(Vector2.ZERO, UiStyle.screen()).grow(1.0).encloses(r):
					_check(false, "'%s' suits a finger: %s" % [b.text, r])
				await _tap(r.get_center())
				break


func _day(day: int) -> void:
	var gs := GameState
	await _press("영업 시작")
	if hair:
		await _until(func(): return main.booking_board.visible)
		await _wait(0.2)
		await _shot("07_board%d" % day)
		var lanes: Control = main.booking_board.lanes
		var c: Dictionary = main.booking_board.picked
		await _tap(lanes.get_global_rect().position + Vector2(main.booking_board.edge + (int(c["from"]) + 0.5) * main.booking_board.cell, BookingBoard.HEAD + main.booking_board.tall * 0.5))
		_check(int(c["slot"]) == int(c["from"]), "a call is put on the board with a finger")
		await _press("추천대로 넣기")
		await _shot("07_board%d_full" % day)
		_check(_whole(main.booking_board.cards.get_parent()), "the board fits: %s" % main.booking_board.cards.get_parent().get_global_rect())
		await _press("이대로 문 열기")
	await _until(func(): return gs.is_open)
	await _serve_until_closed()
	await _wait(0.9)
	var last: Dictionary = gs.data["receipts"][-1] if not gs.data["receipts"].is_empty() else {}
	_check(not gs.is_open and main.receipt_overlay.visible, "day %d ended with a receipt: %s teams, %s ate, score %s, net %s" % [day, last.get("visitors"), last.get("sold_count"), last.get("mean_score"), last.get("net_profit")])
	_check(int(last.get("sold_count", 0)) >= 5, "enough guests ate")
	await _shot("2%d_receipt" % day)
	await _press("본사 소식 보기" if chain else ("내일 반죽 정하기" if bakery else "수건과 음료 주문하기" if gym else "약과 수건 주문하기" if hair else "재료 주문하기"))
	await _wait(0.3)
	_check(main.office_pc.visible, "the order for tomorrow opens")
	await _shot("3%d_order" % day)
	if chain:
		await _press("넉넉히")
		_check(int(Diner.hq()["load"]) == 2, "the lorry can be asked for more")
		await _tap(main.office_pc.tab_buttons["food"].get_global_rect().get_center())
		_check(main.office_pc.active_tab == "food", "the ingredients tab opens")
		await _shot("4%d_food" % day)
	elif bakery:
		var minus := _find(" - ")
		_check(minus != null and minus.get_global_rect().size.y >= 40.0, "a tray fewer suits a finger")
		await _press(" - ")
		await _shot("4%d_dough" % day)
		await _press("재료 사서 반죽하기" if _find("재료 사서 반죽하기") != null else "이대로 반죽하기")
	else:
		await _press("담은 물건 사기" if gym and _find("담은 물건 사기") != null else "담은 약 사기" if hair and _find("담은 약 사기") != null else "담은 재료 사기" if _find("담은 재료 사기") != null else "추천만큼 담기")
	if main.office_pc.visible:
		await _press("전원 끄기")
	await _wait(0.3)
	_check(not main.office_pc.visible, "the order closes")


func _whole(c: Control) -> bool:
	return Rect2(Vector2.ZERO, UiStyle.screen()).grow(1.0).encloses(c.get_global_rect())
