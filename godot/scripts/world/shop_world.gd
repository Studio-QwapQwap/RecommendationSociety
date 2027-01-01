extends Node2D
class_name ShopWorld
## Playable 2D Top-Down Pixel Art Shop World (640x360 logical world @ integer 2x zoom = 1280x720)
## Unified 3/4 oblique top-down tiles, Y-sorted furniture & characters, soft 2D lamps & day->sunset lighting.

signal request_open_office_pc
signal request_office_tab(tab: String)
signal request_open_checkout
signal request_open_shelf(shelf: Dictionary)
signal nearby_prompt_changed(prompt: String)

const WORLD_W := 640
const WORLD_H := 360 # of the first shop; a bigger one adds rows at the front, see world_h()
const TILE := 16.0
const FLOOR_ORIGIN := Vector2(40.0, 184.0)

const DELIVERY_POS := Vector2(98.0, 166.0)
const ROOM_DARK := 0.2 # how dim the room is before opening time
const DOOR_POS := Vector2(320.0, 146.0)
const INSIDE := Vector2(320.0, 160.0) # the first step inside the door
const STREET_Y := 98.0 # where people walk past
const OFFICE_PC_POS := Vector2(542.0, 164.0)
const CONSULT_WISH := Vector2(320.0, 234.0)
const NAV_CELL := Vector2(4.0, 8.0)
const BODY_HALF_W := 28.0 # shelves, counter and desk

var camera: Camera2D
var looking := false # the player dragged the view away from the shopkeeper
var celebrating := false
var press_at := Vector2.INF
var panned := false
var bg_layer: Node2D
var rug_layer: Node2D
var ysort_layer: Node2D
var fx_layer: Node2D
var canvas_mod: CanvasModulate

var player: ShopPlayer
var stocker: StockerNpc
var consult_npc: Node2D
var ambient_peds: Array = []

var shelf_stands: Array = [] # {shelf, pos}: where to stand at each shelf
var counter_world_pos: Vector2 = Vector2(490.0, 290.0)
var active_interact_callable: Callable = Callable()
var last_prompt: String = ""
var rival_sign: Node2D
var rival_lbl: Label
var front_wall: CollisionShape2D
var sign_stars: Array = []
var button_at := Vector2.INF # where a button of the shop was last pressed, and until when clicks there are still meant for it
var button_until := 0
var sign_turn := 0 # whose #1 the billboard shows
var sign_clock := 0.0
var consult_pos := CONSULT_WISH
var decor_spots: Array = [] # where a shopper stands to look at each decoration
var nav := AStarGrid2D.new()

var billboard_top_lbl: Label
var billboard_main_lbl: Label
var shop_sign_lbl: Label
var door_status_lbl: Label
var wall_tile := "tile_wall"
var desk := "prop_pc_desk"
var pc_pos := OFFICE_PC_POS # where the office PC stands
var door_plate: ColorRect
var door_sign: Node2D # plate and words, turned over when the shop opens
var sign_open := false # what the sign says; it turns a moment after the lights
var room_dark: Array = [] # three strips over the room, taken away one after the other when the lights go on
var evening_lights: Array = []
var last_night: Node2D # stars and street light while people say what the week was like
var consult_bubble: Sprite2D
var consult_sprite: AnimatedSprite2D


func _ready() -> void:
	camera = Camera2D.new()
	camera.position = Vector2(WORLD_W * 0.5, WORLD_H * 0.5)
	camera.zoom = Vector2(2.0, 2.0) # Strict integer 2x scale -> crisp pixel art!
	add_child(camera)

	bg_layer = Node2D.new()
	rug_layer = Node2D.new()
	ysort_layer = Node2D.new()
	ysort_layer.y_sort_enabled = true
	fx_layer = Node2D.new()
	canvas_mod = CanvasModulate.new()
	canvas_mod.color = Color.WHITE

	add_child(bg_layer)
	add_child(rug_layer)
	add_child(ysort_layer)
	add_child(fx_layer)
	add_child(canvas_mod)

	_build_boundary_walls()
	_build_static_backdrop()
	_build_ambient_lights()

	player = ShopPlayer.new()
	player.position = Vector2(320.0, 166.0)
	ysort_layer.add_child(player)

	stocker = StockerNpc.new()
	stocker.world = self
	stocker.home = DELIVERY_POS + Vector2(52, 14)
	stocker.position = stocker.home
	ysort_layer.add_child(stocker)

	_build_consult_npc()
	_spawn_ambient_pedestrians()

	GameState.state_changed.connect(_refresh_dynamic_signs)
	GameState.layout_changed.connect(_rebuild_shop_floor)
	GameState.boxes_changed.connect(_rebuild_shop_floor)
	GameState.checkout_queue_changed.connect(_rebuild_shop_floor)
	GameState.consult_ready_changed.connect(_on_consult_ready_changed)
	GameState.shopper_spawned.connect(_on_shopper_spawned)
	GameState.shop_started.connect(_on_shop_started)
	GameState.sale_completed.connect(_on_sale_completed)

	if not GameState.data.is_empty():
		_rebuild_shop_floor()
		_refresh_dynamic_signs()
	else:
		_build_title_preview_scene()


## Populates a lively default shop diorama behind the Main Title Screen so the title is alive!
func _build_title_preview_scene() -> void:
	_clear_floor("warm_oak")
	_sprite(rug_layer, "prop_warm_rug", Vector2(400, 290))
	for ps in [[18, 1, 9, "rb-3"], [23, 1, 7, "au-call"], [18, 4, 5, "au-quiet"], [23, 4, 10, "au-wire"]]:
		_place(PixelArt.get_shelf_texture("shelf_unit", 0, [[ps[3], ps[2]]]), tile_rect(Rect2i(ps[0], ps[1], 4, 1)))
	_place(PixelArt.tex("prop_monstera_plant"), tile_rect(Rect2i(29, 1, 2, 1)))
	_place(PixelArt.tex("prop_neon_lamp"), tile_rect(Rect2i(29, 4, 2, 1)))
	_place(PixelArt.tex("prop_counter"), tile_rect(Rect2i(23, 7, 4, 1)))
	_stand(_new_sprite("prop_pc_desk"), pc_pos)
	_place(PixelArt.tex("prop_box"), tile_rect(Rect2i(29, 7, 2, 1)))
	player.position = tile_rect(Rect2i(23, 7, 4, 1)).get_center() + Vector2(0, -10)
	player.facing = "down"
	billboard_top_lbl.text = "AI 답으로 본 우리 가게 순위"
	rival_sign.visible = false
	billboard_main_lbl.text = "1위 %s" % GameState.product_name(GameState.brands_of("electronics")[0])
	shop_sign_lbl.text = "네오거리 작은 상점"
	door_plate.color = PixelArt.LEAF_MID
	door_status_lbl.text = "영업 중"


func world_h() -> float:
	return WORLD_H + (GameState.floor_rows() - GameState.FLOOR_ROWS) * TILE


## Shows the whole shop when it fits. A smaller screen follows the shopkeeper and leaves room for the HUD.
func aim_camera(delta: float = 1.0) -> void:
	if celebrating:
		return
	var half := UiStyle.screen() / camera.zoom * 0.5
	var goal := camera.position if looking else player.position + Vector2(0, -14)
	goal.x = _within(goal.x, half.x, WORLD_W, 0.0, 0.0)
	goal.y = _within(goal.y, half.y, world_h(), 26.0 if UiStyle.compact else 0.0, 24.0 if UiStyle.compact else 0.0)
	var at := camera.position.lerp(goal, 1.0 - exp(-7.0 * delta)) if delta < 1.0 else goal
	camera.position = goal if at.distance_to(goal) < 0.5 else at


func _within(v: float, half: float, size: float, before: float, after: float) -> float:
	var lo := half - before
	var hi := size - half + after
	return clampf(v, lo, hi) if lo < hi else (lo + hi) * 0.5


func pan(by: Vector2) -> void:
	looking = true
	camera.position += by
	aim_camera()


func look_at_spot(at: Vector2) -> void:
	pan(at - camera.position)


func set_input_blocked(blocked: bool) -> void:
	if player:
		player.input_blocked = blocked


func _build_boundary_walls() -> void:
	var walls := StaticBody2D.new()
	add_child(walls)
	var rects := [
		[Vector2(320, 145), Vector2(600, 14)], # top wall
		[Vector2(320, 348), Vector2(600, 16)], # bottom wall
		[Vector2(32, 300), Vector2(16, 320)],  # left wall
		[Vector2(608, 300), Vector2(16, 320)], # right wall
	]
	for r in rects:
		var cs := CollisionShape2D.new()
		var sh := RectangleShape2D.new()
		sh.size = r[1]
		cs.shape = sh
		cs.position = r[0]
		walls.add_child(cs)
		if r[0].y > 340:
			front_wall = cs


func _new_sprite(sprite_name: String) -> Sprite2D:
	var sp := Sprite2D.new()
	sp.texture = PixelArt.tex(sprite_name)
	return sp


func _sprite(parent: Node, sprite_name: String, pos: Vector2) -> Sprite2D:
	var sp := _new_sprite(sprite_name)
	sp.position = pos.round()
	parent.add_child(sp)
	return sp


## Puts a sprite on the floor so that its bottom edge sits 4px below `pos` and it sorts by `pos.y`.
func _stand(sp: Sprite2D, pos: Vector2, body_half_w: float = 0.0) -> Node2D:
	var root: Node2D = StaticBody2D.new() if body_half_w > 0.0 else Node2D.new()
	root.position = pos
	sp.centered = false
	sp.position = Vector2(-floorf(sp.texture.get_width() / 2.0), 4 - sp.texture.get_height())
	root.add_child(sp)
	if body_half_w > 0.0:
		var cs := CollisionShape2D.new()
		var sh := RectangleShape2D.new()
		sh.size = Vector2(body_half_w * 2.0, 14)
		cs.shape = sh
		cs.position = Vector2(0, -4)
		root.add_child(cs)
	ysort_layer.add_child(root)
	return root


func tile_rect(r: Rect2i) -> Rect2:
	return Rect2(FLOOR_ORIGIN + Vector2(r.position) * TILE, Vector2(r.size) * TILE)


## Furniture on its tiles: the sprite's bottom edge meets the front of the footprint, the body fills it.
func _place(texture: Texture2D, r: Rect2) -> Node2D:
	var root := StaticBody2D.new()
	root.position = Vector2(r.get_center().x, r.end.y - 4.0)
	var sp := Sprite2D.new()
	sp.texture = texture
	sp.centered = false
	sp.position = Vector2(-floorf(texture.get_width() / 2.0), 4 - texture.get_height())
	root.add_child(sp)
	var body := _body_rect(r)
	var sh := RectangleShape2D.new()
	sh.size = body.size
	var cs := CollisionShape2D.new()
	cs.shape = sh
	cs.position = body.get_center() - root.position
	root.add_child(cs)
	ysort_layer.add_child(root)
	return root


func _body_rect(r: Rect2) -> Rect2:
	return r.grow_individual(-3.0, -1.0, -3.0, -1.0)


func _tiled(parent: Node, tile: Texture2D, rect: Rect2) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tile
	t.stretch_mode = TextureRect.STRETCH_TILE
	t.position = rect.position
	t.size = rect.size
	t.visible = rect.has_area() # never smaller than one tile, so a room that is not there would still show one
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(t)
	return t


func _rect(parent: Node, rect: Rect2, col: Color) -> ColorRect:
	var r := ColorRect.new()
	r.position = rect.position
	r.size = rect.size
	r.color = col
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(r)
	return r


## Outlined plate with a centred label: shop signs, door sign, floor markings.
func _plate(parent: Node, rect: Rect2, col: Color, txt: String, font_sz: int, font_col: Color) -> Label:
	_rect(parent, rect.grow(1), PixelArt.INK)
	_rect(parent, rect, col)
	var l := _make_world_label(txt, rect.position, font_sz, font_col, rect.size)
	parent.add_child(l)
	return l


## What hangs on the back wall and what stands along the side walls: every kind of shop has its own.
func _wall_things() -> Array:
	return [["prop_window", 170, 133], ["prop_window", 230, 133], ["prop_clock", 278, 133], ["prop_wall_shelf", 424, 134],
		["prop_poster", 466, 135], ["prop_window", 596, 133], ["prop_poster", 28, 135]]


func _side_things() -> Array:
	return [["prop_fridge", 22, 206], ["prop_monstera_plant", 22, 244], ["prop_crates", 23, 292], ["prop_monstera_plant", 616, 206],
		["prop_fridge", 618, 262], ["prop_crates", 617, 318]]


## What the bigger shop adds along its sides.
func _more_side_things() -> Array:
	return [["prop_crates", 23, 340], ["prop_monstera_plant", 22, 398], ["prop_monstera_plant", 616, 352], ["prop_fridge", 618, 404]]


func _build_static_backdrop() -> void:
	# Screens of another shape see past the edges of the street and the floor
	_rect(bg_layer, Rect2(-900, -900, 2440, 1300), Color("#8fd7f2"))
	_rect(bg_layer, Rect2(-900, 78, 900, 1200), PixelArt.INK)
	_rect(bg_layer, Rect2(WORLD_W, 78, 900, 1200), PixelArt.INK)
	_rect(bg_layer, Rect2(-900, WORLD_H, 2440, 900), PixelArt.INK)
	# Sky, clouds and the row of neighbours
	_rect(bg_layer, Rect2(0, 0, WORLD_W, 78), Color("#8fd7f2"))
	for c in [Rect2(170, 26, 34, 6), Rect2(178, 21, 18, 6), Rect2(446, 24, 30, 6), Rect2(452, 19, 16, 6)]:
		_rect(bg_layer, c, Color.WHITE)
	for b in [["bld_workshop", 62], ["bld_books", 163], ["bld_bakery", 477], ["bld_chain", 578]]:
		_sprite(bg_layer, b[0], Vector2(b[1], 47))
	_plate(bg_layer, Rect2(30, 34, 62, 9), PixelArt.WOOD_DEEP, "골목 작은 공방", 7, Color("#fff0a0"))
	_plate(bg_layer, Rect2(546, 34, 62, 9), PixelArt.CYAN_DEEP, "알고 체인점", 7, Color("#8fd7f2"))
	rival_sign = Node2D.new() # the chain's offer on this week's #1
	bg_layer.add_child(rival_sign)
	rival_lbl = _plate(rival_sign, Rect2(541, 46, 72, 9), Color("#b8373f"), "", 6, Color("#fff0a0"))

	# GenRank street screen
	for px in [226, 410]:
		_rect(bg_layer, Rect2(px, 60, 5, 18), PixelArt.INK)
	_rect(bg_layer, Rect2(207, 24, 226, 38), PixelArt.INK)
	_rect(bg_layer, Rect2(208, 25, 224, 36), Color("#8f93ad"))
	_rect(bg_layer, Rect2(210, 27, 220, 32), PixelArt.INK)
	_rect(bg_layer, Rect2(211, 28, 218, 30), Color("#223a6b"))
	for y in range(29, 58, 3):
		_rect(bg_layer, Rect2(211, y, 218, 1), Color("#2a4478"))
	billboard_top_lbl = _make_world_label("", Vector2(211, 30), 7, Color("#8fd7f2"), Vector2(218, 10))
	billboard_main_lbl = _make_world_label("", Vector2(211, 42), 9, Color("#fff0a0"), Vector2(218, 13))
	bg_layer.add_child(billboard_top_lbl)
	bg_layer.add_child(billboard_main_lbl)

	# Road, pavement, trees and lamps
	_tiled(bg_layer, PixelArt.tex("tile_road"), Rect2(0, 78, WORLD_W, 16))
	_tiled(bg_layer, PixelArt.tex("tile_sidewalk"), Rect2(0, 92, WORLD_W, 18))
	for x in [118, 528]:
		_sprite(bg_layer, "prop_street_lamp", Vector2(x, 56))
	for x in [10, 630]:
		_sprite(bg_layer, "prop_tree", Vector2(x, 54))

	# Back wall with an open doorway
	_tiled(bg_layer, PixelArt.tex(wall_tile), Rect2(0, 124, WORLD_W, 28))
	_rect(bg_layer, Rect2(300, 122, 40, 30), PixelArt.INK)
	_rect(bg_layer, Rect2(302, 122, 36, 30), Color("#d9c7ae"))
	_rect(bg_layer, Rect2(302, 122, 5, 30), PixelArt.WOOD_MID)
	_rect(bg_layer, Rect2(333, 122, 5, 30), PixelArt.WOOD_MID)
	door_sign = Node2D.new()
	door_sign.position = Vector2(366, 136)
	bg_layer.add_child(door_sign)
	door_plate = _rect(door_sign, Rect2(-20, -5, 40, 11), PixelArt.TERRA_MID)
	door_status_lbl = _make_world_label("", Vector2(-20, -5), 7, Color.WHITE, Vector2(40, 11))
	door_sign.add_child(door_status_lbl)
	for i in range(3):
		var dark := _rect(fx_layer, Rect2([0, 213, 426][i], 124, [213, 213, 214][i], 100), Color(PixelArt.INK, 0.0))
		dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		room_dark.append(dark)
	for d in _wall_things():
		_sprite(bg_layer, d[0], Vector2(d[1], d[2]))
	bg_layer.move_child(door_sign, -1) # hangs in front of a window

	# Awning and sign hang over the pavement: people walk under them
	var front := Node2D.new()
	front.z_index = 2
	add_child(front)
	_tiled(front, PixelArt.tex("tile_awning"), Rect2(0, 110, WORLD_W, 14))
	_rect(front, Rect2(0, 109, WORLD_W, 1), PixelArt.INK)
	shop_sign_lbl = _plate(front, Rect2(236, 106, 168, 15), PixelArt.WOOD_DEEP, "", 9, Color("#fff0a0"))
	_rect(front, Rect2(236, 106, 168, 1), PixelArt.WOOD_MID)
	for x in [227, 413]: # the bigger shop's sign
		sign_stars.append(_sprite(front, "icon_star", Vector2(x, 113)))

	# Fixtures along the side walls, outside the area where furniture is placed
	for f in _side_things():
		var sp := _new_sprite(f[0])
		sp.set_meta("fixture", true)
		var root := _stand(sp, Vector2(f[1], f[2]))
		root.set_meta("fixture", true)


func _build_ambient_lights() -> void:
	for pos in [Vector2(170, 210), Vector2(320, 190), Vector2(480, 250), Vector2(300, 370)]:
		var pl := PointLight2D.new()
		pl.texture = PixelArt.get_soft_light_texture()
		pl.texture_scale = 2.6
		pl.energy = 0.0
		pl.color = Color("#ffe5b4")
		pl.position = pos
		add_child(pl)
		evening_lights.append(pl)


func _build_consult_npc() -> void:
	consult_npc = Node2D.new()
	consult_npc.position = consult_pos
	consult_npc.visible = false
	consult_sprite = AnimatedSprite2D.new()
	consult_sprite.position = PixelArt.CHAR_OFFSET
	consult_npc.add_child(consult_sprite)
	consult_bubble = Sprite2D.new()
	consult_bubble.texture = PixelArt.get_bubble_texture("emote_ask")
	consult_bubble.position = Vector2(0, -38)
	consult_npc.add_child(consult_bubble)
	ysort_layer.add_child(consult_npc)


func _spawn_ambient_pedestrians() -> void:
	for i in range(5):
		var sp := AnimatedSprite2D.new()
		var dir_right := (i % 2 == 0)
		sp.sprite_frames = PixelArt.get_character_frames("cit-%d" % (i * 2 + 1))
		sp.position = Vector2(60 + i * 120, 84 + (i % 2) * 4)
		sp.speed_scale = 0.4 # out for a stroll
		sp.play("walk_right" if dir_right else "walk_left")
		bg_layer.add_child(sp)
		ambient_peds.append({"node": sp, "vx": 22.0 if dir_right else -20.0})


## Clears everything that depends on the layout; people and wall fixtures stay.
func _clear_floor(theme_id: String) -> void:
	for ch in rug_layer.get_children():
		ch.queue_free()
	_tiled(rug_layer, PixelArt.get_floor_tile(theme_id), Rect2(0, 152, WORLD_W, world_h() - 152))
	_rect(rug_layer, Rect2(0, 152, WORLD_W, 3), Color(0.23, 0.14, 0.19, 0.28)) # shade under the wall
	_rect(rug_layer, Rect2(300, 152, 40, 13), PixelArt.INK)
	_rect(rug_layer, Rect2(301, 152, 38, 12), Color("#5cae4b"))
	_rect(rug_layer, Rect2(304, 154, 32, 8), Color("#2f7a45"))
	for ch in ysort_layer.get_children():
		if ch != player and ch != stocker and ch != consult_npc and not (ch is ShopperNpc) and not ch.has_meta("fixture"):
			ch.queue_free()


func _rebuild_shop_floor() -> void:
	if GameState.data.is_empty():
		return
	_clear_floor(str(GameState.data["layout"].get("floor_theme", "warm_oak")))
	shelf_stands.clear()
	_reset_nav()
	front_wall.position.y = world_h() - 12.0
	for s in sign_stars:
		s.visible = GameState.shop_stage() >= 2
	if GameState.shop_stage() >= 2:
		for f in _more_side_things():
			_stand(_new_sprite(f[0]), Vector2(f[1], f[2]))

	# 1. Delivery zone: floor marking + the boxes that are really waiting
	var boxes: Array = []
	for b in GameState.data.get("delivery_boxes", []):
		if not str(b["id"]) in [GameState.carrying_box_id, GameState.stocker_box_id] and not GameState.cart.has(str(b["id"])):
			boxes.append(b)
	var mark := Rect2(DELIVERY_POS.x - 38, DELIVERY_POS.y - 8, 76, 18)
	_rect(rug_layer, mark, Color("#f7c53b"))
	_rect(rug_layer, mark.grow(-2), Color("#e3ae6b"))
	for x in range(0, 72, 8):
		_rect(rug_layer, Rect2(mark.position.x + 2 + x, mark.position.y, 3, 2), PixelArt.INK)
		_rect(rug_layer, Rect2(mark.position.x + 2 + x, mark.end.y - 2, 3, 2), PixelArt.INK)
	for bi in range(boxes.size()):
		var row := bi / 4
		_stand(_new_sprite("prop_box"), DELIVERY_POS + Vector2(-27 + (bi % 4) * 18 + (row % 2) * 9, 2 + row * 0.1)).get_child(0).position.y -= 13 * row

	# 2. Office PC
	_stand(_new_sprite(desk), pc_pos, BODY_HALF_W)

	# 3. Furniture on the floor tiles. Bodies first: standing spots depend on every piece.
	var objs: Array = GameState.data["layout"]["objects"]
	for o in objs:
		if o["def_id"] != "warm_rug":
			_block_nav(_body_rect(tile_rect(GameState.object_footprint(o))))
	consult_pos = Vector2(_nearest_free_cell(CONSULT_WISH)) * NAV_CELL
	consult_npc.position = consult_pos

	var carried := GameState.get_carried_item()
	for shelf in GameState.get_shelves():
		var r := tile_rect(GameState.object_footprint(shelf))
		shelf_stands.append({"shelf": shelf, "pos": _standing_spot(r)})
		var goods := []
		var sold_out := false
		var has_top := false
		for item_id in shelf["items"]:
			var item := GameState.find_item(str(item_id))
			goods.append([item["brand_id"], int(item["stock"])])
			sold_out = sold_out or int(item["stock"]) <= 0
			has_top = has_top or GameState.is_top(item)
		var target := not carried.is_empty() and GameState.shelf_accepts(shelf, str(carried["id"]))
		var texture := PixelArt.get_shelf_texture(str(shelf["def_id"]), int(shelf["rot"]), goods, target)
		var body := _place(texture, r)
		var half := texture.get_width() / 2
		var narrow := half < 12
		var txt := "빈 칸"
		if sold_out:
			txt = "품절"
		elif goods.size() == 1:
			txt = "%d개" % goods[0][1]
		elif goods.size() > 1:
			txt = "%d종" % goods.size()
		_plate(body, Rect2(-8, -4, 16, 8) if narrow else Rect2(half - 21, -4, 20, 8), Color("#b8373f") if sold_out else PixelArt.INK, txt, 6, Color("#fff0a0"))
		if shelf.has("corner"):
			var corner_name := str(Catalog.corner(shelf["corner"]).get("name_ko", ""))
			var wide := 10.0 + 7.0 * corner_name.length()
			_rect(body, Rect2(-wide * 0.5 - 1, -13 - texture.get_height(), wide + 2, 12), PixelArt.INK)
			_plate(body, Rect2(-wide * 0.5, -12 - texture.get_height(), wide, 10), PixelArt.LEAF_MID, corner_name, 7, Color.WHITE)
		if has_top:
			var tag := _new_sprite("icon_antenna")
			tag.texture = PixelArt.get_bubble_texture("icon_antenna")
			tag.position = Vector2(0 if half < 20 else 12 - half, -3 - texture.get_height() - (14 if shelf.has("corner") else 0))
			body.add_child(tag)

	decor_spots.clear()
	for o in objs:
		if o["kind"] == "shelf":
			continue
		var r := tile_rect(GameState.object_footprint(o))
		var texture := PixelArt.get_furniture_texture(str(o["def_id"]), int(o["rot"]))
		if o["def_id"] == "warm_rug":
			var rug := Sprite2D.new()
			rug.texture = texture
			rug.position = r.get_center()
			rug_layer.add_child(rug)
			continue
		_place(texture, r)
		if o["kind"] == "counter":
			counter_world_pos = Vector2(r.get_center().x, r.position.y - 4.0)
			if GameState.has_cashier():
				var clerk := AnimatedSprite2D.new()
				clerk.sprite_frames = PixelArt.get_character_frames("staff-cashier")
				clerk.play("idle_up")
				clerk.position = PixelArt.CHAR_OFFSET
				var spot := Node2D.new()
				spot.position = Vector2(r.get_center().x - 16.0, r.end.y + 8.0)
				spot.add_child(clerk)
				ysort_layer.add_child(spot)
		else:
			decor_spots.append(_standing_spot(r))


## In front of a piece if there is room, otherwise behind it or beside it.
func _standing_spot(r: Rect2) -> Vector2:
	var c := r.get_center()
	for p in [Vector2(c.x, r.end.y + 8.0), Vector2(c.x, r.position.y - 8.0), Vector2(r.position.x - 8.0, c.y), Vector2(r.end.x + 8.0, c.y)]:
		var cell := Vector2i((p / NAV_CELL).round())
		if nav.region.has_point(cell) and not nav.is_point_solid(cell) and not nav.get_id_path(_nearest_free_cell(DOOR_POS), cell).is_empty():
			return Vector2(cell) * NAV_CELL
	return Vector2(c.x, r.end.y + 8.0)


func _on_sale_completed(gain: int) -> void:
	var pop := Node2D.new()
	pop.position = counter_world_pos + Vector2(0, -26)
	pop.z_index = 5
	var coin := _new_sprite("icon_coin")
	coin.position = Vector2(-26, 0)
	pop.add_child(coin)
	var l := _make_world_label("+₩%s" % GameState.format_won(gain), Vector2(-18, -7), 9, Color("#fff0a0"))
	l.add_theme_color_override("font_outline_color", PixelArt.INK)
	l.add_theme_constant_override("outline_size", 8)
	pop.add_child(l)
	fx_layer.add_child(pop)
	var tw := create_tween()
	tw.tween_property(pop, "position:y", pop.position.y - 16.0, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.9)
	tw.tween_property(pop, "modulate:a", 0.0, 0.25)
	tw.tween_callback(pop.queue_free)


# === WALKABLE GRID (rebuilt from the furniture actually placed) ===
func _reset_nav() -> void:
	nav.region = Rect2i(12, 20, 137, 23 + (GameState.floor_rows() - GameState.FLOOR_ROWS) * 2)
	nav.cell_size = NAV_CELL
	nav.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	nav.update()
	nav.fill_solid_region(nav.region, false)
	_block_nav(Rect2(pc_pos.x - BODY_HALF_W, pc_pos.y - 11.0, BODY_HALF_W * 2.0, 14.0))


## Marks the feet positions that would overlap a furniture body as blocked.
func _block_nav(body: Rect2) -> void:
	var r := body.grow_individual(6.5, 2.0, 6.5, 8.0)
	var a := Vector2i((r.position / NAV_CELL).ceil())
	var b := Vector2i((r.end / NAV_CELL).floor())
	nav.fill_solid_region(Rect2i(a, b - a + Vector2i.ONE).intersection(nav.region))


func _nearest_free_cell(p: Vector2) -> Vector2i:
	var last := nav.region.end - Vector2i.ONE
	var c := Vector2i((p / NAV_CELL).round()).clamp(nav.region.position, last)
	if not nav.is_point_solid(c):
		return c
	var best := c
	var best_d := INF
	for reach in [8, 200]: # nearly always a few steps away
		for x in range(maxi(nav.region.position.x, c.x - reach), mini(last.x, c.x + reach) + 1):
			for y in range(maxi(nav.region.position.y, c.y - reach), mini(last.y, c.y + reach) + 1):
				var d := p.distance_squared_to(Vector2(x, y) * NAV_CELL)
				if d < best_d and not nav.is_point_solid(Vector2i(x, y)):
					best_d = d
					best = Vector2i(x, y)
		if best_d < INF:
			break
	return best


## The way over the shop floor.
func find_path(from: Vector2, to: Vector2) -> PackedVector2Array:
	var pts := _straighten(nav.get_point_path(_nearest_free_cell(from), _nearest_free_cell(to)))
	if pts.size() > 1:
		pts.remove_at(0)
	# Finish on the exact spot unless it lies inside furniture
	if not pts.is_empty() and pts[-1].distance_to(to) < NAV_CELL.y:
		pts[-1] = to
	return pts


## The way for people from the street: whoever is outside comes along the pavement and in through the door, and leaves the same way.
func guest_path(from: Vector2, to: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	var in_front := Vector2(INSIDE.x, STREET_Y)
	var starts_in := from.y >= INSIDE.y - 1.0
	if to.y >= INSIDE.y - 1.0:
		if starts_in:
			return find_path(from, to)
		if absf(from.x - INSIDE.x) > 1.0:
			out.append(in_front)
		out.append(INSIDE)
		out.append_array(find_path(INSIDE, to))
		return out
	if starts_in:
		out = find_path(from, INSIDE)
	if starts_in or from.y > STREET_Y + 1.0:
		out.append(in_front)
	out.append(to)
	return out


## Long straight walks in place of the little steps from cell to cell.
func _straighten(pts: PackedVector2Array) -> PackedVector2Array:
	if pts.size() < 3:
		return pts
	var corners := PackedVector2Array([pts[0]])
	for i in range(1, pts.size() - 1):
		if not (pts[i] - pts[i - 1]).is_equal_approx(pts[i + 1] - pts[i]):
			corners.append(pts[i])
	corners.append(pts[-1])
	var out := PackedVector2Array([corners[0]])
	var at := 0
	while at < corners.size() - 1:
		var next := corners.size() - 1
		while next > at + 1 and not _is_clear(corners[at], corners[next]):
			next -= 1
		out.append(corners[next])
		at = next
	return out


func _is_clear(a: Vector2, b: Vector2) -> bool:
	var n := ceili(a.distance_to(b) / 3.0)
	for i in range(n + 1):
		var p := a.lerp(b, float(i) / maxi(1, n)) / NAV_CELL
		for c in [Vector2i(p.floor()), Vector2i(p.ceil()), Vector2i(floori(p.x), ceili(p.y)), Vector2i(ceili(p.x), floori(p.y))]:
			if not nav.region.has_point(c) or nav.is_point_solid(c):
				return false
	return true


## Nearest shelf the given test accepts ({} when there is none).
func _nearest_shelf(from: Vector2, accepts: Callable) -> Dictionary:
	var best := {}
	for s in shelf_stands:
		if accepts.call(s["shelf"]) and (best.is_empty() or from.distance_to(s["pos"]) < from.distance_to(best["pos"])):
			best = s
	return best


## Where the carried box should go: a shelf already showing the product, otherwise a free slot.
func _carried_shelf() -> Dictionary:
	return shelf_for(GameState.get_carried_item(), player.position)


func shelf_for(item: Dictionary, from: Vector2) -> Dictionary:
	var id := str(item.get("id", ""))
	var home := _nearest_shelf(from, func(o): return o["items"].has(id))
	if home.is_empty(): # a corner's own shelves come before the others
		home = _nearest_shelf(from, func(o): return o.get("corner", "") == GameState.corner_of(item) and GameState.shelf_accepts(o, id))
	return home if not home.is_empty() else _nearest_shelf(from, func(o): return GameState.shelf_accepts(o, id))


func _carried_shelf_pos() -> Vector2:
	return _carried_shelf().get("pos", player.position)


## HUD shortcuts and clicks never act at a distance: the shopkeeper walks over first.
func walk_and_do(spot: String) -> void:
	if player.input_blocked:
		return
	looking = false
	if GameState.build_mode != "none":
		GameState.set_build_mode("none")
	var goal := Vector2.ZERO
	var act := Callable()
	match spot:
		"pc":
			goal = pc_pos + Vector2(-12, 20)
			act = func(): request_open_office_pc.emit()
		"box":
			goal = DELIVERY_POS + Vector2(12, 14)
			act = func(): GameState.pickup_delivery_box()
		"shelf":
			var to := _carried_shelf()
			if to.is_empty():
				GameState.toast_emitted.emit("빈 진열 칸이 없습니다. 매대를 더 놓거나 진열 상품을 빼 주세요.")
				return
			goal = to["pos"]
			act = func(): GameState.stock_carried_box(to["shelf"])
		"door":
			goal = DOOR_POS + Vector2(0, 22)
			act = func(): GameState.open_business_day()
		"consult":
			goal = consult_pos + Vector2(0, 14)
			act = func():
				if GameState.consult_ready:
					GameState.trigger_consult()
		"advise":
			var who := deciding_shopper()
			if who == null:
				return
			goal = who.position + Vector2(20 if who.position.x < player.position.x else -20, 0)
			act = func():
				if is_instance_valid(who) and who.deciding:
					who.hear_advice()
		"counter":
			goal = counter_world_pos + Vector2(0, 28)
			act = func(): request_open_checkout.emit()
	player.follow_path(find_path(player.position, goal), act)


func _refresh_dynamic_signs() -> void:
	if GameState.data.is_empty():
		return
	var open := GameState.open_corners()
	var turn: Dictionary = open[sign_turn % open.size()] if not open.is_empty() else {}
	var top := GameState.get_top_trend_item(str(turn.get("id", "")))
	if not GameState.is_measured(top) and open.size() > 1: # no ranking there: the next corner with one
		top = GameState.get_top_trend_item()
		turn = open[0]
	var week := str(GameState.data["active_edition_week"])
	billboard_top_lbl.text = "AI 답으로 본 우리 가게 순위  %s 주차" % week if GameState.is_measured_shop() else "GenRank 추천 순위  %s 주차%s" % [week, "" if GameState.data_label() == "실제 데이터" else "  (테스트 데이터)"]
	if not top.is_empty():
		billboard_main_lbl.text = ("" if open.size() < 2 else "%s " % turn["name_ko"]) + "1위 %s" % (top["name_ko"] if open.size() < 2 else GameState.short_name(top))
	var rival := int(top.get("rival_price", 0))
	rival_sign.visible = rival > 0
	rival_lbl.text = "%s %s원" % [GameState.short_name(top), GameState.format_won(rival)]
	shop_sign_lbl.text = str(GameState.data["shop_name"])
	_write_door_sign()


func _write_door_sign() -> void:
	door_plate.color = PixelArt.LEAF_MID if sign_open else PixelArt.TERRA_MID
	door_status_lbl.text = "영업 중" if sign_open else "준비 중"


## Lights on from left to right, then the sign turns over and the bell rings. At closing time the other way round.
func _open_or_close(open: bool) -> void:
	sign_open = open
	for i in range(3):
		var strip := create_tween()
		strip.tween_interval(0.16 * i if open else 0.5)
		if open:
			strip.tween_callback(SoundFx.play_click)
			strip.tween_property(room_dark[i], "color:a", 0.0, 0.05)
			strip.tween_property(room_dark[i], "color:a", ROOM_DARK * 0.6, 0.05) # a tube that flickers once
		strip.tween_property(room_dark[i], "color:a", 0.0 if open else ROOM_DARK, 0.08 if open else 0.6)
	var turn := create_tween()
	turn.tween_interval(0.55 if open else 0.1)
	turn.tween_property(door_sign, "scale:x", 0.0, 0.12)
	turn.tween_callback(func():
		_write_door_sign()
		if open:
			SoundFx.play_doorbell()
			_say_open()
	)
	turn.tween_property(door_sign, "scale:x", 1.0, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _say_open() -> void:
	var l := _make_world_label("영업 시작!", door_sign.position + Vector2(-50, -8), 11, Color("#fff0a0"), Vector2(100, 16))
	l.add_theme_color_override("font_outline_color", PixelArt.INK)
	l.add_theme_constant_override("outline_size", 10)
	fx_layer.add_child(l)
	var tw := l.create_tween()
	tw.tween_property(l, "position:y", l.position.y + 16.0, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.9)
	tw.tween_property(l, "modulate:a", 0.0, 0.3)
	tw.tween_callback(l.queue_free)


func _on_shop_started() -> void:
	sign_open = GameState.is_open
	for d in room_dark:
		d.color.a = 0.0 if sign_open else ROOM_DARK
	if player:
		player.position = Vector2(320.0, 168.0)
		player.facing = "down"
		player.stop()
	end_last_night()
	for ch in ysort_layer.get_children():
		if ch is ShopperNpc:
			ch.queue_free()
	_rebuild_shop_floor()
	_refresh_dynamic_signs()


func _on_consult_ready_changed(is_ready: bool) -> void:
	consult_sprite.sprite_frames = PixelArt.get_character_frames(str(GameState.get_consult_citizen()["id"]))
	consult_sprite.play("idle_down")
	consult_npc.visible = is_ready or not GameState.active_consult.is_empty()


func _stand_for(ev: Dictionary, item_id: String) -> Vector2:
	var stands := shelf_stands.filter(func(s): return s["shelf"]["items"].has(item_id))
	return stands[absi(str(ev["id"]).hash()) % stands.size()]["pos"] if not stands.is_empty() else counter_world_pos


func shopper_by_citizen(cit_id: String) -> ShopperNpc:
	for ch in ysort_layer.get_children():
		if ch is ShopperNpc and str(ch.event_data["citizen_id"]) == cit_id and ch.phase < ShopperNpc.Phase.EXITING:
			return ch
	return null


## Somebody just became a regular: the camera leans in for a moment.
func _celebrate_regular(npc: ShopperNpc) -> void:
	SoundFx.play_consult_chime()
	npc._hop()
	var home := camera.position
	var half := UiStyle.screen() / 6.0 # half the view at 3x
	celebrating = true
	var at := npc.position + Vector2(0, -14)
	at = Vector2(_within(at.x, half.x, WORLD_W, 0, 0), _within(at.y, half.y, world_h(), 0, 0))
	var badge := _make_world_label("♥ 새 단골 %s님!" % npc.event_data["citizen_name"], npc.position + Vector2(-70, -84), 11, Color("#fff0a0"), Vector2(140, 16))
	badge.add_theme_color_override("font_outline_color", PixelArt.INK)
	badge.add_theme_constant_override("outline_size", 10)
	fx_layer.add_child(badge)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(camera, "zoom", Vector2(3, 3), 0.3).set_trans(Tween.TRANS_SINE)
	tw.tween_property(camera, "position", at, 0.3).set_trans(Tween.TRANS_SINE)
	tw.chain().tween_interval(1.4)
	tw.chain().tween_property(camera, "zoom", Vector2(2, 2), 0.3).set_trans(Tween.TRANS_SINE)
	tw.tween_property(camera, "position", home, 0.3).set_trans(Tween.TRANS_SINE)
	tw.tween_property(badge, "modulate:a", 0.0, 0.3)
	tw.chain().tween_callback(func():
		badge.queue_free()
		celebrating = false
	)


## The morning after the builders: a look over the new floor, with confetti, and back to the shopkeeper.
func celebrate_growth() -> void:
	SoundFx.play_consult_chime()
	celebrating = true
	var half := UiStyle.screen() / camera.zoom * 0.5
	var home := camera.position
	var at := Vector2(_within(320.0, half.x, WORLD_W, 0, 0), _within(world_h(), half.y, world_h(), 0, 0))
	var badge := _make_world_label("가게가 넓어졌어요!" if Catalog.opened_by(GameState.shop_stage()).is_empty() else "%s 코너가 열렸어요!" % Catalog.opened_by(GameState.shop_stage())["name_ko"], at + Vector2(-110, 26), 14, Color("#fff0a0"), Vector2(220, 20))
	badge.add_theme_color_override("font_outline_color", PixelArt.INK)
	badge.add_theme_constant_override("outline_size", 12)
	badge.modulate.a = 0.0
	badge.z_index = 6
	fx_layer.add_child(badge)
	var colors := [Color("#f7c53b"), Color("#e2604a"), Color("#4a9fdf"), Color("#5cae4b"), Color("#f08aa8")]
	for i in range(44):
		var bit := _rect(fx_layer, Rect2(at.x + randf_range(-half.x, half.x), at.y - half.y - randf_range(6, 90), 3, 2 + i % 2), colors[i % colors.size()])
		var fall := create_tween()
		fall.tween_interval(0.6)
		fall.tween_property(bit, "position", bit.position + Vector2(randf_range(-20, 20), half.y * 2.0 + 100.0), randf_range(1.6, 2.6))
		fall.tween_callback(bit.queue_free)
	var tw := create_tween()
	tw.tween_property(camera, "position", at, 0.8).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_property(badge, "modulate:a", 1.0, 0.4).set_delay(0.5)
	tw.tween_interval(1.8)
	tw.tween_property(camera, "position", home, 0.6).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_property(badge, "modulate:a", 0.0, 0.3)
	tw.tween_callback(func():
		badge.queue_free()
		celebrating = false
	)


## The end of the week: night falls, and these people come and stand in front of the door.
func start_last_night(ids: Array, closed: bool) -> Array:
	end_last_night()
	last_night = Node2D.new()
	fx_layer.add_child(last_night)
	for i in range(16):
		_rect(last_night, Rect2(206.0 + fmod(i * 61.0, 226.0), 2.0 + fmod(i * 7.0, 19.0), 1 + i % 2, 1 + i % 2), Color("#fff6c8"))
	for x in [118.0, 528.0] if closed else [118.0, 528.0, 320.0]:
		var pl := PointLight2D.new()
		pl.texture = PixelArt.get_soft_light_texture()
		pl.texture_scale = 2.2
		pl.color = Color("#ffd890")
		pl.energy = 0.9
		pl.position = Vector2(x, 60.0 if x != 320.0 else 110.0)
		last_night.add_child(pl)
	for p in ambient_peds:
		p["node"].visible = false
	for ch in ysort_layer.get_children():
		if ch is ShopperNpc:
			ch.queue_free()
	door_plate.color = PixelArt.INK if closed else door_plate.color
	door_status_lbl.text = "영업 종료"
	player.stop()
	player.position = Vector2(320.0, 168.0)
	player.facing = "up"
	player.sprite.play("idle_up")
	looking = false
	celebrating = true # the camera stays on the street
	var half := UiStyle.screen() / camera.zoom * 0.5
	var at := Vector2(320.0, _within(96.0, half.y, world_h(), 26.0 if UiStyle.compact else 0.0, 0.0))
	create_tween().tween_property(camera, "position", at, 0.8).set_trans(Tween.TRANS_SINE)
	var out: Array = []
	for i in range(ids.size()):
		var g := NightGuest.new()
		g.event_data = {"citizen_id": ids[i], "kind": "night"}
		var side := -1.0 if i % 2 == 0 else 1.0
		g.goal = Vector2(320.0 + (i - (ids.size() - 1) * 0.5) * 36.0, 98.0 + (i % 2) * 5.0)
		g.position = Vector2(g.goal.x + side * (150.0 + i * 12.0), g.goal.y)
		last_night.add_child(g)
		out.append(g)
	return out


func end_last_night() -> void:
	if last_night == null:
		return
	last_night.queue_free()
	last_night = null
	celebrating = false
	for p in ambient_peds:
		p["node"].visible = true
	_refresh_dynamic_signs()


## Somebody about to leave over a price, nearest to the shopkeeper (null when there is nobody).
func deciding_shopper() -> ShopperNpc:
	var best: ShopperNpc = null
	for ch in ysort_layer.get_children():
		if ch is ShopperNpc and ch.deciding and (best == null or ch.position.distance_to(player.position) < best.position.distance_to(player.position)):
			best = ch
	return best


func _on_shopper_spawned(ev: Dictionary) -> void:
	var npc := ShopperNpc.new()
	var target_shelf := _stand_for(ev, str(ev.get("item_id", "")))
	if str(ev.get("put_back_id", "")) != "":
		npc.second_shelf_pos = target_shelf
		target_shelf = _stand_for(ev, str(ev["put_back_id"]))
	npc.setup(ev, target_shelf, counter_world_pos, DOOR_POS, (randi() % 2 == 0))
	npc.find_path = guest_path
	npc.shelf_of = _stand_for
	npc.neighbours = shopper_by_citizen
	npc.regular_moment.connect(func(): _celebrate_regular(npc))
	# Every other shopper stops to look at a decoration first
	var pick := absi(str(ev["id"]).hash())
	if not decor_spots.is_empty() and pick % 2 == 0:
		npc.decor_pos = decor_spots[(pick / 2) % decor_spots.size()]
	if ev.get("from_consult", false):
		npc.start_inside(consult_pos, ev["kind"] == "buy")
	ysort_layer.add_child(npc)


## Somebody hammering a button that has just gone does not mean the floor below it.
func after_button(event: InputEventMouseButton) -> bool:
	if Time.get_ticks_msec() > button_until or event.position.distance_to(button_at) > 30.0:
		return false
	button_until = Time.get_ticks_msec() + 450
	return true


func _unhandled_input(event: InputEvent) -> void:
	if player == null or player.input_blocked or GameState.build_mode != "none":
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_E:
		if active_interact_callable.is_valid():
			active_interact_callable.call()
			get_viewport().set_input_as_handled()
		elif not Diner.on(): # from afar: what the button with the [E] does
			if GameState.is_open:
				if GameState.consult_ready and GameState.active_consult.is_empty():
					walk_and_do("consult")
			elif GameState.carrying_box_id != "":
				walk_and_do("shelf")
			elif not GameState.waiting_boxes().is_empty():
				walk_and_do("box")
	elif UiStyle.touch and event is InputEventMouseMotion and press_at != Vector2.INF:
		if panned or event.position.distance_to(press_at) > 10.0:
			panned = true
			pan(-event.relative / camera.zoom)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if after_button(event):
			return
		# A finger may be starting to drag the view, so a tap only counts once it is lifted
		if event.pressed == UiStyle.touch:
			press_at = event.position if event.pressed else Vector2.INF
			panned = false
			return
		var was_tap := not UiStyle.touch or (press_at != Vector2.INF and not panned)
		press_at = Vector2.INF
		if not was_tap:
			return
		looking = false
		var world_click: Vector2 = get_viewport().get_canvas_transform().affine_inverse() * event.position
		if world_click.y >= 146.0 and world_click.y <= world_h() - 15.0:
			# Direct click shortcuts on key zones!
			if consult_npc.visible and world_click.distance_to(consult_pos) < 28.0:
				walk_and_do("consult")
			elif not GameState.checkout_queue.is_empty() and world_click.distance_to(counter_world_pos + Vector2(0, 14)) < 36.0:
				walk_and_do("counter")
			elif deciding_shopper() != null and world_click.distance_to(deciding_shopper().position + Vector2(0, -12)) < 22.0:
				walk_and_do("advise")
			elif pc_available() and world_click.distance_to(pc_pos) < 32.0:
				walk_and_do("pc")
			elif not GameState.is_open and not GameState.waiting_boxes().is_empty() and world_click.distance_to(DELIVERY_POS) < 36.0:
				walk_and_do("box")
			else:
				player.follow_path(find_path(player.position, world_click))


func _process(delta: float) -> void:
	aim_camera(minf(delta, 0.1))
	if GameState.is_open != sign_open and not GameState.data.is_empty():
		_open_or_close(GameState.is_open)
	for d in room_dark:
		d.size.y = world_h() - 124.0
	sign_clock += delta
	if sign_clock > 6.0:
		sign_clock = 0.0
		sign_turn += 1
		if not GameState.data.is_empty() and GameState.open_corners().size() > 1:
			_refresh_dynamic_signs()
	consult_bubble.position.y = -38.0 + 1.0 - cos(Time.get_ticks_msec() / 1000.0 * TAU / 0.8)
	# Ambient street walkers
	for p in ambient_peds:
		var n: AnimatedSprite2D = p["node"]
		var vx: float = p["vx"]
		n.position.x += vx * delta
		if n.position.x > WORLD_W + 20:
			n.position.x = -16
		elif n.position.x < -20:
			n.position.x = WORLD_W + 16

	# Live business day tick
	if GameState.is_open:
		GameState.tick_business_day(delta)

	# Day -> Sunset -> Evening CanvasModulate lighting! (Keep warm golden hour on Title preview)
	if GameState.data.is_empty():
		canvas_mod.color = Color("#ffe8cc")
	elif last_night != null:
		canvas_mod.color = canvas_mod.color.lerp(NightGuest.NIGHT, 1.0 - exp(-2.5 * delta))
		door_status_lbl.text = "영업 종료" # the sign turns with the billboard, back to the usual words
	elif GameState.is_open and GameState.clock_hour >= 17.0:
		var t := clampf((GameState.clock_hour - 17.0) / 4.0, 0.0, 1.0)
		canvas_mod.color = Color.WHITE.lerp(Color("#ffd1a4") if GameState.clock_hour < 19.5 else Color("#aebcd6"), t * 0.45)
	else:
		canvas_mod.color = Color.WHITE
	var night := clampf((GameState.clock_hour - 17.0) / 4.0, 0.0, 1.0) if GameState.is_open else 0.0
	for pl in evening_lights:
		pl.energy = 0.3 * night if last_night == null else (0.0 if GameState.is_closed_down() else 0.7)

	# Contextual [E] Proximity Interaction Detection
	_update_proximity_prompt()


## During opening hours the PC only helps when somebody is there to unpack the order.
func pc_available() -> bool:
	return not GameState.is_open or GameState.has_staff("stocker")


func _update_proximity_prompt() -> void:
	var next_prompt := ""
	var next_cb := Callable()

	if player and not player.input_blocked and GameState.build_mode == "none" and not GameState.data.is_empty():
		var pp := player.global_position
		if consult_npc.visible and pp.distance_to(consult_pos) < 42.0:
			next_prompt = "[E] 손님 상담하기 (상품 추천 대화)"
			next_cb = func(): GameState.trigger_consult()
		elif deciding_shopper() != null and pp.distance_to(deciding_shopper().position) < 36.0:
			next_prompt = "[E] 망설이는 손님에게 권하기"
			next_cb = func():
				var who := deciding_shopper()
				if who != null:
					who.hear_advice()
		elif not GameState.checkout_queue.is_empty() and pp.distance_to(counter_world_pos) < 52.0:
			next_prompt = "[E] 바코드 계산대 열기 (%d명 대기)" % GameState.checkout_queue.size()
			next_cb = func(): request_open_checkout.emit()
		elif GameState.carrying_box_id != "":
			var item_name := str(GameState.get_carried_item().get("name_ko", ""))
			var carried_id := str(GameState.get_carried_item().get("id", ""))
			var near := _nearest_shelf(pp, func(o): return GameState.shelf_accepts(o, carried_id))
			if not near.is_empty() and pp.distance_to(near["pos"]) < 34.0:
				next_prompt = "[E] 「%s」 진열하기" % item_name + (" (박스 %d개 더)" % GameState.cart.size() if not GameState.cart.is_empty() else "")
				next_cb = func(): GameState.stock_carried_box(near["shelf"])
			else:
				next_prompt = "「%s」 박스 — 초록 테두리 진열대로 옮기세요!" % item_name
		elif not GameState.is_open and not GameState.waiting_boxes().is_empty() and pp.distance_to(DELIVERY_POS) < 46.0:
			next_prompt = "[E] 배송 박스 들기 (%d개 대기)" % GameState.waiting_boxes().size()
			next_cb = func(): GameState.pickup_delivery_box()
		elif pc_available() and pp.distance_to(pc_pos) < 46.0:
			next_prompt = "[E] 사무실 PC에서 추가 발주하기" if GameState.is_open else "[E] 사무실 PC 열기 (발주·가격·시장·직원)"
			next_cb = func(): request_open_office_pc.emit()
		elif not GameState.is_open and pp.distance_to(DOOR_POS) < 38.0:
			next_prompt = "[E] 가게 문 열고 영업 시작!"
			next_cb = func(): GameState.open_business_day()

		elif not GameState.is_open:
			var near := _nearest_shelf(pp, func(_o): return true)
			if not near.is_empty() and pp.distance_to(near["pos"]) < 22.0:
				var shelf: Dictionary = near["shelf"]
				next_prompt = "[E] %s 진열 상품 고르기 (%d/%d칸)" % [FurnitureCatalog.find(str(shelf["def_id"]))["name_ko"], shelf["items"].size(), GameState.shelf_slots(shelf)]
				next_cb = func(): request_open_shelf.emit(shelf)

	active_interact_callable = next_cb
	if next_prompt != last_prompt:
		last_prompt = next_prompt
		nearby_prompt_changed.emit(next_prompt)


## World text is laid out at 2x and scaled down, so under the 2x camera it lands 1:1 on screen pixels.
func _make_world_label(txt: String, pos: Vector2, font_sz: int, col: Color, box: Vector2 = Vector2.ZERO) -> Label:
	var l := Label.new()
	l.text = txt
	l.position = pos
	l.scale = Vector2(0.5, 0.5)
	UiStyle.set_font(l, font_sz * 2)
	l.add_theme_color_override("font_color", col)
	if box != Vector2.ZERO:
		l.size = box * 2.0
		l.custom_minimum_size = box * 2.0
		l.clip_text = true
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l
