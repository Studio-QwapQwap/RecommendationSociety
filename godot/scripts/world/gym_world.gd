extends DinerWorld
class_name GymWorld
## The gym: one open room without a kitchen. Machines stand where the player puts them, whoever is next waits beside them,
## and the parts that are lifted, pulled or hit move with the person who uses them.

const GYM_STEPS := [["order", "상담"], ["use", "운동"], ["spot", "자세"], ["clear", "정리"], ["pay", "계산"]]
const GYM_WORDS := {
	"order": "안내대에 새 손님이 왔어요. 무엇을 바라는지 듣고 운동을 권해 보세요.",
	"spot": "자세가 흔들려요! 다가가서 박자를 맞춰 주세요.",
	"clear": "쓰고 난 기구를 정리하세요. 줄이 있는 기구부터 하면 좋아요.",
	"pay": "안내대에서 기다리는 회원의 계산을 도와주세요.",
}
const IN_FRONT := ["dumb", "bell", "bag"] # used from the floor in front of it, not from on it
const GEAR := {"gy_press": ["prop_gym_bar_red", 9.0], "gy_squat": ["prop_gym_bar_blue", 19.0], "gy_pull": ["prop_gym_grip", 17.0], "gy_bag": ["prop_gym_bag", 27.0]}

var gear := {} # machine id -> [sprite, where it hangs]


func _ready() -> void:
	steps = GYM_STEPS
	step_words = GYM_WORDS
	wall_tile = Gym.plan["wall"]
	var pc := tile_rect(Gym.plan["pc"])
	pc_pos = Vector2(pc.get_center().x, pc.end.y - 2.0)
	cook_home = Vector2(278, 206)
	super()
	Gym.team_came.connect(_on_team_came)
	Gym.delivered.connect(_on_delivered)


func plan() -> Dictionary:
	return Gym.plan


func walled() -> bool:
	return false


func _new_guest() -> DinerGuest:
	return GymGuest.new()


func _wall_things() -> Array:
	return [["prop_window", 66, 134], ["prop_gym_poster", 112, 136], ["prop_window", 160, 134], ["prop_big_clock", 208, 137], ["prop_gym_photos", 262, 137], ["prop_window", 420, 134], ["prop_gym_poster", 472, 136], ["prop_gym_door", 536, 136], ["prop_window", 598, 134]]


func _side_things() -> Array:
	return [["prop_rubber_tree", 22, 196], ["prop_stand_fan", 22, 262], ["prop_shoe_shelf", 20, 322], ["prop_water_tank", 618, 200], ["prop_gym_lockers", 618, 254], ["prop_stand_fan", 618, 318]]


func _more_side_things() -> Array:
	return [["prop_shoe_shelf", 20, 400], ["prop_rubber_tree", 618, 390]]


## The room goes on to the left wall: nothing here is a kitchen.
func _clear_floor(theme_id: String) -> void:
	kitchen = Rect2(0, 0, 0, 0)
	super(theme_id)


## The shopkeeper has the PC behind them and the room in front: guests come up from the floor.
func _rebuild_shop_floor() -> void:
	gear.clear()
	super()
	if rects.has("counter"):
		var r: Rect2 = rects["counter"]
		counter_world_pos = Vector2(r.get_center().x, r.end.y + 10.0)
		stands["counter"] = Vector2(r.get_center().x + 4.0, r.position.y - 8.0)


func _dress(body: Node2D, id: String, def_id: String, high: float) -> void:
	if GEAR.has(def_id):
		var sp := _new_sprite(GEAR[def_id][0])
		sp.position = Vector2(0, high + float(GEAR[def_id][1]))
		body.add_child(sp)
		gear[id] = [sp, sp.position]
	var kind := _kind(def_id)
	if kind == "dumb":
		_top(body, Vector2(0, 7), func(): return PixelArt.tex("gym_loose") if _dirty(id) else null)
	elif kind != "":
		_top(body, Vector2(0, -2), func(): return PixelArt.tex("gym_sweat") if _dirty(id) else null)


func _dirty(id: String) -> bool:
	return GameState.is_open and Gym.tables.get(id, {}).get("dirty", false)


func _kind(def_id: String) -> String:
	return str(FurnitureCatalog.find(def_id).get("machine", ""))


func hands_texture(_hands: Dictionary) -> Texture2D:
	return null


## Next to whoever is busy at the machine, on the side that is free.
func stand_for(t: Dictionary, _from: Vector2) -> Vector2:
	var id := str(t["at"])
	if t["id"] == "spot":
		var r: Rect2 = rects[id]
		for x in [r.end.x + 9.0, r.position.x - 9.0]:
			if _free(Vector2(x, r.end.y - 2.0)):
				return Vector2(x, r.end.y - 2.0)
	return stands[id]


func faces(at: String, from: Vector2) -> String:
	if at == "counter":
		return "down"
	var r: Rect2 = rects[at]
	return "left" if from.x > r.end.x else ("right" if from.x < r.position.x else "")


func _free(p: Vector2) -> bool:
	var cell := Vector2i((p / NAV_CELL).round())
	return nav.region.has_point(cell) and not nav.is_point_solid(cell)


## Where somebody is while they use it.
func use_spot(id: String) -> Vector2:
	if not rects.has(id):
		return ShopWorld.INSIDE
	var r: Rect2 = rects[id]
	return stands[id] if _kind(_def(id)) in IN_FRONT else Vector2(r.get_center().x, r.end.y - 3.0)


## The nth in the queue at a machine: near it, and never on top of anything.
func wait_spot(id: String, nth: int) -> Vector2:
	var from: Vector2 = stands.get(id, ShopWorld.INSIDE)
	var tries: Array = []
	var beside: float = rects[id].size.x * 0.5 + 11.0 if rects.has(id) else 20.0 # never in front of whoever is busy
	for down in [2, 20]:
		for side in [beside, -beside, beside + 17.0, -beside - 17.0]:
			tries.append(from + Vector2(side, down))
	tries = tries.filter(_free)
	return from if tries.is_empty() else tries[mini(nth, tries.size() - 1)]


## Everybody with business at the desk stands in one line, the first right in front of it.
func pay_spot(team: Dictionary) -> Vector2:
	var line := Gym.teams.filter(func(t): return t["phase"] in ["order", "pay"])
	line.sort_custom(func(a, b): return a["wait"] > b["wait"])
	return counter_world_pos + Vector2(22.0 * mini(5, maxi(0, line.find(team))), 0)


func _hands_after() -> Dictionary:
	return {}


func idle_step() -> Dictionary:
	var busy := Gym.teams.any(func(t): return t["phase"] in ["line", "seat", "use"])
	return {"id": "use" if busy else "", "words": "운동하는 중이에요. 다 쓴 기구는 다음 사람이 쓰기 전에 정리해 주세요." if busy else "문을 열었어요. 회원들을 기다리세요."}


func _arrow_spot(id: String) -> Vector2:
	return Vector2(rects[id].get_center().x, rects[id].end.y - (50.0 if id == "counter" else 70.0))


func _process(delta: float) -> void:
	super(delta)
	if Gym.here != Gym:
		return
	for id in gear:
		gear[id][0].position = gear[id][1] + _moved(id)
		gear[id][0].z_index = int(_def(id) in ["gy_press", "gy_pull"] and GameState.is_open and not user_of(id).is_empty()) # held in front of them


func user_of(id: String) -> Dictionary:
	for t in Gym.teams:
		if t["phase"] == "use" and t["machine"] == id:
			return t
	return {}


## 0 at rest to 1 at the hardest point, once in two seconds; slower and shakier for somebody who needs a hand.
static func effort(team: Dictionary) -> float:
	var t := float(team["t"])
	return 0.5 - 0.5 * cos(t * TAU / 2.0)


func _moved(id: String) -> Vector2:
	var t := user_of(id) if GameState.is_open else {}
	if t.is_empty():
		return Vector2.ZERO
	var p := effort(t)
	var shake := sin(float(t["t"]) * 40.0) if Gym.wobbling(t) else 0.0
	match _def(id):
		"gy_press":
			return Vector2(shake, 14.0 - 12.0 * p).round()
		"gy_squat":
			return Vector2(shake, 21.0 + 5.0 * p).round()
		"gy_pull":
			return Vector2(shake, 11.0 * p).round()
		"gy_bag":
			return Vector2(sin(float(t["t"]) * TAU * 1.5) * 2.5, 0).round()
	return Vector2.ZERO


func _draw_gauges() -> void:
	if Diner.on() and not GameState.is_open:
		_draw_heat()
	super()


## Where people stood waiting on the last day: the longer, the redder.
func _draw_heat() -> void:
	var heat: Dictionary = Gym.kept().get("heat", {})
	for id in heat:
		if rects.has(id) and float(heat[id]) > 15.0:
			gauges.draw_rect(rects[id].grow(3.0), Color(0.85, 0.2, 0.2, clampf(float(heat[id]) / 160.0, 0.12, 0.5)))


func _draw_kitchen() -> void:
	pass


## How long somebody still needs on a machine, over their head.
func _draw_orders() -> void:
	for t in Gym.teams:
		if t["phase"] == "use" and rects.has(t["machine"]) and not Gym.wobbling(t):
			var at := use_spot(t["machine"]) + Vector2(0, -45.0 - (18.0 if _def(t["machine"]) == "gy_bar" else 0.0))
			_bar(at, 18, float(t["t"]) / float(Gym.book["routine"]["use_seconds"]), Color("#4a9fdf"))
