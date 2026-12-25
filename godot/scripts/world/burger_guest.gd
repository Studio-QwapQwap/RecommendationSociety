extends DinerGuest
class_name BurgerGuest
## A guest of the burger shop: queues at the till, sits down with a numbered flag, and brings the tray back before leaving.

var tray: Sprite2D


func _come_back() -> void:
	if team["phase"] in ["line", "choose"]:
		position = _line_spot()
	else:
		_sit()


func _line_spot() -> Vector2:
	return (world as BurgerWorld).line_spot(team) + [Vector2.ZERO, Vector2(12, 9), Vector2(-3, 17)][mini(nth, 2)]


func _act(phase_now: String, delta: float, step: float, speed_up: float) -> void:
	match phase_now:
		"line", "choose":
			if _walk_to(_line_spot(), step):
				sprite.play("idle_up")
				if lead and Burger.line().find(team) == 0:
					Burger.reached_counter(team)
			if lead:
				_say("emote_dots" if float(team["t"]) < 22.0 else "emote_sad")
		"leave":
			if lead and team.get("carries", false) and world.stands.has(_shelf()):
				timer -= delta
				if timer > 0.0:
					return
				if tray == null:
					tray = Sprite2D.new()
					tray.texture = PixelArt.tex("burger_tray_empty")
					tray.position = Vector2(0, -10)
					add_child(tray)
				if _walk_to(world.stands[_shelf()], step):
					Burger.tray_back(team)
					tray.queue_free()
					path_goal = Vector2.INF
				return
			super(phase_now, delta, step, speed_up)
		_:
			super(phase_now, delta, step, speed_up)


func _shelf() -> String:
	var all := Burger.pieces("tray_return")
	return "" if all.is_empty() else str(all[0]["id"])


func _changed(to: String) -> void:
	match to:
		"seat":
			waited = 0.0
			bubble.visible = false
			path_goal = Vector2.INF
			if lead:
				speak(str(team["words"]), 2.8)
		"food":
			bubble.visible = false
		_:
			super(to)
