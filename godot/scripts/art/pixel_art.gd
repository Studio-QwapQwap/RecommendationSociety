extends Node
## Sprite access for the pixel world. The art itself is built by art_src/build_sprites.py into assets/sprites
## (one palette, top-left light, tinted outlines). This file only loads, cuts and combines it.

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

const SPRITE_DIR := "res://assets/sprites/"
const CHAR_W := 24
const CHAR_H := 30
## Feet sit on row 28 of the 30px frame, so this puts them on the node origin
const CHAR_OFFSET := Vector2(0, -13)

var _cache: Dictionary = {}


func _make_img(w: int, h: int) -> Image:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	return img


func _to_tex(img: Image) -> ImageTexture:
	return ImageTexture.create_from_image(img)


func tex(sprite_name: String) -> Texture2D:
	var key := "tex_" + sprite_name # kept: a picture drawn by hand must outlive the frame that asked for it
	if not _cache.has(key):
		_cache[key] = load(SPRITE_DIR + sprite_name + ".png")
	return _cache[key]


func _image(sprite_name: String) -> Image:
	var key := "img_" + sprite_name
	if not _cache.has(key):
		var img := tex(sprite_name).get_image()
		img.convert(Image.FORMAT_RGBA8)
		_cache[key] = img
	return _cache[key]


func get_floor_tile(theme_id: String) -> Texture2D:
	return tex("tile_" + theme_id)


## A plate of chicken: [[coat, sauce, topping]], or two of them for half and half.
func get_dish_texture(halves: Array) -> Texture2D:
	var key := "dish_%s" % str(halves)
	if not _cache.has(key):
		var looks: Array = halves.map(func(h):
			var one: Image = _image("food_%s_%s" % [h[0], h[1]]).duplicate()
			if h[2] != "none":
				one.blend_rect(_image("food_top_" + h[2]), Rect2i(Vector2i.ZERO, one.get_size()), Vector2i.ZERO)
			return one)
		if looks.size() > 1:
			looks[0].blit_rect(looks[1], Rect2i(7, 0, 7, looks[1].get_height()), Vector2i(7, 0))
		_cache[key] = _to_tex(looks[0])
	return _cache[key]


## A pizza from above, cut into 1, 2 or 4 cells of [dough, sauce, topping]. size: "s", "m" or "l".
## state: as the oven left it. eaten: how many quarters are gone.
func get_pie_texture(cells: Array, size: String, state: String = "good", eaten: int = 0) -> Texture2D:
	var key := "pie_%s_%s_%s_%d" % [size, state, str(cells), eaten]
	if not _cache.has(key):
		var parts: Array = cells.map(func(c):
			var one: Image = _image("pie_%s_crust_%s" % [size, c[0]]).duplicate()
			for layer in ["sauce_" + str(c[1]), "top_" + str(c[2])]:
				if not layer.ends_with("_"):
					one.blend_rect(_image("pie_%s_%s" % [size, layer]), Rect2i(Vector2i.ZERO, one.get_size()), Vector2i.ZERO)
			return one)
		var img: Image = parts[0].duplicate()
		var half: Vector2i = img.get_size() / 2
		if parts.size() == 2:
			img.blit_rect(parts[1], Rect2i(half.x, 0, half.x, half.y * 2), Vector2i(half.x, 0))
		elif parts.size() == 4:
			for i in range(1, 4):
				var at := Vector2i(half.x * (i % 2), half.y * (i / 2))
				img.blit_rect(parts[i], Rect2i(at, half), at)
		var tint: Color = {"raw": Color("#fff6dc"), "good": Color.WHITE, "brown": Color("#7a4420"), "burnt": Color("#241418")}[state]
		var much: float = {"raw": 0.45, "good": 0.0, "brown": 0.4, "burnt": 0.72}[state]
		if much > 0.0:
			for y in range(img.get_height()):
				for x in range(img.get_width()):
					var c := img.get_pixel(x, y)
					if c.a > 0.0:
						img.set_pixel(x, y, c.lerp(Color(tint, c.a), much))
		for i in range(mini(eaten, 4)):
			var at := Vector2i(half.x * [1, 1, 0, 0][i], half.y * [0, 1, 1, 0][i])
			img.fill_rect(Rect2i(at, half), Color.TRANSPARENT)
		_cache[key] = _to_tex(img)
	return _cache[key]


## A burger from the side: a bun, then whatever was put on it, from the bottom up, and the lid. room: how big the picture
## is, with the burger standing on its lower edge; as big as the burger when left out.
func get_burger_texture(layers: Array, size: String, lid: bool, room: Vector2i = Vector2i.ZERO) -> Texture2D:
	var key := "burger_%s_%s_%s_%s" % [size, lid, str(layers), room]
	if not _cache.has(key):
		var strips: Array = []
		var inset: Array[int] = []
		var bun := "sesame"
		for id in layers:
			if str(id).begins_with("bun_"):
				bun = str(id).trim_prefix("bun_")
				strips.push_front(_image("burger_%s_bun_%s" % [size, bun]))
				inset.push_front(0)
			else:
				strips.append(_image("burger_%s_%s" % [size, id]))
				# Let the drips overlap the filling so the flat edge rests on it.
				inset.append(3 if id == "top_cheese" else (2 if str(id).begins_with("sauce_") else 0))
		if lid:
			strips.append(_image("burger_%s_lid_%s" % [size, bun]))
			inset.append(0)
		var over := 4 if size == "l" else 0
		var high: int = strips.reduce(func(n, s): return n + s.get_height() - over, over)
		if size == "l":
			for i in range(1, inset.size()):
				high -= inset[i]
		var w: int = strips[0].get_width() if room.x == 0 else room.x
		var img := _make_img(w, maxi(high, room.y))
		var y := img.get_height() - (4 if room.y > 0 else 0)
		if room.y > 0 and high > room.y - 4: # a tower too high for the window is pressed together
			over += ceili((high - room.y + 4) / float(strips.size()))
		for i in range(strips.size()):
			var s: Image = strips[i]
			if size == "l" and i > 0:
				y += inset[i]
			y -= s.get_height()
			img.blend_rect(s, Rect2i(Vector2i.ZERO, s.get_size()), Vector2i((w - s.get_width()) / 2, y))
			y += over
		_cache[key] = _to_tex(img)
	return _cache[key]


## What boils in a wide pan. look: 0 still raw, 1 good, 2 thick, 3 swollen; full: 0 to 2; f: which of the two pictures.
const STEWS := ["market", "fire", "soy", "rose", "garlic", "jajang"]
const PLATE_TOPS := ["fishcake", "egg", "scallion", "ramyeon", "cheese", "glass", "sausage", "squid", "cabbage"]
func get_pan_texture(sauce: String, look: int, full: int, f: int) -> Texture2D:
	return _cut_out("tteok_pan", Rect2(28 * (full * 2 + f), 11 * (maxi(0, STEWS.find(sauce)) * 4 + look), 28, 11))


func get_tteok_plate(sauce: String, topping: String) -> Texture2D:
	return _cut_out("tteok_plate", Rect2(16 * maxi(0, PLATE_TOPS.find(topping)), 12 * maxi(0, STEWS.find(sauce)), 16, 12))


func _cut_out(sheet: String, r: Rect2) -> Texture2D:
	var key := "cut_%s_%s" % [sheet, r]
	if not _cache.has(key):
		var part := AtlasTexture.new()
		part.atlas = tex(sheet)
		part.region = r
		_cache[key] = part
	return _cache[key]


## A tray with somebody's burgers in front, and fries and drinks behind them.
func get_tray_texture(burgers: Array, more: Array) -> Texture2D:
	var key := "tray_%s_%s" % [str(burgers), str(more)]
	if not _cache.has(key):
		var img := _make_img(28, 27)
		var tray := _image("burger_tray")
		img.blend_rect(tray, Rect2i(Vector2i.ZERO, tray.get_size()), Vector2i(2, 20))
		for i in range(more.size()):
			var one := _image("ing_" + str(more[i]))
			img.blend_rect(one, Rect2i(Vector2i.ZERO, one.get_size()), Vector2i(9 if more.size() == 1 else roundi(1.0 + 16.0 * i / (more.size() - 1)), 5))
		for i in range(burgers.size()):
			var one: Image = get_burger_texture(burgers[i], "s", true).get_image()
			img.blend_rect(one, Rect2i(Vector2i.ZERO, one.get_size()), Vector2i(6 if burgers.size() == 1 else roundi(12.0 * i / (burgers.size() - 1)), 25 - one.get_height()))
		_cache[key] = _to_tex(img)
	return _cache[key]


## A picture some times as big, for buttons.
func get_big_texture(sprite_name: String, zoom: int) -> Texture2D:
	var key := "big_%d_%s" % [zoom, sprite_name]
	if not _cache.has(key):
		var img: Image = _image(sprite_name).duplicate()
		img.resize(img.get_width() * zoom, img.get_height() * zoom, Image.INTERPOLATE_NEAREST)
		_cache[key] = _to_tex(img)
	return _cache[key]


## One loaf: its dough, what is in it, and how it was baked ("raw", "good", "brown", "burnt").
func get_bread_texture(dough: String, filling: String, state: String = "good") -> Texture2D:
	var key := "bread_%s_%s_%s" % [dough, filling, state]
	if not _cache.has(key):
		var img: Image = _image("bread_%s_%s" % [dough, state]).duplicate()
		if filling != "none" and state in ["good", "brown"]:
			var top := _image("bread_top_" + filling)
			img.blend_rect(top, Rect2i(Vector2i.ZERO, top.get_size()), Vector2i.ZERO)
		_cache[key] = _to_tex(img)
	return _cache[key]


func get_item_texture(brand_id: String) -> Texture2D:
	return tex("item_" + brand_id)


func get_icon(icon_name: String) -> Texture2D:
	return tex("icon_" + icon_name)


## Where products stand on each shelf sprite: [origin, columns, rows, step].
const SHELF_SPOTS := {
	"shelf_unit": [Vector2i(5, 6), 5, 2, Vector2i(10, 14)],
	"shelf_wall": [Vector2i(3, 6), 4, 3, Vector2i(10, 13)],
	"shelf_low": [Vector2i(1, 1), 3, 1, Vector2i(9, 0)],
	"shelf_double": [Vector2i(4, 3), 3, 4, Vector2i(14, 12)],
	"shelf_round": [Vector2i(5, 1), 2, 2, Vector2i(12, 9)],
	"shelf_glass": [Vector2i(4, 5), 2, 1, Vector2i(12, 0)],
	"shelf_window": [Vector2i(3, 1), 2, 1, Vector2i(14, 4)],
	"shelf_hook": [Vector2i(3, 4), 1, 2, Vector2i(0, 11)],
	"shelf_unit_side": [Vector2i(4, 4), 1, 5, Vector2i(0, 11)],
	"shelf_wall_side": [Vector2i(4, 3), 1, 6, Vector2i(0, 6)],
	"shelf_low_side": [Vector2i(4, 3), 1, 3, Vector2i(0, 7)],
	"shelf_double_side": [Vector2i(3, 3), 2, 6, Vector2i(14, 6)],
	"shelf_glass_side": [Vector2i(4, 4), 1, 2, Vector2i(0, 10)],
	"shelf_window_side": [Vector2i(4, 4), 1, 2, Vector2i(0, 10)],
}


## A shelf with its products on it. goods: [[brand_id, stock], ...], one entry per slot in use.
func get_shelf_texture(def_id: String, rot: int, goods: Array, highlight: bool = false) -> ImageTexture:
	var art := def_id + "_side" if rot % 2 == 1 and SHELF_SPOTS.has(def_id + "_side") else def_id
	var spots: Array = SHELF_SPOTS[art]
	var total: int = spots[1] * spots[2]
	var n := goods.size()
	var shown := []
	for i in range(total if n > 0 else 0):
		# Products take turns, so every kind is visible and piles shrink as stock sells
		if i / n < int(goods[i % n][1]):
			shown.append([i, str(goods[i % n][0])])
	var key := "%s_%s_%s" % [art, shown, highlight]
	if _cache.has(key):
		return _cache[key]
	var base := _image("prop_" + art)
	var img: Image = base.duplicate()
	for s in shown:
		var cell := Vector2i(s[0] % int(spots[1]), s[0] / int(spots[1]))
		img.blend_rect(_image("item_" + s[1]), Rect2i(0, 0, 10, 10), spots[0] + cell * spots[3])
	if highlight:
		var area := Rect2i(Vector2i.ZERO, base.get_size())
		for x in range(area.size.x):
			for y in range(area.size.y):
				if base.get_pixel(x, y).a == 0.0:
					continue
				for d in [Vector2i(-2, 0), Vector2i(2, 0), Vector2i(0, -2), Vector2i(0, 2)]:
					var q: Vector2i = Vector2i(x, y) + d
					if not area.has_point(q) or base.get_pixelv(q).a == 0.0:
						img.set_pixel(x, y, Color("#5cae4b") if (x + y) % 6 < 3 else Color("#fff0a0"))
						break
	var out := _to_tex(img)
	_cache[key] = out
	return out


## Furniture as it looks on the floor, also used for the build preview.
func get_furniture_texture(def_id: String, rot: int) -> Texture2D:
	if SHELF_SPOTS.has(def_id):
		return get_shelf_texture(def_id, rot, [])
	if def_id in ["counter", "table_set"]:
		var eatery := get_node_or_null("/root/Diner") # looked up by path: scripts run without the game have no Diner
		if eatery != null and eatery.on():
			return tex(eatery.here.plan.get("till" if def_id == "counter" else "table", "prop_" + def_id))
		var game := get_node_or_null("/root/GameState")
		return tex("prop_till_tech" if def_id == "counter" and game != null and game.data.get("sector_id", "") == "electronics" else "prop_" + def_id)
	if rot == 0:
		return tex("prop_" + def_id)
	var key := "turned_" + def_id
	if not _cache.has(key):
		var img: Image = _image("prop_" + def_id).duplicate()
		if def_id == "warm_rug":
			img.rotate_90(CLOCKWISE)
		else:
			img.flip_x()
		_cache[key] = _to_tex(img)
	return _cache[key]


## Speech bubble with a product, an icon or an emote inside.
func get_bubble_texture(content: String) -> ImageTexture:
	var key := "bubble_" + content
	if _cache.has(key):
		return _cache[key]
	var img: Image = _image("bubble").duplicate()
	var inner := _image(content)
	img.blend_rect(inner, Rect2i(Vector2i.ZERO, inner.get_size()), Vector2i((18 - inner.get_width()) / 2, 2 + (10 - inner.get_height()) / 2))
	var out := _to_tex(img)
	_cache[key] = out
	return out


const CUP_BASE := {"espresso": ["#5c3226", "#c98f5c"], "cold_brew": ["#3f2a33", "#a5775a"], "black_tea": ["#b8502f", "#dda277"], "dark_roast": ["#2c1b25", "#94664e"]} # as it is, with milk
const CUP_FLAVOR := {"vanilla": "#fff0a0", "citrus": "#f7c53b", "caramel": "#d98b2b", "berry": "#e2607f", "regular_secret": "#a47bd0"}

## A cup from the café, seen from the side: milk on top, the drink, syrup at the bottom.
func get_cup_texture(base: String, milk: String, flavor: String) -> Texture2D:
	var key := "cup_%s_%s_%s" % [base, milk, flavor]
	if not _cache.has(key):
		var drink := Color(CUP_BASE[base][0 if milk == "none" else 1])
		var layers := [drink if milk == "none" else Color({"milk": "#f4dfc0", "oat": "#e3c48d", "foam": "#ffffff"}[milk]), Color("#fffaf0") if milk == "foam" else drink, Color(CUP_FLAVOR.get(flavor, drink.to_html()))]
		var img: Image = _image("cup_glass").duplicate()
		for i in range(3):
			var part := _image("cup_layer%d" % (i + 1))
			for x in range(part.get_width()):
				for y in range(part.get_height()):
					if part.get_pixel(x, y).a > 0.0:
						img.set_pixel(x, y, layers[i])
		_cache[key] = _to_tex(img)
	return _cache[key]


## Look = sheet name: "player", a citizen id ("cit-3") or a staff role ("staff-cashier").
func get_character_frames(look: String) -> SpriteFrames:
	if look.begins_with("cit-"): # where hair is cut, everybody wears it as they left the chair
		var salon := get_node_or_null("/root/Hair") # by path: scripts run without the game have no autoloads
		if salon != null and salon.on() and salon.here == salon:
			return get_salon_frames(look, salon.look_of(look), salon.natural(look))
	return _frames_of("sf_" + look, tex("char_" + look))


func _frames_of(key: String, sheet: Texture2D) -> SpriteFrames:
	if _cache.has(key):
		return _cache[key]
	var sf := SpriteFrames.new()
	sf.remove_animation("default")
	var dirs := ["down", "up", "left", "right"]
	for row in range(4):
		for anim in [["idle_", [0]], ["walk_", [1, 0, 2, 0]]]:
			var n: String = anim[0] + dirs[row]
			sf.add_animation(n)
			sf.set_animation_speed(n, 12.0)
			for f in anim[1]:
				var at := AtlasTexture.new()
				at.atlas = sheet
				at.region = Rect2(f * CHAR_W, row * CHAR_H, CHAR_W, CHAR_H)
				sf.add_frame(n, at)
	_cache[key] = sf
	return sf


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




# === THE HAIRDRESSER'S ===
## Hair is drawn in five marker colours: dark, middle, light, the crown (roots show there) and strands (highlights).
const HAIR_MARKS := ["400040", "800080", "ff00ff", "a000ff", "ff0080"]
const HAIR_BORN := {"black": ["#3a2430", "#5a5a78"], "brown": ["#5c3226", "#8f5230"], "chest": ["#8f5230", "#c07f45"], "blond": ["#d98b2b", "#f7c53b"], "red": ["#7a2438", "#b8373f"], "grey": ["#8f93ad", "#c5cbd8"], "navy": ["#223a6b", "#2f66ad"], "violet": ["#6b4a9e", "#a47bd0"]}
const HAIR_DYED := {"natural": ["#5c3226", "#97603a"], "ash": ["#5b5560", "#8d8489"], "red": ["#4e1626", "#86283b"], "orange": ["#c05a1c", "#f08c34"], "ink": ["#141c33", "#2a3a5e"], "mint": ["#3f9a86", "#7fd6bd"]}
const HAIR_LENGTHS := ["short", "bob", "mid", "long"]
const HAIR_WAVES := ["none", "cwave", "root", "big", "curl", "straight"]


func _hair_shades(color: String, born: String) -> Array:
	var two: Array = HAIR_DYED.get(color, HAIR_BORN.get(born, HAIR_BORN["chest"]))
	return [Color(two[0]), Color(two[1])]


## What stands for each marker on this head. part: how far the dye has come, more than 1 is too long.
func _hair_paint(look: Dictionary, born: String) -> Dictionary:
	var to := _hair_shades(str(look["color"]), born)
	var part := float(look.get("part", 1.0))
	if part < 1.0:
		var was := _hair_shades(str(look.get("from", "none")), born)
		to = [was[0].lerp(to[0], part), was[1].lerp(to[1], part)]
	elif part > 1.15:
		to = [to[0].darkened(0.25), to[1].darkened(0.2)]
	var light: Color = to[1].lightened(0.38)
	var crown: Color = _hair_shades("none", born)[1] if look.get("root", false) else to[1]
	var strand: Color = Color("#ffe08a").lerp(to[1], 1.0 - minf(1.0, part)) if look["color"] == "highlight" else to[1]
	return {HAIR_MARKS[0]: to[0], HAIR_MARKS[1]: to[1], HAIR_MARKS[2]: light, HAIR_MARKS[3]: crown, HAIR_MARKS[4]: strand}


func _painted(sheet: String, r: Rect2i, paint: Dictionary) -> Image:
	var img := _image(sheet).get_region(r)
	for y in range(img.get_height()):
		for x in range(img.get_width()):
			var c := img.get_pixel(x, y)
			if c.a > 0.0:
				var to = paint.get(c.to_html(false))
				if to != null:
					img.set_pixel(x, y, to)
	return img


## Colour on its way counts in steps, or every frame would be a new picture.
func hair_key(look: Dictionary) -> String:
	return "%s_%s_%s_%s_%d_%s_%s" % [look["length"], look["wave"], look["color"], look.get("from", ""), int(float(look.get("part", 1.0)) * 5.0), look.get("root", false), look.get("rolled", false)]


func _salon_sheet(who: String, look: Dictionary, born: String) -> Texture2D:
	var key := "salon_%s_%s_%s" % [who, born, hair_key(look)]
	if not _cache.has(key):
		var wave := 3 if look.get("rolled", false) else int({"cwave": 1, "big": 1, "curl": 2}.get(look["wave"], 0))
		var r := Rect2i(HAIR_LENGTHS.find(look["length"]) * CHAR_W * 3, wave * CHAR_H * 4, CHAR_W * 3, CHAR_H * 4)
		_cache[key] = _to_tex(_painted("salon_" + who, r, _hair_paint(look, born)))
	return _cache[key]


## Somebody from the town with their hair as it is today.
func get_salon_frames(who: String, look: Dictionary, born: String) -> SpriteFrames:
	return _frames_of("sf_%s_%s_%s" % [who, born, hair_key(look)], _salon_sheet(who, look, born))


## The face in the mirror, 48 x 54.
func get_mirror_texture(who: String, look: Dictionary, born: String, mouth: String) -> Texture2D:
	var key := "mirror_%s_%s_%s_%s" % [who, born, hair_key(look), mouth]
	if not _cache.has(key):
		var nth := int(who.get_slice("-", 1)) if who.get_slice("-", 1).is_valid_int() else 34
		_cache[key] = _to_tex(_head_of(_image("salon_faces").get_region(Rect2i(nth % 9 * 48, nth / 9 * 54, 48, 54)), look, born, mouth))
	return _cache[key]


func _head_of(face: Image, look: Dictionary, born: String, mouth: String) -> Image:
	var r := Rect2i(HAIR_LENGTHS.find(look["length"]) * 48, HAIR_WAVES.find(look["wave"]) * 54, 48, 54)
	var paint := _hair_paint(look, born)
	var img := _painted("salon_back", r, paint)
	var all := Rect2i(0, 0, 48, 54)
	img.blend_rect(face, all, Vector2i.ZERO)
	if mouth != "":
		var m := _image("salon_mouth_" + mouth)
		img.blend_rect(m, Rect2i(Vector2i.ZERO, m.get_size()), Vector2i(21, 32))
	img.blend_rect(_painted("salon_front", r, paint), all, Vector2i.ZERO)
	return img


## A head of hair on its own, small enough for lists: "short", "bob" ... on whoever wears it best.
func get_wig_texture(d: Dictionary) -> Texture2D:
	var look := {"length": d.get("length", "bob"), "wave": d.get("wave", "none"), "color": d.get("color", "none")}
	var key := "wig_" + hair_key(look)
	if not _cache.has(key):
		_cache[key] = _to_tex(_salon_sheet("cit-2", look, "chest").get_image().get_region(Rect2i(2, 2, 20, 18)))
	return _cache[key]
