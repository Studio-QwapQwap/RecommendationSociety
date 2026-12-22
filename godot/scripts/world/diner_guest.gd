extends ShopperNpc
class_name DinerGuest
## One person of a team in the restaurant. Diner decides what the team is doing; this walks, sits, eats and talks.

const SEAT := 18.0 # left and right of the middle of the table

var team: Dictionary
var world: DinerWorld
var lead := true
var sitting := false
var was := ""
var eating := 0.0


func _ready() -> void:
	super()
	facing = "right"
	if team["phase"] in ["come", "leave"]:
		if not lead:
			position.x += -15.0 if position.x < 0.0 else 15.0
	else:
		_come_back()
	was = str(team["phase"])


## Where they were when the game was left in the middle of the day.
func _come_back() -> void:
	if team["phase"] == "line":
		position = _line_spot()
	elif team["phase"] == "pay":
		position = world.pay_spot(team) + Vector2(0 if lead else -15, 0)
	else:
		_sit()


func _side() -> float:
	return -1.0 if lead else 1.0


func _seat() -> Vector2:
	var r: Rect2 = world.rects.get(team["table"], Rect2(position, Vector2.ZERO))
	return Vector2(r.get_center().x + _side() * SEAT, r.end.y - 14.0)


func _sit() -> void:
	position = _seat()
	sitting = true
	facing = "right" if lead else "left"
	sprite.play("idle_" + facing)
	if lead:
		Diner.here.sat_down(team)


func _line_spot() -> Vector2:
	var line := Diner.here.teams.filter(func(t): return t["phase"] == "line")
	return Vector2(352 + maxi(0, line.find(team)) * 34 + (0 if lead else 14), 172)


func _process(delta: float) -> void:
	if not GameState.is_open and team["phase"] != "leave":
		queue_free()
		return
	if GameState.modal_paused:
		sprite.play("idle_" + facing)
		return
	_place_speech(delta)
	var speed_up := float(GameState.sim_speed) if GameState.is_open else 1.0
	var step := 78.0 * delta * speed_up
	var phase_now := str(team["phase"])
	if phase_now != was:
		_changed(phase_now)
		was = phase_now
	_act(phase_now, delta, step, speed_up)


func _act(phase_now: String, delta: float, step: float, speed_up: float) -> void:
	match phase_now:
		"come":
			if phase == Phase.ENTERING and _move_toward(Vector2(door_pos.x + (0.0 if lead else 14.0), door_pos.y + 14.0), step):
				phase = Phase.ADMIRING
				sprite.play("idle_down")
				if lead:
					speak(str(team["hello"]))
					Diner.here.at_door(team)
		"line":
			if _walk_to(_line_spot(), step):
				sprite.play("idle_down")
			if lead:
				_say("emote_dots")
		"seat", "order", "choose", "food", "eat":
			if not sitting:
				var seat := _seat()
				if path_goal == Vector2.INF or absf(position.x - seat.x) > 26.0 or absf(position.y - seat.y) > 26.0:
					if _walk_to(seat, step):
						_move_toward(seat, step)
				elif _move_toward(seat, step):
					_sit()
			else:
				_at_table(phase_now, delta * speed_up)
		"pay":
			var spot := world.pay_spot(team) + Vector2(0 if lead else -15, 0)
			if _walk_to(spot, step):
				sprite.play("idle_down")
				if lead:
					Diner.here.reached_counter(team)
					_say("icon_coin")
		"leave":
			timer -= delta
			if timer > 0.0:
				return
			bubble.visible = false
			if phase != Phase.LEAVING:
				if _walk_to(Vector2(door_pos.x + (0.0 if lead else 10.0), door_pos.y + 14.0), step):
					phase = Phase.LEAVING
					if lead:
						Diner.here.gone(team)
			elif absf(position.y - sidewalk_y) > 1.0:
				_move_toward(Vector2(position.x, sidewalk_y), step)
			elif _move_toward(Vector2(exit_x, sidewalk_y), step):
				queue_free()


func _changed(to: String) -> void:
	waited = 0.0
	match to:
		"seat":
			bubble.visible = false
		"food":
			if lead:
				speak(str(team["words"]), 2.4)
				bubble.visible = false
		"eat":
			var mood := Diner.here.verdict(team)
			_say({"happy": "emote_heart", "okay": "emote_note", "meh": "emote_dots", "sad": "emote_sad"}[mood])
			timer = 2.2
			if mood == "happy":
				_hop()
		"pay":
			sitting = false
			bubble.visible = false
			path_goal = Vector2.INF
		"leave":
			var stands := sitting
			sitting = false
			path_goal = Vector2.INF
			timer = 0.0
			if not lead:
				timer = 0.5 if not stands else 0.0
				return
			if team.get("paid", false):
				var mood := Diner.here.verdict(team)
				_say({"happy": "emote_heart", "okay": "emote_note", "meh": "emote_dots", "sad": "emote_sad"}[mood])
				timer = 1.0
				if team.get("became_regular", false):
					timer = 2.0
					speak("여기, 앞으로 자주 올게요!", 2.6)
					regular_moment.emit()
				else:
					speak(Diner.here.review(team), 3.2)
			else:
				_say("emote_sad")
				timer = 0.8
				speak(str(team.get("words", "")), 2.8)


func _at_table(phase_now: String, d: float) -> void:
	sprite.play("idle_" + facing)
	match phase_now:
		"order":
			if lead:
				_say("emote_raise" if float(team["wait"]) < 45.0 else "emote_sad")
		"food":
			var long: bool = float(team["wait"]) > float(Diner.here.book["wait"]["long"])
			if lead and long:
				_say("emote_sad" if float(team["wait"]) > float(Diner.here.book["wait"]["very_long"]) else "emote_dots")
		"eat":
			timer -= d
			if timer <= 0.0:
				bubble.visible = false
			eating += d
			# Heads go down for a bite, one after the other
			sprite.position.y = PixelArt.CHAR_OFFSET.y + (1.0 if fmod(eating + (0.0 if lead else 0.5), 1.0) < 0.35 else 0.0)
