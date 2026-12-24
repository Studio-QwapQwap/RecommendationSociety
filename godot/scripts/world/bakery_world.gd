extends DinerWorld
class_name BakeryWorld
## The bakery floor: ovens behind the bar, shelves in front of it, and guests who fill a tray of their own.

const BAKERY_STEPS := [["bake", "굽기"], ["take", "꺼내기"], ["shelve", "진열"], ["pay", "계산"], ["sale", "떨이"]]
const BAKERY_WORDS := {
	"bake": "밤새 부푼 반죽을 오븐에 넣으세요. 어떤 빵부터 구울지 골라요.",
	"take": "빵이 노릇해요! 막대가 초록색일 때 꺼내세요.",
	"shelve": "빵 진열대에 올리세요. 갓 나온 빵은 손님이 더 많이 담아요.",
	"rest": "진열할 자리가 없으면 식힘망에 잠깐 올려 두세요.",
	"grab": "진열대에 자리가 났어요. 식힘망의 빵을 옮기세요.",
	"pay": "계산대에서 기다리는 손님의 빵을 봉투에 담아 주세요.",
	"sale": "곧 문을 닫아요. 떨이 팻말을 걸면 남은 빵을 싸게 팔 수 있어요.",
	"toss": "놓을 수 없는 빵이에요. 반죽대 옆 통에 버리세요.",
}


func _ready() -> void:
	steps = BAKERY_STEPS
	step_words = BAKERY_WORDS
	super()
	cook_home = Vector2(236, 240)
	cook_npc.home = cook_home
	cook_npc.position = cook_home
	Bakery.team_came.connect(_on_team_came)
	Bakery.delivered.connect(_on_delivered)


func plan() -> Dictionary:
	return Bakery.plan


func _wall_things() -> Array:
	return [["prop_wheat_frame", 283, 137], ["prop_window", 372, 134], ["prop_bread_racks", 430, 136], ["prop_window", 488, 134], ["prop_clock", 524, 134], ["prop_bread_racks", 562, 136], ["prop_window", 610, 134]]


func _side_things() -> Array:
	return [["prop_flour_sacks", 20, 200], ["prop_sink", 20, 242], ["prop_flour_sacks", 20, 318], ["prop_lavender", 618, 214], ["prop_baguettes", 618, 268], ["prop_lavender", 618, 318]]


func _new_guest() -> DinerGuest:
	return BakeryGuest.new()


func _rebuild_shop_floor() -> void:
	super()
	if Diner.on(): # the sale sign hangs at the door
		rects["door"] = Rect2(DOOR_POS + Vector2(-16, 6), Vector2(32, 14))
		stands["door"] = DOOR_POS + Vector2(-26, 28)


func stand_for(t: Dictionary, from: Vector2) -> Vector2:
	return stands["door"] if t["at"] == "door" else super(t, from)


func _dress(body: Node2D, id: String, def_id: String, high: float) -> void:
	match def_id:
		"kit_oven":
			for i in range(2):
				_top(body, Vector2(-6 + i * 12, high + 21), func(): return _in_oven(id), 0.75)
		"kit_rack":
			var first := bodies.keys().filter(func(k): return _def(k) == "kit_rack").size() - 1
			for i in range(3):
				var n := first * 3 + i
				_top(body, Vector2(0, high + 7 + i * 11), func(): return _loaf(Bakery.racks[n]["menu"], Bakery.racks[n]["loss"]) if GameState.is_open and Bakery.racks.size() > n else null, 0.8)
		"kit_dough": # what is still to be baked today
			for i in range(8):
				_top(body, Vector2(-11 + i % 4 * 7, high + 10 + i / 4 * 5), func(): return _dough(i), 0.45)
		"bread_shelf":
			for i in range(6):
				_top(body, Vector2(-10 + i % 3 * 10, high + 11 + i / 3 * 13), func(): return _on_shelf(id, i), 0.62)


func _loaf(menu_id: String, loss: float) -> Texture2D:
	var d := Bakery.dish(menu_id)
	return PixelArt.get_bread_texture(d["dough"], d["filling"], "brown" if loss > 0.0 else "good") if not d.is_empty() else null


func _in_oven(id: String) -> Texture2D:
	var o: Dictionary = Bakery.ovens.get(id, {})
	if not GameState.is_open or not o.has("menu"):
		return null
	var d := Bakery.dish(o["menu"])
	return PixelArt.get_bread_texture(d["dough"], d["filling"], Bakery.cook_state(o["t"]))


func _dough(i: int) -> Texture2D:
	if not Diner.on():
		return null
	for id in Bakery.kept()["risen"]:
		i -= int(Bakery.kept()["risen"][id])
		if i < 0:
			return PixelArt.get_bread_texture(Bakery.dish(id)["dough"], "none", "raw")
	return null


## Six pictures stand for up to sixteen loaves.
func _on_shelf(id: String, i: int) -> Texture2D:
	if not GameState.is_open or not Bakery.shelves.has(id):
		return null
	var n := Bakery.count(id)
	return _loaf(Bakery.shelves[id]["menu"], Bakery.top_bun(id)["loss"]) if n > 0 and i < ceili(n * 6.0 / Bakery.shelf_room()) else null


func hands_texture(hands: Dictionary) -> Texture2D:
	if not hands.has("menu"):
		return null
	var d := Bakery.dish(hands["menu"])
	return PixelArt.get_bread_texture(d["dough"], d["filling"], "burnt" if hands.get("burnt", false) else ("brown" if float(hands["loss"]) > 0.0 else "good"))


## Several people may stand at one shelf: the next ones a little to the side.
func shelf_spot(team: Dictionary) -> Vector2:
	var id := str(team["shelf"])
	if team["phase"] == "tray" and not Bakery.pieces("tray_stand").is_empty():
		id = Bakery.pieces("tray_stand")[0]["id"]
	if not stands.has(id):
		return INSIDE + Vector2(0, 24)
	var same := Bakery.teams.filter(func(t): return t["phase"] == team["phase"] and (t["phase"] == "tray" or t["shelf"] == team["shelf"]))
	var i := maxi(0, same.find(team))
	return stands[id] + Vector2([0, -14, 14, -26, 26][i % 5], 0)


func line_spot(team: Dictionary) -> Vector2:
	var i := maxi(0, Bakery.line().find(team))
	return counter_world_pos + Vector2(-28.0 * (i % 5), 4.0 + 22.0 * (i / 5))


## Which bread goes into the oven next is for the player to say, so every kind gets a button.
func actions() -> Array:
	var out: Array = []
	for t in Bakery.tasks(Bakery.me):
		if t["id"] in ["rest", "toss"] and not out.is_empty():
			continue
		if out.size() < 4 and (t["id"] == "bake" or not out.any(func(o): return o["id"] == t["id"])):
			out.append(t)
	return out


func idle_step() -> Dictionary:
	if Bakery.ovens.values().any(func(o): return o.has("menu")):
		return {"id": "take", "words": "빵이 부푸는 중이에요. 막대가 초록색이 되면 꺼내세요."}
	if Bakery.dough_left() == 0:
		return {"id": "", "words": "오늘 반죽은 다 구웠어요. 남은 빵을 팔아요."}
	return {"id": "", "words": "손님이 빵을 고르는 중이에요. 다음 할 일이 곧 생겨요."}


func _hands_after() -> Dictionary:
	var h: Dictionary = Bakery.me["hands"]
	var work: Dictionary = Bakery.me["work"]
	match str(work.get("id", "")):
		"take":
			return {"kind": "bread", "menu": Bakery.ovens[work["at"]].get("menu", ""), "n": int(Bakery.book["tray"]), "loss": 0.0, "t": 0.0} if Bakery.ovens[work["at"]].has("menu") else {}
		"shelve", "rest", "toss":
			return {}
	return h


func _question() -> String:
	var all := Bakery._reasons()
	return all[int(Time.get_ticks_msec() / 7000.0) % all.size()]["question"]


func _shown_ranking() -> Array:
	return Bakery.ranking_for(_question())


func _pick_words() -> String:
	return "AI에게 물은 " + ("빵 맛있는 프랜차이즈" if _question() == Bakery._reasons()[0]["question"] else "빵지순례 빵집")


func _arrow_spot(id: String) -> Vector2:
	if id == "door":
		return DOOR_POS + Vector2(0, -8)
	return super(id) + Vector2(0, -8.0 if _def(id) == "kit_oven" else 6.0)


func _draw_kitchen() -> void:
	var bake := Bakery.bake_times()
	var full := float(bake["burnt"])
	for id in Bakery.ovens:
		var o: Dictionary = Bakery.ovens[id]
		if not rects.has(id) or not o.has("menu"):
			continue
		var state := Bakery.cook_state(o["t"])
		var top := Vector2(rects[id].get_center().x, rects[id].end.y - 47.0)
		_bar(top, 30, float(o["t"]) / full, {"raw": Color("#f7d9a0"), "good": Color("#5cae4b"), "brown": Color("#e8743b"), "burnt": Color("#b8373f")}[state])
		gauges.draw_rect(Rect2(top.x - 15 + 30 * float(bake["ready"]) / full, top.y - 1, 1, 5), Color.WHITE)
		if state in ["good", "brown"]:
			var hop := 1.0 - cos(Time.get_ticks_msec() / 1000.0 * TAU / 0.5)
			gauges.draw_texture(PixelArt.get_bubble_texture("emote_ready"), top + Vector2(-9, -22 - hop))


## Steam over fresh bread, and how much is left of it: the bar runs down as people help themselves.
func _draw_orders() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	for id in Bakery.shelves:
		var n := Bakery.count(id)
		if not rects.has(id) or n == 0:
			continue
		var top := Vector2(rects[id].get_center().x, rects[id].end.y - 38.0)
		if Bakery.is_fresh(Bakery.top_bun(id)):
			for i in range(3):
				var rise := fposmod(now * 0.7 + i * 0.37, 1.0)
				var x := top.x - 9.0 + i * 9.0 + sin((rise + i) * TAU) * 1.5
				gauges.draw_rect(Rect2(roundf(x), roundf(top.y - 1.0 - rise * 9.0), 1, 3), Color(1, 1, 1, 0.85 * (1.0 - rise)))
		_bar(Vector2(top.x, rects[id].end.y + 1.0), 26, float(n) / Bakery.shelf_room(), Color("#5cae4b") if n > 5 else (Color("#f7c53b") if n > 2 else Color("#b8373f")))
	if Bakery.tally.get("sale", false):
		var at := DOOR_POS + Vector2(-42, -16)
		gauges.draw_rect(Rect2(at, Vector2(24, 15)), PixelArt.INK)
		gauges.draw_rect(Rect2(at + Vector2(1, 1), Vector2(22, 13)), Color("#f7c53b"))
		gauges.draw_texture(PixelArt.get_bread_texture("butter", "none"), at + Vector2(5, 3))
