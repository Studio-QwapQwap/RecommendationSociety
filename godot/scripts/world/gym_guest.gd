extends DinerGuest
class_name GymGuest
## Somebody in the gym: up to the desk or straight to a machine, queueing next to it, and really moving while they use it.

var band: Sprite2D # won by coming often
var towel: Sprite2D


func _ready() -> void:
	super()
	towel = Sprite2D.new()
	towel.texture = PixelArt.tex("gym_neck")
	towel.position = Vector2(0, 5)
	towel.visible = false
	sprite.add_child(towel)
	band = Sprite2D.new()
	band.position = Vector2(0, -7)
	sprite.add_child(band)


func _process(delta: float) -> void:
	super(delta)
	if is_queued_for_deletion():
		return
	var far: int = Gym.BODY.reduce(func(most, a): return maxi(most, Gym.stage(str(team["citizen_id"]), a)), 0)
	band.texture = PixelArt.tex("gym_band%d" % mini(far, 3)) if far > 0 else null
	towel.visible = team["towel"] and team["phase"] in ["order", "line", "seat", "use", "pay"] and facing != "up"
	var bob := 1.0 if str(sprite.animation).begins_with("walk") and sprite.frame % 2 == 0 else 0.0
	band.position.y = -7.0 + bob
	towel.position.y = 5.0 + bob


func _gym() -> GymWorld:
	return world as GymWorld


func _come_back() -> void:
	match str(team["phase"]):
		"line":
			position = _line_spot()
		"seat", "use":
			position = _gym().use_spot(team["machine"])
			sitting = team["phase"] == "use"
		_:
			position = _pay_spot()


func _line_spot() -> Vector2:
	return _gym().wait_spot(team["machine"], maxi(0, Gym.queue_at(team["machine"]).find(team)))


func _act(phase_now: String, delta: float, step: float, speed_up: float) -> void:
	match phase_now:
		"order", "pay":
			if _walk_to(_pay_spot(), step):
				facing = "up"
				sprite.play("idle_up")
				Gym.reached_counter(team)
				_say("icon_coin" if phase_now == "pay" else ("emote_talk" if float(team["wait"]) < 40.0 else "emote_sad"))
		"line":
			if _walk_to(_line_spot(), step):
				sprite.play("idle_up")
				_say("emote_dots" if float(team["t"]) < 9.0 else "emote_sad")
		"seat":
			var spot := _gym().use_spot(team["machine"])
			if path_goal != spot or not path.is_empty():
				_walk_to(spot, step)
			elif _move_toward(spot, step):
				sitting = true
				Gym.at_machine(team)
		"use":
			if Gym.wobbling(team):
				_say("emote_wobble")
			elif bubble.visible:
				bubble.visible = false
			_exercise()
		_:
			super(phase_now, delta, step, speed_up)


func _changed(to: String) -> void:
	item_sprite.visible = false
	item_sprite.flip_v = false
	match to:
		"order", "line", "seat", "use", "pay":
			if to != "use":
				sitting = false
				sprite.position = PixelArt.CHAR_OFFSET
				sprite.rotation = 0.0
				sprite.scale = Vector2.ONE
			if was == "order" and str(team.get("words", "")) != "":
				speak(str(team["words"]), 2.6)
			waited = 0.0
			bubble.visible = false
			path_goal = Vector2.INF
		_:
			sprite.position = PixelArt.CHAR_OFFSET
			sprite.rotation = 0.0
			sprite.scale = Vector2.ONE
			super(to)


## Every exercise has its own movement. The clock of the exercise drives it, so it stops when the shop stands still.
func _exercise() -> void:
	var stop: Array = team["stops"][mini(int(team["stop"]), team["stops"].size() - 1)]
	var t := float(team["t"])
	var p := GymWorld.effort(team)
	var beat := t * TAU
	var way := "down"
	var walks := false
	var pace := 1.0
	var at := Vector2.ZERO
	var lean := 0.0
	var tall := 1.0
	match str(stop[0]):
		"walk", "run":
			way = "up"
			walks = true
			pace = 0.6 if stop[0] == "walk" else 1.5
			at.y = -5.0
		"bike", "cool":
			walks = true
			pace = 1.2 if stop[0] == "bike" else 0.7
			at.y = -10.0
		"press":
			at.y = -2.0
		"squat":
			at.y = -5.0 + 4.0 * p
			tall = 1.0 - 0.08 * p
		"pull":
			way = "up"
			at.y = -3.0
		"dumb":
			at.y = -p
		"ball":
			at.y = p
			tall = 1.0 - 0.05 * p
		"hang":
			at = Vector2(sin(beat * 0.4) * 1.5, -20.0 - 3.0 * p)
		"box":
			way = "up"
			at.x = 2.0 * signf(sin(beat * 1.5))
		"rope":
			at.y = -3.0 - 6.0 * absf(sin(beat))
		"dance":
			way = ["left", "down", "right", "down"][int(t * 2.0) % 4]
			at.y = -3.0 - 3.0 * absf(sin(beat))
		"mat":
			at.y = -3.0
			tall = 1.0 - 0.2 * p
		"stretch":
			at.y = -3.0
			lean = 0.3 * sin(beat * 0.25)
	if Gym.wobbling(team):
		at.x += sin(t * 40.0)
	facing = way
	sprite.speed_scale = pace * float(GameState.sim_speed)
	sprite.play(("walk_" if walks else "idle_") + way)
	sprite.scale = Vector2(1.0, tall)
	sprite.rotation = lean
	sprite.position = PixelArt.CHAR_OFFSET + at.round() + Vector2(0, (1.0 - tall) * 13.0)
	item_sprite.texture = {"dumb": PixelArt.tex("gym_dumbbells"), "ball": PixelArt.tex("gym_kettle"), "rope": PixelArt.tex("gym_rope")}.get(stop[0], null)
	item_sprite.visible = item_sprite.texture != null
	item_sprite.position = {"dumb": Vector2(0, -6.0 - 9.0 * p), "ball": Vector2(0, -3.0 - 11.0 * p), "rope": Vector2(0, -14.0)}.get(stop[0], Vector2.ZERO)
	item_sprite.flip_v = stop[0] == "rope" and sin(beat) > 0.0
