extends DinerWorld
class_name TteokWorld
## The tteokbokki shop's floor: two wide pans and a tub of skewers boil on the counter, in sight of everybody. Tables for
## those who sit down, and a shelf by the wall where pupils stand with their paper cups.

const TTEOK_STEPS := [["order", "주문"], ["fill", "끓이기"], ["stir", "젓기"], ["plate", "담기"], ["serve", "서빙"], ["cups", "컵"], ["pay", "계산"], ["clear", "정리"]]
const TTEOK_WORDS := {
	"order": "손님이 손을 들었어요. 식탁으로 가서 주문을 받으세요.",
	"fill": "빈 판이 있어요. 떡과 양념을 골라 끓이세요.",
	"stir": "떡이 눌어붙기 전에 판을 저어 주세요.",
	"broth": "국물이 졸았어요. 육수를 부으면 다시 말랑해져요.",
	"dump": "떡이 불어 버렸어요. 비우고 새로 끓이세요.",
	"plate": "떡볶이가 익었어요! 접시에 담고 토핑을 올리세요.",
	"take": "접시가 다 찼어요. 들고 나가세요.",
	"serve": "주문한 손님의 식탁으로 가져다주세요.",
	"shelve": "접시를 잠깐 내려놓으세요.",
	"cups": "학생들이 선반에서 기다려요. 컵에 담아 주세요.",
	"hand": "컵떡볶이를 선반의 학생들에게 건네세요.",
	"cup": "매워하는 손님이 있어요! 어묵 국물을 떠 주세요.",
	"cool": "국물이 식기 전에 매워하는 손님에게 건네세요.",
	"fries": "튀김을 시킨 손님이 있어요. 다 되면 저절로 올라와요.",
	"pay": "빈 꼬치가 몇 개인지 보고 계산하세요.",
	"clear": "빈 접시를 치워야 다음 손님이 앉아요.",
	"toss": "받을 사람이 없어요.",
}
const STEP_OF := {"broth": "stir", "dump": "fill", "take": "serve", "shelve": "serve", "cup": "serve", "cool": "serve", "hand": "cups", "fries": "plate"}


func _ready() -> void:
	steps = TTEOK_STEPS
	step_words = TTEOK_WORDS
	super()
	Tteok.team_came.connect(_on_team_came)
	Tteok.delivered.connect(_on_delivered)


func plan() -> Dictionary:
	return Tteok.plan


func _new_guest() -> DinerGuest:
	return TteokGuest.new()


func _wall_things() -> Array:
	return [["prop_wall_fan", 283, 136], ["prop_hand_menu", 414, 138], ["prop_note_wall", 470, 138], ["prop_window", 526, 134], ["prop_clock", 560, 134], ["prop_window", 598, 134]]


func _side_things() -> Array:
	return [["prop_scallion_can", 20, 196], ["prop_sink", 20, 242], ["prop_scallion_can", 18, 320], ["prop_barley_tank", 618, 226], ["prop_ice_box", 618, 288]]


func _dress(body: Node2D, id: String, def_id: String, high: float) -> void:
	match def_id:
		"kit_tteokpan":
			_top(body, Vector2(0, high + 12.5), func(): return _in_pan(id))
		"kit_frypot":
			_top(body, Vector2(0, high + 12), func(): return PixelArt.tex("ing_" + str(Tteok.fryers[id][0]["side"])) if GameState.is_open and not Tteok.fryers.get(id, []).is_empty() else null, 0.9)
		"kit_pass":
			for i in range(3):
				_top(body, Vector2(-10 + i * 10, high + 11), func(): return _on_pass(i))
		"table_set":
			for i in range(3):
				_top(body, Vector2([0, -5, 5][i], high + [6, 7, 7][i]), func(): return _side_dish(id, i), 0.7)
			for i in range(4):
				_top(body, Vector2.ZERO, func(): return _plate_at(id, i))
				var sp: Sprite2D = tops[-1][0]
				tops[-1][1] = func():
					sp.position = _plate_spot(id, i) + Vector2(0, high)
					return _plate_at(id, i)


func _in_pan(id: String) -> Texture2D:
	var p: Dictionary = Tteok.pans.get(id, {})
	if not GameState.is_open or p.is_empty() or int(p["n"]) <= 0:
		return null
	var look: int = {"raw": 0, "thin": 1, "good": 1, "thick": 2, "swollen": 3}[Tteok.pan_state(p)]
	return PixelArt.get_pan_texture(str(p["base"]).get_slice("|", 1), look, clampi((int(p["n"]) - 1) / 4, 0, 2), int(Time.get_ticks_msec() / 350) % 2)


## Plates that are full and wait to be carried.
func _on_pass(i: int) -> Texture2D:
	if not GameState.is_open:
		return null
	var full: Array = []
	for t in Tteok._waiting():
		if not [Tteok.me, Tteok.cook].any(func(w): return w["hands"].get("team", "") == t["id"]):
			full.append_array(t["plates"].filter(func(x): return x["state"] == "done"))
	return Tteok.food_art(full[i]["menu"]) if full.size() > i else null


func _eaters(id: String) -> Dictionary:
	var t: Dictionary = Tteok.tables.get(id, {})
	if not GameState.is_open or t.is_empty():
		return {}
	var team := Tteok._team(str(t["team"]))
	return team if team.get("phase", "") == "eat" else {}


func _plate_spot(id: String, i: int) -> Vector2:
	return Vector2(0, 12) if _eaters(id).get("plates", []).size() < 2 else [Vector2(-7, 9), Vector2(7, 9), Vector2(-7, 17), Vector2(7, 17)][i]


func _plate_at(id: String, i: int) -> Texture2D:
	if GameState.is_open and Tteok.tables.get(id, {}).get("dirty", false):
		return PixelArt.tex("tteok_empty") if i == 0 else null
	var team := _eaters(id)
	if team.is_empty() or team["plates"].size() <= i:
		return null
	return Tteok.food_art(team["plates"][i]["menu"]) if float(team["t"]) > 4.0 else PixelArt.tex("tteok_empty")


func _side_dish(id: String, i: int) -> Texture2D:
	var team := _eaters(id)
	if team.is_empty():
		return null
	if i == 0 and team.get("cooled", false):
		return PixelArt.tex("tteok_broth")
	var more := Tteok.extras(team)
	return PixelArt.tex("ing_" + str(more[i])) if more.size() > i else null


func hands_texture(hands: Dictionary) -> Texture2D:
	match str(hands.get("kind", "")):
		"tray":
			return Tteok.food_art(Tteok._team(hands["team"]).get("menu", "market"))
		"cups":
			return PixelArt.tex("tteok_cup")
		"broth":
			return PixelArt.tex("tteok_broth")
	return null


## A pan at the wall is tended from the front, like everything else there.
func stand_for(t: Dictionary, from: Vector2) -> Vector2:
	var at := str(t["at"])
	return stands[at] if _def(at) == "kit_tteokpan" and rects[at].end.y < tile_rect(plan()["bar"]).position.y else super(t, from)


## The till is at the far end of the counter, so whoever pays next stands on the side of the door.
func pay_spot(team: Dictionary) -> Vector2:
	return counter_world_pos + Vector2(32.0 * maxi(0, Tteok.teams.filter(func(t): return t["phase"] == "pay").find(team)), 0)


## In front of the shelf, four next to each other.
func shelf_spot(team: Dictionary) -> Vector2:
	var room := int(Tteok.book["students"]["room"])
	var spot := maxi(0, int(team["spot"]))
	var r: Rect2 = rects[Tteok.pieces("stand_shelf")[spot / room]["id"]]
	return Vector2(r.position.x + r.size.x * (spot % room + 0.5) / room, r.end.y + 10.0)


## A second ladle makes it watery: only for somebody who clicks on the pan.
func _risky(t: Dictionary) -> bool:
	return str(t["label"]).contains("두 번째는") or str(t["label"]).contains("비우고 바꾸기")


func _hands_after() -> Dictionary:
	var work: Dictionary = Tteok.me["work"]
	match str(work.get("id", "")):
		"take":
			return {"kind": "tray", "team": work["team"]}
		"cups":
			return {"kind": "cups", "n": work["n"], "loss": 0.0, "base": Tteok.pans[work["at"]]["base"]}
		"cup":
			return {"kind": "broth", "team": work["team"]}
		"serve", "shelve", "hand", "cool", "toss":
			return {}
	return Tteok.me["hands"]


func guide_step() -> Dictionary:
	var out := super()
	if STEP_OF.has(out.get("id", "")):
		out["id"] = STEP_OF[out["id"]]
	return out


func idle_step() -> Dictionary:
	if Tteok.teams.any(func(t): return t["phase"] == "food") and Tteok.pans.values().any(func(p): return Tteok.pan_state(p) == "raw"):
		return {"id": "plate", "words": "떡이 말랑해지는 중이에요. 막대가 초록색이 되면 담으세요."}
	if Tteok.fryers.values().any(func(f): return not f.is_empty()):
		return {"id": "plate", "words": "튀김이 익는 중이에요. 다 되면 저절로 올라와요."}
	return {"id": "", "words": "손님이 먹는 중이에요. 다음 할 일이 곧 생겨요." if not Tteok.teams.is_empty() else "문을 열었어요. 손님을 기다리세요."}


func _arrow_spot(id: String) -> Vector2:
	return Vector2(rects[id].get_center().x, rects[id].end.y - (66.0 if _def(id) == "kit_tteokpan" else 56.0))


func _draw_kitchen() -> void:
	var g := Tteok.pan_times()
	var hop := 1.0 - cos(Time.get_ticks_msec() / 1000.0 * TAU / 0.5)
	for id in Tteok.pans:
		var p: Dictionary = Tteok.pans[id]
		var state := Tteok.pan_state(p)
		if not rects.has(id) or state == "":
			continue
		var at := Vector2(rects[id].get_center().x, rects[id].end.y - 38.0)
		var full := float(g["swollen"])
		_bar(at, 28, float(p["t"]) / full, {"raw": Color("#f7d9a0"), "thin": Color("#b9d878"), "good": Color("#5cae4b"), "thick": Color("#e8743b"), "swollen": Color("#b8373f")}[state])
		gauges.draw_rect(Rect2(at.x - 14 + 28 * float(g["ready"]) / full, at.y - 1, 1, 5), Color.WHITE)
		for i in range(int(p["n"])): # a dot for every portion left
			gauges.draw_rect(Rect2(at + Vector2(-15 + 2.5 * i, -5).round(), Vector2(2, 2)), PixelArt.INK if not p["stuck"] else Color("#b8373f"))
		var due: bool = float(p["still"]) >= float(g["stir_every"]) and state != "swollen"
		if due or state == "swollen":
			gauges.draw_texture(PixelArt.get_bubble_texture("emote_stir" if due else "emote_sad"), at + Vector2(-9, -25 - hop))
	for id in Tteok.fryers:
		if rects.has(id) and not Tteok.fryers[id].is_empty():
			var x: Dictionary = Tteok.fryers[id][0]
			_bar(Vector2(rects[id].get_center().x, rects[id].end.y - 38), 16, float(x["t"]) / float(Tteok.ingredient(x["side"])["fry"]), Color("#4a9fdf"))


## The plates each table waits for; the pale ones are still to come.
func _draw_orders() -> void:
	for team in Tteok.teams:
		if team["phase"] == "eat" and float(team.get("hot", 0.0)) > 0.0 and rects.has(team["table"]):
			var c := Vector2(rects[team["table"]].get_center().x, rects[team["table"]].end.y - 44.0)
			_bar(c, 18, float(team["hot"]) / float(Tteok.book["broth_cup"]["for_seconds"]), Color("#e8743b"))
		if team["phase"] != "food" or not rects.has(team["table"]):
			continue
		var c := Vector2(rects[team["table"]].get_center().x, rects[team["table"]].end.y - (42.0 if Tteok.party(team).size() == 1 and Tteok.extras(team).is_empty() else 62.0)).round()
		var more := Tteok.extras(team)
		var w: float = 17.0 * team["plates"].size() + 11.0 * more.size() + 3.0
		var x := roundf(c.x - w * 0.5)
		gauges.draw_rect(Rect2(x - 1, c.y - 4, w + 2, 18), PixelArt.INK)
		gauges.draw_rect(Rect2(x, c.y - 3, w, 16), Color("#fffdf0"))
		for i in range(team["plates"].size()):
			gauges.draw_texture(Tteok.food_art(team["plates"][i]["menu"]), Vector2(x + 1 + 17 * i, c.y - 2), Color.WHITE if team["plates"][i]["state"] == "done" else Color(1, 1, 1, 0.42))
		for i in range(more.size()):
			gauges.draw_texture(PixelArt.tex("ing_" + more[i]), Vector2(x + 2 + 17 * team["plates"].size() + 11 * i, c.y - 1))
		var left := 1.0 - float(team["wait"]) / Tteok.patience("leave")
		gauges.draw_rect(Rect2(x, c.y + 11, w * clampf(left, 0.0, 1.0), 2), Color("#5cae4b") if left > 0.55 else (Color("#f7c53b") if left > 0.28 else Color("#b8373f")))
	# Fried things that are done, over the counter
	var at := 0
	for id in Tteok.sides_done:
		for k in range(int(Tteok.sides_done[id])):
			var r: Rect2 = rects[Tteok.pieces("kit_pass")[0]["id"]]
			gauges.draw_texture(PixelArt.tex("ing_" + id), Vector2(r.position.x + 2 + 9 * at, r.end.y - 40))
			at += 1
