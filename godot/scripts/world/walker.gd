extends Node2D
class_name Walker
## Anybody who walks through the shop without the player: guests, shoppers and staff of every kind of shop.
## The way comes from find_path, which knows the furniture, the walls and the door.

const WALK := 78.0 # px a second at which the feet of the walk animation keep up with the floor

var find_path: Callable # ShopWorld.guest_path for people from the street, ShopWorld.find_path for staff
var path: PackedVector2Array = []
var path_goal := Vector2.INF
var facing := "down"
var sprite: AnimatedSprite2D


## True once the goal is reached.
func _walk_to(goal: Vector2, step: float) -> bool:
	if goal != path_goal:
		path_goal = goal
		path = find_path.call(position, goal)
	var way := Vector2.ZERO
	while not path.is_empty():
		var diff := path[0] - position
		var dist := diff.length()
		if dist > 0.01:
			way = diff
		if dist > step:
			position += diff / dist * step
			break
		# What is left of this step goes on after the corner, so the pace never changes
		step -= dist
		position = path[0]
		path.remove_at(0)
	_face(way)
	return path.is_empty()


## Straight there, for the last bit onto a chair.
func _move_toward(target: Vector2, step: float) -> bool:
	var diff := target - position
	position = position.move_toward(target, step)
	_face(diff)
	return position == target


func _face(way: Vector2) -> void:
	if way.length() <= 0.01:
		return
	if absf(way.x) > absf(way.y):
		facing = "right" if way.x > 0.0 else "left"
	else:
		facing = "down" if way.y > 0.0 else "up"
	sprite.speed_scale = float(GameState.sim_speed) if GameState.is_open else 1.0
	sprite.play("walk_" + facing)
