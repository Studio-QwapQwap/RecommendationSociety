extends Control
class_name BuildOverlay
## Build mode: floor tiles plus a preview of the held piece that follows the cursor.

const PX := ShopWorld.TILE * 2.0 # one tile on screen under the 2x camera

var hover := Vector2i(-1, -1)
var world: ShopWorld
var drag_from := Vector2.ZERO
var dragged := false
var touching := false # a finger that went down on the floor, not on a button
var finger := Vector2.ZERO # where it is on the screen: the mouse pointer may be somewhere else
var good := Vector2i(-1, -1) # where the piece from the box would stand well
var shown := "" # the piece the view has been moved for


## Stays glued to the floor while the camera moves.
func _process(delta: float) -> void:
	if not visible:
		return
	var view := world.get_viewport().get_canvas_transform()
	position = view * ShopWorld.FLOOR_ORIGIN
	scale = view.get_scale() * 0.5
	size = Vector2(GameState.FLOOR_COLS, GameState.floor_rows()) * PX
	if good.x >= 0:
		queue_redraw() # it glows
	# A piece carried to the edge of a small screen takes the view with it
	if UiStyle.touch and touching and not GameState.get_build_held().is_empty() and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		var at := finger
		var full := UiStyle.screen()
		var push := Vector2(float(at.x > full.x - 44) - float(at.x < 44), float(at.y > full.y - 130) - float(at.y < 100))
		if push != Vector2.ZERO:
			world.pan(push * 160.0 * delta)
			_aim(get_global_transform().affine_inverse() * finger)


func _ready() -> void:
	visible = false
	GameState.layout_changed.connect(func():
		_find_good_spot()
		queue_redraw()
	)


func _find_good_spot() -> void:
	good = Vector2i(-1, -1)
	if GameState.data.is_empty() or not Diner.on() or not Diner.here.unpacking():
		shown = ""
		return
	good = Diner.here.good_spot()
	var key := str(Diner.here.kept()["setup"]["boxes"][0]["id"])
	if good.x < 0 or shown == key:
		return
	shown = key
	var fp := _good_rect()
	hover = good + (fp.size - Vector2i.ONE) / 2
	world.look_at_spot(ShopWorld.FLOOR_ORIGIN + (Vector2(fp.position) + fp.size * 0.5) * ShopWorld.TILE)


func _good_rect() -> Rect2i:
	return GameState.footprint(GameState.build_place_def_id, good.x, good.y, 0)


## Tile for the piece's top-left corner so that the piece sits centred under the cursor.
func anchor() -> Vector2i:
	var held := GameState.get_build_held()
	var fp := GameState.footprint(str(held["def_id"]), 0, 0, _rot(held)).size
	return (hover - (fp - Vector2i.ONE) / 2).clamp(Vector2i.ZERO, Vector2i(GameState.FLOOR_COLS, GameState.floor_rows()) - fp)


func turn() -> void:
	GameState.rotate_build(hover)
	queue_redraw()


func _rot(held: Dictionary) -> int:
	return 0 if held["def_id"] == "counter" else GameState.build_rot


func _aim(at: Vector2) -> void:
	var t := Vector2i((at / PX).floor()).clamp(Vector2i.ZERO, Vector2i(GameState.FLOOR_COLS - 1, GameState.floor_rows() - 1))
	if t != hover:
		hover = t
		queue_redraw()


## Puts the held piece where the preview stands (touch screens confirm with a button).
func put_down() -> void:
	if hover.x < 0:
		GameState.toast_emitted.emit("바닥을 눌러 놓을 자리를 먼저 고르세요.")
		return
	var at := anchor()
	GameState.handle_floor_tile_click(at.x, at.y)


func _gui_input(event: InputEvent) -> void:
	if UiStyle.touch:
		_touch_input(event)
		return
	if event is InputEventMouse:
		_aim(event.position)
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			var at := hover if GameState.get_build_held().is_empty() else anchor()
			GameState.handle_floor_tile_click(at.x, at.y)
			accept_event()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			turn()
			accept_event()


## Fingers: drag the floor to look around, tap a piece to pick it up, drag it into place.
func _touch_input(event: InputEvent) -> void:
	var holding := not GameState.get_build_held().is_empty()
	if event is InputEventMouse:
		finger = event.global_position
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		touching = event.pressed
		if event.pressed:
			drag_from = event.global_position
			dragged = false
			if holding:
				_aim(event.position)
		elif not dragged and not holding:
			_aim(event.position)
			GameState.handle_floor_tile_click(hover.x, hover.y)
		accept_event()
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		if holding:
			_aim(event.position)
		elif dragged or event.global_position.distance_to(drag_from) > 10.0:
			dragged = true
			world.pan(-event.relative * scale / world.get_viewport().get_canvas_transform().get_scale())
		accept_event()


func _unhandled_key_input(event: InputEvent) -> void:
	if visible and event.is_pressed() and not event.is_echo() and event is InputEventKey and event.keycode == KEY_R:
		turn()


func _draw() -> void:
	if GameState.data.is_empty():
		return
	for x in range(GameState.FLOOR_COLS + 1):
		draw_rect(Rect2(x * PX - 1, 0, 2, size.y), Color(1, 1, 1, 0.22))
	for y in range(GameState.floor_rows() + 1):
		draw_rect(Rect2(0, y * PX - 1, size.x, 2), Color(1, 1, 1, 0.22))

	if good.x >= 0:
		var glow := 0.55 + 0.45 * sin(Time.get_ticks_msec() / 1000.0 * TAU / 1.2)
		var px := Rect2(Vector2(_good_rect().position) * PX, Vector2(_good_rect().size) * PX)
		draw_rect(px, Color(1.0, 0.94, 0.5, 0.25 + 0.35 * glow))
		draw_rect(px.grow(2.0 + 2.0 * glow), Color("#fff0a0"), false, 3.0)

	var held := GameState.get_build_held()
	if held.is_empty():
		var o := GameState.furniture_at(hover)
		if not o.is_empty():
			_mark(GameState.object_footprint(o), Color("#e8743b") if GameState.build_mode == "remove" else Color("#f7c53b"))
		return
	if held.has("tx"):
		_mark(GameState.object_footprint(held), Color("#f7c53b"))
	if hover.x < 0:
		return
	var at := anchor()
	var fp := GameState.footprint(str(held["def_id"]), at.x, at.y, _rot(held))
	var ok := GameState.placement_error(str(held["def_id"]), at.x, at.y, _rot(held), str(held["id"])) == ""
	_mark(fp, Color("#5cae4b") if ok else Color("#d9403a"))
	var t := PixelArt.get_furniture_texture(str(held["def_id"]), _rot(held))
	var sz := t.get_size() * 2.0
	var bottom := (fp.end.y * PX) if held["def_id"] != "warm_rug" else (fp.position.y + fp.size.y / 2.0) * PX + sz.y / 2.0
	draw_texture_rect(t, Rect2(Vector2((fp.position.x + fp.size.x / 2.0) * PX - sz.x / 2.0, bottom - sz.y), sz), false, Color(1, 1, 1, 0.8) if ok else Color(1, 0.6, 0.6, 0.7))


func _mark(r: Rect2i, col: Color) -> void:
	var px := Rect2(Vector2(r.position) * PX, Vector2(r.size) * PX)
	draw_rect(px, Color(col, 0.45))
	draw_rect(px.grow(-1), col, false, 2.0)
