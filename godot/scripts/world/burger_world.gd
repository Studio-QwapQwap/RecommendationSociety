extends DinerWorld
class_name BurgerWorld
## The burger shop's floor: a griddle along the wall, a warm drawer beside it, the stacking place and the trays on the
## counter, a queue at the till, booths with numbered flags, and a shelf by the door where guests bring their trays back.

const BURGER_STEPS := [["order", "주문"], ["smash", "굽기"], ["flip", "뒤집기"], ["lift", "꺼내기"], ["fries", "튀기기"], ["stack", "쌓기"], ["serve", "서빙"], ["clear", "정리"]]
const BURGER_WORDS := {
	"order": "손님이 계산대에 왔어요. 주문을 받고 바로 계산하세요.",
	"smash": "철판에 고기를 올리고 꾹 누르세요. 한 번에 여섯 장까지 구워요.",
	"flip": "가장자리가 익었어요! 지금 뒤집으세요.",
	"lift": "다 익었어요! 막대가 초록색일 때 서랍에 넣으세요.",
	"fries": "세트 손님이 있어요. 감자는 다 되면 저절로 올라와요.",
	"stack": "쪽지를 보고 버거를 쌓으세요. 손님마다 빼 달라는 게 달라요.",
	"wrap": "뚜껑을 덮고 포장지로 싸는 중이에요.",
	"take": "쟁반이 다 찼어요. 들고 나가세요.",
	"serve": "쟁반과 같은 번호의 깃발로 가져다주세요.",
	"clear": "식탁에 쟁반이 남아 있어요. 치워야 다음 손님이 앉아요.",
	"empty": "퇴식대에 쟁반이 쌓였어요. 가득 차기 전에 비우세요.",
	"shelve": "쟁반을 잠깐 내려놓으세요.",
}
const DIGIT_ROWS := ["111101101101111", "010110010010111", "111001111100111", "111001111001111", "101101111001001", "111100111001111", "111100111101111", "111001001001001", "111101111101111", "111101111001111"]


func _ready() -> void:
	steps = BURGER_STEPS
	step_words = BURGER_WORDS
	super()
	Burger.team_came.connect(_on_team_came)
	Burger.delivered.connect(_on_delivered)


func plan() -> Dictionary:
	return Burger.plan


func _new_guest() -> DinerGuest:
	return BurgerGuest.new()


func _wall_things() -> Array:
	return [["prop_window", 372, 134], ["prop_globe_lamp", 404, 137], ["prop_burger_sign", 440, 138], ["prop_globe_lamp", 476, 137], ["prop_window", 508, 134], ["prop_clock", 540, 134], ["prop_globe_lamp", 568, 137], ["prop_window", 604, 134]]


func _side_things() -> Array:
	return [["prop_bottle_crates", 20, 202], ["prop_sink", 20, 246], ["prop_cactus", 18, 310], ["prop_drink_fountain", 616, 222], ["prop_jukebox", 618, 292], ["prop_cactus", 620, 330]]


func _dress(body: Node2D, id: String, def_id: String, high: float) -> void:
	match def_id:
		"kit_griddle":
			for i in range(6):
				_top(body, Vector2(-15 + 15 * (i % 3), high + 10 + 5 * (i / 3)), func(): return _on_grill(id, i))
		"kit_fries":
			_top(body, Vector2(0, high + 12), func(): return PixelArt.tex("ing_" + str(Burger.fryers[id][0]["side"])) if GameState.is_open and not Burger.fryers.get(id, []).is_empty() else null, 0.9)
		"kit_stack":
			_top(body, Vector2(0, high + 8), func(): return _in_the_making())
		"kit_tray":
			for i in range(2):
				_top(body, Vector2(-8 + 16 * i, high + 6), func(): return _waiting_tray(i), 0.8)
		"tray_return":
			for i in range(6):
				_top(body, Vector2(0, high + 27 - 3 * i), func(): return PixelArt.tex("burger_tray_empty") if GameState.is_open and Burger.returned > i else null, 0.6)
		"table_set":
			_top(body, Vector2(0, high + 15), func(): return _table_texture(id))


func _on_grill(id: String, i: int) -> Texture2D:
	var in_it: Array = Burger.grills.get(id, [])
	if not GameState.is_open or in_it.size() <= i:
		return null
	var state := Burger.patty_state(in_it[i])
	return PixelArt.tex("grill_%s_%s" % [in_it[i]["id"], "burnt" if state == "burnt" else ("done" if float(in_it[i]["flipped"]) >= 0.0 else "raw")])


func _in_the_making() -> Texture2D:
	if not GameState.is_open:
		return null
	for who in [Burger.me, Burger.cook]:
		if who["work"].get("id", "") in ["wrap", "stack"]:
			var b := Burger.burger(who["work"])
			return Burger.burger_art(b["layers"], "s", true) if b.has("layers") else Burger.food_art(b.get("menu", "cheese"))
	return null


## The trays that fill up while their burgers are made, the first two of them.
func _waiting_tray(i: int) -> Texture2D:
	if not GameState.is_open:
		return null
	var held := str(Burger.me["hands"].get("team", ""))
	var some := Burger._waiting().filter(func(t): return t["id"] != held and t["burgers"].any(func(b): return b["state"] == "done"))
	return tray_texture(some[i], false) if some.size() > i else null


## Everything of a team that is ready, on one tray.
func tray_texture(team: Dictionary, whole: bool) -> Texture2D:
	return PixelArt.get_tray_texture(team["burgers"].filter(func(b): return b.has("layers") and b["state"] == "done").map(func(b): return b["layers"]), Burger.extras(team) if whole else team["drinks"])


func _table_texture(id: String) -> Texture2D:
	var t: Dictionary = Burger.tables.get(id, {})
	if not GameState.is_open or t.is_empty():
		return null
	if t["dirty"]:
		return PixelArt.tex("burger_tray_empty")
	var team := Burger._team(t["team"])
	if team.get("phase", "") != "eat":
		return null
	return tray_texture(team, true) if float(team["t"]) > 4.0 else PixelArt.tex("burger_tray_empty")


func hands_texture(hands: Dictionary) -> Texture2D:
	if hands.get("kind", "") != "tray":
		return null
	var team := Burger._team(hands["team"])
	return tray_texture(team, true) if team.has("burgers") else null


## Guests queue in front of the counter, from the till towards the door.
func line_spot(team: Dictionary) -> Vector2:
	return counter_world_pos + Vector2(32.0 * maxi(0, Burger.line().find(team)), 2.0)


func _hands_after() -> Dictionary:
	match str(Burger.me["work"].get("id", "")):
		"take":
			return {"kind": "tray", "team": Burger.me["work"]["team"]}
		"serve", "shelve":
			return {}
	return Burger.me["hands"]


func idle_step() -> Dictionary:
	if Burger.grills.values().any(func(g): return not g.is_empty()):
		var turned: bool = Burger.grills.values().all(func(g): return g.all(func(p): return float(p["flipped"]) >= 0.0))
		return {"id": "lift" if turned else "flip", "words": "고기가 익는 중이에요. " + ("막대가 초록색이 되면 서랍에 넣으세요." if turned else "막대가 흰 줄을 넘으면 뒤집어요.")}
	if Burger.line().size() > 0 and Burger.free_table() == "":
		return {"id": "", "words": "빈 식탁이 없어요. 자리가 나면 주문을 받을 수 있어요."}
	if Burger.fryers.values().any(func(f): return not f.is_empty()):
		return {"id": "fries", "words": "감자가 튀겨지는 중이에요. 다 되면 저절로 올라와요."}
	return super()


func _arrow_spot(id: String) -> Vector2:
	return Vector2(rects[id].get_center().x, rects[id].end.y - (66.0 if _def(id) == "tray_return" or not Burger.grills.get(id, []).is_empty() else 46.0))


func _draw_kitchen() -> void:
	var times := Burger.grill_times()
	var hop := 1.0 - cos(Time.get_ticks_msec() / 1000.0 * TAU / 0.5)
	for id in Burger.grills:
		if not rects.has(id):
			continue
		var c := Vector2(rects[id].get_center().x, rects[id].end.y)
		for turned in [false, true]: # one bar for each side of the meat, for whatever is furthest
			var group: Array = Burger.grills[id].filter(func(p): return (float(p["flipped"]) >= 0.0) == turned)
			if group.is_empty():
				continue
			var key := "flipped" if turned else "t"
			group.sort_custom(func(a, b): return a[key] > b[key])
			var state := Burger.patty_state(group[0])
			var full := float(times["burnt" if turned else "side_burnt"])
			var at := c + Vector2(12 if turned else -12, -40)
			_bar(at, 20, float(group[0][key]) / full, {"raw": Color("#f7d9a0"), "back": Color("#f7d9a0"), "flip": Color("#4a9fdf"), "good": Color("#5cae4b"), "late": Color("#e8743b"), "brown": Color("#e8743b"), "burnt": Color("#b8373f")}[state])
			gauges.draw_rect(Rect2(at.x - 10 + 20 * float(times["ready" if turned else "flip_from"]) / full, at.y - 1, 1, 5), Color.WHITE)
			if state in ["flip", "late", "good", "brown", "burnt"]:
				gauges.draw_texture(PixelArt.get_bubble_texture("emote_turn" if not turned else "emote_ready"), at + Vector2(-9, -20 - hop))
	for id in Burger.fryers:
		if rects.has(id) and not Burger.fryers[id].is_empty():
			var x: Dictionary = Burger.fryers[id][0]
			_bar(Vector2(rects[id].get_center().x, rects[id].end.y - 38), 16, float(x["t"]) / float(Burger.ingredient(x["side"])["fry"]), Color("#4a9fdf"))
	# What is warm in the drawer, one dot for each patty, going pale before it is too old
	for o in Burger.pieces("kit_drawer").slice(0, 1):
		var c := Vector2(rects[o["id"]].get_center().x, rects[o["id"]].end.y - 32)
		for i in range(Burger.drawer.size()):
			var p: Dictionary = Burger.drawer[i]
			var old: bool = float(p["t"]) > float(Burger.book["drawer"]["good_seconds"]) - 10.0
			var at := c + Vector2(-9 + 6 * (i % 3), -4 - 5 * (i / 3))
			gauges.draw_rect(Rect2(at, Vector2(6, 5)), PixelArt.INK)
			gauges.draw_rect(Rect2(at + Vector2(1, 1), Vector2(4, 3)), Color("#c5cbd8") if old and int(Time.get_ticks_msec() / 250) % 2 == 0 else {"patty_beef": Color("#96593a"), "patty_chicken": Color("#f3c67c"), "patty_shrimp": Color("#ef9a76"), "patty_bean": Color("#97a35a")}[p["id"]])
	# Fries that are done, beside the trays
	var at := 0
	for id in Burger.sides_done:
		for k in range(int(Burger.sides_done[id])):
			var r: Rect2 = rects[Burger.pieces("kit_tray")[0]["id"]]
			gauges.draw_texture(PixelArt.tex("ing_" + id), Vector2(r.end.x - 4 + 7 * at, r.end.y - 29))
			at += 1


func _digit(n: int, at: Vector2, col: Color) -> void:
	for i in range(15):
		if DIGIT_ROWS[n][i] == "1":
			gauges.draw_rect(Rect2(at + Vector2(i % 3, i / 3), Vector2.ONE), col)


func _number(n: int, at: Vector2) -> void:
	var w := 7.0 if n < 10 else 11.0
	gauges.draw_rect(Rect2(at, Vector2(w + 2, 11)), PixelArt.INK)
	gauges.draw_rect(Rect2(at + Vector2.ONE, Vector2(w, 9)), Color("#e2604a"))
	if n >= 10:
		_digit(n / 10 % 10, at + Vector2(3, 3), Color.WHITE)
	_digit(n % 10, at + Vector2(w - 3, 3), Color.WHITE)


## The flag on each table and the burgers it waits for; the pale ones are still to come. The same number over the tray.
func _draw_orders() -> void:
	for team in Burger.teams:
		if not team["phase"] in ["seat", "food"] or not rects.has(team["table"]):
			continue
		var c := Vector2(rects[team["table"]].get_center().x, rects[team["table"]].end.y - 60.0)
		var all: Array = team["burgers"]
		var w := 13.0 * all.size() + 5.0
		gauges.draw_rect(Rect2(c + Vector2(-w * 0.5 - 1, -4), Vector2(w + 2, 20)), PixelArt.INK)
		gauges.draw_rect(Rect2(c + Vector2(-w * 0.5, -3), Vector2(w, 18)), Color("#fffdf0"))
		for i in range(all.size()):
			var art := Burger.food_art(all[i]["menu"])
			gauges.draw_texture(art, c + Vector2(-w * 0.5 + 1 + 13 * i, 12 - art.get_height()), Color.WHITE if all[i]["state"] == "done" else Color(1, 1, 1, 0.42))
		_number(int(team["flag"]), c + Vector2(-w * 0.5 - 8, -8))
		var left := 1.0 - float(team["wait"]) / Burger.patience("leave")
		gauges.draw_rect(Rect2(c + Vector2(-w * 0.5, 13), Vector2(w * clampf(left, 0.0, 1.0), 2)), Color("#5cae4b") if left > 0.6 else (Color("#f7c53b") if left > 0.3 else Color("#b8373f")))
	if Burger.me["hands"].has("team") and Burger._team(Burger.me["hands"]["team"]).has("flag"):
		_number(int(Burger._team(Burger.me["hands"]["team"])["flag"]), player.position + Vector2(10, -56))
