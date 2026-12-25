extends StockerNpc
class_name DinerCook
## The hired cook: batters, fries, lifts and dresses whatever has been ordered. Serving stays with the shopkeeper.

var task: Dictionary = {}
var dressed_as := ""


func _ready() -> void:
	super()
	_dress()


## The room can be built before it is known what kind of shop opens in it.
func _dress() -> void:
	dressed_as = Diner.here.role
	sprite.sprite_frames = PixelArt.get_character_frames("staff-" + dressed_as)
	sprite.play("idle_down")


func _process(delta: float) -> void:
	visible = GameState.has_staff(Diner.here.role)
	if not visible:
		return
	if dressed_as != Diner.here.role:
		_dress()
	box_sprite.texture = world.hands_texture(Diner.here.cook["hands"])
	box_sprite.visible = box_sprite.texture != null
	box_sprite.position.y = -36
	if GameState.modal_paused or GameState.build_mode != "none":
		sprite.play("idle_" + facing)
		return
	if not Diner.here.cook["work"].is_empty():
		var way: String = world.faces(str(Diner.here.cook["work"]["at"]), position) if world.rects.has(Diner.here.cook["work"]["at"]) else ""
		facing = way if way != "" else "up"
		sprite.play("idle_" + facing)
		return
	var step := SPEED * delta * (float(GameState.sim_speed) if GameState.is_open else 1.0)
	var can := Diner.here.cook_tasks()
	if can.is_empty():
		if _walk_to(home, step):
			facing = "down"
			sprite.play("idle_down")
		return
	var same := can.filter(func(t): return t["id"] == task.get("id", "") and t["at"] == task["at"])
	task = can[0] if same.is_empty() else same[0] # as it is now: somebody else may be waiting at the same till
	if _walk_to(world.stand_for(task, position) if world.stands.has(task["at"]) else position, step):
		Diner.here.begin(Diner.here.cook, task)
