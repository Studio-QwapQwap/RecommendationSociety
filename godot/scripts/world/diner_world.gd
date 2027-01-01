extends ShopWorld
class_name DinerWorld
## The restaurant floor: a kitchen, tables with guests on their chairs, and one shopkeeper (plus a cook) in between.
## What can be done right now comes from Diner.here.tasks(); [E], a click on the furniture and the HUD buttons all use it.

const REACH := 22.0 # from the edge of a piece to the shopkeeper's feet

var seat_up := 14.0 # how far behind the front of the table people sit, and how much further the second row
var row_gap := 11.0
var look_again := 0.0
var draw_again := 0.0
var kitchen := Rect2(40, 168, 192, 176) # tiled part of the floor
var cook_home := Vector2(140, 262)
var steps := STEPS
var step_words := STEP_WORDS
var rects := {} # furniture id -> floor rectangle ("counter" for the till)
var stands := {} # furniture id -> where to stand for it
var bodies := {} # furniture id -> node, for what lies on top of it
var tops: Array = [] # [sprite, callable giving its texture or null]
var cook_npc: DinerCook
var gauges: Node2D
var hand_sprite: Sprite2D
var queued: Callable = Callable() # clicked while the hands were still busy


func _ready() -> void:
	if walled():
		wall_tile = plan().get("wall", "tile_wall_chicken")
		var pc: Rect2 = tile_rect(plan()["pc"])
		pc_pos = Vector2(pc.get_center().x, pc.end.y - 4.0)
		cook_home = Vector2(150, 230)
	super()
	hand_sprite = Sprite2D.new()
	hand_sprite.position = Vector2(0, -36)
	player.add_child(hand_sprite)
	cook_npc = DinerCook.new()
	cook_npc.world = self
	cook_npc.home = cook_home
	cook_npc.position = cook_npc.home
	cook_npc.set_meta("fixture", true)
	ysort_layer.add_child(cook_npc)
	gauges = Node2D.new()
	gauges.z_index = 15
	gauges.draw.connect(_draw_gauges)
	fx_layer.add_child(gauges)
	Diner.here.team_came.connect(_on_team_came)
	Diner.here.delivered.connect(_on_delivered)


## The kitchen of this kind of restaurant, see Eatery.plan. Asked before a game is loaded too, so not through Diner.here.
func plan() -> Dictionary:
	return Diner.plan


func walled() -> bool:
	return not plan().is_empty()


func _wall_things() -> Array:
	if not walled():
		return super()
	return [["prop_chicken_frame", 283, 137], ["prop_window", 414, 134], ["prop_menu_strips", 476, 136], ["prop_tv", 536, 136], ["prop_clock", 566, 134], ["prop_window", 602, 134]]


func _side_things() -> Array:
	if not walled():
		return super()
	return [["prop_flour_sacks", 20, 200], ["prop_sink", 20, 242], ["prop_bottle_crates", 22, 318], ["prop_cola_case", 619, 222], ["prop_bottle_crates", 618, 270]]


## The kitchen: tiled wall with the hood on it, slate floor, and the bar that keeps the guests out.
func _build_kitchen() -> void:
	var p := plan()
	var side := tile_rect(p["side"])
	var bar := tile_rect(p["bar"])
	var deep := side.position.x # the kitchen reaches from the left wall to here
	_tiled(rug_layer, PixelArt.tex("tile_kitchen_slate"), Rect2(0, 152, deep, bar.end.y - 152))
	_tiled(rug_layer, PixelArt.tex("tile_kitchen_wall"), Rect2(0, 124, deep, 52))
	_rect(rug_layer, Rect2(0, 124, deep, 2), PixelArt.INK)
	_rect(rug_layer, Rect2(0, 175, deep, 2), Color("#5a5a78"))
	_rect(rug_layer, Rect2(deep, 124, 2, 53), PixelArt.INK)
	_rect(rug_layer, Rect2(0, 177, deep, 4), Color(0.23, 0.14, 0.19, 0.22))
	_sprite(rug_layer, plan().get("racks", "prop_wall_racks"), Vector2(38, 142))
	_sprite(rug_layer, plan().get("hood", "prop_hood"), plan().get("hood_at", Vector2(160, 145)))
	_block_nav(Rect2(0, 152, deep, 26))
	# The low wall at the side, seen from above
	var low := Node2D.new()
	low.position = Vector2(side.position.x, bar.end.y - 4.0)
	var tall := bar.end.y - 172.0
	_rect(low, Rect2(0, 4 - tall, 12, tall), PixelArt.INK)
	_rect(low, Rect2(1, 5 - tall, 10, tall - 15), Color("#f7d9a0"))
	_rect(low, Rect2(9, 5 - tall, 2, tall - 15), Color("#e3ae6b"))
	_rect(low, Rect2(1, -9, 10, 12), Color("#8f5230"))
	ysort_layer.add_child(low)
	_solid(Rect2(side.position.x, 172, 12, tall))
	_build_bar(p.get("bar_tile", "tile_bar"))
	var pc := tile_rect(p["pc"])
	_place(PixelArt.tex("prop_order_pc"), pc)
	_block_nav(_body_rect(pc))


## The bar itself, except where the till and the pass stand.
func _build_bar(tile_name: String) -> void:
	var p := plan()
	for x in range(-3, p["bar"].end.x):
		var tile := Rect2i(x, p["bar"].position.y, 1, 1)
		if x >= 0 and GameState.data["layout"]["objects"].any(func(o): return GameState.object_footprint(o).intersects(tile)):
			continue
		var r := tile_rect(tile)
		var sp := _new_sprite(tile_name)
		sp.centered = false
		sp.position = Vector2(0, -20)
		var piece := Node2D.new()
		piece.position = Vector2(r.position.x, r.end.y - 4.0)
		piece.add_child(sp)
		ysort_layer.add_child(piece)
	_solid(tile_rect(p["bar"]))


## Something nobody walks through, without a picture of its own.
func _solid(r: Rect2) -> void:
	var body := StaticBody2D.new()
	body.position = r.get_center()
	var sh := RectangleShape2D.new()
	sh.size = r.size
	var cs := CollisionShape2D.new()
	cs.shape = sh
	body.add_child(cs)
	ysort_layer.add_child(body)
	_block_nav(r)


## The side of a piece from which this is done: whoever cooks or takes money stands inside the bar, a full plate is taken from either side.
func stand_for(t: Dictionary, from: Vector2) -> Vector2:
	var id := str(t["at"])
	if not walled() or not (id == "counter" or Diner.here.on_bar(_def(id))):
		return stands[id]
	var inside := Vector2(stands[id].x, rects[id].position.y - 8.0)
	if t["id"] in ["take", "shelve"]:
		var outside := Vector2(inside.x, rects[id].end.y + 9.0)
		return inside if _way(from, inside) <= _way(from, outside) else outside
	return inside


func _way(a: Vector2, b: Vector2) -> float:
	var long := 0.0
	for p in find_path(a, b):
		long += a.distance_to(p)
		a = p
	return long


func _build_title_preview_scene() -> void:
	_clear_floor("warm_oak")


func _clear_floor(theme_id: String) -> void:
	super(theme_id)
	if walled():
		return
	_tiled(rug_layer, PixelArt.get_floor_tile("terrazzo_cream" if theme_id != "terrazzo_cream" else "cyber_cyan"), kitchen)
	_rect(rug_layer, Rect2(kitchen.end.x, kitchen.position.y, 2, kitchen.size.y), Color(0.23, 0.14, 0.19, 0.35))


func _rebuild_shop_floor() -> void:
	if not Diner.on():
		return
	_clear_floor(str(GameState.data["layout"].get("floor_theme", "warm_oak")))
	_reset_nav()
	for s in sign_stars:
		s.visible = false
	if walled():
		_build_kitchen()
	else:
		_stand(_new_sprite("prop_pc_desk"), pc_pos, BODY_HALF_W)
	rects.clear()
	stands.clear()
	bodies.clear()
	tops.clear()
	var objs: Array = GameState.data["layout"]["objects"]
	for o in objs:
		if o["def_id"] != "warm_rug":
			_block_nav(_body_rect(tile_rect(GameState.object_footprint(o))))
	for o in objs:
		var r := tile_rect(GameState.object_footprint(o))
		var id := "counter" if o["kind"] == "counter" else str(o["id"])
		var texture := PixelArt.get_furniture_texture(str(o["def_id"]), 0 if o["kind"] in ["table", "kitchen"] else int(o["rot"]))
		if o["def_id"] == "warm_rug":
			var rug := Sprite2D.new()
			rug.texture = texture
			rug.position = r.get_center()
			rug_layer.add_child(rug)
			continue
		var body := _place(texture, r)
		rects[id] = r
		stands[id] = _standing_spot(r)
		bodies[id] = body
		var high := 4.0 - texture.get_height()
		if id == "counter":
			counter_world_pos = Vector2(r.get_center().x, r.position.y - 4.0)
			stands[id] = Vector2(r.get_center().x - 14.0, r.end.y + 8.0)
			if nav.is_point_solid(Vector2i((stands[id] / NAV_CELL).round())) or not nav.region.has_point(Vector2i((stands[id] / NAV_CELL).round())):
				stands[id] = _standing_spot(r)
			if walled():
				counter_world_pos = Vector2(r.get_center().x, r.end.y + 10.0)
				stands[id] = Vector2(r.get_center().x + 14.0, r.position.y - 8.0)
		_dress(body, id, str(o["def_id"]), high)


## What stands or lies on a piece while the shop is open.
func _dress(body: Node2D, id: String, def_id: String, high: float) -> void:
	match def_id:
		"kit_fryer":
			for i in range(Diner.here.fryer_room()):
				_top(body, Vector2(-3 + i * 6, high + 10 + i), func(): return _bird_texture(id, i), 0.75)
		"kit_pass":
			var first := bodies.keys().filter(func(k): return str(k).begins_with("pass") or _def(k) == "kit_pass").size() - 1
			for i in range(3):
				var n := first * 3 + i
				_top(body, Vector2(-10 + i * 10, high + 11), func(): return Diner.here.food_art(Diner.here.plates[n]["menu"]) if Diner.here.plates.size() > n else null)
		"table_set":
			_top(body, Vector2(0, high + 14), func(): return _table_texture(id))
			for i in range(3): # the side dish at the back, a glass for each of them in front
				_top(body, Vector2([0, -9, 9][i], high + [8, 17, 17][i]), func(): return _extra_texture(id, i), 0.8)


func _def(id: String) -> String:
	for o in GameState.data["layout"]["objects"]:
		if o["id"] == id:
			return o["def_id"]
	return ""


func _top(body: Node2D, at: Vector2, look: Callable, size: float = 1.0) -> void:
	var sp := Sprite2D.new()
	sp.position = at
	sp.scale = Vector2(size, size)
	body.add_child(sp)
	tops.append([sp, look])


func _bird_texture(fryer: String, i: int) -> Texture2D:
	var birds: Array = Diner.here.fryers.get(fryer, [])
	if not GameState.is_open or birds.size() <= i:
		return null
	return PixelArt.tex("ing_" + str(birds[i]["side"])) if birds[i].has("side") else PixelArt.tex("bird_" + Diner.here.cook_state(birds[i]["t"]))


func _table_texture(id: String) -> Texture2D:
	var t: Dictionary = Diner.here.tables.get(id, {})
	if not GameState.is_open or t.is_empty():
		return null
	if t["dirty"]:
		return PixelArt.tex("food_bones")
	for team in Diner.here.teams:
		if team["id"] == t["team"] and team["phase"] == "eat":
			return Diner.here.food_art(team["menu"])
	return null


func _extra_texture(id: String, i: int) -> Texture2D:
	var t: Dictionary = Diner.here.tables.get(id, {})
	if not GameState.is_open or t.is_empty():
		return null
	for team in Diner.here.teams:
		if team["id"] == t["team"] and team["phase"] == "eat":
			var what: String = str(team.get("side", "")) if i == 0 else (str(team["drinks"][i - 1]) if team.get("drinks", []).size() >= i else "")
			return PixelArt.tex("ing_" + what) if what != "" else null
	return null


func hands_texture(hands: Dictionary) -> Texture2D:
	match str(hands.get("kind", "")):
		"coated":
			return PixelArt.tex("bird_raw")
		"fried":
			return PixelArt.tex("bird_" + Diner.here.cook_state(hands["cooked"]))
		"plate":
			return Diner.here.food_art(hands["menu"])
	return null


## Where a team stands to pay: in front of the till, the next ones behind.
func pay_spot(team: Dictionary) -> Vector2:
	var line := Diner.here.teams.filter(func(t): return t["phase"] == "pay")
	return counter_world_pos + Vector2(-32.0 * maxi(0, line.find(team)), 0)


func _new_guest() -> DinerGuest:
	return DinerGuest.new()


## What was ordered comes in through the door. It is in the fridge already, this only shows it.
func _on_delivered(goods: Array) -> void:
	var there := bodies.keys().filter(func(k): return _def(k) == Diner.here.store)
	if there.is_empty():
		return
	for ch in ysort_layer.get_children():
		if ch is Courier and ch.stage in ["wait", "in", "unpack"]:
			ch.goods.append_array(goods)
			return
	var man := Courier.new()
	man.world = self
	man.goods = goods
	man.fridge = there[0]
	man.set_meta("fixture", true)
	ysort_layer.add_child(man)


func _on_team_came(team: Dictionary) -> void:
	var from_left := randi() % 2 == 0
	var people := Diner.here.party(team)
	for i in range(people.size()):
		var npc := _new_guest()
		npc.nth = i
		npc.team = team
		npc.world = self
		npc.lead = i == 0
		npc.find_path = guest_path
		npc.setup({"id": team["id"], "kind": "eat", "citizen_id": people[i], "citizen_name": team["citizen_name"]}, Vector2.ZERO, counter_world_pos, DOOR_POS, from_left)
		if i == 0:
			npc.regular_moment.connect(func(): _celebrate_regular(npc))
		ysort_layer.add_child(npc)


# === DOING THINGS ===
func gap(id: String, p: Vector2) -> float:
	var r: Rect2 = rects[id]
	return p.distance_to(p.clamp(r.position, r.end))


## Never offered by the buttons, only by a click on the very thing: taking a raw bird out of the oil.
func _risky(t: Dictionary) -> bool:
	return str(t["label"]).contains("덜 익었")


## The task the shopkeeper can start from here, the most pressing first.
func _task_here() -> Dictionary:
	var can := Diner.here.tasks(Diner.here.me)
	var to_serve := can.any(func(t): return t["id"] == "serve")
	for t in can:
		if t["id"] == "shelve" and to_serve: # pressing [E] twice must not put the plate back; a click still does
			continue
		if _risky(t):
			continue
		if rects.has(t["at"]) and gap(t["at"], player.position) < REACH:
			return t
	return {}


## Which way to look while working at a piece, "" for towards it.
func faces(_at: String, _from: Vector2) -> String:
	return ""


func do_task(t: Dictionary) -> void:
	if player.input_blocked or t.is_empty() or not stands.has(t["at"]):
		return
	if not Diner.here.me["work"].is_empty():
		queued = func(): do_task(t)
		return
	looking = false
	var act := func():
		player.facing = "up" if rects[t["at"]].get_center().y < player.position.y - 4.0 else ("down" if rects[t["at"]].position.y > player.position.y else player.facing)
		if faces(t["at"], player.position) != "":
			player.facing = faces(t["at"], player.position)
		Diner.here.begin(Diner.here.me, t)
	if gap(t["at"], player.position) < REACH:
		player.stop()
		act.call()
	else:
		player.follow_path(find_path(player.position, stand_for(t, player.position)), act)


## HUD buttons: the most pressing thing for each kind of work.
func actions() -> Array:
	var out: Array = []
	for t in Diner.here.tasks(Diner.here.me):
		if t["id"] == "shelve" and not out.is_empty():
			continue
		if out.size() < 3 and t["id"] != "toss" and not out.any(func(o): return o["id"] == t["id"]) and not _risky(t):
			out.append(t)
	return out if not out.is_empty() else Diner.here.tasks(Diner.here.me).filter(func(t): return t["id"] == "toss")


const STEPS := [["order", "주문"], ["coat", "튀김옷"], ["fry", "튀기기"], ["lift", "건지기"], ["sauce", "담기"], ["serve", "서빙"], ["pay", "계산"], ["clear", "치우기"]]
const STEP_WORDS := {
	"order": "손님이 손을 들었어요. 식탁으로 가서 주문을 받으세요.",
	"coat": "주문이 들어왔어요. 손질대에서 닭에 튀김옷을 입히세요.",
	"fry": "튀김옷 입힌 닭을 튀김기에 넣으세요.",
	"lift": "닭이 노릇해요! 막대가 초록색일 때 건지세요.",
	"sauce": "카운터의 체크무늬 칸에서 접시에 담으세요.",
	"side": "함께 시킨 곁들임이 있어요. 튀김기에 넣으면 다 됐을 때 저절로 올라와요.",
	"take": "다 된 접시를 들고 나가세요.",
	"serve": "주문한 손님의 식탁으로 가져다주세요.",
	"pay": "계산대에서 기다리는 손님의 계산을 도와주세요.",
	"clear": "빈 접시를 치워야 다음 손님이 앉아요.",
	"toss": "덜 익었거나 탔어요. 손질대에 버리고 다시 만드세요.",
	"shelve": "기다리는 손님이 없어요. 접시를 잠깐 내려놓으세요.",
}


## What somebody who has never cooked here should do next: {id, at, words}. {} once the first days are over.
func guide_step() -> Dictionary:
	if Diner.on() and not GameState.is_open and Diner.here.setup_step() != "":
		var out := {"id": "", "words": Diner.here.setup_words()}
		var spot: Vector2 = {"pc": pc_pos + Vector2(0, -34), "door": DOOR_POS + Vector2(0, -8)}.get(Diner.here.setup_step(), Vector2.INF)
		return out.merged({"spot": spot}) if spot != Vector2.INF and GameState.build_mode == "none" else out
	if not Diner.on() or not GameState.is_open:
		return {}
	if Diner.here.inspection_on(int(GameState.data["day"])):
		var checks := Diner.here.inspection()
		return {"id": "", "inspection": true, "words": "본사 점검 중! " + "  ".join(checks.map(func(c): return "%s %s%s" % [{"실망한 손님": "실망", "기다리다 나간 손님": "나감"}.get(c[0], "버린 닭"), c[2], "" if c[1] else " (!)"]))}
	if not Diner.here.first_days():
		return {}
	var jobs := actions() if Diner.here.me["work"].is_empty() else [Diner.here.me["work"]]
	if not jobs.is_empty():
		var id := str(jobs[0]["id"])
		return {"id": {"take": "serve", "pickup": "serve", "shelve": "serve", "brew": "finish", "toss": "lift", "side": "fry", "wood": "bake", "wrap": "stack", "empty": "clear"}.get(id, id), "at": jobs[0]["at"], "words": step_words.get(id, "")}
	return idle_step()


func idle_step() -> Dictionary:
	if Diner.here.fryers.values().any(func(f): return not f.is_empty()):
		return {"id": "lift", "words": "닭이 익는 중이에요. 막대가 초록색이 되면 건지세요."}
	return {"id": "", "words": "손님이 먹는 중이에요. 다음 할 일이 곧 생겨요." if not Diner.here.teams.is_empty() else "문을 열었어요. 손님을 기다리세요."}


func walk_and_do(spot: String) -> void:
	if spot == "fridge" and not player.input_blocked:
		var id: String = Diner.here.pieces(Diner.here.store)[0]["id"]
		player.follow_path(find_path(player.position, stands[id]), func(): request_open_office_pc.emit())
		return
	if spot == "help" and not player.input_blocked: # to the PC, straight to where people are hired
		player.follow_path(find_path(player.position, pc_pos + Vector2(-12, 20)), func(): request_office_tab.emit("staff"))
		return
	super(spot)


func pc_available() -> bool:
	return not GameState.is_open


func deciding_shopper() -> ShopperNpc:
	return null


func _unhandled_input(event: InputEvent) -> void:
	if player != null and not player.input_blocked and GameState.build_mode == "none":
		var tap: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and (not event.pressed and press_at != Vector2.INF and not panned if UiStyle.touch else event.pressed)
		if tap and not after_button(event):
			var at: Vector2 = get_viewport().get_canvas_transform().affine_inverse() * event.position
			for id in rects:
				# Tall pieces and the people on the chairs count as part of what was clicked
				if not rects[id].grow_individual(2, 18, 2, 2).has_point(at):
					continue
				for t in Diner.here.tasks(Diner.here.me) if Diner.here.me["work"].is_empty() else Diner.here.tasks({"hands": _hands_after(), "work": {}}):
					if t["at"] == id:
						press_at = Vector2.INF
						do_task(t)
						return
				if not GameState.is_open and _def(id) == Diner.here.store:
					press_at = Vector2.INF
					walk_and_do("fridge")
					return
	super(event)


## What the hands will hold once the current job is done (for clicks made ahead of time).
func _hands_after() -> Dictionary:
	var h: Dictionary = Diner.here.me["hands"]
	match str(Diner.here.me["work"].get("id", "")):
		"coat":
			return {"kind": "coated", "menu": Diner.here.next_dish()}
		"sauce":
			return {"kind": "plate", "menu": h["menu"], "cooked": h["cooked"], "t": 0.0}
		"fry", "serve", "toss", "shelve":
			return {}
	return h


func _update_proximity_prompt() -> void:
	var prompt := ""
	var cb := Callable()
	if player and not player.input_blocked and GameState.build_mode == "none" and Diner.on():
		var pp := player.position
		if GameState.is_open:
			var t := _task_here() if Diner.here.me["work"].is_empty() else {}
			if not t.is_empty():
				prompt = "[E] " + str(t["label"])
				cb = func(): do_task(t)
		elif pp.distance_to(pc_pos) < 46.0:
			prompt = Diner.here.reword("[E] 사무실 PC 열기 (재료·메뉴·순위·직원)")
			cb = func(): request_open_office_pc.emit()
		elif pp.distance_to(DOOR_POS) < 38.0:
			prompt = "[E] 가게 문 열고 영업 시작!"
			cb = func(): GameState.open_business_day()
		else:
			for f in Diner.here.pieces(Diner.here.store):
				if gap(f["id"], pp) < REACH:
					prompt = "[E] %s 보기 (%s)" % [Diner.here.words.get("store", "냉장고"), Diner.here.in_fridge()]
					cb = func(): request_open_office_pc.emit()
	active_interact_callable = cb
	if prompt != last_prompt:
		last_prompt = prompt
		nearby_prompt_changed.emit(prompt)


func _shown_ranking() -> Array:
	return Diner.here.ranking()


func _pick_words() -> String:
	return Diner.here.words["pick"]


func _refresh_dynamic_signs() -> void:
	if not Diner.on():
		return
	var top := _shown_ranking()
	billboard_top_lbl.text = "%s  %s 주차%s" % [_pick_words(), GameState.data["active_edition_week"], "" if GameState.data_label() == "실제 데이터" else "  (테스트 데이터)"]
	billboard_main_lbl.text = "1위 %s" % Diner.here.rival(top[0]["entity_id"])["name_ko"] if not top.is_empty() else ""
	if not Diner.here.hq().is_empty() and Diner.here.hq_rank() != 1:
		billboard_main_lbl.text += "  ·  우리 본사 %s" % ("%d위" % Diner.here.hq_rank() if Diner.here.hq_rank() > 0 else "순위 밖")
	rival_sign.visible = false
	shop_sign_lbl.text = str(GameState.data["shop_name"])
	_write_door_sign()


func _process(delta: float) -> void:
	super(delta)
	if not Diner.on():
		return
	player.busy = GameState.is_open and not Diner.here.me["work"].is_empty()
	if not player.busy and queued.is_valid():
		var next := queued
		queued = Callable()
		next.call()
	hand_sprite.texture = hands_texture(Diner.here.me["hands"]) if GameState.is_open else null
	look_again -= delta
	if look_again <= 0.0: # ten times a second is enough for the eye, and much less work for a phone
		look_again = 0.1
		for t in tops:
			t[0].texture = t[1].call()
	draw_again -= delta
	if draw_again <= 0.0:
		draw_again = 0.045
		gauges.queue_redraw()


func _bar(at: Vector2, w: float, part: float, col: Color) -> void:
	gauges.draw_rect(Rect2(at.x - w * 0.5 - 1, at.y - 1, w + 2, 5), PixelArt.INK)
	gauges.draw_rect(Rect2(at.x - w * 0.5, at.y, w, 3), Color("#6b4a3f"))
	gauges.draw_rect(Rect2(at.x - w * 0.5, at.y, w * clampf(part, 0.0, 1.0), 3), col)


func _draw_gauges() -> void:
	if not Diner.on():
		return
	if not GameState.is_open:
		_draw_arrow()
		return
	_draw_kitchen()
	_draw_work()
	_draw_orders()


func _draw_kitchen() -> void:
	var fry := Diner.here.fry_times()
	for id in Diner.here.fryers:
		if not rects.has(id):
			continue
		var birds: Array = Diner.here.fryers[id]
		var top := Vector2(rects[id].get_center().x, rects[id].end.y - 40.0)
		for i in range(birds.size()):
			var t := float(birds[i]["t"])
			var at := top - Vector2(0, 7 * i)
			if birds[i].has("side"):
				_bar(at, 24, t / float(Diner.here.ingredient(birds[i]["side"])["fry"]), Color("#4a9fdf"))
				continue
			var full := float(fry["burnt"])
			var state := Diner.here.cook_state(t)
			_bar(at, 24, t / full, {"raw": Color("#f7d9a0"), "good": Color("#5cae4b"), "brown": Color("#e8743b"), "burnt": Color("#b8373f")}[state])
			gauges.draw_rect(Rect2(at.x - 12 + 24 * float(fry["ready"]) / full, at.y - 1, 1, 5), Color.WHITE) # golden from here
		if birds.any(func(b): return not b.has("side") and Diner.here.cook_state(b["t"]) in ["good", "brown"]):
			var hop := 1.0 - cos(Time.get_ticks_msec() / 1000.0 * TAU / 0.5)
			gauges.draw_texture(PixelArt.get_bubble_texture("emote_ready"), top + Vector2(-9, -24 - 7 * (birds.size() - 1) - hop))


func _draw_work() -> void:
	for pair in [[Diner.here.me, player.position], [Diner.here.cook, cook_npc.position]]:
		var work: Dictionary = pair[0]["work"]
		if not work.is_empty():
			_bar(pair[1] + Vector2(0, -42), 22, 1.0 - float(work["left"]) / float(work["total"]), Color("#f7c53b"))
	_draw_arrow()


## The first days: an arrow over the place where the next step happens
func _draw_arrow() -> void:
	var next := guide_step()
	if next.has("spot") or (next.has("at") and rects.has(next["at"])):
		var c: Vector2 = next["spot"] if next.has("spot") else _arrow_spot(str(next["at"]))
		c.y += 1.0 - cos(Time.get_ticks_msec() / 1000.0 * TAU / 0.7)
		for pair in [[1.0, PixelArt.INK], [0.0, Color("#f7c53b")]]:
			var g: float = pair[0]
			gauges.draw_rect(Rect2(c + Vector2(-2 - g, -8 - g), Vector2(4 + g * 2, 6 + g)), pair[1])
			gauges.draw_colored_polygon(PackedVector2Array([c + Vector2(-6 - g * 2, -2 - g), c + Vector2(6 + g * 2, -2 - g), c + Vector2(0, 5 + g * 2)]), pair[1])


func _arrow_spot(id: String) -> Vector2:
	return Vector2(rects[id].get_center().x, rects[id].end.y - (54.0 if _def(id) == "table_set" else (80.0 if _def(id) == "kit_fryer" else 62.0))) # above the bubble of a fryer


## What each table is still waiting for
func _draw_orders() -> void:
	for team in Diner.here.teams:
		if team["phase"] == "food" and rects.has(team["table"]):
			var c: Vector2 = Vector2(rects[team["table"]].get_center().x, rects[team["table"]].end.y - (40.0 if Diner.here.party(team).size() < 3 else 62.0))
			var more := Diner.here.extras(team)
			var w := 18.0 + 11.0 * more.size()
			var x := c.x - w * 0.5
			gauges.draw_rect(Rect2(x - 1, c.y - 3, w + 2, 14), PixelArt.INK)
			gauges.draw_rect(Rect2(x, c.y - 2, w, 12), Color("#fffdf0"))
			gauges.draw_texture(Diner.here.food_art(team["menu"]), Vector2(x + 2, c.y - 1).round())
			for i in range(more.size()):
				gauges.draw_texture(PixelArt.tex("ing_" + more[i]), Vector2(x + 17 + 11 * i, c.y - 2))
			var left := 1.0 - float(team["wait"]) / Diner.here.patience("leave")
			gauges.draw_rect(Rect2(x, c.y + 9, w * clampf(left, 0.0, 1.0), 2), Color("#5cae4b") if left > 0.55 else (Color("#f7c53b") if left > 0.28 else Color("#b8373f")))
	# Fried side dishes that are done, on the bar next to the pass
	var at := 0
	for id in Diner.here.sides_done:
		for k in range(int(Diner.here.sides_done[id])):
			var pass_id: String = Diner.here.pieces("kit_pass")[0]["id"]
			gauges.draw_texture(PixelArt.tex("ing_" + id), Vector2(rects[pass_id].position.x - 12 - 11 * at, rects[pass_id].end.y - 28))
			at += 1
