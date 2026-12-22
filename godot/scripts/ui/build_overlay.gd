extends Control
class_name BuildOverlay
## Build mode: floor tiles plus a preview of the held piece that follows the cursor.

const PX := ShopWorld.TILE * 2.0 # one tile on screen under the 2x camera

var hover := Vector2i(-1, -1)


func _ready() -> void:
	position = ShopWorld.FLOOR_ORIGIN * 2.0
	size = Vector2(GameState.FLOOR_COLS, GameState.FLOOR_ROWS) * PX
	visible = false
	GameState.layout_changed.connect(queue_redraw)


## Tile for the piece's top-left corner so that the piece sits centred under the cursor.
func anchor() -> Vector2i:
	var held := GameState.get_build_held()
	var fp := GameState.footprint(str(held["def_id"]), 0, 0, _rot(held)).size
	return (hover - (fp - Vector2i.ONE) / 2).clamp(Vector2i.ZERO, Vector2i(GameState.FLOOR_COLS, GameState.FLOOR_ROWS) - fp)


func turn() -> void:
	GameState.rotate_build(hover)
	queue_redraw()


func _rot(held: Dictionary) -> int:
	return 0 if held["def_id"] == "counter" else GameState.build_rot


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouse:
		var t := Vector2i((event.position / PX).floor()).clamp(Vector2i.ZERO, Vector2i(GameState.FLOOR_COLS - 1, GameState.FLOOR_ROWS - 1))
		if t != hover:
			hover = t
			queue_redraw()
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			var at := hover if GameState.get_build_held().is_empty() else anchor()
			GameState.handle_floor_tile_click(at.x, at.y)
			accept_event()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			turn()
			accept_event()


func _unhandled_key_input(event: InputEvent) -> void:
	if visible and event.is_pressed() and not event.is_echo() and event is InputEventKey and event.keycode == KEY_R:
		turn()


func _draw() -> void:
	if GameState.data.is_empty():
		return
	for x in range(GameState.FLOOR_COLS + 1):
		draw_rect(Rect2(x * PX - 1, 0, 2, size.y), Color(1, 1, 1, 0.22))
	for y in range(GameState.FLOOR_ROWS + 1):
		draw_rect(Rect2(0, y * PX - 1, size.x, 2), Color(1, 1, 1, 0.22))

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
