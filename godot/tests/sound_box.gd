extends Node
## The speaker button: opens the box, keeps what was set, shuts on a press beside it.
func _ready() -> void:
	var out := OS.get_cmdline_user_args()[0]
	var main = load("res://scenes/Main.tscn").instantiate()
	add_child(main)
	await get_tree().create_timer(9.0).timeout
	main.title_screen.start_new_shop_requested.emit("tteok", "람람 분식", "independent", false)
	await get_tree().create_timer(1.0).timeout
	main.btn_mute.pressed.emit()
	await get_tree().create_timer(0.3).timeout
	get_viewport().get_texture().get_image().save_png(out)
	var bad := 0
	var check := func(ok: bool, what: String):
		print("PASS: " if ok else "FAIL: ", what)
		return 0 if ok else 1
	bad += check.call(main.sound_box.visible, "the box is open")
	SoundFx.set_level("effects", 9)
	bad += check.call(SoundFx.effects == SoundFx.STEPS, "no louder than the last bar")
	SoundFx.set_level("effects", 1)
	SoundFx.toggle_mute()
	var c := ConfigFile.new()
	c.load(SoundFx.SAVE)
	bad += check.call(int(c.get_value("sound", "effects")) == 1 and bool(c.get_value("sound", "muted")), "kept for next time")
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	e.position = Vector2(12, 400)
	Input.parse_input_event(e)
	await get_tree().create_timer(0.3).timeout
	bad += check.call(not main.sound_box.visible, "a press beside it shuts it")
	print("SOUND_RESULT failures=", bad)
	get_tree().quit()
