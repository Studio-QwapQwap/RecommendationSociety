extends DinerGuest
class_name HairGuest
## Somebody in the hairdresser's chair. Their hair on screen is their hair: it changes while they sit there.

var cape: Sprite2D
var hair_key := ""


func _ready() -> void:
	super()
	cape = Sprite2D.new()
	cape.texture = PixelArt.tex("salon_cape")
	cape.position = Vector2(0, -7)
	cape.visible = false
	add_child(cape)
	move_child(cape, 1) # over the clothes, under what they carry
	_do_hair()


func _process(delta: float) -> void:
	super(delta)
	if not is_queued_for_deletion():
		_do_hair()
		cape.visible = sitting and (team["phase"] in ["food", "wash"] or team["phase"] == "eat")


func _do_hair() -> void:
	var who := str(team["citizen_id"])
	var look := Hair.look_of(who)
	var key := PixelArt.hair_key(look)
	if key == hair_key:
		return
	hair_key = key
	var now := sprite.animation
	var frame := sprite.frame
	sprite.sprite_frames = PixelArt.get_salon_frames(who, look, Hair.natural(who))
	sprite.play(now)
	sprite.frame = frame


func _come_back() -> void:
	match str(team["phase"]):
		"wash", "wash_go":
			position = (world as HairWorld).basin_spot(team)
			sitting = true
			facing = "down"
		_:
			super()


func _seat() -> Vector2:
	var r: Rect2 = world.rects.get(team["table"], Rect2(position, Vector2.ZERO))
	return Vector2(r.get_center().x, r.end.y - 3.0)


func _sit() -> void:
	position = _seat()
	sitting = true
	facing = "up" # towards the mirror
	sprite.play("idle_up")
	Hair.sat_down(team)


func _line_spot() -> Vector2:
	return (world as HairWorld).sofa_spot(maxi(0, Hair.teams.filter(func(t): return t["phase"] == "line").find(team)))


func _act(phase_now: String, delta: float, step: float, speed_up: float) -> void:
	if phase_now != "line":
		sprite.offset.y = 0.0
	match phase_now:
		"line": # the sofa stands in the way of the path, so the last step is straight up on the cushions
			var place := _line_spot()
			if position.distance_to(place) < 0.5:
				sprite.offset.y = -7.0 if (world as HairWorld).on_sofa(place) else 0.0
				sprite.play("idle_down")
			elif path_goal != place or not path.is_empty():
				sprite.offset.y = 0.0
				_walk_to(place, step)
			else:
				_move_toward(place, step)
			_say("emote_dots")
		"wash_go", "wash":
			if sitting:
				sprite.play("idle_down")
				return
			var spot := (world as HairWorld).basin_spot(team)
			if path_goal != spot or not path.is_empty():
				_walk_to(spot, step)
			elif _move_toward(spot, step):
				sitting = true
				facing = "down"
				Hair.at_basin(team)
		"back":
			super("seat", delta, step, speed_up)
		_:
			super(phase_now, delta, step, speed_up)


func _changed(to: String) -> void:
	match to:
		"wash_go", "back":
			waited = 0.0
			sitting = false
			bubble.visible = false
			path_goal = Vector2.INF
		"wash":
			pass
		"food":
			if was == "order":
				super(to)
			else:
				bubble.visible = false
		"eat":
			facing = "down" # the chair turns round
			super(to)
		_:
			super(to)


func _at_table(phase_now: String, d: float) -> void:
	sprite.play("idle_" + facing)
	match phase_now:
		"order":
			_say("emote_talk" if float(team["wait"]) < 45.0 else "emote_sad")
		"food":
			var idle := float(team["idle"])
			if not Hair.step_of(team) in Hair.WORKING and idle > float(Hair.book["wait"]["long"]):
				_say("emote_sad" if idle > float(Hair.book["wait"]["very_long"]) else "emote_dots")
				bubble.visible = true
			else:
				bubble.visible = false
		"eat":
			timer -= d
			if timer <= 0.0:
				bubble.visible = false
