extends Node2D
class_name ShopWorld
## Playable 2D Top-Down Pixel Art Shop World (640x360 logical world @ integer 2x zoom = 1280x720)
## Unified 3/4 oblique top-down tiles, Y-sorted furniture & characters, soft 2D lamps & day->sunset lighting.

signal request_open_office_pc
signal request_open_checkout
signal nearby_prompt_changed(prompt: String)

const WORLD_W := 640
const WORLD_H := 360
const GRID_COLS := 6
const GRID_ROWS := 3
const CELL_W := 76.0
const CELL_H := 46.0
const GRID_ORIGIN := Vector2(92.0, 192.0)

const DELIVERY_POS := Vector2(98.0, 166.0)
const DOOR_POS := Vector2(320.0, 146.0)
const OFFICE_PC_POS := Vector2(542.0, 164.0)
const CONSULT_POS := Vector2(320.0, 224.0)

var camera: Camera2D
var bg_layer: Node2D
var rug_layer: Node2D
var ysort_layer: Node2D
var fx_layer: Node2D
var canvas_mod: CanvasModulate

var player: ShopPlayer
var consult_npc: Node2D
var ambient_peds: Array = []

var shelf_world_positions: Array = []
var counter_world_pos: Vector2 = Vector2(490.0, 290.0)
var active_interact_callable: Callable = Callable()
var last_prompt: String = ""

# Street billboard labels updated dynamically
var billboard_top_lbl: Label
var billboard_main_lbl: Label
var shop_sign_lbl: Label
var door_status_lbl: Label
var door_bg_rect: ColorRect
var menu_board_bg: ColorRect
var menu_board_lbl: Label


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

	_build_consult_npc()
	_spawn_ambient_pedestrians()

	GameState.state_changed.connect(_refresh_dynamic_signs)
	GameState.layout_changed.connect(_rebuild_shop_floor)
	GameState.boxes_changed.connect(_rebuild_shop_floor)
	GameState.consult_ready_changed.connect(_on_consult_ready_changed)
	GameState.shopper_spawned.connect(_on_shopper_spawned)
	GameState.shop_started.connect(_on_shop_started)

	if not GameState.data.is_empty():
		_rebuild_shop_floor()
		_refresh_dynamic_signs()
	else:
		_build_title_preview_scene()


## Populates a lively default shop diorama behind the Main Title Screen so the title is alive!
func _build_title_preview_scene() -> void:
	for ch in rug_layer.get_children():
		ch.queue_free()
	var floor_rect := TextureRect.new()
	floor_rect.texture = PixelArt.get_floor_tile("warm_oak")
	floor_rect.stretch_mode = TextureRect.STRETCH_TILE
	floor_rect.position = Vector2(0, 152)
	floor_rect.size = Vector2(WORLD_W, WORLD_H - 152)
	rug_layer.add_child(floor_rect)

	var rug := Sprite2D.new()
	rug.texture = PixelArt.get_decor_texture("warm_rug")
	rug.position = get_cell_center(3, 1)
	rug_layer.add_child(rug)

	for ch in ysort_layer.get_children():
		if ch != player and ch != consult_npc and not (ch is ShopperNpc):
			ch.queue_free()

	# Warm cozy right-side showcase (visible clearly next to left-aligned Title Menu!)
	var preview_shelves := [
		[3, 0, 7, 0, true],
		[4, 0, 6, 1, false],
		[3, 1, 5, 2, false],
		[4, 1, 8, 3, false],
	]
	for ps in preview_shelves:
		var sp := Sprite2D.new()
		sp.texture = PixelArt.get_shelf_texture(ps[2], ps[3], ps[4], false)
		sp.position = get_cell_center(ps[0], ps[1]) + Vector2(0, -10)
		ysort_layer.add_child(sp)

	var plant := Sprite2D.new()
	plant.texture = PixelArt.get_decor_texture("monstera_plant")
	plant.position = get_cell_center(5, 0) + Vector2(0, -10)
	ysort_layer.add_child(plant)

	var lamp := Sprite2D.new()
	lamp.texture = PixelArt.get_decor_texture("neon_lamp")
	lamp.position = get_cell_center(5, 1) + Vector2(0, -10)
	ysort_layer.add_child(lamp)

	var counter := Sprite2D.new()
	counter.texture = PixelArt.get_counter_texture()
	counter.position = get_cell_center(4, 2) + Vector2(0, -10)
	ysort_layer.add_child(counter)

	var pc := Sprite2D.new()
	pc.texture = PixelArt.get_office_pc_texture()
	pc.position = OFFICE_PC_POS + Vector2(0, -10)
	ysort_layer.add_child(pc)

	var box := Sprite2D.new()
	box.texture = PixelArt.get_delivery_box_texture()
	box.position = get_cell_center(5, 2) + Vector2(-8, -4)
	ysort_layer.add_child(box)

	player.position = get_cell_center(4, 2) + Vector2(0, -24)
	player.facing = "down"
	billboard_top_lbl.text = "GenRank.com  ·  LIVE RANKING CITY"
	billboard_main_lbl.text = "#1 네오프로 초경량 게이밍마우스  (AI 100%)"
	shop_sign_lbl.text = "네오거리 작은 상점"
	door_bg_rect.color = Color("#16a34a")
	door_status_lbl.text = "OPEN"
	menu_board_bg.visible = false
	menu_board_lbl.visible = false
	canvas_mod.color = Color("#fff0dc")


func set_input_blocked(blocked: bool) -> void:
	if player:
		player.input_blocked = blocked


func _build_boundary_walls() -> void:
	var walls := StaticBody2D.new()
	add_child(walls)
	var rects := [
		[Vector2(320, 145), Vector2(600, 14)], # top wall
		[Vector2(320, 348), Vector2(600, 16)], # bottom wall
		[Vector2(32, 246), Vector2(16, 210)],  # left wall
		[Vector2(608, 246), Vector2(16, 210)], # right wall
	]
	for r in rects:
		var cs := CollisionShape2D.new()
		var sh := RectangleShape2D.new()
		sh.size = r[1]
		cs.shape = sh
		cs.position = r[0]
		walls.add_child(cs)


func _build_static_backdrop() -> void:
	# 1. Sky
	var sky := ColorRect.new()
	sky.position = Vector2(0, 0)
	sky.size = Vector2(WORLD_W, 74)
	sky.color = Color("#f5ede0")
	bg_layer.add_child(sky)

	# 2. Left indie neighbor shop
	var left_bldg := ColorRect.new()
	left_bldg.position = Vector2(14, 38)
	left_bldg.size = Vector2(128, 36)
	left_bldg.color = Color("#f3d7c3")
	bg_layer.add_child(left_bldg)
	var left_roof := ColorRect.new()
	left_roof.position = Vector2(14, 38)
	left_roof.size = Vector2(128, 10)
	left_roof.color = PixelArt.TERRA_MID
	bg_layer.add_child(left_roof)
	var left_lbl := _make_world_label("골목 작은 공방", Vector2(20, 38), 7, Color.WHITE)
	bg_layer.add_child(left_lbl)

	# 3. Center GenRank Digital Billboard
	var board_border := ColorRect.new()
	board_border.position = Vector2(198, 32)
	board_border.size = Vector2(244, 38)
	board_border.color = PixelArt.CYAN_MID
	bg_layer.add_child(board_border)
	var board_bg := ColorRect.new()
	board_bg.position = Vector2(200, 34)
	board_bg.size = Vector2(240, 34)
	board_bg.color = Color("#0f172a")
	bg_layer.add_child(board_bg)

	billboard_top_lbl = _make_world_label("📡 GenRank · Day 1 트렌드 고정", Vector2(206, 36), 7, Color("#38bdf8"))
	billboard_main_lbl = _make_world_label("#1 로딩 중...", Vector2(206, 49), 8, Color("#f8fafc"))
	bg_layer.add_child(billboard_top_lbl)
	bg_layer.add_child(billboard_main_lbl)

	# 4. Right rival AI chain shop
	var right_bldg := ColorRect.new()
	right_bldg.position = Vector2(498, 38)
	right_bldg.size = Vector2(128, 36)
	right_bldg.color = Color("#dff2fe")
	bg_layer.add_child(right_bldg)
	var right_roof := ColorRect.new()
	right_roof.position = Vector2(498, 38)
	right_roof.size = Vector2(128, 10)
	right_roof.color = PixelArt.CYAN_DARK
	bg_layer.add_child(right_roof)
	var right_lbl := _make_world_label("⚡ 알고 체인점 (AI 1위 특가)", Vector2(503, 38), 7, Color.WHITE)
	bg_layer.add_child(right_lbl)

	# 5. Street Asphalt + Dashed Centerline + Warm Cobble Sidewalk
	var road := ColorRect.new()
	road.position = Vector2(0, 74)
	road.size = Vector2(WORLD_W, 18)
	road.color = Color("#cfccc6")
	bg_layer.add_child(road)
	for dx in range(10, WORLD_W, 28):
		var dash := ColorRect.new()
		dash.position = Vector2(dx, 82)
		dash.size = Vector2(14, 2)
		dash.color = Color("#f5f5f4")
		bg_layer.add_child(dash)

	var sidewalk := ColorRect.new()
	sidewalk.position = Vector2(0, 92)
	sidewalk.size = Vector2(WORLD_W, 18)
	sidewalk.color = Color("#e7dfd1")
	bg_layer.add_child(sidewalk)

	# 6. Storefront Striped Awning + Shop Name Sign + Door Sign
	var stripe_w := 16
	for sx in range(0, WORLD_W, stripe_w):
		if sx >= 288 and sx < 352:
			continue
		var st := ColorRect.new()
		st.position = Vector2(sx, 110)
		st.size = Vector2(stripe_w, 10)
		st.color = PixelArt.TERRA_MID if ((sx / stripe_w) % 2 == 0) else Color("#fffbeb")
		bg_layer.add_child(st)

	var trim := ColorRect.new()
	trim.position = Vector2(0, 120)
	trim.size = Vector2(WORLD_W, 4)
	trim.color = PixelArt.WOOD_DEEP
	bg_layer.add_child(trim)

	var sign_bg := ColorRect.new()
	sign_bg.position = Vector2(246, 98)
	sign_bg.size = Vector2(148, 14)
	sign_bg.color = Color("#4c2e1f")
	bg_layer.add_child(sign_bg)
	shop_sign_lbl = _make_world_label("나의 상점", Vector2(252, 99), 8, Color("#fef3c7"))
	shop_sign_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	shop_sign_lbl.custom_minimum_size = Vector2(136, 12)
	bg_layer.add_child(shop_sign_lbl)

	door_bg_rect = ColorRect.new()
	door_bg_rect.position = Vector2(290, 112)
	door_bg_rect.size = Vector2(60, 12)
	door_bg_rect.color = Color("#d97706")
	bg_layer.add_child(door_bg_rect)
	door_status_lbl = _make_world_label("☀️ [E] 개점", Vector2(292, 112), 7, Color.WHITE)
	door_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	door_status_lbl.custom_minimum_size = Vector2(56, 12)
	bg_layer.add_child(door_status_lbl)

	# 7. Interior Back Wall + Wainscoting + Menu Chalkboard
	var wall := ColorRect.new()
	wall.position = Vector2(0, 124)
	wall.size = Vector2(WORLD_W, 28)
	wall.color = Color("#ebe0cb")
	bg_layer.add_child(wall)

	var wainscot := ColorRect.new()
	wainscot.position = Vector2(0, 146)
	wainscot.size = Vector2(WORLD_W, 6)
	wainscot.color = PixelArt.WOOD_DARK
	bg_layer.add_child(wainscot)

	menu_board_bg = ColorRect.new()
	menu_board_bg.position = Vector2(46, 128)
	menu_board_bg.size = Vector2(146, 16)
	menu_board_bg.color = Color("#1f2937")
	bg_layer.add_child(menu_board_bg)
	menu_board_lbl = _make_world_label("전자기기 · ★3.0", Vector2(52, 130), 7, Color("#fef3c7"))
	bg_layer.add_child(menu_board_lbl)

	# 8. Welcome Mat inside entrance
	var mat := ColorRect.new()
	mat.position = Vector2(296, 152)
	mat.size = Vector2(48, 12)
	mat.color = PixelArt.WOOD_DARK
	bg_layer.add_child(mat)


func _build_ambient_lights() -> void:
	var light_tex := PixelArt.get_soft_light_texture()
	for pos in [Vector2(170, 210), Vector2(320, 190), Vector2(480, 250)]:
		var pl := PointLight2D.new()
		pl.texture = light_tex
		pl.texture_scale = 2.6
		pl.energy = 0.28
		pl.color = Color("#ffe5b4")
		pl.position = pos
		add_child(pl)


func _build_consult_npc() -> void:
	consult_npc = Node2D.new()
	consult_npc.position = CONSULT_POS
	consult_npc.visible = false

	var sp := AnimatedSprite2D.new()
	sp.sprite_frames = PixelArt.build_character_sprite_frames("consult", PixelArt.CYAN_DARK, false, true, false)
	sp.position = Vector2(0, -10)
	sp.play("idle_down")
	consult_npc.add_child(sp)

	var tag_bg := ColorRect.new()
	tag_bg.position = Vector2(-42, -36)
	tag_bg.size = Vector2(84, 13)
	tag_bg.color = PixelArt.CYAN_DARK
	consult_npc.add_child(tag_bg)

	var tag_lbl := _make_world_label("💬 [E] 상품 문의!", Vector2(-40, -35), 7, Color.WHITE)
	tag_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag_lbl.custom_minimum_size = Vector2(80, 11)
	consult_npc.add_child(tag_lbl)

	ysort_layer.add_child(consult_npc)


func _spawn_ambient_pedestrians() -> void:
	var colors := [Color("#0284c7"), Color("#d96b43"), Color("#558038"), Color("#6366f1"), Color("#d97706")]
	for i in range(5):
		var sp := AnimatedSprite2D.new()
		var dir_right := (i % 2 == 0)
		sp.sprite_frames = PixelArt.build_character_sprite_frames("amb_%d" % i, colors[i], false, i < 2, i == 4)
		sp.position = Vector2(60 + i * 120, 88 + (i % 2) * 3)
		sp.play("walk_right" if dir_right else "walk_left")
		bg_layer.add_child(sp)
		ambient_peds.append({"node": sp, "vx": 22.0 if dir_right else -20.0})


func _rebuild_shop_floor() -> void:
	if GameState.data.is_empty():
		return

	# Rebuild floor tiles inside rug_layer (drawn behind Y-sorted world)
	for ch in rug_layer.get_children():
		ch.queue_free()

	var theme_id: String = str(GameState.data["layout"].get("floor_theme", "warm_oak"))
	var floor_tex := PixelArt.get_floor_tile(theme_id)
	var floor_rect := TextureRect.new()
	floor_rect.texture = floor_tex
	floor_rect.stretch_mode = TextureRect.STRETCH_TILE
	floor_rect.position = Vector2(0, 152)
	floor_rect.size = Vector2(WORLD_W, WORLD_H - 152)
	rug_layer.add_child(floor_rect)

	# Remove old dynamic furniture from ysort_layer (keep player & consult_npc!)
	for ch in ysort_layer.get_children():
		if ch != player and ch != consult_npc and not (ch is ShopperNpc):
			ch.queue_free()

	shelf_world_positions.clear()

	# 1. Delivery Drop Zone + Stacked Physical Cardboard Boxes
	var del_zone := Node2D.new()
	del_zone.position = DELIVERY_POS
	var del_pad := ColorRect.new()
	del_pad.position = Vector2(-36, -12)
	del_pad.size = Vector2(72, 24)
	var boxes: Array = GameState.data.get("delivery_boxes", [])
	del_pad.color = Color("#fef3c7") if not boxes.is_empty() else Color("#e7dfd1")
	del_zone.add_child(del_pad)

	for bi in range(mini(4, boxes.size())):
		var bs := Sprite2D.new()
		bs.texture = PixelArt.get_delivery_box_texture()
		bs.position = Vector2(-24 + bi * 16, -4)
		del_zone.add_child(bs)

	var del_lbl := _make_world_label(
		"📦 박스 %d개 [E]" % boxes.size() if not boxes.is_empty() else "📦 배송 구역",
		Vector2(-35, 3),
		7,
		Color("#92400e") if not boxes.is_empty() else Color("#57534e")
	)
	del_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	del_lbl.custom_minimum_size = Vector2(70, 10)
	del_zone.add_child(del_lbl)
	ysort_layer.add_child(del_zone)

	# 2. Backroom Office PC Desk (StaticBody2D)
	var pc_body := StaticBody2D.new()
	pc_body.position = OFFICE_PC_POS
	var pc_sp := Sprite2D.new()
	pc_sp.texture = PixelArt.get_office_pc_texture()
	pc_sp.position = Vector2(0, -10)
	pc_body.add_child(pc_sp)
	var pc_col := CollisionShape2D.new()
	var pc_sh := RectangleShape2D.new()
	pc_sh.size = Vector2(40, 14)
	pc_col.shape = pc_sh
	pc_col.position = Vector2(0, -4)
	pc_body.add_child(pc_col)
	var pc_lbl := _make_world_label("💻 사무실 PC [E]", Vector2(-34, 4), 7, Color("#0f172a"))
	pc_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pc_lbl.custom_minimum_size = Vector2(68, 10)
	pc_body.add_child(pc_lbl)
	ysort_layer.add_child(pc_body)

	# 3. Placed Shelves, Decor, and Checkout Counter on 6x3 Grid!
	var objs: Array = GameState.data["layout"]["objects"]
	var items: Array = GameState.data["items"]

	# Rugs under everything
	for o in objs:
		if o["kind"] == "decor" and o["def_id"] == "warm_rug":
			var rp := get_cell_center(int(o["col"]), int(o["row"]))
			var rs := Sprite2D.new()
			rs.texture = PixelArt.get_decor_texture("warm_rug")
			rs.position = rp
			rug_layer.add_child(rs)

	# Sort shelves by shelf_order
	var shelves: Array = []
	for o in objs:
		if o["kind"] == "shelf":
			shelves.append(o)
	shelves.sort_custom(func(a, b): return int(a.get("shelf_order", 0)) < int(b.get("shelf_order", 0)))

	for idx in range(shelves.size()):
		var o: Dictionary = shelves[idx]
		var pos := get_cell_center(int(o["col"]), int(o["row"]))
		shelf_world_positions.append(pos + Vector2(0, 16))
		var item: Dictionary = items[idx] if idx < items.size() else {}
		var stock_cnt: int = int(item.get("stock", 0))
		var is_ai_top: bool = float(item.get("ai_visibility", 0.0)) >= 0.65

		var sb := StaticBody2D.new()
		sb.position = pos
		var sp := Sprite2D.new()
		sp.texture = PixelArt.get_shelf_texture(stock_cnt, idx, is_ai_top, GameState.carrying_box_id != "")
		sp.position = Vector2(0, -10)
		sb.add_child(sp)

		var col := CollisionShape2D.new()
		var sh := RectangleShape2D.new()
		sh.size = Vector2(40, 14)
		col.shape = sh
		col.position = Vector2(0, -4)
		sb.add_child(col)

		if not item.is_empty():
			# AI visibility pill badge on top-right
			if float(item["ai_visibility"]) >= 0.55:
				var ai_bg := ColorRect.new()
				ai_bg.position = Vector2(2, -29)
				ai_bg.size = Vector2(24, 9)
				ai_bg.color = PixelArt.CYAN_DARK
				sb.add_child(ai_bg)
				var ai_t := _make_world_label("AI %d" % int(round(float(item["ai_visibility"]) * 100.0)), Vector2(2, -30), 6, Color.WHITE)
				ai_t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				ai_t.custom_minimum_size = Vector2(24, 9)
				sb.add_child(ai_t)

			# Price & stock strip at bottom of shelf
			var strip := ColorRect.new()
			strip.position = Vector2(-28, 3)
			strip.size = Vector2(56, 10)
			strip.color = Color(0.11, 0.09, 0.08, 0.88)
			sb.add_child(strip)
			var short_name: String = str(item["name_ko"]).left(5)
			var lbl := _make_world_label("%s(%d)" % [short_name, stock_cnt], Vector2(-28, 3), 6, Color("#fca5a5") if stock_cnt <= 0 else Color("#fef3c7"))
			lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			lbl.custom_minimum_size = Vector2(56, 10)
			sb.add_child(lbl)

		ysort_layer.add_child(sb)

	# Other Decor items
	for o in objs:
		if o["kind"] == "decor" and o["def_id"] != "warm_rug":
			var dp := get_cell_center(int(o["col"]), int(o["row"]))
			var ds := Sprite2D.new()
			ds.texture = PixelArt.get_decor_texture(str(o["def_id"]))
			ds.position = dp + Vector2(0, -10)
			ysort_layer.add_child(ds)

	# Checkout Counter
	for o in objs:
		if o["kind"] == "counter":
			var cp := get_cell_center(int(o["col"]), int(o["row"]))
			counter_world_pos = cp + Vector2(0, -14)
			var cb := StaticBody2D.new()
			cb.position = cp
			var csp := Sprite2D.new()
			csp.texture = PixelArt.get_counter_texture()
			csp.position = Vector2(0, -10)
			cb.add_child(csp)
			var ccol := CollisionShape2D.new()
			var csh := RectangleShape2D.new()
			csh.size = Vector2(40, 14)
			ccol.shape = csh
			ccol.position = Vector2(0, -4)
			cb.add_child(ccol)

			var waiting := GameState.checkout_queue.size()
			var clbl_text := "💳 계산대 (%d명!)" % waiting if waiting > 0 else "💳 계산대 [E]"
			var cbg := ColorRect.new()
			cbg.position = Vector2(-28, 3)
			cbg.size = Vector2(56, 10)
			cbg.color = Color("#16a34a") if waiting > 0 else Color("#4c2e1f")
			cb.add_child(cbg)
			var clbl := _make_world_label(clbl_text, Vector2(-28, 3), 6, Color.WHITE)
			clbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			clbl.custom_minimum_size = Vector2(56, 10)
			cb.add_child(clbl)
			ysort_layer.add_child(cb)


func _refresh_dynamic_signs() -> void:
	if GameState.data.is_empty():
		return
	var top := GameState.get_top_trend_item()
	var status_tag := "LIVE" if str(GameState.data["snapshot"].get("status", "")) == "LIVE" else "TEST"
	billboard_top_lbl.text = "📡 GenRank (%s · %s) · Day %d 트렌드 고정" % [GameState.data["active_edition_week"], status_tag, int(GameState.data["day"])]
	if not top.is_empty():
		billboard_main_lbl.text = "#1 %s (AI %d%%)" % [top["name_ko"], int(round(float(top["ai_visibility"]) * 100.0))]

	shop_sign_lbl.text = str(GameState.data["shop_name"])
	door_bg_rect.color = Color("#16a34a") if GameState.is_open else Color("#d97706")
	door_status_lbl.text = "🟢 OPEN" if GameState.is_open else "☀️ [E] 개점"
	var sec: Dictionary = GameState.SECTORS.get(GameState.data["sector_id"], GameState.SECTORS["electronics"])
	menu_board_bg.visible = true
	menu_board_lbl.visible = true
	menu_board_lbl.text = "%s · ★%.1f" % [sec["name_ko"], float(GameState.data["reputation"])]


func _on_shop_started() -> void:
	if player:
		player.position = Vector2(320.0, 168.0)
		player.facing = "down"
		player.has_move_target = false
	_rebuild_shop_floor()
	_refresh_dynamic_signs()


func _on_consult_ready_changed(is_ready: bool) -> void:
	consult_npc.visible = is_ready


func _on_shopper_spawned(ev: Dictionary) -> void:
	var npc := ShopperNpc.new()
	var s_idx: int = int(ev.get("shelf_idx", 0))
	var target_shelf: Vector2 = shelf_world_positions[s_idx % shelf_world_positions.size()] if not shelf_world_positions.is_empty() else Vector2(220, 240)
	npc.setup(ev, target_shelf, counter_world_pos, DOOR_POS, (randi() % 2 == 0))
	ysort_layer.add_child(npc)


func get_cell_center(col: int, row: int) -> Vector2:
	return Vector2(
		GRID_ORIGIN.x + (float(col) + 0.5) * CELL_W,
		GRID_ORIGIN.y + (float(row) + 0.5) * CELL_H
	)


func world_to_viewport_rect(col: int, row: int) -> Rect2:
	# Exact 2x integer camera mapping from 640x360 world to 1280x720 CanvasLayer
	var x := (GRID_ORIGIN.x + float(col) * CELL_W) * 2.0
	var y := (GRID_ORIGIN.y + float(row) * CELL_H) * 2.0
	return Rect2(x + 4.0, y + 4.0, CELL_W * 2.0 - 8.0, CELL_H * 2.0 - 8.0)


func _unhandled_input(event: InputEvent) -> void:
	if player == null or player.input_blocked or GameState.build_mode != "none":
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_E:
		if active_interact_callable.is_valid():
			active_interact_callable.call()
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var world_click := get_global_mouse_position()
		if world_click.y >= 146.0 and world_click.y <= 345.0:
			# Direct click shortcuts on key zones!
			if consult_npc.visible and world_click.distance_to(CONSULT_POS) < 28.0:
				GameState.trigger_consult()
			elif not GameState.checkout_queue.is_empty() and world_click.distance_to(counter_world_pos + Vector2(0, 14)) < 36.0:
				request_open_checkout.emit()
			elif not GameState.is_open and world_click.distance_to(OFFICE_PC_POS) < 32.0:
				request_open_office_pc.emit()
			elif not GameState.is_open and not GameState.data.get("delivery_boxes", []).is_empty() and world_click.distance_to(DELIVERY_POS) < 36.0:
				GameState.pickup_delivery_box()
			else:
				player.set_click_target(world_click)


func _process(delta: float) -> void:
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
	elif GameState.is_open and GameState.clock_hour >= 17.0:
		var t := clampf((GameState.clock_hour - 17.0) / 4.0, 0.0, 1.0)
		canvas_mod.color = Color.WHITE.lerp(Color("#ffd1a4") if GameState.clock_hour < 19.5 else Color("#aebcd6"), t * 0.45)
	else:
		canvas_mod.color = Color.WHITE

	# Contextual [E] Proximity Interaction Detection
	_update_proximity_prompt()


func _update_proximity_prompt() -> void:
	var next_prompt := ""
	var next_cb := Callable()

	if player and not player.input_blocked and GameState.build_mode == "none" and not GameState.data.is_empty():
		var pp := player.global_position
		if consult_npc.visible and pp.distance_to(CONSULT_POS) < 42.0:
			next_prompt = "[E] 💬 손님 상담하기 (상품 추천 대화)"
			next_cb = func(): GameState.trigger_consult()
		elif not GameState.checkout_queue.is_empty() and pp.distance_to(counter_world_pos) < 52.0:
			next_prompt = "[E] 💳 바코드 계산대 열기 (%d명 대기)" % GameState.checkout_queue.size()
			next_cb = func(): request_open_checkout.emit()
		elif GameState.carrying_box_id != "":
			var near_shelf := false
			for sp in shelf_world_positions:
				if pp.distance_to(sp) < 46.0:
					near_shelf = true
					break
			if near_shelf:
				next_prompt = "[E] 📦 들고 있는 박스 선반에 진열하기"
				next_cb = func(): GameState.stock_carried_box()
			else:
				next_prompt = "📦 박스를 들고 있습니다 — 선반 근처로 이동해 [E]를 누르세요!"
		elif not GameState.is_open and not GameState.data.get("delivery_boxes", []).is_empty() and pp.distance_to(DELIVERY_POS) < 46.0:
			next_prompt = "[E] 📦 배송 박스 들기 (%d개 대기)" % GameState.data["delivery_boxes"].size()
			next_cb = func(): GameState.pickup_delivery_box()
		elif not GameState.is_open and pp.distance_to(OFFICE_PC_POS) < 46.0:
			next_prompt = "[E] 💻 사무실 PC 열기 (발주·가격·시장·직원)"
			next_cb = func(): request_open_office_pc.emit()
		elif not GameState.is_open and pp.distance_to(DOOR_POS) < 38.0:
			next_prompt = "[E] ☀️ 가게 문 열고 영업 시작!"
			next_cb = func(): GameState.open_business_day()

	active_interact_callable = next_cb
	if next_prompt != last_prompt:
		last_prompt = next_prompt
		nearby_prompt_changed.emit(next_prompt)


func _make_world_label(txt: String, pos: Vector2, font_sz: int, col: Color) -> Label:
	var l := Label.new()
	l.text = txt
	l.position = pos
	l.add_theme_font_size_override("font_size", font_sz)
	l.add_theme_color_override("font_color", col)
	return l
