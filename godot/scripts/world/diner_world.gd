extends ShopWorld
class_name DinerWorld
## The restaurant floor: a kitchen, tables with guests on their chairs, and one shopkeeper (plus a cook) in between.
## What can be done right now comes from Diner.tasks(); [E], a click on the furniture and the HUD buttons all use it.

const REACH := 22.0 # from the edge of a piece to the shopkeeper's feet
const KITCHEN := Rect2(40, 168, 192, 176) # tiled part of the floor

var rects := {} # furniture id -> floor rectangle ("counter" for the till)
var stands := {} # furniture id -> where to stand for it
var bodies := {} # furniture id -> node, for what lies on top of it
var tops: Array = [] # [sprite, callable giving its texture or null]
var cook_npc: DinerCook
var gauges: Node2D
var hand_sprite: Sprite2D
var queued: Callable = Callable() # clicked while the hands were still busy


func _ready() -> void:
	super()
	hand_sprite = Sprite2D.new()
	hand_sprite.position = Vector2(0, -36)
	player.add_child(hand_sprite)
	cook_npc = DinerCook.new()
	cook_npc.world = self
	cook_npc.home = Vector2(140, 262)
	cook_npc.position = cook_npc.home
	cook_npc.set_meta("fixture", true)
	ysort_layer.add_child(cook_npc)
	gauges = Node2D.new()
	gauges.z_index = 15
	gauges.draw.connect(_draw_gauges)
	fx_layer.add_child(gauges)
	Diner.team_came.connect(_on_team_came)


func _build_title_preview_scene() -> void:
	_clear_floor("warm_oak")


func _clear_floor(theme_id: String) -> void:
	super(theme_id)
	_tiled(rug_layer, PixelArt.get_floor_tile("terrazzo_cream" if theme_id != "terrazzo_cream" else "cyber_cyan"), KITCHEN)
	_rect(rug_layer, Rect2(KITCHEN.end.x, KITCHEN.position.y, 2, KITCHEN.size.y), Color(0.23, 0.14, 0.19, 0.35))


func _rebuild_shop_floor() -> void:
	if not Diner.on():
		return
	_clear_floor(str(GameState.data["layout"].get("floor_theme", "warm_oak")))
	_reset_nav()
	for s in sign_stars:
		s.visible = false
	_stand(_new_sprite("prop_pc_desk"), OFFICE_PC_POS, BODY_HALF_W)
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
		match str(o["def_id"]):
			"counter":
				counter_world_pos = Vector2(r.get_center().x, r.position.y - 4.0)
				stands[id] = Vector2(r.get_center().x - 14.0, r.end.y + 8.0)
				if nav.is_point_solid(Vector2i((stands[id] / NAV_CELL).round())) or not nav.region.has_point(Vector2i((stands[id] / NAV_CELL).round())):
					stands[id] = _standing_spot(r)
			"kit_fryer":
				for i in range(Diner.fryer_room()):
					_top(body, Vector2(-3 + i * 6, high + 10 + i), func(): return _bird_texture(id, i), 0.75)
			"kit_pass":
				var first := bodies.keys().filter(func(k): return str(k).begins_with("pass") or _def(k) == "kit_pass").size() - 1
				for i in range(3):
					var n := first * 3 + i
					_top(body, Vector2(-10 + i * 10, high + 11), func(): return PixelArt.tex(Diner.food_art(Diner.plates[n]["menu"])) if Diner.plates.size() > n else null)
			"table_set":
				_top(body, Vector2(0, high + 14), func(): return _table_texture(id))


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
	var birds: Array = Diner.fryers.get(fryer, [])
	return PixelArt.tex("bird_" + Diner.cook_state(birds[i]["t"])) if GameState.is_open and birds.size() > i else null


func _table_texture(id: String) -> Texture2D:
	var t: Dictionary = Diner.tables.get(id, {})
	if not GameState.is_open or t.is_empty():
		return null
	if t["dirty"]:
		return PixelArt.tex("food_bones")
	for team in Diner.teams:
		if team["id"] == t["team"] and team["phase"] == "eat":
			return PixelArt.tex(Diner.food_art(team["menu"]))
	return null


func hands_texture(hands: Dictionary) -> Texture2D:
	match str(hands.get("kind", "")):
		"coated":
			return PixelArt.tex("bird_raw")
		"fried":
			return PixelArt.tex("bird_" + Diner.cook_state(hands["cooked"]))
		"plate":
			return PixelArt.tex(Diner.food_art(hands["menu"]))
	return null


## Where a team stands to pay: in front of the till, the next ones behind.
func pay_spot(team: Dictionary) -> Vector2:
	var line := Diner.teams.filter(func(t): return t["phase"] == "pay")
	return counter_world_pos + Vector2(-32.0 * maxi(0, line.find(team)), 0)


func _on_team_came(team: Dictionary) -> void:
	var from_left := randi() % 2 == 0
	for i in range(1 if str(team["friend"]) == "" else 2):
		var npc := DinerGuest.new()
		npc.team = team
		npc.world = self
		npc.lead = i == 0
		npc.find_path = find_path
		npc.setup({"id": team["id"], "kind": "eat", "citizen_id": team["citizen_id"] if i == 0 else team["friend"], "citizen_name": team["citizen_name"]}, Vector2.ZERO, counter_world_pos, DOOR_POS, from_left)
		if i == 0:
			npc.regular_moment.connect(func(): _celebrate_regular(npc))
		ysort_layer.add_child(npc)


# === DOING THINGS ===
func gap(id: String, p: Vector2) -> float:
	var r: Rect2 = rects[id]
	return p.distance_to(p.clamp(r.position, r.end))


## The task the shopkeeper can start from here, the most pressing first.
func _task_here() -> Dictionary:
	var can := Diner.tasks(Diner.me)
	var to_serve := can.any(func(t): return t["id"] == "serve")
	for t in can:
		if t["id"] == "shelve" and to_serve: # pressing [E] twice must not put the plate back; a click still does
			continue
		if str(t["label"]).contains("덜 익었"): # only a click on the fryer itself takes a raw bird out
			continue
		if rects.has(t["at"]) and gap(t["at"], player.position) < REACH:
			return t
	return {}


func do_task(t: Dictionary) -> void:
	if player.input_blocked or t.is_empty() or not stands.has(t["at"]):
		return
	if not Diner.me["work"].is_empty():
		queued = func(): do_task(t)
		return
	looking = false
	var act := func():
		player.facing = "up" if rects[t["at"]].get_center().y < player.position.y - 4.0 else ("down" if rects[t["at"]].position.y > player.position.y else player.facing)
		Diner.begin(Diner.me, t)
	if gap(t["at"], player.position) < REACH:
		player.stop()
		act.call()
	else:
		player.follow_path(find_path(player.position, stands[t["at"]]), act)


## HUD buttons: the most pressing thing for each kind of work.
func actions() -> Array:
	var out: Array = []
	for t in Diner.tasks(Diner.me):
		if t["id"] == "shelve" and not out.is_empty():
			continue
		if out.size() < 3 and t["id"] != "toss" and not out.any(func(o): return o["id"] == t["id"]) and not str(t["label"]).contains("덜 익었"):
			out.append(t)
	return out if not out.is_empty() else Diner.tasks(Diner.me).filter(func(t): return t["id"] == "toss")


const STEPS := [["order", "주문"], ["coat", "튀김옷"], ["fry", "튀기기"], ["lift", "건지기"], ["sauce", "담기"], ["serve", "서빙"], ["pay", "계산"], ["clear", "치우기"]]
const STEP_WORDS := {
	"order": "손님이 손을 들었어요. 식탁으로 가서 주문을 받으세요.",
	"coat": "주문이 들어왔어요. 손질대에서 닭에 튀김옷을 입히세요.",
	"fry": "튀김옷 입힌 닭을 튀김기에 넣으세요.",
	"lift": "닭이 노릇해요! 막대가 초록색일 때 건지세요.",
	"sauce": "주황색 조리대에서 접시에 담으세요.",
	"take": "다 된 접시를 들고 나가세요.",
	"serve": "주문한 손님의 식탁으로 가져다주세요.",
	"pay": "계산대에서 기다리는 손님의 계산을 도와주세요.",
	"clear": "빈 접시를 치워야 다음 손님이 앉아요.",
	"toss": "덜 익었거나 탔어요. 손질대에 버리고 다시 만드세요.",
	"shelve": "기다리는 손님이 없어요. 접시를 잠깐 내려놓으세요.",
}


## What somebody who has never cooked here should do next: {id, at, words}. {} once the first days are over.
func guide_step() -> Dictionary:
	if not Diner.on() or not GameState.is_open or not Diner.first_days():
		return {}
	var jobs := actions() if Diner.me["work"].is_empty() else [Diner.me["work"]]
	if not jobs.is_empty():
		var id := str(jobs[0]["id"])
		return {"id": "serve" if id == "take" else id, "at": jobs[0]["at"], "words": STEP_WORDS.get(id, "")}
	if Diner.fryers.values().any(func(f): return not f.is_empty()):
		return {"id": "lift", "words": "닭이 익는 중이에요. 막대가 초록색이 되면 건지세요."}
	return {"id": "", "words": "손님이 먹는 중이에요. 다음 할 일이 곧 생겨요." if not Diner.teams.is_empty() else "문을 열었어요. 손님을 기다리세요."}


func walk_and_do(spot: String) -> void:
	if spot == "fridge" and not player.input_blocked:
		var id: String = Diner.pieces("kit_fridge")[0]["id"]
		player.follow_path(find_path(player.position, stands[id]), func(): request_open_office_pc.emit())
		return
	super(spot)


func pc_available() -> bool:
	return not GameState.is_open


func deciding_shopper() -> ShopperNpc:
	return null


func _unhandled_input(event: InputEvent) -> void:
	if player != null and not player.input_blocked and GameState.build_mode == "none":
		var tap: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and (not event.pressed and press_at != Vector2.INF and not panned if UiStyle.touch else event.pressed)
		if tap:
			var at: Vector2 = get_viewport().get_canvas_transform().affine_inverse() * event.position
			for id in rects:
				# Tall pieces and the people on the chairs count as part of what was clicked
				if not rects[id].grow_individual(2, 18, 2, 2).has_point(at):
					continue
				for t in Diner.tasks(Diner.me) if Diner.me["work"].is_empty() else Diner.tasks({"hands": _hands_after(), "work": {}}):
					if t["at"] == id:
						press_at = Vector2.INF
						do_task(t)
						return
				if not GameState.is_open and _def(id) == "kit_fridge":
					press_at = Vector2.INF
					walk_and_do("fridge")
					return
	super(event)


## What the hands will hold once the current job is done (for clicks made ahead of time).
func _hands_after() -> Dictionary:
	var h: Dictionary = Diner.me["hands"]
	match str(Diner.me["work"].get("id", "")):
		"coat":
			return {"kind": "coated", "menu": Diner.next_dish()}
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
			var t := _task_here() if Diner.me["work"].is_empty() else {}
			if not t.is_empty():
				prompt = "[E] " + str(t["label"])
				cb = func(): do_task(t)
		elif pp.distance_to(OFFICE_PC_POS) < 46.0:
			prompt = "[E] 사무실 PC 열기 (재료·메뉴·순위·직원)"
			cb = func(): request_open_office_pc.emit()
		elif pp.distance_to(DOOR_POS) < 38.0:
			prompt = "[E] 가게 문 열고 영업 시작!"
			cb = func(): GameState.open_business_day()
		else:
			for f in Diner.pieces("kit_fridge"):
				if gap(f["id"], pp) < REACH:
					prompt = "[E] 냉장고 보기 (닭 %d마리)" % Diner.left("chicken")
					cb = func(): request_open_office_pc.emit()
	active_interact_callable = cb
	if prompt != last_prompt:
		last_prompt = prompt
		nearby_prompt_changed.emit(prompt)


func _refresh_dynamic_signs() -> void:
	if not Diner.on():
		return
	var top := Diner.ranking()
	billboard_top_lbl.text = "AI가 추천한 치킨집  %s 주차%s" % [GameState.data["active_edition_week"], "" if GameState.data_label() == "실제 데이터" else "  (테스트 데이터)"]
	billboard_main_lbl.text = "1위 %s" % Diner.rival(top[0]["entity_id"])["name_ko"] if not top.is_empty() else ""
	rival_sign.visible = false
	shop_sign_lbl.text = str(GameState.data["shop_name"])
	door_plate.color = PixelArt.LEAF_MID if GameState.is_open else PixelArt.TERRA_MID
	door_status_lbl.text = "영업 중" if GameState.is_open else "준비 중"


func _process(delta: float) -> void:
	super(delta)
	if not Diner.on():
		return
	player.busy = GameState.is_open and not Diner.me["work"].is_empty()
	if not player.busy and queued.is_valid():
		var next := queued
		queued = Callable()
		next.call()
	hand_sprite.texture = hands_texture(Diner.me["hands"]) if GameState.is_open else null
	for t in tops:
		t[0].texture = t[1].call()
	gauges.queue_redraw()


func _bar(at: Vector2, w: float, part: float, col: Color) -> void:
	gauges.draw_rect(Rect2(at.x - w * 0.5 - 1, at.y - 1, w + 2, 5), PixelArt.INK)
	gauges.draw_rect(Rect2(at.x - w * 0.5, at.y, w, 3), Color("#6b4a3f"))
	gauges.draw_rect(Rect2(at.x - w * 0.5, at.y, roundf(w * clampf(part, 0.0, 1.0)), 3), col)


func _draw_gauges() -> void:
	if not GameState.is_open or not Diner.on():
		return
	var fry := Diner.fry_times()
	for id in Diner.fryers:
		if not rects.has(id):
			continue
		var birds: Array = Diner.fryers[id]
		var top := Vector2(rects[id].get_center().x, rects[id].end.y - 40.0)
		for i in range(birds.size()):
			var t := float(birds[i]["t"])
			var at := top - Vector2(0, 7 * i)
			var full := float(fry["burnt"])
			var state := Diner.cook_state(t)
			_bar(at, 24, t / full, {"raw": Color("#f7d9a0"), "good": Color("#5cae4b"), "brown": Color("#e8743b"), "burnt": Color("#b8373f")}[state])
			gauges.draw_rect(Rect2(at.x - 12 + 24 * float(fry["ready"]) / full, at.y - 1, 1, 5), Color.WHITE) # golden from here
		if birds.any(func(b): return Diner.cook_state(b["t"]) in ["good", "brown"]):
			var hop := 2.0 if fmod(Time.get_ticks_msec() / 1000.0, 0.5) < 0.25 else 0.0
			gauges.draw_texture(PixelArt.get_bubble_texture("emote_ready"), top + Vector2(-9, -24 - 7 * (birds.size() - 1) - hop))
	for pair in [[Diner.me, player.position], [Diner.cook, cook_npc.position]]:
		var work: Dictionary = pair[0]["work"]
		if not work.is_empty():
			_bar(pair[1] + Vector2(0, -42), 22, 1.0 - float(work["left"]) / float(work["total"]), Color("#f7c53b"))
	# The first days: an arrow over the place where the next step happens
	var next := guide_step()
	if next.has("at") and rects.has(next["at"]):
		var c := Vector2(rects[next["at"]].get_center().x, rects[next["at"]].end.y - (54.0 if _def(next["at"]) == "table_set" else (80.0 if _def(next["at"]) == "kit_fryer" else 62.0))) # above the bubble of a fryer
		c.y += 2.0 if fmod(Time.get_ticks_msec() / 1000.0, 0.7) < 0.35 else 0.0
		for pair in [[1.0, PixelArt.INK], [0.0, Color("#f7c53b")]]:
			var g: float = pair[0]
			gauges.draw_rect(Rect2(c + Vector2(-2 - g, -8 - g), Vector2(4 + g * 2, 6 + g)), pair[1])
			gauges.draw_colored_polygon(PackedVector2Array([c + Vector2(-6 - g * 2, -2 - g), c + Vector2(6 + g * 2, -2 - g), c + Vector2(0, 5 + g * 2)]), pair[1])
	# What each table is still waiting for
	for team in Diner.teams:
		if team["phase"] == "food" and rects.has(team["table"]):
			var c: Vector2 = Vector2(rects[team["table"]].get_center().x, rects[team["table"]].end.y - 40.0)
			gauges.draw_rect(Rect2(c + Vector2(-10, -3), Vector2(20, 14)), PixelArt.INK)
			gauges.draw_rect(Rect2(c + Vector2(-9, -2), Vector2(18, 12)), Color("#fffdf0"))
			gauges.draw_texture(PixelArt.tex(Diner.food_art(team["menu"])), c + Vector2(-7, -1))
			var left := 1.0 - float(team["wait"]) / Diner.patience("leave")
			gauges.draw_rect(Rect2(c + Vector2(-9, 9), Vector2(roundf(18 * left), 2)), Color("#5cae4b") if left > 0.55 else (Color("#f7c53b") if left > 0.28 else Color("#b8373f")))
