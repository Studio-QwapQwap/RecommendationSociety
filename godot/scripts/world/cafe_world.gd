extends DinerWorld
class_name CafeWorld
## The café floor: a counter along the wall for making, a bar open to the guests, the queue in front of it along the dessert case.

const CAFE_STEPS := [["order", "주문"], ["pull", "내리기"], ["lift", "꺼내기"], ["finish", "완성"], ["serve", "내기"], ["offer", "권하기"], ["clear", "치우기"]]
const CAFE_WORDS := {
	"order": "손님이 계산대에 왔어요. 주문을 받고 바로 계산하세요.",
	"pull": "커피 머신에서 샷을 내리세요. 한 번에 두 잔까지 돼요.",
	"lift": "줄기가 황금색이에요! 막대가 초록색일 때 꺼내세요.",
	"finish": "제조대에서 우유와 시럽을 넣어 완성하세요.",
	"brew": "제조대에서 바로 만드는 음료예요.",
	"take": "다 된 음료를 들고 나가세요.",
	"serve": "앉아서 기다리는 손님의 자리로 가져다주세요.",
	"pickup": "포장 음료는 픽업대에 올려 두면 손님이 가져가요.",
	"offer": "빈 컵을 들고 두리번거려요. 한 잔 더 권해 보세요.",
	"clear": "빈 컵을 치워야 다음 손님이 앉아요.",
	"toss": "샷이 탔어요. 버리고 다시 내리세요.",
	"shelve": "음료를 픽업대에 잠깐 내려놓으세요.",
}


func _ready() -> void:
	steps = CAFE_STEPS
	step_words = CAFE_WORDS
	super()
	cook_home = Vector2(196, 214)
	cook_npc.home = cook_home
	cook_npc.position = cook_home
	Cafe.team_came.connect(_on_team_came)
	Cafe.delivered.connect(_on_delivered)


func plan() -> Dictionary:
	return Cafe.plan


func _wall_things() -> Array:
	return [["prop_window", 422, 134], ["prop_plant_shelf", 474, 138], ["prop_window", 526, 134], ["prop_clock", 560, 134], ["prop_cafe_frame", 586, 137], ["prop_window", 622, 134]]


func _side_things() -> Array:
	return [["prop_bean_sacks", 20, 286], ["prop_fig_tree", 20, 330], ["prop_self_bar", 620, 214], ["prop_book_rack", 621, 272], ["prop_fig_tree", 620, 330]]


## Tiles and the menu over the counter along the wall, a dark floor behind the bar, and the bar around the corner.
func _build_kitchen() -> void:
	var bar := tile_rect(plan()["bar"])
	var side := tile_rect(plan()["side"])
	var deep := side.end.x
	_tiled(rug_layer, PixelArt.tex("tile_cafe_kitchen"), Rect2(0, 176, deep, bar.end.y - 176))
	_tiled(rug_layer, PixelArt.tex("tile_cafe_subway"), Rect2(0, 124, deep, 52))
	_rect(rug_layer, Rect2(0, 124, deep, 2), PixelArt.INK)
	_rect(rug_layer, Rect2(deep - 4, 124, 5, 60), PixelArt.INK)
	_rect(rug_layer, Rect2(deep - 3, 125, 3, 58), PixelArt.WOOD_MID)
	_rect(rug_layer, Rect2(0, 176, deep - 4, 1), Color("#5a5a78"))
	_sprite(rug_layer, "prop_cup_shelf", Vector2(38, 145))
	_sprite(rug_layer, "prop_menu_board", Vector2(126, 142))
	for x in [200, 226, 252]:
		_sprite(rug_layer, "prop_pendant", Vector2(x, 138))
	var back := tile_rect(plan()["back"])
	_tiled(rug_layer, PixelArt.tex("tile_back_bar"), Rect2(0, back.end.y - 26, back.end.x, 26))
	_rect(rug_layer, Rect2(0, back.end.y, deep, 3), Color(0.23, 0.14, 0.19, 0.22))
	_block_nav(Rect2(0, 152, back.end.x, back.end.y - 152))
	_block_nav(Rect2(back.end.x, 152, deep - back.end.x, 26))
	var corner := Node2D.new() # the short side of the bar, seen from above
	corner.position = Vector2(side.position.x, bar.end.y - 4.0)
	var tall := side.size.y + 8.0
	_rect(corner, Rect2(0, 4 - tall, 16, tall), PixelArt.INK)
	_rect(corner, Rect2(0, 5 - tall, 15, tall - 16), Color("#e3ae6b"))
	_rect(corner, Rect2(0, 5 - tall, 15, 1), Color("#f7d9a0"))
	_rect(corner, Rect2(13, 6 - tall, 2, tall - 17), Color("#c07f45"))
	_rect(corner, Rect2(0, -10, 15, 13), Color("#1f4a3d"))
	for x in [3, 7, 11]:
		_rect(corner, Rect2(x, -10, 1, 11), Color("#17382f"))
	ysort_layer.add_child(corner)
	_solid(side)
	_build_bar("tile_bar_cafe")
	var pc := tile_rect(plan()["pc"])
	_place(PixelArt.tex("prop_order_pc"), pc)
	_block_nav(_body_rect(pc))


## Whoever wears earphones is only asked when the player really means it.
func _risky(t: Dictionary) -> bool:
	return t["id"] == "offer" and Cafe._team(t["team"]).get("sign", "") == "ear"


func _new_guest() -> DinerGuest:
	return CafeGuest.new()


func _dress(body: Node2D, id: String, def_id: String, high: float) -> void:
	match def_id:
		"kit_machine":
			for i in range(2):
				_top(body, Vector2(-1 + i * 10, high + 20), func(): return _cup_in(Cafe.machines.get(id, {"cups": []})["cups"], i), 0.7)
		"kit_pickup":
			var first := bodies.keys().filter(func(k): return _def(k) == "kit_pickup").size() - 1
			for i in range(8):
				var n := first * 8 + i
				_top(body, Vector2(-11 + i % 4 * 7, high + 5 + i / 4 * 5), func(): return _cup_in(Cafe.plates, n), 0.8)
		"kit_case":
			for i in range(6):
				_top(body, Vector2(-9 + i % 3 * 9, high + 7 + i / 3 * 9), func(): return _sweet(i), 0.8)
		"table_set", "seat_outlet":
			var y := high + (13 if def_id == "table_set" else 2)
			var gap := 8.0 if def_id == "table_set" else 11.0
			_top(body, Vector2(-gap, y - 1), func(): return _on_table(id, "cup0"), 0.8)
			_top(body, Vector2(gap, y - 1), func(): return _on_table(id, "cup1"), 0.8)
			_top(body, Vector2(0, y + 1), func(): return _on_table(id, "middle"), 0.9)


func _cup_in(cups: Array, i: int) -> Texture2D:
	return Cafe.food_art(cups[i]["menu"]) if GameState.is_open and cups.size() > i else null


## The case shows what is left, kinds taking turns.
func _sweet(i: int) -> Texture2D:
	if not Diner.on():
		return null
	var kinds := Cafe.on_sale("desserts").filter(func(x): return Cafe.left(x["id"]) > 0)
	return PixelArt.tex("ing_" + str(kinds[i % kinds.size()]["id"])) if not kinds.is_empty() and Cafe.left(kinds[i % kinds.size()]["id"]) > i / kinds.size() else null


func _on_table(id: String, what: String) -> Texture2D:
	var t: Dictionary = Cafe.tables.get(id, {})
	if not GameState.is_open or t.is_empty():
		return null
	if t["dirty"]:
		return PixelArt.tex("cups_empty") if what == "middle" else null
	var team := Cafe._team(t["team"])
	if team.is_empty() or team["phase"] not in ["food", "eat"]:
		return null
	if what == "middle":
		return PixelArt.tex("ing_" + str(team["dessert"])) if team["dessert"] != "" else (PixelArt.tex("laptop") if team["long"] and team["friend"] == "" else null)
	var i := 0 if what == "cup0" else 1
	return Cafe.food_art(team["cups"][i]["menu"]) if int(team.get("got", 0)) > i and not (i == 0 and team["sign"] == "cup" and int(team["got"]) == int(team["want"])) else null


func hands_texture(hands: Dictionary) -> Texture2D:
	return _cup_in(hands.get("cups", []), 0)


## Guests queue in front of the bar, from the till past the dessert case towards the door.
func line_spot(team: Dictionary) -> Vector2:
	return counter_world_pos + Vector2(30.0 * maxi(0, Cafe.line().find(team)), 2.0)


func pickup_spot(team: Dictionary) -> Vector2:
	var waiting := Cafe.teams.filter(func(t): return t["phase"] == "pick")
	var r: Rect2 = rects[Cafe.pieces("kit_pickup")[0]["id"]]
	var i := maxi(0, waiting.find(team))
	return Vector2(r.get_center().x + [0.0, -26.0, 26.0][i % 3] + 12.0 * (i / 3), r.end.y + 12.0 + 16.0 * (i / 3))


func _arrow_spot(id: String) -> Vector2:
	if _def(id) == "seat_outlet":
		return Vector2(rects[id].get_center().x, rects[id].end.y - 70.0)
	return super(id) + Vector2(0, -8.0 if _def(id) == "kit_machine" else 0.0)


func idle_step() -> Dictionary:
	if Cafe.machines.values().any(func(m): return not m["cups"].is_empty()):
		return {"id": "lift", "words": "샷이 내려오는 중이에요. 막대가 초록색이 되면 꺼내세요."}
	if Cafe.teams.any(func(t): return t["sign"] == "ear" and t["phase"] == "eat"):
		return {"id": "", "words": "이어폰을 낀 손님은 쉬고 싶어 해요. 가만히 두세요."}
	return {"id": "", "words": "손님이 쉬는 중이에요. 다음 할 일이 곧 생겨요." if not Cafe.teams.is_empty() else "문을 열었어요. 손님을 기다리세요."}


func _hands_after() -> Dictionary:
	var h: Dictionary = Cafe.me["hands"]
	match str(Cafe.me["work"].get("id", "")):
		"lift":
			return {"kind": "shots", "cups": Cafe.machines[Cafe.me["work"]["at"]]["cups"].map(func(c): return c.merged({"shot": 9.0}, true))}
		"finish":
			return {"kind": "drinks", "cups": h.get("cups", [])}
		"serve", "toss", "shelve", "pickup":
			return {}
	return h


## The sign on the wall takes turns: one question after the other.
func _question() -> String:
	var all: Array = Cafe.book["purposes"]
	return all[int(Time.get_ticks_msec() / 7000.0) % all.size()]["question"]


func _shown_ranking() -> Array:
	return Cafe.ranking_for(_question())


func _pick_words() -> String:
	return "AI에게 물은 " + {"commute": "저가 커피 맛집", "any": "카페 순위", "taste": "프리미엄 커피 맛집", "dessert": "디저트 카페"}[Cafe.book["purposes"].filter(func(p): return p["question"] == _question())[0]["id"]]


func _draw_kitchen() -> void:
	var shot := Cafe.shot_times()
	for id in Cafe.machines:
		var m: Dictionary = Cafe.machines[id]
		if not rects.has(id) or m["cups"].is_empty():
			continue
		var t := float(m["t"])
		var state := Cafe.shot_state(t)
		var top := Vector2(rects[id].get_center().x, rects[id].end.y - 49.0)
		# The stream tells it too: dark, then golden, then pale
		for i in range(m["cups"].size()):
			gauges.draw_rect(Rect2(top.x - 1 + i * 10, rects[id].end.y - 27.0, 1, 4), {"raw": Color("#5c3226"), "good": Color("#f7c53b"), "bitter": Color("#fff0a0"), "burnt": Color("#fffdf0")}[state])
		var full := float(shot["burnt"])
		_bar(top, 24, t / full, {"raw": Color("#f7d9a0"), "good": Color("#5cae4b"), "bitter": Color("#e8743b"), "burnt": Color("#b8373f")}[state])
		gauges.draw_rect(Rect2(top.x - 12 + 24 * float(shot["ready"]) / full, top.y - 1, 1, 5), Color.WHITE)
		if state in ["good", "bitter"]:
			var hop := 1.0 - cos(Time.get_ticks_msec() / 1000.0 * TAU / 0.5)
			gauges.draw_texture(PixelArt.get_bubble_texture("emote_ready"), top + Vector2(-9, -22 - hop))


## The cups each guest has paid for; the pale ones are still to come.
func _draw_orders() -> void:
	for team in Cafe.teams:
		var again: bool = team.get("again", false)
		if not (team["phase"] in ["food", "pick"] or again):
			continue
		var c: Vector2
		if team["phase"] == "pick":
			c = pickup_spot(team) + Vector2(0, -48)
		elif rects.has(team["table"]):
			c = Vector2(rects[team["table"]].get_center().x, rects[team["table"]].end.y - (42.0 if _def(team["table"]) == "table_set" else 62.0))
		else:
			continue
		var cups: Array = team["cups"].slice(-1) if again else team["cups"]
		var here := 0 if again else (Cafe._ready_cups(team).size() if team["phase"] == "pick" else int(team.get("got", 0)))
		var w := 8.0 * cups.size() + 4.0
		gauges.draw_rect(Rect2(c + Vector2(-w * 0.5 - 1, -4), Vector2(w + 2, 18)), PixelArt.INK)
		gauges.draw_rect(Rect2(c + Vector2(-w * 0.5, -3), Vector2(w, 16)), Color("#fffdf0"))
		for i in range(cups.size()):
			gauges.draw_texture(Cafe.food_art(cups[i]["menu"]), c + Vector2(-w * 0.5 + 1 + 8 * i, -3), Color.WHITE if i < here else Color(1, 1, 1, 0.45))
		var left := 1.0 - float(team["wait"]) / Cafe.patience("very_long" if again else "leave")
		gauges.draw_rect(Rect2(c + Vector2(-w * 0.5, 11), Vector2(w * clampf(left, 0.0, 1.0), 2)), Color("#5cae4b") if left > 0.6 else (Color("#f7c53b") if left > 0.28 else Color("#b8373f")))
