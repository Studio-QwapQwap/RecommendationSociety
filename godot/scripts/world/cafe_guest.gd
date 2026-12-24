extends DinerGuest
class_name CafeGuest
## A guest of the café: queues at the counter, then waits by the pickup counter or sits down for a while.


func _bar_seat() -> bool:
	return world._def(str(team["table"])) == "seat_outlet"


func _come_back() -> void:
	if team["phase"] in ["line", "choose"]:
		position = _line_spot()
	elif team["phase"] == "pick":
		position = _pick_spot()
	else:
		_sit()


func _behind() -> Vector2:
	return Vector2(0 if lead else 13, 0 if lead else -8)


func _line_spot() -> Vector2:
	return (world as CafeWorld).line_spot(team) + _behind()


func _pick_spot() -> Vector2:
	return (world as CafeWorld).pickup_spot(team) + _behind()


func _seat() -> Vector2:
	if not _bar_seat():
		return super()
	var r: Rect2 = world.rects[team["table"]]
	return Vector2(r.get_center().x + (0.0 if team["friend"] == "" else _side() * 9.0), r.end.y - 14.0)


func _sit() -> void:
	super()
	if _bar_seat():
		facing = "down"
		sprite.play("idle_down")


func _act(phase_now: String, delta: float, step: float, speed_up: float) -> void:
	match phase_now:
		"line", "choose":
			if _walk_to(_line_spot(), step):
				sprite.play("idle_down")
				if lead and Cafe.line().find(team) == 0:
					Cafe.reached_counter(team)
			if lead:
				_say({"commute": "emote_watch", "any": "emote_dots", "taste": "emote_bean", "dessert": "emote_cake"}[team["purpose"]])
		"pick":
			if _walk_to(_pick_spot(), step):
				sprite.play("idle_down")
		_:
			super(phase_now, delta, step, speed_up)
	if lead and team.has("say"):
		speak(str(team["say"]), 2.6)
		team.erase("say")


func _changed(to: String) -> void:
	match to:
		"seat", "pick":
			waited = 0.0
			bubble.visible = false
			path_goal = Vector2.INF
			if lead:
				speak(str(team["words"]), 2.6)
		"food":
			bubble.visible = false
		_:
			super(to)


func _at_table(phase_now: String, d: float) -> void:
	sprite.play("idle_" + facing)
	if phase_now != "eat":
		return
	timer -= d
	eating += d
	var sign := str(team["sign"]) if not team["asked_more"] else ""
	if lead and sign != "":
		_say("emote_cup" if sign == "cup" else "emote_ear")
	elif timer <= 0.0:
		bubble.visible = false
	if lead and sign == "cup": # looks around for somebody
		sprite.play("idle_" + ["left", "down", "right", "down"][int(eating / 0.7) % 4])
	elif sign != "ear":
		sprite.position.y = PixelArt.CHAR_OFFSET.y + maxf(0.0, sin((eating / 1.8 + (0.0 if lead else 0.5)) * TAU)) * 1.2
