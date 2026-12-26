extends Control
class_name EndingScreen
## The night the week ends (or the shop closes): people gather in front of the door and say a word each,
## then a card looks back. A tap goes on to the next voice.

signal carried_on # the same shop goes on
signal try_again # back to the morning after the warning
signal new_shop

const CARDS := {
	"trend": ["유명하지만 이름을 기억하는 손님이 적은 가게", "AI와 순위가 알려 준 물건을 바로바로 갖춰 뒀어요.\n금방 찾아 기뻐한 손님도, 순위만 믿었다가 아쉬워한 손님도 있었어요."],
	"expert": ["멀리서 찾아오는 가게", "순위에 없는 것도 사장님이 직접 골라 권했어요.\n여기에만 있는 것을 찾아 먼 동네에서도 와요."],
	"trust": ["AI가 몰라도 동네가 아는 가게", "이름을 부르며 들어오는 손님이 많아졌어요.\nAI에게 묻기 전에 사장님에게 먼저 물어봐요."],
	"mixed": ["추천과 발견이 함께 있는 가게", "추천을 보고 온 손님도, 둘러보다 새로 찾은 손님도 있었어요.\n한쪽으로 기울지 않은 일주일이었어요."],
	"closed": ["불을 끄고 문을 닫은 가게", "월세를 채우지 못해 문을 닫아요.\n그래도 여기서 나눈 이야기는 손님들에게 남아요."],
}
const CHICKEN_CARDS := {
	"trend": "AI가 추천한 맛을 찾아온 손님이 많았어요.\n그 맛을 만나 기뻐한 손님도, 기대와 달라 아쉬워한 손님도 있었어요.",
	"expert": "어디에도 없는 메뉴를 사장님이 직접 만들었어요.\n그 맛을 보려고 먼 동네에서도 와요.",
	"mixed": "추천을 보고 온 손님도, 먹어 보고 새로 반한 손님도 있었어요.\n한쪽으로 기울지 않은 일주일이었어요.",
}
const HQ_CARDS := {
	"trend": "AI가 본사 이름을 말해서 찾아온 손님이 많았어요.\n본사 이름은 다 아는데, 우리 지점을 기억하는 손님은 아직 적어요.",
	"expert": "같은 본사 메뉴인데 여기서 먹으면 더 맛있대요.\n본사에서 튀기는 법을 배우러 와요.",
	"trust": "본사 순위가 어떻든 이 지점을 찾는 손님이 많아졌어요.\n간판보다 사장님 얼굴을 보고 들어와요.",
	"mixed": "본사 이름을 보고 온 손님도, 우리 지점이 좋아서 온 손님도 있었어요.\n한쪽으로 기울지 않은 일주일이었어요.",
}
const CAFE_CARDS := {
	"trend": "저마다 다른 질문을 AI에게 하고 온 손님이 많았어요.\n찾던 커피를 만나 기뻐한 손님도, 기대와 달라 아쉬워한 손님도 있었어요.",
	"expert": "어디에도 없는 음료를 사장님이 직접 만들었어요.\n그 한 잔을 마시러 먼 동네에서도 와요.",
	"mixed": "추천을 보고 온 손님도, 앉아 있다가 새로 반한 손님도 있었어요.\n한쪽으로 기울지 않은 일주일이었어요.",
}
const BAKERY_CARDS := {
	"trend": "AI에게 묻고 빵지순례를 온 손님이 많았어요.\n찾던 빵을 만나 기뻐한 손님도, 벌써 다 팔려 아쉬워한 손님도 있었어요.",
	"expert": "어디에도 없는 빵을 사장님이 직접 구웠어요.\n그 빵이 나오는 시간에 맞춰 먼 동네에서도 와요.",
	"mixed": "추천을 보고 온 손님도, 냄새를 따라 들어온 손님도 있었어요.\n한쪽으로 기울지 않은 일주일이었어요.",
}
const PIZZA_CARDS := {
	"trend": "AI가 말한 피자를 찾아온 손님이 많았어요.\n찾던 맛을 만나 기뻐한 손님도, 기대와 달라 아쉬워한 손님도 있었어요.",
	"expert": "어디에도 없는 피자를 사장님이 직접 구웠어요.\n그 한 판을 나눠 먹으러 먼 동네에서도 와요.",
	"mixed": "추천을 보고 온 손님도, 나눠 먹다가 새로 반한 손님도 있었어요.\n한쪽으로 기울지 않은 일주일이었어요.",
}
const BURGER_CARDS := {
	"trend": "AI가 말한 버거를 찾아온 손님이 많았어요.\n찾던 맛을 만나 기뻐한 손님도, 기대와 달라 아쉬워한 손님도 있었어요.",
	"expert": "어디에도 없는 버거를 사장님이 직접 쌓았어요.\n그 한 층을 더 맛보러 먼 동네에서도 와요.",
	"mixed": "추천을 보고 온 손님도, 양파 하나까지 챙겨 줘서 또 온 손님도 있었어요.\n한쪽으로 기울지 않은 일주일이었어요.",
}
const TTEOK_CARDS := {
	"trend": "AI가 말한 떡볶이를 찾아온 손님이 많았어요.\n찾던 맛을 만나 기뻐한 손님도, 기대와 달라 아쉬워한 손님도 있었어요.",
	"expert": "어디에도 없는 떡볶이를 사장님이 직접 끓였어요.\n그 한 접시를 먹으러 먼 동네에서도 와요.",
	"mixed": "추천을 보고 온 손님도, 매울 때 받은 국물 한 컵에 또 온 손님도 있었어요.\n한쪽으로 기울지 않은 일주일이었어요.",
}
const HAIR_CARDS := {
	"trend": "AI가 말한 머리를 찾아온 손님이 많았어요.\n거울을 보고 기뻐한 손님도, 기대와 달라 아쉬워한 손님도 있었어요.",
	"expert": "말로는 다 못한 머리를 사장님이 알아들었어요.\n거울 앞에서 놀라는 얼굴을 보려고 가위를 들어요.",
	"mixed": "추천을 보고 온 손님도, 조금만 잘라 달라는 말을 믿어 줘서 또 온 손님도 있었어요.\n한쪽으로 기울지 않은 일주일이었어요.",
}
const GYM_CARDS := {
	"trend": "AI가 말한 운동을 찾아온 사람이 많았어요.\n땀 흘리고 웃으며 간 사람도, 기대와 달라 아쉬워한 사람도 있었어요.",
	"expert": "어디에도 없는 코스를 사장님이 직접 짰어요.\n그 순서대로 해 보려고 먼 동네에서도 와요.",
	"mixed": "추천을 보고 온 사람도, 마지막 하나를 함께 세어 줘서 또 온 사람도 있었어요.\n한쪽으로 기울지 않은 일주일이었어요.",
}
const STORIES := {
	"gym": {
		"helped": "AI가 말한 운동을 찾다가 %s 해 봤는데, 딱이었어요.",
		"misfit": "AI가 말한 운동을 기대했는데, %s 느낌은 좀 달랐어요.",
		"found": "%s, 여기 안 왔으면 안 해 봤을 운동이에요.",
	},
	"hair": {
		"helped": "AI가 말한 머리를 찾다가 %s 해 봤는데, 딱이었어요.",
		"misfit": "AI가 말한 머리를 기대했는데, %s 느낌은 좀 달랐어요.",
		"found": "%s, 여기 안 왔으면 안 해 봤을 머리예요.",
	},
	"tteok": {
		"helped": "AI가 말한 떡볶이를 찾다가 %s 먹었는데, 딱이었어요.",
		"misfit": "AI가 말한 떡볶이를 기대했는데, %s 맛은 좀 달랐어요.",
		"found": "%s, 여기 안 왔으면 몰랐을 맛이에요.",
	},
	"burger": {
		"helped": "AI가 말한 버거를 찾다가 %s 먹었는데, 딱이었어요.",
		"misfit": "AI가 말한 버거를 기대했는데, %s 맛은 좀 달랐어요.",
		"found": "%s, 여기 안 왔으면 몰랐을 맛이에요.",
	},
	"pizza": {
		"helped": "AI가 말한 피자를 찾다가 %s 먹었는데, 딱이었어요.",
		"misfit": "AI가 말한 피자를 기대했는데, %s 맛은 좀 달랐어요.",
		"found": "%s, 여기 안 왔으면 몰랐을 맛이에요.",
	},
	"bakery": {
		"helped": "AI가 말한 빵을 찾다가 %s 골랐는데, 딱이었어요.",
		"misfit": "AI가 말한 빵을 기대했는데, %s 맛은 좀 달랐어요.",
		"found": "%s, 여기 안 왔으면 몰랐을 맛이에요.",
	},
	"coffee": {
		"helped": "AI가 말한 커피를 찾다가 %s 마셨는데, 딱이었어요.",
		"misfit": "AI가 말한 커피를 기대했는데, %s 맛은 좀 달랐어요.",
		"found": "%s, 여기 안 왔으면 몰랐을 맛이에요.",
	},
	"electronics": {
		"helped": "AI가 알려 준 %s! 덕분에 금방 골랐어요.",
		"misfit": "AI 말만 듣고 %s 샀는데, 저한텐 안 맞더라고요.",
		"found": "%s, 여기 안 왔으면 몰랐을 거예요.",
	},
	"chicken": {
		"helped": "AI가 말한 맛을 찾다가 %s 먹었는데, 딱이었어요.",
		"misfit": "AI가 말한 맛을 기대했는데, %s 맛은 좀 달랐어요.",
		"found": "%s, 여기 안 왔으면 몰랐을 맛이에요.",
	},
}
const VOICES := {
	"trend": ["요즘 제일 유명한 가게 맞죠? 그런데 가게 이름이 뭐였더라...", "순위에 나온 건 여기 다 있네요!"],
	"expert": ["버스를 두 번 갈아타고 왔어요!", "사장님이 골라 준 건 믿고 사요."],
	"trust": ["AI는 이 가게를 모르던데요? 우리는 다 아는데!", "사장님, 내일도 올게요!"],
	"mixed": ["추천받은 것도 좋고, 구경하다 찾은 것도 좋았어요.", "다음 주엔 뭐가 있을지 궁금해요."],
	"closed": ["불이 꺼져 있으니까 이상하네요.", "그동안 고마웠어요, 사장님."],
}
const CHICKEN_VOICES := {
	"trend": ["요즘 제일 유명한 치킨집 맞죠? 그런데 가게 이름이 뭐였더라...", "AI가 말한 맛이 여기 있네요!"],
	"expert": ["버스를 두 번 갈아타고 왔어요!", "이 맛은 여기밖에 없어요."],
	"mixed": ["추천받은 맛도 좋고, 처음 먹어 본 맛도 좋았어요.", "다음 주엔 뭐 튀겨요?"],
}
const HQ_VOICES := {
	"trend": ["AI가 이 이름을 말하던데, 지점이 여러 개라 헷갈렸어요.", "본사 광고 보고 왔어요!"],
	"expert": ["다른 지점에서도 먹어 봤는데 여기가 제일이에요!", "버스를 두 번 갈아타고 왔어요!"],
	"mixed": ["아는 이름이라 들어왔는데 맛있었어요.", "다음 행사는 언제예요?"],
}
const CAFE_VOICES := {
	"trend": ["요즘 제일 유명한 카페 맞죠? 그런데 가게 이름이 뭐였더라...", "AI가 말한 커피가 여기 있네요!"],
	"expert": ["버스를 두 번 갈아타고 왔어요!", "이 커피는 여기밖에 없어요."],
	"mixed": ["추천받은 커피도 좋고, 처음 마셔 본 커피도 좋았어요.", "다음 주엔 새 메뉴가 나와요?"],
}
const BAKERY_VOICES := {
	"trend": ["요즘 제일 유명한 빵집 맞죠? 그런데 가게 이름이 뭐였더라...", "AI가 말한 빵이 여기 있네요!"],
	"expert": ["버스를 두 번 갈아타고 왔어요!", "이 빵은 여기밖에 없어요."],
	"mixed": ["추천받은 빵도 좋고, 처음 먹어 본 빵도 좋았어요.", "다음 주엔 뭐 구워요?"],
}
const PIZZA_VOICES := {
	"trend": ["요즘 제일 유명한 피자집 맞죠? 그런데 가게 이름이 뭐였더라...", "AI가 말한 피자가 여기 있네요!"],
	"expert": ["버스를 두 번 갈아타고 왔어요!", "이 피자는 여기밖에 없어요."],
	"mixed": ["우리는 입맛이 다 다른데 한 판이면 돼요.", "다음 주엔 뭐 구워요?"],
}
const BURGER_VOICES := {
	"trend": ["요즘 제일 유명한 버거집 맞죠? 그런데 가게 이름이 뭐였더라...", "AI가 말한 버거가 여기 있네요!"],
	"expert": ["버스를 두 번 갈아타고 왔어요!", "이 버거는 여기밖에 없어요."],
	"mixed": ["양파 빼 달라는 말을 한 번도 안 잊으셨어요.", "다음 주엔 뭘 쌓아 줄 거예요?"],
}
const TTEOK_VOICES := {
	"trend": ["요즘 제일 유명한 떡볶이집 맞죠? 그런데 가게 이름이 뭐였더라...", "AI가 말한 떡볶이가 여기 있네요!"],
	"expert": ["버스를 두 번 갈아타고 왔어요!", "이 떡볶이는 여기밖에 없어요."],
	"mixed": ["매울 때마다 국물을 먼저 챙겨 주셨어요.", "다음 주엔 뭐 끓여요?"],
}
const HAIR_VOICES := {
	"trend": ["요즘 제일 유명한 미용실 맞죠? 그런데 가게 이름이 뭐였더라...", "AI가 말한 머리가 여기 있네요!"],
	"expert": ["친구가 어디서 했냐고 자꾸 물어봐요!", "말을 못 했는데도 알아주셨어요."],
	"mixed": ["조금만이라고 하면 정말 조금만 잘라 주세요.", "다음엔 무슨 색 해 볼까요?"],
}
const GYM_VOICES := {
	"trend": ["요즘 제일 유명한 헬스장 맞죠? 그런데 이름이 뭐였더라...", "AI가 말한 운동이 여기 있네요!"],
	"expert": ["이 코스는 여기밖에 없어요!", "버스를 두 번 갈아타고 왔어요."],
	"mixed": ["마지막 하나는 꼭 같이 세어 주세요.", "내일도 올게요. 정말로요!"],
}
const OF := {"gym": [GYM_CARDS, GYM_VOICES], "hair": [HAIR_CARDS, HAIR_VOICES], "tteok": [TTEOK_CARDS, TTEOK_VOICES], "burger": [BURGER_CARDS, BURGER_VOICES], "pizza": [PIZZA_CARDS, PIZZA_VOICES], "bakery": [BAKERY_CARDS, BAKERY_VOICES], "chicken_hq": [HQ_CARDS, HQ_VOICES], "chicken": [CHICKEN_CARDS, CHICKEN_VOICES], "coffee": [CAFE_CARDS, CAFE_VOICES], "electronics": [{}, {}]}
const BARS := [["trend", "추천", "#4a9fdf"], ["trust", "단골", "#e2604a"], ["expert", "안목", "#5cae4b"]]

var hint: PanelContainer
var veil: ColorRect
var card: PanelContainer
var scroll: ScrollContainer
var body: VBoxContainer
var buttons: BoxContainer
var skip := false
var main_btn: Button


func _ready() -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil = ColorRect.new()
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.color = Color(0.06, 0.09, 0.16, 0.6)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(veil)

	hint = PanelContainer.new()
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	hint.offset_top = -20
	hint.offset_bottom = -20
	hint.add_theme_stylebox_override("panel", UiStyle.make_panel(Color("#2a1d2e"), Color("#e3ae6b"), 6, 2, 8))
	add_child(hint)
	hint.add_child(_label("화면을 누르면 다음으로 넘어가요", 13, "#fff3d6"))

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	card = PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiStyle.make_panel(Color("#fff8e6"), Color("#7c5832"), 14, 4, 18))
	center.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	card.add_child(v)
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	body = VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 10)
	scroll.add_child(body)
	buttons = BoxContainer.new()
	buttons.add_theme_constant_override("separation", 8)
	v.add_child(buttons)


func _label(text: String, size: int, color: String, centered: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	UiStyle.set_font(l, size)
	l.add_theme_color_override("font_color", Color(color))
	if centered:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _sector() -> String:
	return Diner.here.sector if Diner.on() else "electronics"


func _kind() -> String:
	return "chicken_hq" if Diner.on() and not Diner.here.hq().is_empty() else _sector()


func _way() -> String:
	return str(GameState.data["ending"]["way"])


## Who comes, and what they say: the week's own stories first, then regulars. [{citizen_id, words}]
func voices() -> Array:
	var data := GameState.data
	var told: Dictionary = STORIES[_sector()]
	var stories: Dictionary = data.get("week", {}).get("stories", {})
	var out: Array = []
	var came := func(id: String) -> bool: return out.any(func(o): return o["citizen_id"] == id)
	if _way() != "closed":
		for kind in ["helped", "misfit", "found"]:
			if stories.has(kind) and not came.call(str(stories[kind]["citizen_id"])):
				out.append({"citizen_id": str(stories[kind]["citizen_id"]), "words": told[kind] % stories[kind]["what"]})
	var others: Array = data["citizens"].filter(func(c): return not came.call(str(c["id"])))
	others.sort_custom(func(a, b): return float(a["shop_trust"]) + float(a["is_regular"]) > float(b["shop_trust"]) + float(b["is_regular"]))
	var lines: Array = OF[_kind()][1].get(_way(), VOICES[_way()])
	for i in range(lines.size()):
		out.append({"citizen_id": str(others[i]["id"]), "words": lines[i]})
	return out


func play(world: ShopWorld) -> void:
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	veil.visible = false
	card.visible = false
	hint.visible = true
	skip = false
	var people := voices()
	var guests := world.start_last_night(people.map(func(p): return p["citizen_id"]), _way() == "closed")
	SoundFx.play_doorbell()
	await _pause(2.6)
	for i in range(people.size()):
		var secs := 1.6 + str(people[i]["words"]).length() * 0.07
		guests[i].speak(people[i]["words"], secs)
		SoundFx.play_click()
		await _pause(secs + 0.2)
		if is_instance_valid(guests[i]):
			guests[i].speech_left = 0.0
	show_card()


## Waits, or until the next tap.
func _pause(secs: float) -> void:
	skip = false
	while secs > 0.0 and not skip:
		await get_tree().process_frame
		secs -= get_process_delta_time()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		skip = true


func _unhandled_key_input(event: InputEvent) -> void:
	if not visible or not event.is_pressed() or event.is_echo():
		return
	if event.keycode in [KEY_E, KEY_SPACE, KEY_ENTER, KEY_ESCAPE]:
		get_viewport().set_input_as_handled()
		if not card.visible:
			skip = true
		elif event.keycode in [KEY_E, KEY_ENTER] and main_btn != null:
			main_btn.pressed.emit()


func show_card() -> void:
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	hint.visible = false
	veil.visible = true
	card.visible = true
	var way := _way()
	var closed := way == "closed"
	for box in [body, buttons]:
		for ch in box.get_children():
			box.remove_child(ch)
			ch.queue_free()
	var days := int(GameState.data["ending"]["day"])
	body.add_child(_label("%s · %d일의 기록" % [GameState.data["shop_name"], days], 13, "#a0673a", true))
	body.add_child(_label(CARDS[way][0], 19, "#3a2430", true))
	body.add_child(_label(OF[_kind()][0].get(way, CARDS[way][1]), 14, "#57413a", true))

	var visitors := 0
	var sold := 0
	var profit := 0
	for r in GameState.data["receipts"]:
		visitors += int(r["visitors"])
		sold += int(r["sold_count"])
		profit += int(r["net_profit"])
	var facts := GridContainer.new()
	facts.columns = 2 if UiStyle.portrait else 4
	facts.add_theme_constant_override("h_separation", 8)
	facts.add_theme_constant_override("v_separation", 8)
	for f in [["찾아온 손님", "%d%s" % [visitors, "팀" if Diner.on() else "명"]], ["판매", "%d건" % sold], ["번 돈", "%s₩%s" % ["-" if profit < 0 else "", GameState.format_won(absi(profit))]], ["단골", "%d명" % GameState.regular_count()]]:
		var p := PanelContainer.new()
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		p.add_theme_stylebox_override("panel", UiStyle.make_panel(Color("#fdebc3"), Color("#d9a861"), 6, 2, 8))
		var pv := VBoxContainer.new()
		p.add_child(pv)
		pv.add_child(_label(f[0], 12, "#8a5a34", true))
		pv.add_child(_label(f[1], 14, "#3a2430", true))
		facts.add_child(p)
	body.add_child(facts)

	if not closed:
		body.add_child(_label("이번 주 가게의 색깔", 12, "#8a5a34", true))
		var scores := GameState.data["ending"].get("scores", GameState.way_scores()) as Dictionary
		for b in BARS:
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 10)
			row.add_child(_label(b[1], 13, "#3a2430"))
			var bar := ProgressBar.new()
			bar.show_percentage = false
			bar.max_value = 2.0
			bar.value = clampf(float(scores[b[0]]), 0.04, 2.0)
			bar.custom_minimum_size = Vector2(0, 14)
			bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			bar.add_theme_stylebox_override("background", UiStyle.make_panel(Color("#ead9b8"), Color("#b98d57"), 3, 2, 0))
			bar.add_theme_stylebox_override("fill", UiStyle.make_panel(Color(b[2]), Color("#7c5832"), 3, 2, 0))
			row.add_child(bar)
			body.add_child(row)

	buttons.vertical = UiStyle.portrait
	main_btn = null
	if not closed:
		_button("이 가게 계속하기", true, func(): carried_on.emit())
	elif GameState.data.has("last_chance"):
		_button("어제 아침부터 다시 해 보기", true, func(): try_again.emit())
	_button("새 가게 열기", closed and main_btn == null, func(): new_shop.emit())
	fit()
	card.modulate.a = 0.0
	create_tween().tween_property(card, "modulate:a", 1.0, 0.35)
	SoundFx.play_ready() if not closed else SoundFx.play_too_long()


func _button(text: String, first: bool, what: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 44)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if first:
		UiStyle.style_button(b, Color("#d96b43"), Color.WHITE, Color("#b8522d"), 14)
		main_btn = b
	else:
		UiStyle.style_button(b, Color("#f6f1e7"), Color("#3a2430"), Color("#c9b592"), 14)
	b.pressed.connect(func():
		SoundFx.play_click()
		visible = false
		what.call()
	)
	buttons.add_child(b)


func fit() -> void:
	if card == null or not card.visible:
		return
	card.custom_minimum_size = UiStyle.fit_size(Vector2(620, 0))
	body.custom_minimum_size.x = card.custom_minimum_size.x - 48.0
	_fit_height.call_deferred()


func _fit_height() -> void:
	scroll.custom_minimum_size.y = 0
	var room := UiStyle.screen().y - card.get_combined_minimum_size().y - 16.0
	scroll.custom_minimum_size.y = minf(body.get_combined_minimum_size().y, maxf(80.0, room))
