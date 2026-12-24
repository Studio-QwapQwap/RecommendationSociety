extends ShopWorld
class_name GadgetWorld
## The electronics shop: the desk with the office PC and the boxes stand together in a stock corner left of the door,
## so that the rest of the floor belongs to the goods and the guests.

const STOCK := Rect2(40, 152, 208, 32) # between the left wall and the screen beside the door


func _ready() -> void:
	wall_tile = "tile_wall_tech"
	desk = "prop_office_desk"
	pc_pos = Vector2(210, 164)
	super()


func _wall_things() -> Array:
	return [["prop_stock_rack", 84, 146], ["prop_stock_rack", 158, 146], ["prop_clock", 276, 134], ["prop_demo_screen", 424, 137], ["prop_peg_board", 490, 137], ["prop_window", 552, 134], ["prop_window", 602, 134]]


func _side_things() -> Array:
	return [["prop_case_spinner", 21, 234], ["prop_snake_plant", 20, 288], ["prop_battery_box", 20, 330], ["prop_charge_locker", 619, 226], ["prop_snake_plant", 619, 282], ["prop_case_spinner", 620, 340]]


func _more_side_things() -> Array:
	return [["prop_charge_locker", 21, 392], ["prop_battery_box", 619, 390]]


func _clear_floor(theme_id: String) -> void:
	super(theme_id)
	_tiled(rug_layer, PixelArt.tex("tile_stock_floor"), Rect2(0, STOCK.position.y, STOCK.end.x, STOCK.size.y))
	_rect(rug_layer, Rect2(0, 152, STOCK.end.x, 3), Color(0.23, 0.14, 0.19, 0.28))
	for x in range(0, int(STOCK.end.x), 12): # tape on the floor: staff only
		_rect(rug_layer, Rect2(x, STOCK.end.y - 2, 8, 2), Color("#f7c53b"))
	var screen := Node2D.new() # keeps the corner out of sight from the door
	screen.position = Vector2(STOCK.end.x, STOCK.end.y - 2.0)
	_rect(screen, Rect2(0, -58, 8, 60), PixelArt.INK)
	_rect(screen, Rect2(1, -57, 6, 58), Color("#46587a"))
	_rect(screen, Rect2(1, -57, 6, 3), Color("#4a9fdf"))
	ysort_layer.add_child(screen)


func _reset_nav() -> void:
	super()
	_block_nav(Rect2(STOCK.end.x, STOCK.position.y, 8, STOCK.size.y))
