extends Object
class_name UiStyle
## Chunky pixel-game panels and buttons: square cut corners, hard outlines, no anti-aliasing

## Galmuri is a bitmap-style face: it is only crisp at whole multiples of its design size.
const FONT_9 := preload("res://assets/fonts/Galmuri9.ttf")
const FONT_11 := preload("res://assets/fonts/Galmuri11.ttf")
const FONT_14 := preload("res://assets/fonts/Galmuri14.ttf")
const FONT_BOLD := preload("res://assets/fonts/Galmuri11-Bold.ttf")

const TOUCH_HEIGHT := 44.0

static var compact := false # phone-sized screen: one UI pixel per CSS pixel instead of the 1280x720 canvas
static var portrait := false
static var touch := false # no keyboard: hide key hints


## Decides how the game is laid out on this screen. Returns the canvas size to use.
static func measure(window_px: Vector2) -> Vector2i:
	var css := window_px / (DisplayServer.screen_get_scale() if OS.has_feature("web") else 1.0)
	compact = minf(css.x, css.y) < 600.0
	portrait = compact and css.y > css.x
	touch = compact or OS.has_feature("web_android") or OS.has_feature("web_ios")
	return Vector2i(css) if compact else Vector2i(1280, 720)


static func screen() -> Vector2:
	return (Engine.get_main_loop() as SceneTree).root.get_visible_rect().size


## The size a window would like, limited to what this screen can show.
static func fit_size(want: Vector2) -> Vector2:
	return want.min(screen() - Vector2(12, 12)) if compact else want


## Drops keyboard and mouse wording on touch screens.
static func keys(text: String) -> String:
	if not touch:
		return text
	text = text.replace("[WASD] 이동 · [E] 상호작용 · [B] 인테리어 배치", "바닥을 누르면 걷고, 끌면 둘러봅니다.")
	text = text.replace("다가가서 [E]를 누르세요", "다가가서 말을 걸어 보세요").replace(" (클릭 또는 Space)", "").replace("클릭하세요", "누르세요")
	var re := RegEx.create_from_string("\\[(E|ESC|R|B|[1-4])\\](로 |를 눌러 )?")
	return re.sub(text, "", true).strip_edges()


## Goods lie in a little wooden tray wherever they are listed.
static func make_tray(texture: Texture2D, zoom: int) -> PanelContainer:
	var tray := PanelContainer.new()
	tray.add_theme_stylebox_override("panel", make_panel(Color("#8a5a3c"), Color("#5b3426"), 4, 3, 5))
	tray.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tray.add_child(make_picture(texture, zoom))
	return tray


## Lets a finger drag that starts on a card or a button scroll the list around it.
static func pass_drags(root: Node) -> void:
	for c in root.find_children("*", "Control", true, false):
		if c.mouse_filter == Control.MOUSE_FILTER_STOP:
			c.mouse_filter = Control.MOUSE_FILTER_PASS


## Picks the face whose native size is nearest to the requested one.
## Whether every size of our lettering has this character: browsers have nothing else to fall back on.
static func can_draw(c: String) -> bool:
	return [FONT_9, FONT_11, FONT_BOLD].all(func(f): return f.has_char(c.unicode_at(0)))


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
	normal.content_margin_left = 9 if compact else 12
	normal.content_margin_right = normal.content_margin_left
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

	if touch:
		btn.custom_minimum_size.y = maxf(btn.custom_minimum_size.y, TOUCH_HEIGHT)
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
	sb.content_margin_left = 5 if compact else 8
	sb.content_margin_right = 6 if compact else 10
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	pc.add_theme_stylebox_override("panel", sb)
	parent.add_child(pc)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 3 if compact else 6)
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
