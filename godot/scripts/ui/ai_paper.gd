class_name AiPaper
## The evening's report on what the AIs' answers did to the shop: one little square for every guest, then the counts.

const MARKS := [["got", "#2f9e5b"], ["swayed", "#e0a526"], ["lost", "#c9432f"], ["rest", "#c9bda8"]]


static func fill(box: VBoxContainer, r: Dictionary, week: String, width: float) -> void:
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()
	box.add_theme_constant_override("separation", 8)
	box.custom_minimum_size.x = width
	var u := AiReport.unit()
	var guests := int(r["guests"])
	var heard := int(r["heard"])
	var lost := AiReport.lost(r)
	_say(box, "오늘의 AI 추천 영향 보고서", 15, "#1c1917", width)
	_say(box, "손님 %d%s 중 %d%s이 AI 추천을 듣고 왔어요" % [guests, u, heard, u], 14, "#8f3c1f", width)
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 3)
	row.add_theme_constant_override("v_separation", 3)
	box.add_child(row)
	var counts := {"got": int(r["got"]), "swayed": int(r["swayed"]), "lost": lost, "rest": guests - heard}
	for m in MARKS:
		for i in range(counts[m[0]]):
			row.add_child(_square(m[1], 12))
	var own := Diner.on()
	var words := {
		"got": "찾던 %s 만난 손님" % ("맛을" if own and not Diner.here.sector in ["hair", "gym"] else ("머리를" if own and Diner.here.sector == "hair" else ("운동을" if own else "상품을"))),
		"swayed": "다른 %s 고른 손님" % ("메뉴를" if own else "상품을"),
		"lost": "그냥 돌아간 손님",
		"rest": "그 밖의 손님",
	}
	for m in MARKS:
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 8)
		box.add_child(line)
		var dot := _square(m[1], 12)
		dot.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		line.add_child(dot)
		var txt := "%s: %d%s" % [words[m[0]], counts[m[0]], u]
		if m[0] == "lost" and lost > 0:
			txt += " (%s)" % AiReport.why_lost(r)
		if m[0] == "rest" and int(r["empty"]) > 0:
			txt += " (AI가 우리 거리에 없는 이름만 말한 %d%s 포함)" % [int(r["empty"]), u]
		_say(line, txt, 13, "#292524", width - 20.0)
	var wants := AiReport.wants(r)
	if not wants.is_empty():
		_say(box, "많이 찾은 이름: " + ", ".join(wants.slice(0, 3).map(func(w): return "%s%s %d%s" % [w[0], "" if str(w[1]["flavor"]) == "" else "(%s)" % w[1]["flavor"], int(w[1]["n"]), u])), 13, "#292524", width)
	if int(r["regulars"]) > 0:
		_say(box, "새 단골 %d명%s" % [int(r["regulars"]), "" if int(r["own_regulars"]) == 0 else ". 그중 %d명은 %s 단골이에요" % [int(r["own_regulars"]), "직접 만든 메뉴로 생긴" if own else "AI가 말하지 않은 상품으로 생긴"]], 13, "#292524", width)
	_say(box, AiReport.advice(r), 13, "#8f3c1f", width)
	_say(box, "손님 수는 오늘 플레이한 기록이고, 손님이 들은 순위는 %s" % ("GenRank.com %s 주차의 실제 답이에요. 이름과 맛은 지어낸 것이에요." % week if GameState.data_label() == "실제 데이터" else "지어낸 시험용 순위예요."), 11, "#78716c", width)


static func _square(col: String, side: int) -> ColorRect:
	var c := ColorRect.new()
	c.color = Color(col)
	c.custom_minimum_size = Vector2(side, side)
	return c


static func _say(parent: Node, txt: String, size_px: int, col: String, width: float) -> void:
	var l := Label.new()
	l.text = txt
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = width
	l.add_theme_color_override("font_color", Color(col))
	UiStyle.set_font(l, size_px)
	parent.add_child(l)
