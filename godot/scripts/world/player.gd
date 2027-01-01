extends CharacterBody2D
class_name ShopPlayer
## Controllable 2D Top-Down Shopkeeper (WASD / Arrow keys / Click-to-move + Real Collision)

const MOVE_SPEED := 92.0
const LONG_WALK := 2.0 # seconds; farther than this, and the shopkeeper runs
const RUN := 1.9 # times the walking speed, at most

var held := {} # keys that are down
var sprite: AnimatedSprite2D
var carry_box_sprite: Sprite2D
var facing: String = "down"
var move_target: Vector2 = Vector2.ZERO
var has_move_target: bool = false
var path: PackedVector2Array = []
var pace: float = 1.0 # of the walk along path
var keys_held: float = 0.0 # seconds the direction keys have been down
var on_arrive: Callable = Callable()
var input_blocked: bool = false
var busy := false # both hands at work: stands still until it is done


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
	for i in range(GameState.CART_BOXES - 1): # the rest of the cart, piled on top
		var more := Sprite2D.new()
		more.texture = carry_box_sprite.texture
		more.position = Vector2((1 - i % 2 * 2) * 1.0, -11 * (i + 1))
		carry_box_sprite.add_child(more)


## Kept here and not asked of Input: a key let go in another window is never reported, and the shopkeeper walked on for ever.
func _input(event: InputEvent) -> void:
	if event is InputEventKey and not event.echo:
		if event.pressed:
			held[event.keycode] = true
		else:
			held.erase(event.keycode)


func let_go() -> void:
	held.clear()


## Follow a walkable path, then run on_done (used by clicks and HUD shortcuts: the shopkeeper always walks there).
func follow_path(points: PackedVector2Array, on_done: Callable = Callable()) -> void:
	path = points
	on_arrive = on_done
	has_move_target = not path.is_empty()
	if has_move_target:
		move_target = path[0]
	var way := 0.0
	var from := global_position
	for p in path:
		way += from.distance_to(p)
		from = p
	pace = clampf(way / (MOVE_SPEED * LONG_WALK), 1.0, RUN)


func stop() -> void:
	path = []
	on_arrive = Callable()
	has_move_target = false


## Every drawn frame, not every physics step: on screens faster than 60 Hz the shopkeeper would stutter against the camera.
func _process(delta: float) -> void:
	carry_box_sprite.visible = GameState.carrying_box_id != ""
	for i in range(carry_box_sprite.get_child_count()):
		carry_box_sprite.get_child(i).visible = i < GameState.cart.size()

	if busy:
		velocity = Vector2.ZERO
		sprite.play("idle_" + facing)
		return
	if input_blocked or GameState.build_mode != "none":
		velocity = Vector2.ZERO
		stop()
		sprite.play("idle_" + facing)
		return

	var dir := Vector2.ZERO
	if held.has(KEY_W) or held.has(KEY_UP):
		dir.y -= 1.0
	if held.has(KEY_S) or held.has(KEY_DOWN):
		dir.y += 1.0
	if held.has(KEY_A) or held.has(KEY_LEFT):
		dir.x -= 1.0
	if held.has(KEY_D) or held.has(KEY_RIGHT):
		dir.x += 1.0

	if dir.length() > 0.01:
		stop()
		dir = dir.normalized()
		keys_held += delta
	else:
		keys_held = 0.0
	if has_move_target:
		dir = _along_path(delta)

	var on_path := has_move_target
	sprite.speed_scale = (pace if has_move_target else (1.5 if keys_held > 1.0 else 1.0))
	velocity = dir * MOVE_SPEED * sprite.speed_scale
	if velocity.length() > 1.0:
		if absf(velocity.x) > absf(velocity.y):
			facing = "right" if velocity.x > 0.0 else "left"
		else:
			facing = "down" if velocity.y > 0.0 else "up"
		sprite.play("walk_" + facing)
		if not on_path:
			move_and_slide()
	else:
		sprite.play("idle_" + facing)


## The path leads round the furniture already, so it is walked to the point: cutting its corners got the shopkeeper caught on a
## table by a single pixel. Returns the way they are heading, ZERO on arrival.
func _along_path(delta: float) -> Vector2:
	var left := MOVE_SPEED * pace * delta
	var dir := Vector2.ZERO
	while has_move_target and left > 0.0:
		var diff := move_target - global_position
		if diff.length() > left:
			dir = diff.normalized()
			global_position += dir * left
			return dir
		left -= diff.length()
		global_position = move_target
		path.remove_at(0)
		if path.is_empty():
			var done := on_arrive
			stop()
			if done.is_valid():
				done.call()
			return Vector2.ZERO
		move_target = path[0]
	return dir
