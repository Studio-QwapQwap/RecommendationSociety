extends CharacterBody2D
class_name ShopPlayer
## Controllable 2D Top-Down Shopkeeper (WASD / Arrow keys / Click-to-move + Real Collision)

const MOVE_SPEED := 92.0

var sprite: AnimatedSprite2D
var carry_box_sprite: Sprite2D
var facing: String = "down"
var move_target: Vector2 = Vector2.ZERO
var has_move_target: bool = false
var path: PackedVector2Array = []
var on_arrive: Callable = Callable()
var input_blocked: bool = false


func _ready() -> void:
	z_as_relative = true
	var col := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(12, 8)
	col.shape = shape
	col.position = Vector2(0, -3)
	add_child(col)

	sprite = AnimatedSprite2D.new()
	sprite.sprite_frames = PixelArt.get_character_frames("player")
	sprite.position = PixelArt.CHAR_OFFSET
	sprite.play("idle_down")
	add_child(sprite)

	carry_box_sprite = Sprite2D.new()
	carry_box_sprite.texture = PixelArt.tex("prop_box")
	carry_box_sprite.position = Vector2(0, -35)
	carry_box_sprite.visible = false
	add_child(carry_box_sprite)


## Follow a walkable path, then run on_done (used by clicks and HUD shortcuts: the shopkeeper always walks there).
func follow_path(points: PackedVector2Array, on_done: Callable = Callable()) -> void:
	path = points
	on_arrive = on_done
	has_move_target = not path.is_empty()
	if has_move_target:
		move_target = path[0]


func stop() -> void:
	path = []
	on_arrive = Callable()
	has_move_target = false


func _physics_process(_delta: float) -> void:
	carry_box_sprite.visible = GameState.carrying_box_id != ""

	if input_blocked or GameState.build_mode != "none":
		velocity = Vector2.ZERO
		stop()
		sprite.play("idle_" + facing)
		return

	var dir := Vector2.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		dir.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		dir.y += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		dir.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		dir.x += 1.0

	if dir.length() > 0.01:
		stop()
		dir = dir.normalized()
	elif has_move_target:
		var diff := move_target - global_position
		while diff.length() <= 2.5 and has_move_target:
			path.remove_at(0)
			if path.is_empty():
				var cb := on_arrive
				stop()
				if cb.is_valid():
					cb.call()
			else:
				move_target = path[0]
				diff = move_target - global_position
		if has_move_target:
			dir = diff.normalized()

	velocity = dir * MOVE_SPEED
	if velocity.length() > 1.0:
		if absf(velocity.x) > absf(velocity.y):
			facing = "right" if velocity.x > 0.0 else "left"
		else:
			facing = "down" if velocity.y > 0.0 else "up"
		sprite.play("walk_" + facing)
		move_and_slide()
	else:
		sprite.play("idle_" + facing)
