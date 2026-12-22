extends Node2D
class_name StockerNpc
## The hired stocker: walks to a waiting box, carries it to a shelf that takes it and unpacks it, before and during opening hours.

const SPEED := 70.0

var world: ShopWorld
var home := Vector2.ZERO
var path: PackedVector2Array = []
var path_goal := Vector2.INF
var facing := "down"
var sprite: AnimatedSprite2D
var box_sprite: Sprite2D


func _ready() -> void:
	sprite = AnimatedSprite2D.new()
	sprite.sprite_frames = PixelArt.get_character_frames("staff-stocker")
	sprite.position = PixelArt.CHAR_OFFSET
	sprite.play("idle_down")
	add_child(sprite)
	box_sprite = Sprite2D.new()
	box_sprite.texture = PixelArt.tex("prop_box")
	box_sprite.position = Vector2(0, -35)
	add_child(box_sprite)
	GameState.layout_changed.connect(func(): path_goal = Vector2.INF) # furniture may have moved


func _process(delta: float) -> void:
	visible = GameState.has_staff("stocker")
	box_sprite.visible = GameState.stocker_box_id != ""
	if not visible:
		return
	if GameState.modal_paused or GameState.build_mode != "none" or not GameState.active_consult.is_empty():
		sprite.play("idle_" + facing)
		return
	var step := SPEED * delta * (float(GameState.sim_speed) if GameState.is_open else 1.0)
	if GameState.stocker_box_id != "":
		var to := world.shelf_for(GameState.get_box_item(GameState.stocker_box_id), position)
		if to.is_empty():
			GameState.stocker_put_down()
		elif _walk_to(to["pos"], step):
			GameState.stocker_unpack(to["shelf"])
	elif not GameState.next_stocker_box().is_empty():
		if _walk_to(ShopWorld.DELIVERY_POS + Vector2(12, 14), step):
			GameState.stocker_pick_up()
	elif _walk_to(home, step):
		facing = "down"
		sprite.play("idle_down")


func _walk_to(goal: Vector2, step: float) -> bool:
	if goal != path_goal:
		path_goal = goal
		path = world.find_path(position, goal)
	if path.is_empty():
		return true
	var diff := path[0] - position
	if diff.length() <= step + 1.5:
		position = path[0]
		path.remove_at(0)
		return path.is_empty()
	position += diff.normalized() * step
	if absf(diff.x) > absf(diff.y):
		facing = "right" if diff.x > 0.0 else "left"
	else:
		facing = "down" if diff.y > 0.0 else "up"
	sprite.play("walk_" + facing)
	return false
