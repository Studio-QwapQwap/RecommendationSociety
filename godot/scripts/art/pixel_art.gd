extends Node
## Unified 3/4 Oblique Top-Down Pixel Art Generator (Godot 4.7)
## Follows create-game-assets + PixelForge discipline:
## - Strict unified 3/4 oblique perspective (top face + south front face + contact shadow)
## - Integer pixel grid, nearest filtering, shared 24-color warm-analog vs AI-cyan palette
## - 4-direction (down/up/left/right) x 4-frame walk cycles for player & 6 NPC archetypes (temp sprites ready for 1:1 PNG replacement)

const INK := Color("#2a1d17")
const SHADOW := Color(0.16, 0.11, 0.09, 0.28)

# Shared Palette Ramps
const WOOD_HI := Color("#f0d8b6")
const WOOD_MID := Color("#d4aa78")
const WOOD_DARK := Color("#9e6f41")
const WOOD_DEEP := Color("#633f22")

const TERRA_HI := Color("#f29a72")
const TERRA_MID := Color("#d96b43")
const TERRA_DARK := Color("#a34222")

const CYAN_HI := Color("#d9f7ff")
const CYAN_MID := Color("#38cdf0")
const CYAN_DARK := Color("#0284c7")
const CYAN_DEEP := Color("#0f2942")

const LEAF_HI := Color("#8ab35c")
const LEAF_MID := Color("#558038")
const LEAF_DARK := Color("#345224")

const SKIN_HI := Color("#ffdfba")
const SKIN_MID := Color("#f5c690")
const HAIR_DARK := Color("#3b261d")

const PRODUCT_COLORS := [
	Color("#d96b43"), # terracotta
	Color("#0284c7"), # cyan-blue
	Color("#d97706"), # amber
	Color("#558038"), # olive
	Color("#7c3aed"), # violet
	Color("#be123c"), # berry
]

var _cache: Dictionary = {}


func _make_img(w: int, h: int) -> Image:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	return img


func _to_tex(img: Image) -> ImageTexture:
	return ImageTexture.create_from_image(img)


func _fill_rect(img: Image, x: int, y: int, w: int, h: int, col: Color) -> void:
	var iw := img.get_width()
	var ih := img.get_height()
	for py in range(max(0, y), min(ih, y + h)):
		for px in range(max(0, x), min(iw, x + w)):
			img.set_pixel(px, py, col)


func _stroke_rect(img: Image, x: int, y: int, w: int, h: int, col: Color) -> void:
	_fill_rect(img, x, y, w, 1, col)
	_fill_rect(img, x, y + h - 1, w, 1, col)
	_fill_rect(img, x, y, 1, h, col)
	_fill_rect(img, x + w - 1, y, 1, h, col)


func _fill_ellipse(img: Image, cx: float, cy: float, rx: float, ry: float, col: Color) -> void:
	var iw := img.get_width()
	var ih := img.get_height()
	for py in range(max(0, int(cy - ry - 1)), min(ih, int(cy + ry + 2))):
		for px in range(max(0, int(cx - rx - 1)), min(iw, int(cx + rx + 2))):
			var dx := (px + 0.5 - cx) / rx
			var dy := (py + 0.5 - cy) / ry
			if dx * dx + dy * dy <= 1.0:
				var prev := img.get_pixel(px, py)
				img.set_pixel(px, py, prev.blend(col))


func get_floor_tile(theme_id: String) -> ImageTexture:
	var key := "floor_" + theme_id
	if _cache.has(key):
		return _cache[key]
	var img := _make_img(16, 16)
	match theme_id:
		"terrazzo_cream":
			_fill_rect(img, 0, 0, 16, 16, Color("#f4f1ea"))
			_stroke_rect(img, 0, 0, 16, 16, Color("#e4dfd5"))
			img.set_pixel(3, 4, Color("#d4aa78"))
			img.set_pixel(11, 3, Color("#94a3b8"))
			img.set_pixel(7, 11, Color("#d96b43"))
			img.set_pixel(13, 12, Color("#cbd5e1"))
		"cyber_cyan":
			_fill_rect(img, 0, 0, 16, 16, Color("#e6f4fb"))
			_stroke_rect(img, 0, 0, 16, 16, Color("#c3e2f5"))
			_fill_rect(img, 1, 1, 14, 1, Color("#f2faff"))
		"vintage_checker":
			_fill_rect(img, 0, 0, 8, 8, Color("#fbf0d0"))
			_fill_rect(img, 8, 8, 8, 8, Color("#fbf0d0"))
			_fill_rect(img, 8, 0, 8, 8, Color("#e6cfa0"))
			_fill_rect(img, 0, 8, 8, 8, Color("#e6cfa0"))
		_:
			# warm_oak plank tile (seamless 16x16)
			_fill_rect(img, 0, 0, 16, 16, Color("#efe0c4"))
			_fill_rect(img, 0, 7, 16, 1, Color("#dec7a1"))
			_fill_rect(img, 0, 15, 16, 1, Color("#dec7a1"))
			_fill_rect(img, 7, 0, 1, 7, Color("#e3cea9"))
			_fill_rect(img, 15, 8, 1, 7, Color("#e3cea9"))
			_fill_rect(img, 1, 1, 5, 1, Color("#f6ebd5"))
			_fill_rect(img, 9, 9, 5, 1, Color("#f6ebd5"))
	var tex := _to_tex(img)
	_cache[key] = tex
	return tex


## Unified 3/4 Top-Down Display Shelf (44x30 px) with live stock visual & highlight
func get_shelf_texture(stock_count: int, color_idx: int, is_ai_top: bool, highlight_green: bool = false) -> ImageTexture:
	var shown := mini(8, maxi(0, stock_count))
	var key := "shelf_%d_%d_%s_%s" % [shown, color_idx % PRODUCT_COLORS.size(), str(is_ai_top), str(highlight_green)]
	if _cache.has(key):
		return _cache[key]
	var img := _make_img(44, 30)
	# Contact shadow
	_fill_rect(img, 2, 27, 40, 3, SHADOW)
	# Outer frame (3/4 oblique: top surface y=2..8, front face y=8..27)
	_fill_rect(img, 2, 2, 40, 25, WOOD_DARK)
	_stroke_rect(img, 1, 1, 42, 27, Color("#16a34a") if highlight_green else INK)
	# Top horizontal rim (lightest)
	_fill_rect(img, 2, 2, 40, 5, CYAN_MID if is_ai_top else WOOD_HI)
	_fill_rect(img, 2, 6, 40, 1, CYAN_DARK if is_ai_top else WOOD_MID)
	# Interior recess for 2 merchandise tiers
	_fill_rect(img, 4, 8, 36, 7, WOOD_DEEP)
	_fill_rect(img, 4, 15, 36, 2, WOOD_MID) # upper shelf ledge
	_fill_rect(img, 4, 17, 36, 7, WOOD_DEEP)
	_fill_rect(img, 4, 24, 36, 2, WOOD_MID) # lower shelf ledge
	# Stocked product boxes (3/4 mini boxes on both tiers)
	var pcol: Color = PRODUCT_COLORS[color_idx % PRODUCT_COLORS.size()]
	var pcol_hi := pcol.lightened(0.28)
	var pcol_dk := pcol.darkened(0.22)
	for i in range(shown):
		var tier := i / 4
		var col := i % 4
		var bx := 6 + col * 8
		var by := (10 if tier == 0 else 19)
		_fill_rect(img, bx, by, 7, 5, pcol)
		_fill_rect(img, bx, by, 7, 2, pcol_hi)
		_fill_rect(img, bx, by + 4, 7, 1, pcol_dk)
		_stroke_rect(img, bx - 1, by - 1, 9, 7, INK)
	var tex := _to_tex(img)
	_cache[key] = tex
	return tex


## Unified 3/4 Top-Down Checkout Counter (44x30 px) with angled POS screen
func get_counter_texture() -> ImageTexture:
	if _cache.has("counter"):
		return _cache["counter"]
	var img := _make_img(44, 30)
	_fill_rect(img, 2, 27, 40, 3, SHADOW)
	# Base front wood panel
	_fill_rect(img, 2, 11, 40, 16, WOOD_DARK)
	_fill_rect(img, 5, 14, 15, 10, WOOD_DEEP)
	_fill_rect(img, 24, 14, 15, 10, WOOD_DEEP)
	# Top counter surface (3/4 oblique top face)
	_fill_rect(img, 1, 5, 42, 7, WOOD_HI)
	_fill_rect(img, 1, 11, 42, 2, WOOD_MID)
	_stroke_rect(img, 1, 5, 42, 23, INK)
	# POS Monitor sitting on left top of counter
	_fill_rect(img, 5, 1, 12, 8, CYAN_DEEP)
	_stroke_rect(img, 4, 0, 14, 9, INK)
	_fill_rect(img, 6, 2, 10, 5, CYAN_MID)
	_fill_rect(img, 7, 3, 4, 2, CYAN_HI)
	# Barcode scanner mat on right
	_fill_rect(img, 25, 7, 10, 3, Color("#475569"))
	_fill_rect(img, 27, 8, 6, 1, Color("#ef4444")) # laser slit
	var tex := _to_tex(img)
	_cache["counter"] = tex
	return tex


## Unified 3/4 Top-Down Office PC Desk (44x28 px)
func get_office_pc_texture() -> ImageTexture:
	if _cache.has("office_pc"):
		return _cache["office_pc"]
	var img := _make_img(44, 28)
	_fill_rect(img, 2, 25, 40, 3, SHADOW)
	# Desk front & legs
	_fill_rect(img, 3, 14, 38, 11, WOOD_DARK)
	_fill_rect(img, 6, 17, 10, 8, WOOD_DEEP)
	# Desk 3/4 tabletop
	_fill_rect(img, 2, 7, 40, 8, WOOD_MID)
	_fill_rect(img, 2, 7, 40, 2, WOOD_HI)
	_stroke_rect(img, 1, 6, 42, 20, INK)
	# Desktop PC monitor (3/4 facing south)
	_fill_rect(img, 13, 1, 16, 10, CYAN_DEEP)
	_stroke_rect(img, 12, 0, 18, 11, INK)
	_fill_rect(img, 14, 2, 14, 7, CYAN_DARK)
	_fill_rect(img, 15, 3, 10, 2, CYAN_HI)
	_fill_rect(img, 15, 6, 7, 1, CYAN_MID)
	# Keyboard + coffee mug
	_fill_rect(img, 14, 11, 13, 3, Color("#e2e8f0"))
	_fill_rect(img, 32, 9, 4, 4, TERRA_MID)
	var tex := _to_tex(img)
	_cache["office_pc"] = tex
	return tex


## Unified 3/4 Top-Down Cardboard Delivery Box (18x18 px)
func get_delivery_box_texture() -> ImageTexture:
	if _cache.has("delivery_box"):
		return _cache["delivery_box"]
	var img := _make_img(18, 18)
	_fill_rect(img, 2, 15, 14, 3, SHADOW)
	# Top flap (3/4 oblique)
	_fill_rect(img, 2, 2, 14, 6, Color("#e8ba78"))
	# Front face
	_fill_rect(img, 2, 8, 14, 8, Color("#c78f4a"))
	# Packing tape stripe
	_fill_rect(img, 7, 2, 4, 10, Color("#f7dfaa"))
	_fill_rect(img, 2, 7, 14, 1, WOOD_DARK)
	_stroke_rect(img, 1, 1, 16, 15, INK)
	var tex := _to_tex(img)
	_cache["delivery_box"] = tex
	return tex


## Unified 3/4 Top-Down Decor Prop Sprites
func get_decor_texture(def_id: String) -> ImageTexture:
	var key := "decor_" + def_id
	if _cache.has(key):
		return _cache[key]
	var img := _make_img(28, 28)
	match def_id:
		"monstera_plant":
			_fill_ellipse(img, 14, 24, 9, 3, SHADOW)
			# Terracotta pot (3/4 rim + tapered body)
			_fill_rect(img, 8, 16, 12, 9, TERRA_MID)
			_fill_rect(img, 7, 14, 14, 3, TERRA_HI)
			_stroke_rect(img, 7, 14, 14, 11, INK)
			# Leaves
			_fill_ellipse(img, 9, 10, 6, 5, LEAF_MID)
			_fill_ellipse(img, 19, 10, 6, 5, LEAF_MID)
			_fill_ellipse(img, 14, 6, 6, 5, LEAF_HI)
			_fill_rect(img, 13, 10, 2, 5, LEAF_DARK)
		"chalk_aboard":
			_fill_ellipse(img, 14, 25, 10, 3, SHADOW)
			_fill_rect(img, 5, 4, 18, 20, WOOD_DARK)
			_stroke_rect(img, 4, 3, 20, 22, INK)
			_fill_rect(img, 7, 6, 14, 14, Color("#1f2937"))
			_fill_rect(img, 9, 9, 10, 2, Color("#fde047"))
			_fill_rect(img, 9, 13, 7, 2, Color("#f8fafc"))
		"ai_holo_stand":
			_fill_ellipse(img, 14, 24, 10, 3, Color(0.0, 0.72, 0.85, 0.35))
			_fill_rect(img, 8, 18, 12, 6, CYAN_DEEP)
			_stroke_rect(img, 7, 17, 14, 8, INK)
			_fill_rect(img, 5, 3, 18, 14, Color(0.22, 0.80, 0.94, 0.55))
			_stroke_rect(img, 5, 3, 18, 14, CYAN_HI)
			_fill_rect(img, 8, 6, 12, 2, CYAN_HI)
			_fill_rect(img, 8, 10, 8, 2, Color("#ffffff"))
		"warm_rug":
			img = _make_img(44, 28)
			_fill_rect(img, 2, 2, 40, 24, TERRA_MID)
			_stroke_rect(img, 1, 1, 42, 26, TERRA_DARK)
			_fill_rect(img, 6, 6, 32, 16, WOOD_HI)
			_stroke_rect(img, 6, 6, 32, 16, TERRA_HI)
		"neon_lamp":
			_fill_ellipse(img, 14, 25, 7, 3, SHADOW)
			_fill_rect(img, 10, 22, 8, 3, Color("#44403c"))
			_fill_rect(img, 13, 11, 2, 11, Color("#57534e"))
			_fill_rect(img, 7, 3, 14, 9, Color("#fde047"))
			_fill_rect(img, 9, 4, 10, 3, Color("#fef9c3"))
			_stroke_rect(img, 6, 2, 16, 11, Color("#b45309"))
		_:
			_fill_rect(img, 6, 6, 16, 16, WOOD_MID)
			_stroke_rect(img, 5, 5, 18, 18, INK)
	var tex := _to_tex(img)
	_cache[key] = tex
	return tex


## 4-Direction x 4-Frame Pixel Character SpriteFrames (24x24, bottom-center pivot, clean temp walk sprites)
## dir: "down" | "up" | "left" | "right"
func build_character_sprite_frames(role_key: String, shirt_col: Color, has_apron: bool, has_ai_phone: bool, is_regular: bool) -> SpriteFrames:
	var cache_key := "sf_%s_%s_%s_%s" % [role_key, shirt_col.to_html(false), str(has_apron), str(has_ai_phone)]
	if _cache.has(cache_key):
		return _cache[cache_key]

	var sf := SpriteFrames.new()
	if sf.has_animation("default"):
		sf.remove_animation("default")

	var dirs: Array[String] = ["down", "up", "left", "right"]
	for d: String in dirs:
		var anim_idle: String = "idle_" + d
		var anim_walk: String = "walk_" + d
		sf.add_animation(anim_idle)
		sf.set_animation_speed(anim_idle, 4.0)
		sf.add_frame(anim_idle, _draw_char_frame(d, 0, shirt_col, has_apron, has_ai_phone, is_regular))

		sf.add_animation(anim_walk)
		sf.set_animation_speed(anim_walk, 8.0)
		sf.set_animation_loop(anim_walk, true)
		for f in range(4):
			sf.add_frame(anim_walk, _draw_char_frame(d, f, shirt_col, has_apron, has_ai_phone, is_regular))

	_cache[cache_key] = sf
	return sf


func _draw_char_frame(dir: String, frame: int, shirt: Color, has_apron: bool, has_ai_phone: bool, is_regular: bool) -> ImageTexture:
	var img := _make_img(24, 24)
	# Walk bob & alternating feet
	var bob := -1 if (frame == 1 or frame == 3) else 0
	var left_leg_y := 19 + (-1 if frame == 1 else 0)
	var right_leg_y := 19 + (-1 if frame == 3 else 0)

	# Ground contact shadow
	_fill_ellipse(img, 12, 22, 6, 2.2, SHADOW)

	# Legs (dark trousers)
	_fill_rect(img, 9, left_leg_y, 2, 4, INK)
	_fill_rect(img, 13, right_leg_y, 2, 4, INK)

	# Torso (3/4 top-down proportion)
	var ty := 12 + bob
	_fill_rect(img, 7, ty, 10, 8, shirt)
	_fill_rect(img, 7, ty, 10, 2, shirt.lightened(0.18))
	_stroke_rect(img, 6, ty - 1, 12, 9, INK)

	# Shopkeeper apron
	if has_apron and dir != "up":
		_fill_rect(img, 9, ty + 2, 6, 5, Color("#fffbeb"))

	# Head
	var hy := 4 + bob
	_fill_rect(img, 7, hy, 10, 8, SKIN_HI)
	_fill_rect(img, 7, hy + 6, 10, 2, SKIN_MID)
	_stroke_rect(img, 6, hy - 1, 12, 10, INK)

	# Hair cap
	_fill_rect(img, 7, hy - 1, 10, 3, HAIR_DARK)
	if dir == "up":
		_fill_rect(img, 7, hy + 1, 10, 6, HAIR_DARK)
	elif dir == "down":
		img.set_pixel(9, hy + 4, INK)
		img.set_pixel(14, hy + 4, INK)
	elif dir == "left":
		_fill_rect(img, 13, hy + 1, 4, 4, HAIR_DARK)
		img.set_pixel(8, hy + 4, INK)
	elif dir == "right":
		_fill_rect(img, 7, hy + 1, 4, 4, HAIR_DARK)
		img.set_pixel(15, hy + 4, INK)

	# Glowing AI smartphone in hand for AI-dependent citizens
	if has_ai_phone:
		var px := 17 if dir != "left" else 4
		_fill_rect(img, px, ty + 1, 3, 4, CYAN_MID)
		img.set_pixel(px + 1, ty + 2, CYAN_HI)

	# Warm golden regular star badge overhead
	if is_regular:
		_fill_rect(img, 11, maxi(0, hy - 4), 2, 2, Color("#f59e0b"))

	return _to_tex(img)


## Soft radial light texture for cozy 2D PointLight2D ambiance
func get_soft_light_texture() -> ImageTexture:
	if _cache.has("soft_light"):
		return _cache["soft_light"]
	var size := 64
	var img := _make_img(size, size)
	var half := size * 0.5
	for y in range(size):
		for x in range(size):
			var dist := Vector2(x + 0.5 - half, y + 0.5 - half).length() / half
			var a := clampf(1.0 - dist, 0.0, 1.0)
			a = a * a
			img.set_pixel(x, y, Color(1.0, 0.94, 0.80, a))
	var tex := _to_tex(img)
	_cache["soft_light"] = tex
	return tex


## Warm dark-espresso horizontal vignette scrim for the Title Screen (no purple AI gradients!)
func get_title_scrim_texture() -> ImageTexture:
	if _cache.has("title_scrim"):
		return _cache["title_scrim"]
	var w := 128
	var h := 4
	var img := _make_img(w, h)
	for x in range(w):
		var t := float(x) / float(w - 1)
		# Strong warm espresso anchor on left 0..0.38, smooth fade to clear pixel shop on right
		var alpha := clampf(pow(1.0 - t, 1.75) * 0.90, 0.04, 0.88)
		var col := Color(0.11, 0.08, 0.06, alpha)
		for y in range(h):
			img.set_pixel(x, y, col)
	var tex := _to_tex(img)
	_cache["title_scrim"] = tex
	return tex

