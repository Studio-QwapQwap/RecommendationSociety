extends Walker
class_name Courier
## Brings what was ordered: the van stops outside, the box goes to the fridge, and what was in it shows one by one.
## Only to look at. The goods are in the fridge already, so nothing waits for this.

const PACE := 128.0
const UNPACK := 0.38 # seconds between two kinds of goods

var world: DinerWorld
var goods: Array = [] # [[ingredient id, how many]]
var fridge := ""
var van: Sprite2D
var box: Sprite2D
var stage := "wait"
var left := 0.0


func _ready() -> void:
	find_path = world.guest_path
	position = ShopWorld.DOOR_POS + Vector2(0, -50)
	visible = false
	sprite = AnimatedSprite2D.new()
	sprite.sprite_frames = PixelArt.get_character_frames("cit-9")
	sprite.position = PixelArt.CHAR_OFFSET
	add_child(sprite)
	box = Sprite2D.new()
	box.texture = PixelArt.tex("prop_box")
	box.position = Vector2(0, -34)
	add_child(box)
	van = Sprite2D.new()
	van.texture = PixelArt.tex("van_chain" if not Diner.here.hq().is_empty() else "van_market")
	van.position = Vector2(690, 82)
	world.bg_layer.add_child(van)
	var tw := van.create_tween()
	tw.tween_property(van, "position:x", 372.0, 1.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func():
		SoundFx.play_box_pickup()
		visible = true
		stage = "in"
	)


func _exit_tree() -> void:
	if is_instance_valid(van):
		van.queue_free()


func _process(delta: float) -> void:
	if not world.rects.has(fridge): # the kitchen was moved around meanwhile
		stage = "out"
	match stage:
		"in":
			if _walk_to(world.stands[fridge], PACE * delta):
				facing = "up"
				sprite.play("idle_up")
				stage = "unpack"
				left = 0.1
		"unpack":
			left -= delta
			if left > 0.0:
				return
			if goods.is_empty():
				box.visible = false
				stage = "out"
				return
			_put_in(goods.pop_front())
			left = UNPACK
		"out":
			if _walk_to(ShopWorld.DOOR_POS + Vector2(0, -50), PACE * delta):
				stage = "gone"
				visible = false
				var tw := van.create_tween()
				tw.tween_property(van, "position:x", -60.0, 1.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
				tw.tween_callback(queue_free)


## The picture hops from the box into the fridge, the number rises above it.
func _put_in(what: Array) -> void:
	SoundFx.play_shelf_stock()
	var r: Rect2 = world.rects[fridge]
	var to := Vector2(r.get_center().x, r.end.y - 22.0)
	var pic := Sprite2D.new()
	pic.texture = PixelArt.tex("ing_" + str(what[0]))
	pic.position = position + box.position
	world.fx_layer.add_child(pic)
	var hop := pic.create_tween()
	hop.tween_property(pic, "position", (pic.position + to) * 0.5 + Vector2(0, -14), 0.16).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	hop.tween_property(pic, "position", to, 0.16).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	hop.tween_callback(pic.queue_free)
	var l := world._make_world_label("%s +%d" % [Diner.here.ingredient(what[0])["name_ko"], what[1]], to + Vector2(-60, -34), 8, Color("#fff0a0"), Vector2(120, 12))
	l.add_theme_color_override("font_outline_color", PixelArt.INK)
	l.add_theme_constant_override("outline_size", 8)
	world.fx_layer.add_child(l)
	var tw := l.create_tween()
	tw.tween_property(l, "position:y", l.position.y - 16.0, 0.9)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.3).set_delay(0.6)
	tw.tween_callback(l.queue_free)
