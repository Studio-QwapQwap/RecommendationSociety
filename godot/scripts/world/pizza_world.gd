extends DinerWorld
class_name PizzaWorld
## The pizza shop's floor: dough and toppings along the wall, a wood oven whose fire shows how much it still has, and
## tables where up to four people share one pizza.

const PIZZA_STEPS := [["order", "주문"], ["stretch", "도우"], ["top", "토핑"], ["bake", "굽기"], ["turn", "돌리기"], ["lift", "꺼내기"], ["cut", "자르기"], ["serve", "서빙"], ["pay", "계산"], ["clear", "치우기"]]
const PIZZA_WORDS := {
	"order": "손님이 손을 들었어요. 식탁으로 가서 주문을 받으세요.",
	"stretch": "작업대에서 도우를 펴 두세요. 한가할 때 미리 펴 두면 빨라요.",
	"top": "토핑 작업대에서 소스를 바르고 토핑을 올리세요.",
	"bake": "피자를 화덕에 넣으세요. 한 번에 두 판을 구울 수 있어요.",
	"turn": "불 쪽만 익고 있어요. 피자를 한 번 돌려 주세요!",
	"lift": "피자가 다 익었어요! 막대가 초록색일 때 꺼내세요.",
	"wood": "불이 약해졌어요. 장작을 넣으면 다시 빨리 구워져요.",
	"cut": "카운터의 도마에서 피자를 자르세요.",
	"take": "다 된 피자를 들고 나가세요.",
	"serve": "주문한 손님의 식탁으로 가져다주세요.",
	"pay": "계산대에서 기다리는 손님의 계산을 도와주세요.",
	"clear": "빈 접시를 치워야 다음 손님이 앉아요.",
	"toss": "덜 익었거나 탔어요. 작업대 옆 통에 버리고 다시 만드세요.",
	"shelve": "기다리는 손님이 없어요. 피자를 잠깐 내려놓으세요.",
}


func _ready() -> void:
	steps = PIZZA_STEPS
	step_words = PIZZA_WORDS
	seat_up = 21.0 # the benches and the cloth are high: with less the faces in front are hidden
	row_gap = 16.0
	super()
	Pizza.team_came.connect(_on_team_came)
	Pizza.delivered.connect(_on_delivered)


func plan() -> Dictionary:
	return Pizza.plan


func _wall_things() -> Array:
	return [["prop_window", 372, 134], ["prop_pizza_board", 430, 136], ["prop_window", 488, 134], ["prop_clock", 520, 134], ["prop_garlic_braid", 556, 138], ["prop_window", 604, 134]]


func _side_things() -> Array:
	return [["prop_wood_pile", 20, 202], ["prop_sink", 20, 246], ["prop_box_stack", 20, 306], ["prop_soda_fridge", 618, 222], ["prop_basil_pot", 618, 270], ["prop_basil_pot", 618, 322]]


func _dress(body: Node2D, id: String, def_id: String, high: float) -> void:
	match def_id:
		"kit_stretch":
			_top(body, Vector2(5, high + 11), func(): return PixelArt.tex("dough_pile_%d" % mini(6, Pizza.pile.size())) if GameState.is_open and not Pizza.pile.is_empty() else null)
		"kit_woodoven":
			_top(body, Vector2(0, high + 44), func(): return _fire(id))
			for i in range(2):
				_top(body, Vector2(-7 + i * 14, high + 51), func(): return _in_oven(id, i), 0.95)
		"kit_cutpass":
			var first := bodies.keys().filter(func(k): return _def(k) == "kit_cutpass").size() - 1
			for i in range(3):
				var n := first * 3 + i
				_top(body, Vector2(-10 + i * 9, high + 11), func(): return Diner.here.food_art(Pizza.plates[n]["menu"]) if GameState.is_open and Pizza.plates.size() > n else null)
		"table_set":
			_top(body, Vector2(0, high + 18), func(): return _table_texture(id))
			for i in range(5): # the side dish in front, a glass for each of them at the corners
				_top(body, Vector2([0, -10, 10, -10, 10][i], high + [29, 27, 27, 11, 11][i]), func(): return _extra_texture(id, i), 0.7)


func _fire(id: String) -> Texture2D:
	var level := ceili(float(Pizza.fires.get(id, 1.0))) if GameState.is_open else 1
	return PixelArt.tex("fire_%d_%d" % [clampi(level, 1, 3), int(Time.get_ticks_msec() / 180) % 2])


func _in_oven(id: String, i: int) -> Texture2D:
	var in_it: Array = Pizza.fryers.get(id, [])
	if not GameState.is_open or in_it.size() <= i:
		return null
	return Pizza.pie_art(Pizza.dish(in_it[i]["menu"]), "s", Pizza.cook_state(in_it[i]["t"]))


## Quarter by quarter it disappears while they eat.
func _table_texture(id: String) -> Texture2D:
	var t: Dictionary = Pizza.tables.get(id, {})
	if not GameState.is_open or t.is_empty():
		return null
	if t["dirty"]:
		return PixelArt.tex("pie_plate")
	for team in Pizza.teams:
		if team["id"] == t["team"] and team["phase"] == "eat":
			var part := 1.0 - float(team["t"]) / float(Pizza.book["seconds"]["eat"])
			return Pizza.pie_art(Pizza.dish(team["menu"]), "m", Pizza.cook_state(team["cooked"]), clampi(int(part * 4.6), 0, 3))
	return null


func hands_texture(hands: Dictionary) -> Texture2D:
	match str(hands.get("kind", "")):
		"topped":
			return Pizza.pie_art(Pizza.dish(hands["menu"]), "m", "raw")
		"baked", "plate":
			return Pizza.pie_art(Pizza.dish(hands["menu"]), "m", Pizza.cook_state(hands["cooked"]))
	return null


func _hands_after() -> Dictionary:
	var h: Dictionary = Pizza.me["hands"]
	match str(Pizza.me["work"].get("id", "")):
		"top":
			return {"kind": "topped", "menu": Pizza.next_dish()}
		"cut":
			return h.merged({"kind": "plate", "t": 0.0}, true)
		"bake", "serve", "toss", "shelve":
			return {}
	return h


func idle_step() -> Dictionary:
	if Pizza.fryers.values().any(func(f): return not f.is_empty()):
		var turned: bool = Pizza.fryers.values().all(func(f): return f.all(func(x): return x["turn"] >= 0))
		return {"id": "lift" if turned else "turn", "words": "피자가 구워지는 중이에요. " + ("막대가 초록색이 되면 꺼내세요." if turned else "막대가 흰 줄을 넘으면 한 번 돌려요.")}
	return super()


func _arrow_spot(id: String) -> Vector2:
	return Vector2(rects[id].get_center().x, rects[id].end.y - 92.0) if _def(id) == "kit_woodoven" else super(id)


func _draw_kitchen() -> void:
	var times := Pizza.fry_times()
	for id in Pizza.fryers:
		if not rects.has(id):
			continue
		var c := Vector2(rects[id].get_center().x, rects[id].end.y)
		for i in range(Pizza.fryers[id].size()):
			var x: Dictionary = Pizza.fryers[id][i]
			var at := c + Vector2(-13 + 26 * i, -53)
			var t := float(x["t"])
			var full := float(times["burnt"])
			var state: String = Pizza.cook_state(t)
			_bar(at, 22, t / full, {"raw": Color("#f7d9a0"), "good": Color("#5cae4b"), "brown": Color("#e8743b"), "burnt": Color("#b8373f")}[state])
			gauges.draw_rect(Rect2(at.x - 11 + 22 * float(times["ready"]) / full, at.y - 1, 1, 5), Color.WHITE)
			if x["turn"] < 0:
				gauges.draw_rect(Rect2(at.x - 11 + 22 * float(times["turn_from"]) / full, at.y - 1, 1, 5), Color.WHITE)
			var hop := 1.0 - cos(Time.get_ticks_msec() / 1000.0 * TAU / 0.5)
			if state in ["good", "brown"]:
				gauges.draw_texture(PixelArt.get_bubble_texture("emote_ready"), at + Vector2(-9, -20 - hop))
			elif x["turn"] < 0 and t >= float(times["turn_from"]):
				gauges.draw_texture(PixelArt.get_bubble_texture("emote_turn"), at + Vector2(-9, -20 - hop))
		if Pizza.low_fire(id):
			gauges.draw_texture(PixelArt.get_bubble_texture("emote_wood"), c + Vector2(17, -36))
