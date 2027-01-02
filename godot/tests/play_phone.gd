extends Node
## Plays one whole day on a phone-sized screen with finger taps only (no keyboard) and checks that everything fits.
## Run: godot --path . --fixed-fps 60 --resolution 390x844 res://tests/play_phone.tscn -- --out=<dir>
## (use a separate APPDATA: it overwrites the save)

var main: Node
var out := ""
var failures := 0
var limit := 500.0
var shots := {}


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
	seed(3)
	main = load("res://scenes/Main.tscn").instantiate()
	add_child(main)
	get_tree().create_timer(limit).timeout.connect(func():
		print("PLAY_PHONE_RESULT failures=99 (time limit)")
		get_tree().quit(1))
	await _wait(0.8)
	await _play()
	print("PLAY_PHONE_RESULT failures=%d" % failures)
	get_tree().quit(1 if failures > 0 else 0)


func _play() -> void:
	var gs := GameState
	_check(UiStyle.compact, "phone layout is on (%s)" % UiStyle.screen())
	await _shot("01_title")
	await _press("새 가게 열기")
	await _shot("02_deed")
	await _press("계약 날인")
	if main.title_screen.replace_layer.visible:
		await _shot("02_replace")
		await _press("지우고 새 가게 열기")
	await _shot("03_shop")
	_check(int(gs.data.get("day", 0)) == 1, "shop started")

	# Look around with one finger, then tap the floor to walk
	var cam: Vector2 = main.world.camera.position
	await _drag(UiStyle.screen() * 0.5, UiStyle.screen() * 0.5 + Vector2(120, 0))
	_check(main.world.camera.position.x < cam.x - 20.0, "dragging looks around")
	var from: Vector2 = main.world.player.position
	await _tap(UiStyle.screen() * Vector2(0.5, 0.55))
	await _wait(1.0)
	_check(main.world.player.position.distance_to(from) > 15.0, "tapping the floor walks")

	# Order and unpack
	main.btn_pc.pressed.emit()
	await _until(func(): return main.office_pc.visible)
	await _shot("04_order")
	await _press("5개 발주")
	for t in [["가격·재고", "05_price"], ["GenRank 시장", "06_market"], ["단골 수첩", "07_people"], ["직원 채용", "08_staff"], ["인테리어", "09_decor"]]:
		await _press(t[0])
		await _shot(t[1])
	# Place something by dragging it and confirming
	var pieces: int = gs.data["layout"]["objects"].size()
	await _press("바닥에 배치")
	await _wait(0.2)
	var spot := Vector2(UiStyle.screen().x * 0.4, UiStyle.screen().y * 0.62)
	await _drag(UiStyle.screen() * Vector2(0.6, 0.7), spot)
	await _shot("10_build")
	for i in range(6): # move on if the place is taken
		await _press("여기에 놓기")
		if gs.data["layout"]["objects"].size() > pieces:
			break
		await _drag(spot, spot + Vector2(0, 32 * (i + 1)))
	_check(gs.data["layout"]["objects"].size() == pieces + 1, "placed a piece by touch")
	await _press("완료")
	await _press("배송 박스 들기")
	await _until(func(): return gs.carrying_box_id != "")
	await _press("들고 있는 박스")
	await _until(func(): return gs.carrying_box_id == "")
	_check(gs.waiting_boxes().is_empty(), "box is on the shelf")
	await _wait(0.4)
	if main.interact_chip.visible:
		await _shot("11_chip")
		await _tap(main.interact_chip.get_global_rect().get_center())
		await _wait(0.3)
		_check(main.shelf_modal.visible, "prompt button opens the shelf")
		await _shot("12_shelf")
		await _press("진열 마치기")

	# Business hours
	await _press("영업 시작")
	await _until(func(): return gs.is_open)
	var guard := 0
	while gs.is_open and guard < 4000:
		guard += 1
		if main.dialogue_box.visible:
			await _once("13_talk")
			if _find("사용 목적") != null:
				await _press("사용 목적")
				await _once("14_talk2")
			await _press("추천한다" if _find("추천한다") != null else "약속한다")
		elif main.checkout_pos.visible:
			await _once("15_till")
			await _press("바코드 스캔하기")
			if main.checkout_pos.is_cash:
				await _press("정확히 맞추기")
				await _once("16_cash")
				await _press("거스름돈 지급")
			else:
				await _press("카드 단말기")
		elif _find("상담 응대") != null and not main.world.player.has_move_target:
			await _once("17_busy")
			await _press("상담 응대")
		elif _find("바코드 계산대") != null and not main.world.player.has_move_target:
			await _press("바코드 계산대")
		elif _find("망설이는") != null and not main.world.player.has_move_target:
			await _once("18_hesitate")
			await _press("망설이는")
		await _wait(0.1)
	await _wait(0.4)
	_check(main.receipt_overlay.visible, "day ended with a receipt, sold %d" % int(gs.data["receipts"][-1]["sold_count"]))
	_check(int(gs.data["receipts"][-1]["sold_count"]) >= 5, "sold enough by touch")
	await _shot("19_receipt")
	await _press("출근하기")
	_check(int(gs.data["day"]) == 2 and not main.receipt_overlay.visible, "day 2 begins")
	await _shot("20_day2")


func _find(text: String) -> Button:
	for b in (main.stack_picker if main.stack_picker.visible else main.pan_picker if main.pan_picker.visible else main.stick_counter if main.stick_counter.visible else main).find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and not b.disabled and not b.is_queued_for_deletion() and b.text.contains(text):
			return b
	return null


## Finds the button, scrolls to it if it is in a list, checks a finger can hit it and taps it.
func _press(text: String) -> void:
	var b: Button = null
	for i in range(40):
		b = _find(text)
		if b != null:
			break
		await _wait(0.1)
	if b == null:
		_check(false, "button '%s' exists" % text)
		return
	var up: Node = b.get_parent()
	while up != null:
		if up is ScrollContainer:
			up.ensure_control_visible(b)
			await _wait(0.1)
		up = up.get_parent()
	if not is_instance_valid(b):
		b = _find(text)
	var r := b.get_global_rect()
	if not Rect2(Vector2.ZERO, UiStyle.screen()).grow(1.0).encloses(r):
		_check(false, "'%s' fits on the screen: %s" % [text, r])
	if r.size.y < 40.0:
		_check(false, "'%s' is tall enough for a finger: %s" % [text, r.size])
	var hit := [false]
	b.pressed.connect(func(): hit[0] = true, CONNECT_ONE_SHOT)
	await _tap(r.get_center())
	if not hit[0]:
		_check(false, "'%s' reacts to a tap at %s, valid %s, now %s, modal %s %s %s, t %s" % [text, r.get_center(), is_instance_valid(b), _find(text), main.dialogue_box.visible, main.checkout_pos.visible, main.receipt_overlay.visible, Engine.get_process_frames()])


func _touch(at: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.position = get_viewport().get_final_transform() * at
	e.pressed = down
	Input.parse_input_event(e)
	await _wait(0.05)


func _tap(at: Vector2) -> void:
	await _touch(at, true)
	await _touch(at, false)
	await _wait(0.1)


func _drag(from: Vector2, to: Vector2) -> void:
	await _touch(from, true)
	var last := from
	for i in range(1, 11):
		var e := InputEventScreenDrag.new()
		var p := from.lerp(to, i / 10.0)
		e.position = get_viewport().get_final_transform() * p
		e.relative = p - last
		last = p
		Input.parse_input_event(e)
		await _wait(0.02)
	await _touch(to, false)


func _until(cond: Callable) -> void:
	for i in range(150):
		if cond.call():
			return
		await _wait(0.1)
	_check(false, "waited too long")


func _check(ok: bool, what: String) -> void:
	print("PASS " if ok else "FAIL ", what)
	failures += 0 if ok else 1


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout


func _once(nm: String) -> void:
	if not shots.has(nm):
		shots[nm] = true
		await _shot(nm)


func _shot(nm: String) -> void:
	await _wait(0.15)
	_board_is_free(nm)
	await RenderingServer.frame_post_draw
	if out != "":
		get_viewport().get_texture().get_image().save_png(out.path_join(nm + ".png"))


## The real ranking stays readable: nothing of the HUD lies on the billboard.
func _board_is_free(shot_name: String) -> void:
	if main.title_screen.visible or not main.hud_container.visible:
		return
	var board: Rect2 = main.world.bg_layer.get_global_transform_with_canvas() * Rect2(207, 24, 226, 38)
	for panel in [main.guide_panel, main.build_bar, main.toast_panel]:
		if panel.is_visible_in_tree() and panel.get_global_rect().intersects(board):
			_check(false, "%s: something lies on the billboard: %s %s" % [shot_name, panel.get_global_rect(), board])
