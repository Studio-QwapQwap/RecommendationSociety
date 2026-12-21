extends Object
class_name UiStyle
## Shared Cozy Analog vs. AI-Cyan StyleBox helpers for Godot 4.7 UI


static func make_panel(bg: Color, border: Color, radius: int = 12, border_w: int = 2, pad: int = 12) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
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
	normal.content_margin_bottom = 6
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = bg.lightened(0.08)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = bg.darkened(0.1)
	var dis := normal.duplicate() as StyleBoxFlat
	dis.bg_color = Color("#a8a29e")

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("disabled", dis)
	btn.add_theme_color_override("font_color", fg)
	btn.add_theme_color_override("font_hover_color", fg)
	btn.add_theme_color_override("font_pressed_color", fg)
	btn.add_theme_color_override("font_disabled_color", Color("#f5f5f4"))
	btn.add_theme_font_size_override("font_size", font_sz)


static func make_pill_label(text: String, bg: Color, fg: Color, border: Color, font_sz: int = 12) -> PanelContainer:
	var pc := PanelContainer.new()
	var sb := make_panel(bg, border, 14, 1, 6)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	pc.add_theme_stylebox_override("panel", sb)
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", font_sz)
	lbl.add_theme_color_override("font_color", fg)
	pc.add_child(lbl)
	return pc
