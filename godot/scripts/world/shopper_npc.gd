extends CharacterBody2D
class_name ShopperNpc
## In-World Shopper State Machine:
## ENTERING -> TO_SHELF -> BROWSING -> TO_COUNTER -> WAITING_CHECKOUT -> PAYING -> EXITING

enum Phase { ENTERING, TO_SHELF, BROWSING, TO_COUNTER, WAITING_CHECKOUT, PAYING, EXITING }

const ARCHETYPE_COLORS := {
	"ai_devotee": Color("#0284c7"),
	"trend_chaser": Color("#6366f1"),
	"rational": Color("#475569"),
	"taste_driven": Color("#d96b43"),
	"regular": Color("#d97706"),
	"explorer": Color("#558038"),
}

var event_data: Dictionary = {}
var phase: Phase = Phase.ENTERING
var shelf_pos: Vector2 = Vector2(200, 220)
var counter_pos: Vector2 = Vector2(480, 280)
var door_pos: Vector2 = Vector2(320, 145)
var sidewalk_y: float = 98.0
var exit_x: float = -24.0
var timer: float = 0.0
var facing: String = "down"

var sprite: AnimatedSprite2D
var box_sprite: Sprite2D
var bubble_lbl: Label


func setup(ev: Dictionary, target_shelf: Vector2, target_counter: Vector2, door: Vector2, start_left: bool) -> void:
	event_data = ev
	shelf_pos = target_shelf
	counter_pos = target_counter
	door_pos = door
	exit_x = 668.0 if start_left else -28.0
	position = Vector2(-18.0 if start_left else 658.0, sidewalk_y)


func _ready() -> void:
	var arch: String = str(event_data.get("archetype", "rational"))
	var is_reg: bool = bool(event_data.get("is_regular", false))
	var has_ai: bool = (arch == "ai_devotee" or arch == "trend_chaser")
	var shirt: Color = ARCHETYPE_COLORS.get(arch, Color("#475569"))

	sprite = AnimatedSprite2D.new()
	sprite.sprite_frames = PixelArt.build_character_sprite_frames("npc_" + arch, shirt, false, has_ai, is_reg)
	sprite.position = Vector2(0, -10)
	sprite.play("walk_right")
	add_child(sprite)

	box_sprite = Sprite2D.new()
	box_sprite.texture = PixelArt.get_delivery_box_texture()
	box_sprite.scale = Vector2(0.55, 0.55)
	box_sprite.position = Vector2(8, -9)
	box_sprite.visible = false
	add_child(box_sprite)

	bubble_lbl = Label.new()
	bubble_lbl.text = str(event_data.get("bubble", ""))
	bubble_lbl.add_theme_font_size_override("font_size", 7)
	bubble_lbl.add_theme_color_override("font_color", Color("#1c1917"))
	bubble_lbl.add_theme_color_override("font_outline_color", Color("#ffffff"))
	bubble_lbl.add_theme_constant_override("outline_size", 2)
	bubble_lbl.position = Vector2(-28, -32)
	bubble_lbl.visible = false
	add_child(bubble_lbl)


func _process(delta: float) -> void:
	if not GameState.is_open:
		queue_free()
		return
	if GameState.modal_paused or not GameState.active_consult.is_empty():
		sprite.play("idle_" + facing)
		return

	var spd := 78.0 * float(GameState.sim_speed)

	match phase:
		Phase.ENTERING:
			if _move_toward(Vector2(door_pos.x, door_pos.y + 12.0), spd * delta):
				phase = Phase.TO_SHELF
		Phase.TO_SHELF:
			if _move_toward(shelf_pos, spd * delta):
				phase = Phase.BROWSING
				timer = 0.65 / float(GameState.sim_speed)
				sprite.play("idle_up")
		Phase.BROWSING:
			timer -= delta
			if timer <= 0.0:
				box_sprite.visible = true
				phase = Phase.TO_COUNTER
		Phase.TO_COUNTER:
			if _move_toward(counter_pos, spd * delta):
				phase = Phase.WAITING_CHECKOUT
				sprite.play("idle_down")
				GameState.enqueue_customer_at_counter(event_data)
		Phase.WAITING_CHECKOUT:
			if GameState.completed_checkout_ids.has(event_data["id"]):
				phase = Phase.PAYING
				timer = 0.45
				bubble_lbl.visible = true
		Phase.PAYING:
			timer -= delta
			if timer <= 0.0:
				phase = Phase.EXITING
		Phase.EXITING:
			if absf(position.y - sidewalk_y) > 4.0:
				_move_toward(Vector2(door_pos.x, sidewalk_y), spd * delta)
			else:
				if _move_toward(Vector2(exit_x, sidewalk_y), spd * delta):
					queue_free()


func _move_toward(target: Vector2, step: float) -> bool:
	var diff := target - position
	var dist := diff.length()
	if dist <= step + 1.5:
		position = target
		return true
	var v := diff / dist
	position += v * step
	if absf(v.x) > absf(v.y):
		facing = "right" if v.x > 0.0 else "left"
	else:
		facing = "down" if v.y > 0.0 else "up"
	sprite.play("walk_" + facing)
	return false
