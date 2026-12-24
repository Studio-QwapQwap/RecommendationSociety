extends DinerGuest
class_name BakeryGuest
## A guest of the bakery: takes a tray, walks along the shelves, and brings what is on it to the till.

var tray: Sprite2D
var loaves: Array = []


func _ready() -> void:
	super()
	tray = Sprite2D.new()
	tray.texture = PixelArt.tex("tray")
	tray.position = Vector2(0, -7)
	tray.visible = false
	add_child(tray)
	for i in range(3):
		var loaf := Sprite2D.new()
		loaf.scale = Vector2(0.5, 0.5)
		loaf.position = Vector2(-5 + i * 5, -3)
		tray.add_child(loaf)
		loaves.append(loaf)
	if team["purpose"] == "pilgrim": # came from far away
		var bag := Sprite2D.new()
		bag.texture = PixelArt.tex("suitcase")
		bag.position = Vector2(-12, -3)
		add_child(bag)


func _come_back() -> void:
	position = _line_spot() if team["phase"] == "line" else (world as BakeryWorld).shelf_spot(team)


func _line_spot() -> Vector2:
	return (world as BakeryWorld).line_spot(team)


func _act(phase_now: String, delta: float, step: float, speed_up: float) -> void:
	tray.visible = phase_now in ["browse", "line"]
	tray.show_behind_parent = facing == "up"
	for i in range(3):
		loaves[i].texture = (world as BakeryWorld)._loaf(team["bag"][i]["menu"], team["bag"][i]["loss"]) if team["bag"].size() > i else null
	match phase_now:
		"tray", "browse":
			if _walk_to((world as BakeryWorld).shelf_spot(team), step):
				sprite.play("idle_up")
				Bakery.arrived(team)
		"line":
			if _walk_to(_line_spot(), step):
				sprite.play("idle_up")
				if Bakery.line().find(team) == 0:
					Bakery.reached_counter(team)
				_say("emote_dots" if float(team["wait"]) < Bakery.patience("long") else "emote_sad")
		_:
			super(phase_now, delta, step, speed_up)
	if team.has("say"):
		speak(str(team["say"]), 2.6)
		team.erase("say")


func _changed(to: String) -> void:
	if to in ["tray", "browse", "line"]:
		bubble.visible = false
		path_goal = Vector2.INF
	else:
		super(to)
