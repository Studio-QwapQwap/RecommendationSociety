class_name StreetNews
## The week's news of the street, counted from the AIs' real answers and told with the game's made-up names.
## Only counts: why an answer changed cannot be told from them.

const SPAN := 4 # weeks "lately" looks back on


## {name: {answer: place}} of one week. An answer is one AI's list for one question.
static func _week(at: int, question: String, corner: String) -> Dictionary:
	var week := str(GameState.data["snapshot"]["history_weeks"][at]["week_start"])
	var out := {"names": {}, "answers": {}}
	for s in GenRankData.AI_SURFACES:
		var lists := {}
		if Diner.on():
			lists[question] = Diner.here.answer(week, s["id"], question).map(func(p): return [str(p[0]), int(p[1])])
		else:
			for q in GenRankData.questions_for(GameState.shop_stage(), corner):
				var ids := GenRankData.answer(week, q["slug"], s["id"], corner)
				lists[q["slug"]] = range(ids.size()).map(func(i): return [_product(str(ids[i]), q["slug"], corner), i + 1])
		for slug in lists:
			if lists[slug].is_empty():
				continue
			var key := "%s|%s" % [s["id"], slug]
			out["answers"][key] = true
			for p in lists[slug]:
				if p[0] != "":
					var places: Dictionary = out["names"].get_or_add(p[0], {})
					places[key] = mini(int(places.get(key, 99)), p[1])
	return out


static func _product(entity: String, slug: String, corner: String) -> String:
	for it in GameState.items_in(corner):
		if it["real_entities"].has(entity) and (it["real_questions"].is_empty() or it["real_questions"].has(slug)):
			return str(it["id"])
	return ""


static func name_of(id: String) -> String:
	return str(Diner.here.rival(id).get("name_ko", "")) if Diner.on() else GameState.short_name(GameState.find_item(id))


static func _in_top3(week: Dictionary, id: String) -> int:
	return week["names"].get(id, {}).values().filter(func(p): return p <= 3).size()


static func _firsts(week: Dictionary, key: String) -> Array:
	return week["names"].keys().filter(func(id): return int(week["names"][id].get(key, 99)) == 1)


## {"broke", "first_week", "changed": [ai names], "asked", "steady": [id, times, answers, weeks], "up"/"down": [id, before, now], "odd": [ai, id, times, answers, others' times, others' answers]}
static func of(question: String = "", corner: String = "") -> Dictionary:
	var cursor := int(GameState.data["week_cursor"])
	var all: Array = GameState.data["snapshot"]["history_weeks"]
	var weeks: Array = range(maxi(0, cursor - SPAN + 1), cursor + 1).map(func(i): return _week(i, question, corner))
	var now: Dictionary = weeks[-1]
	var out := {"first_week": cursor == 0, "broke": bool(all[cursor].get("is_major_break", false)), "changed": [], "asked": 0, "steady": [], "up": [], "down": [], "odd": [],
		"mixed": range(maxi(1, cursor - SPAN + 2), cursor + 1).any(func(i): return all[i].get("is_major_break", false))}
	var ids := {}
	for w in weeks:
		for id in w["names"]:
			ids[id] = true
	if cursor > 0:
		var before: Dictionary = weeks[-2]
		for key in now["answers"]:
			var x := _firsts(before, key)
			var y := _firsts(now, key)
			if x.is_empty() or y.is_empty():
				continue
			out["asked"] += 1
			if not x.any(func(id): return y.has(id)):
				var ai: String = GenRankData.AI_SURFACES.filter(func(s): return s["id"] == key.get_slice("|", 0))[0]["name"]
				out["changed"].append([ai, x[0], y[0]])
		var moves: Array = ids.keys().map(func(id): return [id, _in_top3(before, id), _in_top3(now, id)])
		out["up"] = moves.filter(func(m): return m[2] > m[1])
		out["up"].sort_custom(func(a, b): return a[2] - a[1] > b[2] - b[1])
		out["down"] = moves.filter(func(m): return m[2] < m[1])
		out["down"].sort_custom(func(a, b): return a[1] - a[2] > b[1] - b[2])
	var answers: int = weeks.reduce(func(sum, w): return sum + w["answers"].size(), 0)
	for id in ids:
		var times: int = weeks.reduce(func(sum, w): return sum + _in_top3(w, id), 0)
		if times > 0 and (out["steady"].is_empty() or times > out["steady"][1]):
			out["steady"] = [id, times, answers, weeks.size()]
	var best := 0.0
	for s in GenRankData.AI_SURFACES:
		var mine: int = weeks.reduce(func(sum, w): return sum + w["answers"].keys().filter(func(k): return k.begins_with(s["id"] + "|")).size(), 0)
		if mine < 2 or answers == mine:
			continue
		for id in ids:
			var said: int = weeks.reduce(func(sum, w): return sum + w["names"].get(id, {}).keys().filter(func(k): return k.begins_with(s["id"] + "|") and w["names"][id][k] <= 3).size(), 0)
			var total: int = weeks.reduce(func(sum, w): return sum + _in_top3(w, id), 0)
			var gap := float(said) / mine - float(total - said) / (answers - mine)
			if said >= 2 and gap > best + 0.001:
				best = gap
				out["odd"] = [s["name"], id, said, mine, total - said, answers - mine]
	return out


## [[heading, sentence], ...]
static func lines(n: Dictionary) -> Array:
	var out: Array = []
	var move := func(m): return "%s (%d곳 → %d곳)" % [name_of(m[0]), m[1], m[2]] if Diner.on() else "%s (답 %d개 → %d개)" % [name_of(m[0]), m[1], m[2]]
	if n["first_week"]:
		out.append(["지난주와 견주기", "첫 주차라 견줄 지난주가 없어요. 내일부터 오르고 내린 이름이 나와요."])
	else:
		var who := {}
		for c in n["changed"]:
			who[c[0]] = true
		out.append(["1위를 바꾼 AI", "지난주와 견준 답 %d개의 1위가 모두 그대로예요." % n["asked"] if n["changed"].is_empty() else "지난주와 견준 답 %d개 중 %d개의 1위가 바뀌었어요. %s: %s → %s" % [n["asked"], n["changed"].size(), n["changed"][0][0], name_of(n["changed"][0][1]), name_of(n["changed"][0][2])]])
		out.append(["오른 이름", "3위 안에 꼽은 답이 늘었어요: " + ", ".join(n["up"].slice(0, 2).map(move)) if not n["up"].is_empty() else "3위 안에 더 많이 꼽힌 이름은 없어요."])
		out.append(["내린 이름", "3위 안에 꼽은 답이 줄었어요: " + ", ".join(n["down"].slice(0, 2).map(move)) if not n["down"].is_empty() else "3위 안에서 줄어든 이름은 없어요."])
	if not n["steady"].is_empty():
		out.append(["꾸준한 이름", "%s: %s 답 %d개 중 %d개에서 3위 안이에요." % [name_of(n["steady"][0]), "이번 주" if n["steady"][3] == 1 else "최근 %d주" % n["steady"][3], n["steady"][2], n["steady"][1]]])
	if not n["odd"].is_empty():
		var o: Array = n["odd"]
		out.append(["AI마다 다른 취향", "%s: %s의 답 %d개 중 %d개, 다른 AI들은 %d개 중 %d개에서 3위 안에 꼽았어요." % [name_of(o[1]), o[0], o[3], o[2], o[5], o[4]]])
	if n["broke"]:
		out.append(["알아 두세요", "이번 주부터 GenRank의 측정 방식이 크게 바뀌었어요. 지난주와 달라진 까닭이 측정 방식일 수도 있어요."])
	elif n["mixed"]:
		out.append(["알아 두세요", "최근 %d주 안에 GenRank의 측정 방식이 바뀌었어요." % SPAN])
	return out
