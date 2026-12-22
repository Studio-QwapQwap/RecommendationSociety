extends Object
class_name UiStyle
## Chunky pixel-game panels and buttons: square cut corners, hard outlines, no anti-aliasing

## Galmuri is a bitmap-style face: it is only crisp at whole multiples of its design size.
const FONT_9 := preload("res://assets/fonts/Galmuri9.ttf")
const FONT_11 := preload("res://assets/fonts/Galmuri11.ttf")
const FONT_14 := preload("res://assets/fonts/Galmuri14.ttf")
const FONT_BOLD := preload("res://assets/fonts/Galmuri11-Bold.ttf")


## Picks the face whose native size is nearest to the requested one.
static func set_font(c: Control, size: int) -> void:
	var font: Font = FONT_11
	var px := 12
	if size > 21:
		font = FONT_BOLD
		px = maxi(24, roundi(size / 12.0) * 12)
	elif size > 15:
		font = FONT_9
		px = 20
	elif size > 12:
		font = FONT_14
		px = 15
	c.add_theme_font_override("font", font)
	c.add_theme_font_size_override("font_size", px)


static func make_panel(bg: Color, border: Color, radius: int = 12, border_w: int = 2, pad: int = 12) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w if border_w == 0 else maxi(border_w, 2))
	sb.anti_aliasing = false
	sb.set_corner_radius_all(mini(radius, 4))
	sb.corner_detail = 1
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad
	sb.content_margin_bottom = pad
	return sb


static func style_button(btn: Button, bg: Color, fg: Color = Color.WHITE, border: Color = Color.TRANSPARENT, font_sz: int = 13, radius: int = 9) -> void:
	var normal := make_panel(bg, border if border != Color.TRANSPARENT else bg.darkened(0.15), radius, 1, 8)
	normal.content_margin_left = 12
	normal.content_margin_right = 12
	normal.content_margin_top = 6
	normal.content_margin_bottom = 8
	normal.border_width_bottom = 5
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = bg.lightened(0.08)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = bg.darkened(0.1)
	pressed.border_width_bottom = 2
	pressed.expand_margin_top = -3
	pressed.content_margin_top = 9
	pressed.content_margin_bottom = 5
	var dis := normal.duplicate() as StyleBoxFlat
	dis.bg_color = Color("#b9ab97")
	dis.border_color = Color("#96866f")

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("disabled", dis)
	btn.add_theme_color_override("font_color", fg)
	btn.add_theme_color_override("font_hover_color", fg)
	btn.add_theme_color_override("font_pressed_color", fg)
	btn.add_theme_color_override("font_disabled_color", Color("#f5f5f4"))
	set_font(btn, font_sz)


## HUD plate with an optional pixel icon. Returns the label so callers can update it.
static func add_plate(parent: Node, icon_name: String, bg: Color, fg: Color, border: Color, font_sz: int = 14) -> Label:
	var pc := PanelContainer.new()
	var sb := make_panel(bg, border, 4, 2, 6)
	sb.content_margin_left = 8
	sb.content_margin_right = 10
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	pc.add_theme_stylebox_override("panel", sb)
	parent.add_child(pc)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	pc.add_child(h)
	if icon_name != "":
		h.add_child(make_picture(PixelArt.get_icon(icon_name), 2))
	var lbl := Label.new()
	set_font(lbl, font_sz)
	lbl.add_theme_color_override("font_color", fg)
	h.add_child(lbl)
	return lbl


## Pixel art shown at a whole-number scale.
static func make_picture(texture: Texture2D, zoom: int) -> TextureRect:
	var r := TextureRect.new()
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	set_picture(r, texture, zoom)
	return r


static func set_picture(r: TextureRect, texture: Texture2D, zoom: int) -> void:
	r.texture = texture
	r.custom_minimum_size = texture.get_size() * zoom if texture else Vector2.ZERO


static func set_icon(btn: Button, icon_name: String) -> void:
	var img := PixelArt.get_icon(icon_name).get_image()
	img.resize(img.get_width() * 2, img.get_height() * 2, Image.INTERPOLATE_NEAREST)
	btn.icon = ImageTexture.create_from_image(img)
	btn.add_theme_constant_override("h_separation", 6)
