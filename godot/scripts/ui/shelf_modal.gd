extends Control
class_name ShelfModal
## Choosing which products stand on one shelf.

var shelf: Dictionary = {}
var title_lbl: Label
var picture: TextureRect
var rows: VBoxContainer
var scroll: ScrollContainer
var card: PanelContainer


func _ready() -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.06, 0.09, 0.16, 0.4)
	add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	card = PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiStyle.make_panel(Color("#fff3d6"), Color("#3a2430"), 8, 4, 16))
	center.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	card.add_child(v)
	title_lbl = Label.new()
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.add_theme_color_override("font_color", Color("#3a2430"))
	UiStyle.set_font(title_lbl, 18)
	v.add_child(title_lbl)
	var pic_box := CenterContainer.new()
	picture = UiStyle.make_picture(PixelArt.get_furniture_texture("shelf_unit", 0), 3)
	pic_box.add_child(picture)
	v.add_child(pic_box)
	rows = VBoxContainer.new()
	rows.add_theme_constant_override("separation", 6)
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.scroll_deadzone = 12
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(rows)
	v.add_child(scroll)
	var done := Button.new()
	done.text = UiStyle.keys("진열 마치기 [ESC]")
	UiStyle.style_button(done, Color("#d96b43"), Color.WHITE, Color("#b8522d"), 14)
	done.pressed.connect(func(): visible = false)
	v.add_child(done)


func open_modal(for_shelf: Dictionary) -> void:
	shelf = for_shelf
	visible = true
	SoundFx.play_click()
	refresh()


## The list gets whatever height is left on this screen; longer lists scroll.
func fit() -> void:
	card.custom_minimum_size.x = UiStyle.fit_size(Vector2(520, 0)).x
	picture.get_parent().visible = not UiStyle.compact or UiStyle.portrait
	scroll.custom_minimum_size.y = 0
	var room := UiStyle.screen().y - card.get_combined_minimum_size().y - 16.0
	scroll.custom_minimum_size.y = minf(rows.get_combined_minimum_size().y, room)


## The corner a shelf belongs to: the one it came with, else that of the goods on it.
func shelf_corner() -> String:
	if shelf.has("corner"):
		return shelf["corner"]
	return GameState.corner_of(GameState.find_item(str(shelf["items"][0]))) if not shelf["items"].is_empty() else ""


func refresh() -> void:
	var def := FurnitureCatalog.find(str(shelf["def_id"]))
	title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_lbl.custom_minimum_size.x = UiStyle.fit_size(Vector2(480, 0)).x - 40
	title_lbl.text = "%s  %d/%d칸\n%s" % [def["name_ko"], shelf["items"].size(), GameState.shelf_slots(shelf), def["desc"]]
	var goods := []
	for id in shelf["items"]:
		var it := GameState.find_item(str(id))
		goods.append([it["brand_id"], int(it["stock"])])
	UiStyle.set_picture(picture, PixelArt.get_shelf_texture(str(shelf["def_id"]), 0, goods), 3)
	for ch in rows.get_children():
		rows.remove_child(ch)
		ch.queue_free()
	var mine := shelf_corner()
	var list: Array = GameState.data["items"].filter(func(it): return shelf["items"].has(it["id"]) or GameState.corner_of(it) == mine)
	list.append_array(GameState.data["items"].filter(func(it): return not list.has(it)))
	for it in list:
		var id := str(it["id"])
		var on: bool = shelf["items"].has(id)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		h.add_child(UiStyle.make_picture(PixelArt.get_item_texture(str(it["brand_id"])), 3))
		var l := Label.new()
		var elsewhere: bool = GameState.shelves_with_item(id).any(func(o): return o != shelf)
		l.text = "%s\n재고 %d개%s" % [it["name_ko"], int(it["stock"]), "" if on or elsewhere else " · 진열하지 않으면 팔리지 않습니다"]
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.add_theme_color_override("font_color", Color("#3a2430"))
		UiStyle.set_font(l, 12)
		if UiStyle.compact:
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		h.add_child(l)
		var b := Button.new()
		b.text = "빼기" if on else "올리기"
		b.tooltip_text = "%s %s" % [it["name_ko"], b.text]
		b.custom_minimum_size = Vector2(84, 0)
		UiStyle.style_button(b, Color("#efe7d8") if on else Color("#5cae4b"), Color("#3a2430") if on else Color.WHITE, Color("#a86f45"), 13)
		b.pressed.connect(func():
			GameState.toggle_shelf_item(shelf, id)
			refresh()
		)
		h.add_child(b)
		rows.add_child(h)
	UiStyle.pass_drags(rows)
	fit.call_deferred()
