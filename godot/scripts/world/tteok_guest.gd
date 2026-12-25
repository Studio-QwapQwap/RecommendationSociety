extends DinerGuest
class_name TteokGuest
## A guest of the tteokbokki shop. Most sit down; pupils stand at the shelf with a paper cup and are off again.

var cup: Sprite2D


func _ready() -> void:
	super()
	cup = Sprite2D.new()
	cup.texture = PixelArt.tex("tteok_cup")
	cup.position = Vector2(4, -7)
	cup.visible = false
	add_child(cup)


func _come_back() -> void:
	if team["phase"] in ["shelf", "cup"]:
		position = (world as TteokWorld).shelf_spot(team)
	else:
		super()


func _pay_spot() -> Vector2:
	return world.pay_spot(team) + Vector2(14 * (nth % 2), 12 * (nth / 2))


func _act(phase_now: String, delta: float, step: float, speed_up: float) -> void:
	cup.visible = phase_now == "cup" and phase == Phase.ADMIRING
	match phase_now:
		"shelf", "cup":
			if not _walk_to((world as TteokWorld).shelf_spot(team), step):
				cup.visible = false
				return
			sprite.play("idle_down")
			if phase_now == "shelf":
				_say("emote_snack" if float(team["wait"]) < float(Tteok.book["students"]["patience"]) * 0.6 else "emote_sad")
				return
			timer -= delta * speed_up
			if timer <= 0.0:
				bubble.visible = false
			eating += delta * speed_up
			sprite.position.y = PixelArt.CHAR_OFFSET.y + maxf(0.0, sin((eating + 0.3 * int(team["spot"])) * TAU)) * 1.2
		_:
			super(phase_now, delta, step, speed_up)


func _changed(to: String) -> void:
	match to:
		"shelf":
			path_goal = Vector2.INF
		"cup":
			bubble.visible = false
			timer = 1.6
			_say("emote_heart" if int(team["score"]) >= 75 else ("emote_note" if int(team["score"]) >= 50 else "emote_dots"))
			_hop()
		_:
			super(to)


## Too spicy: a flame over the head until somebody brings broth.
func _at_table(phase_now: String, d: float) -> void:
	super(phase_now, d)
	if phase_now != "eat" or not lead:
		return
	if float(team.get("hot", 0.0)) > 0.0 and timer <= 0.0:
		_say("emote_hot")
		bubble.visible = true
	elif team.get("cooled", false) and not team.get("thanked", false):
		team["thanked"] = true
		timer = 1.6
		_say("emote_heart")
		bubble.visible = true
