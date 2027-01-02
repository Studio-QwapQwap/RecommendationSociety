extends DinerWorld
class_name HairWorld
## The hairdresser's floor: mirrors along the wall with a chair in front of each, basins and the dye behind the counter.

const HAIR_STEPS := [["order", "상담"], ["snip", "컷"], ["mix", "약"], ["roll", "펌"], ["rinse", "감기"], ["dry", "말리기"], ["pay", "계산"], ["clear", "쓸기"]]
const HAIR_WORDS := {
	"order": "손님이 의자에 앉았어요. 어떤 머리를 원하는지 물어보세요.",
	"snip": "옆, 뒤, 앞 순서로 세 번 자르면 돼요.",
	"mix": "안쪽 약 섞는 자리에서 염색약을 섞으세요.",
	"dye": "약이 마르기 전에 손님 머리에 바르세요.",
	"roll": "머리를 말고 펌약을 바르세요.",
	"neutral": "첫 번째 약이 다 됐어요. 두 번째 약으로 바꾸세요.",
	"lead": "색이 다 들었어요! 샴푸대로 모시세요.",
	"rinse": "샴푸대에서 머리를 감겨 드리세요.",
	"dry": "젖은 머리를 말려 주세요.",
	"mirror": "다 됐어요! 거울을 보여 드리세요.",
	"pay": "계산대에서 기다리는 손님의 계산을 도와주세요.",
	"clear": "머리카락을 쓸어야 다음 손님이 앉아요.",
	"toss": "받을 손님이 없어요. 약을 버리세요.",
}
const STEP_OF := {"dye": "mix", "neutral": "roll", "lead": "rinse", "mirror": "dry", "toss": "mix"}


func _ready() -> void:
	steps = HAIR_STEPS
	step_words = HAIR_WORDS
	super()
	Hair.team_came.connect(_on_team_came)
	Hair.delivered.connect(_on_delivered)


func plan() -> Dictionary:
	return Hair.plan


func _new_guest() -> DinerGuest:
	return HairGuest.new()


func _wall_things() -> Array:
	return [["prop_round_mirror", 283, 137], ["prop_hair_photos", 420, 137], ["prop_window", 470, 134], ["prop_clock", 506, 134], ["prop_window", 598, 134]]


func _side_things() -> Array:
	return [["prop_magazines", 22, 306], ["prop_pole_sign", 546, 153], ["prop_hang_plant", 618, 200], ["prop_tea_shelf", 616, 262], ["prop_magazines", 616, 318]]


func _dress(body: Node2D, id: String, def_id: String, _high: float) -> void:
	if def_id == "hr_chair":
		_top(body, Vector2(0, 7), func(): return PixelArt.tex("salon_hairs") if GameState.is_open and Hair.tables.get(id, {}).get("dirty", false) else null)


func hands_texture(hands: Dictionary) -> Texture2D:
	return PixelArt.tex("salon_bowl") if hands.get("kind", "") == "dye" else null


## Beside the chair or the basin, so that the head under the scissors can be seen.
func stand_for(t: Dictionary, from: Vector2) -> Vector2:
	var at := str(t["at"])
	if _def(at) in ["hr_chair", "hr_basin"] and rects.has(at):
		return Vector2(rects[at].end.x + 7.0, rects[at].end.y - 2.0)
	return super(t, from)


func faces(at: String, from: Vector2) -> String:
	return ("left" if from.x > rects[at].get_center().x else "right") if _def(at) in ["hr_chair", "hr_basin"] else super(at, from)


func basin_spot(team: Dictionary) -> Vector2:
	var r: Rect2 = rects.get(Hair.basin_of(team), rects.values()[0])
	return Vector2(r.get_center().x, r.end.y - 3.0)


## Three on a sofa, whoever comes after that stands next to it.
func sofa_spot(nth: int) -> Vector2:
	var all := Hair.pieces("hr_sofa")
	if all.is_empty():
		return ShopWorld.INSIDE + Vector2(34 + 16 * nth, 12)
	var r: Rect2 = rects[all[mini(nth / 4, all.size() - 1)]["id"]]
	return Vector2(r.position.x + 15 + 18 * (nth % 4), r.end.y + 1.0) if nth % 4 < 2 else Vector2(r.end.x + 10 + 14 * (nth % 4 - 2), r.end.y + 1.0)


func on_sofa(at: Vector2) -> bool:
	return Hair.pieces("hr_sofa").any(func(o): return rects[o["id"]].grow(2.0).has_point(at))


func pay_spot(team: Dictionary) -> Vector2:
	return counter_world_pos + Vector2(26.0 * maxi(0, Hair.teams.filter(func(t): return t["phase"] == "pay").find(team)), 0)


## Rinsing before the colour is there is for somebody who clicks on the chair.
func _risky(t: Dictionary) -> bool:
	return str(t["label"]).contains("아직 색이 연해요")


func _hands_after() -> Dictionary:
	var work: Dictionary = Hair.me["work"]
	match str(work.get("id", "")):
		"mix":
			return {"kind": "dye", "team": work["team"]}
		"dye", "toss":
			return {}
	return Hair.me["hands"]


func guide_step() -> Dictionary:
	var out := super()
	if STEP_OF.has(out.get("id", "")):
		out["id"] = STEP_OF[out["id"]]
	return out


func idle_step() -> Dictionary:
	for t in Hair.teams:
		if t["phase"] == "food" and Hair.step_of(t) in Hair.WORKING:
			return {"id": "rinse", "words": "약이 스며드는 중이에요. 막대가 초록색이 되면 다음 일을 하세요."}
	return {"id": "", "words": "손님이 거울을 보고 있어요." if not Hair.teams.is_empty() else "문을 열었어요. 예약한 손님을 기다리세요."}


func _arrow_spot(id: String) -> Vector2:
	return Vector2(rects[id].get_center().x, rects[id].end.y - (52.0 if _def(id) == "hr_chair" else 58.0))


func _draw_kitchen() -> void:
	for worker in [Hair.me, Hair.cook]:
		var work: Dictionary = worker["work"]
		if not work.get("id") in ["snip", "rinse"] or not rects.has(work["at"]):
			continue
		if work["id"] == "rinse":
			_draw_foam(rects[work["at"]], 1.0 - float(work["left"]) / float(work["total"]))
			continue
		var chair: Rect2 = rects[work["at"]]
		var head := Vector2(chair.get_center().x, chair.end.y - 20)
		var progress := 1.0 - float(work["left"]) / float(work["total"])
		_draw_snip(head, progress)


## Lather grows on the head, the water takes it away again.
func _draw_foam(basin: Rect2, progress: float) -> void:
	var head := Vector2(basin.get_center().x, basin.end.y - 25.0).round()
	var much := clampf(progress * 4.0, 0.0, 1.0) if progress < 0.65 else clampf((0.95 - progress) / 0.3, 0.0, 1.0)
	var rub := roundf(sin(progress * TAU * 5.0))
	for b in [[-7, 1, 3], [7, 1, 3], [-4, -3, 4], [4, -3, 4], [0, -5, 4]]:
		var size := roundf(float(b[2]) * much)
		if size >= 1.0:
			var at := head + Vector2(b[0] + rub, b[1])
			gauges.draw_circle(at, size + 1.0, Color("#a9cfe0"))
			gauges.draw_circle(at, size, Color("#fbfdff"))
	if progress < 0.65:
		for i in range(4):
			var up := fposmod(progress * 3.0 + i * 0.27, 1.0)
			var at := head + Vector2(-12 + i * 8 + roundf(2.0 * sin(up * TAU + i)), -6.0 - roundf(18.0 * up))
			gauges.draw_rect(Rect2(at, Vector2(3, 3) if i % 2 == 0 else Vector2(2, 2)), Color("#dff3fb", 1.0 - up))
	else:
		for i in range(5):
			var fall := fposmod(progress * 9.0 + i * 0.37, 1.0)
			gauges.draw_rect(Rect2(head + Vector2(-8 + i * 4, -8.0 + roundf(14.0 * fall)), Vector2(1, 4)), Color("#6fb7dc"))


func _draw_snip(head: Vector2, progress: float) -> void:
	# Follow simulation time so pausing and changing speed also affect the scissors.
	var phase := fposmod(progress * 3.0, 1.0)
	var gap := roundf(3.0 * absf(2.0 * phase - 1.0))
	var pivot := head + Vector2(11, roundf(3.0 * sin(progress * TAU)))
	for side in [-1, 1]:
		var tip := pivot + Vector2(-10, side * gap)
		var grip := pivot + Vector2(5, -side * (2 + gap * 0.5)).round()
		gauges.draw_line(tip, grip, PixelArt.INK, 3)
		gauges.draw_line(tip, grip, Color("#eef0ea"), 1)
		gauges.draw_circle(grip, 3, PixelArt.INK)
		gauges.draw_circle(grip, 2, Color("#f7c53b"))
		gauges.draw_circle(grip, 1, PixelArt.INK)
	gauges.draw_circle(pivot, 1.5, PixelArt.INK)
	if phase > 0.5:
		var fall := (phase - 0.5) * 2.0
		for i in range(3):
			var bit := head + Vector2(3 + i * 2 + 4 * fall, 3 - i + 16 * fall * fall).round()
			gauges.draw_line(bit, bit + Vector2(2, i - 1), Color("#5c3226"), 1)


## How far the dye or the perm is, over the head it is on: green is the time to rinse.
func _draw_orders() -> void:
	var hop := 1.0 - cos(Time.get_ticks_msec() / 1000.0 * TAU / 0.5)
	for team in Hair.teams:
		if team["phase"] != "food" or not rects.has(team["table"]) or not Hair.step_of(team) in Hair.WORKING:
			continue
		var r: Rect2 = rects[team["table"]]
		var at := Vector2(r.get_center().x, r.end.y - 41.0)
		var need := Hair.due(team)
		var slow := float(Hair.book["first_days"]["slower"]) if Hair.first_days() else 1.0
		var full := need + float(Hair.book["over"]["ruined"]) * slow
		var state := Hair.state_of(team)
		_bar(at, 30, float(team["p"]) / full, {"early": Color("#f7d9a0"), "good": Color("#5cae4b"), "late": Color("#e8743b"), "ruined": Color("#b8373f")}[state])
		gauges.draw_rect(Rect2(at.x - 15 + 30 * need / full, at.y - 1, 1, 5), Color.WHITE)
		if state != "early":
			gauges.draw_texture(PixelArt.get_bubble_texture("emote_ready" if state == "good" else "emote_sad"), at + Vector2(-9, -25 - hop))
