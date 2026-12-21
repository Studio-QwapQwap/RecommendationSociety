extends CharacterBody2D
class_name ShopPlayer
## Controllable 2D Top-Down Shopkeeper (WASD / Arrow keys / Click-to-move + Real Collision)

const MOVE_SPEED := 92.0

var sprite: AnimatedSprite2D
var carry_box_sprite: Sprite2D
var facing: String = "down"
var move_target: Vector2 = Vector2.ZERO
var has_move_target: bool = false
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
	sprite.sprite_frames = PixelArt.build_character_sprite_frames(
		"player",
		PixelArt.TERRA_MID,
		true,
		false,
		false
	)
	sprite.position = Vector2(0, -10)
	sprite.play("idle_down")
	add_child(sprite)

	carry_box_sprite = Sprite2D.new()
	carry_box_sprite.texture = PixelArt.get_delivery_box_texture()
	carry_box_sprite.position = Vector2(0, -24)
	carry_box_sprite.visible = false
	add_child(carry_box_sprite)


func set_click_target(world_pos: Vector2) -> void:
	move_target = world_pos
	has_move_target = true


func _physics_process(_delta: float) -> void:
	carry_box_sprite.visible = GameState.carrying_box_id != ""

	if input_blocked or GameState.build_mode != "none":
		velocity = Vector2.ZERO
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
		has_move_target = false
		dir = dir.normalized()
	elif has_move_target:
		var diff := move_target - global_position
		if diff.length() > 5.0:
			dir = diff.normalized()
		else:
			has_move_target = false
			dir = Vector2.ZERO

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
