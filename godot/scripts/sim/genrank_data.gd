extends Node
## GenRank Dynamic Market Provider (Godot 4.7)
## - Chronological weekly history (1 real week = 1 game day)
## - Deterministic TEST_SNAPSHOT with distinct Day 1 vs Day 2 #1 trends
## - Measured weeks shipped with the game (res://data/genrank_audio.json, built by scripts/build-godot-genrank.mjs)
## - Newer weeks, when the page the game runs on has them (built by scripts/build-site.mjs)
## - The game never talks to GenRank.com itself and holds no key

signal weeks_checked

const FALLBACK_DATES := [
	"2026-11-01",
	"2026-11-08",
	"2026-11-15",
	"2026-11-22",
	"2026-11-29",
	"2026-12-06",
	"2026-12-13",
	"2026-12-20",
]

const AI_SURFACES := [
	{"id": "chatgpt", "name": "ChatGPT"},
	{"id": "naver_briefing", "name": "네이버 AI 브리핑"},
	{"id": "claude", "name": "Claude"},
	{"id": "gemini", "name": "Gemini"},
	{"id": "naver_aitab", "name": "네이버 AI탭"},
	{"id": "google_aio", "name": "구글 AI 개요"},
]


## Real weekly answers of one corner.
func measured(corner: String = "audio") -> Dictionary:
	return Catalog.answers(corner)


func has_measured(sector_id: String) -> bool:
	return sector_id == "electronics" or Diner.of(sector_id) != null


## One real counterpart per product, drawn once per playthrough: {brand_id: {"entities": [...], "questions": [...]}}.
## A real product is never used twice; empty questions means every question.
## stage: draws the products that stage adds; taken: the mapping drawn before.
func draw_mapping(rng: RandomNumberGenerator, stage: int = 1, taken: Dictionary = {}) -> Dictionary:
	var used := {}
	for b in taken:
		for e in taken[b]["entities"]:
			used[e] = true
	var out := {}
	var opens := Catalog.opened_by(stage)
	var products: Array = measured()["products"].filter(func(x): return int(x["stage"]) == stage) if opens.is_empty() else opens["answers"].get("products", [])
	for p in products:
		var pool: Array = []
		for group in p["candidates"]: # a group is one real product under its several names
			if not group.any(func(e): return used.has(e)):
				pool.append(group)
		if pool.is_empty():
			pool = p["candidates"]
		var pick: Array = pool[rng.randi() % pool.size()]
		for e in pick:
			used[e] = true
		out[p["brand_id"]] = {"entities": pick, "questions": p["questions"]}
	return out


## What customers ask about: a bigger shop also draws those who ask for sport and sound quality.
func questions_for(stage: int, corner: String = "audio") -> Array:
	return measured(corner).get("questions", []).filter(func(q): return corner != "audio" or int(q["stage"]) <= stage)


## The products one AI named that week, best first (at most five).
func answer(week: String, question: String, ai: String, corner: String = "audio") -> Array:
	return measured(corner).get("answers", {}).get(week, {}).get(question, {}).get(ai, [])


## Weekly standing of the shop's products, worked out from the real answers: an answer counts by its AI's weight,
## divided by the place it gives the product. This is the game's own figure, not a GenRank score.
func build_measured_snapshot(mapping: Dictionary, stage: int = 1) -> Dictionary:
	var corner_of := {}
	for b in Catalog.products():
		corner_of[b["id"]] = b["corner"]
	var history_weeks: Array = []
	var prev_scores := {}
	var prev_major := ""
	for w in measured()["weeks"]:
		var week := str(w["week_start"])
		var ver := str(w["methodology_version"])
		var is_break := prev_major != "" and ver.get_slice(".", 0) != prev_major
		prev_major = ver.get_slice(".", 0)
		var entries: Array = []
		var scores := {}
		for brand_id in mapping:
			var m: Dictionary = mapping[brand_id]
			var corner := str(corner_of.get(brand_id, "audio"))
			var score := 0.0
			var firsts := 0
			var named := 0
			for q in questions_for(stage, corner):
				if not m["questions"].is_empty() and not m["questions"].has(q["slug"]):
					continue
				for ai in w["weights"]:
					var ids := answer(week, q["slug"], ai, corner)
					for i in range(ids.size()):
						if m["entities"].has(ids[i]):
							score += float(w["weights"][ai]) / float(i + 1)
							named += 1
							firsts += 1 if i == 0 else 0
							break
			scores[brand_id] = score
			if named > 0:
				entries.append({"entity_id": "real:" + str(brand_id), "corner": corner, "score": score, "firsts": firsts, "named": named})
		entries.sort_custom(func(a, b): return a["score"] > b["score"])
		var best := {} # every corner has its own ranking
		var ranked := {}
		for e in entries:
			best.get_or_add(e["corner"], float(e["score"]))
			ranked[e["corner"]] = int(ranked.get(e["corner"], 0)) + 1
			var before := float(prev_scores.get(str(e["entity_id"]).trim_prefix("real:"), 0.0))
			e["rank"] = ranked[e["corner"]]
			e["ai_visibility"] = clampf(pow(float(e["score"]) / float(best[e["corner"]]), 0.72), 0.1, 1.0)
			# Scores from different methodologies are not compared
			e["trend_momentum"] = 0.0 if prev_scores.is_empty() or is_break else clampf((float(e["score"]) - before) / maxf(before, 0.1), -1.0, 1.0)
		prev_scores = scores
		history_weeks.append({
			"week_start": week,
			"methodology_version": "v" + ver,
			"is_major_break": is_break,
			"entries": entries,
		})
	return {
		"source_key": "",
		"status": "MEASURED",
		"attribution": "GenRank.com",
		"week_start": history_weeks[0]["week_start"],
		"methodology_version": history_weeks[0]["methodology_version"],
		"entries": history_weeks[0]["entries"],
		"history_weeks": history_weeks,
	}


## Which AI each of n citizens asks, in proportion to the AIs' latest weights.
func share_out_ais(n: int, rng: RandomNumberGenerator) -> Array:
	var weights: Dictionary = measured()["weeks"][-1]["weights"]
	var total := 0.0
	for s in AI_SURFACES:
		total += float(weights[s["id"]])
	var out: Array = []
	var offset := rng.randf()
	for i in range(n):
		var at := (float(i) + offset) / float(n) * total
		for s in AI_SURFACES:
			at -= float(weights[s["id"]])
			if at < 0.0 or s == AI_SURFACES[-1]:
				out.append(s)
				break
	for i in range(n - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var t = out[i]
		out[i] = out[j]
		out[j] = t
	return out


func build_test_snapshot(source_key: String) -> Dictionary:
	var base_entities := [
		{"id": "%s-ent-1" % source_key, "name": "GenRank %s #1" % source_key, "base_score": 120.0},
		{"id": "%s-ent-2" % source_key, "name": "GenRank %s #2" % source_key, "base_score": 100.8},
		{"id": "%s-ent-3" % source_key, "name": "GenRank %s #3" % source_key, "base_score": 84.7},
		{"id": "%s-ent-4" % source_key, "name": "GenRank %s #4" % source_key, "base_score": 71.1},
	]

	var history_weeks: Array = []
	for wi in range(FALLBACK_DATES.size()):
		var ws: String = FALLBACK_DATES[wi]
		var ver: String = "v4.3" if wi < 5 else "v7.%d" % (wi - 5)
		var is_major_break: bool = (wi == 5)
		var surging_slot: int = wi % base_entities.size()
		var cooling_slot: int = (wi + base_entities.size() - 1) % base_entities.size()

		var rows: Array = []
		for ri in range(base_entities.size()):
			var ent: Dictionary = base_entities[ri]
			var score: float = ent["base_score"]
			if ri == surging_slot:
				score = 141.6
			elif ri == cooling_slot and ri != surging_slot:
				score = 74.4
			else:
				score = ent["base_score"] * (0.88 + float((wi * 3 + ri * 5) % 7) * 0.03)
			rows.append({
				"entity_id": ent["id"],
				"real_name": ent["name"],
				"score": snappedf(score, 0.1),
			})

		rows.sort_custom(func(a, b): return a["score"] > b["score"])
		var max_score: float = maxf(1.0, float(rows[0]["score"]))
		var entries: Array = []
		for idx in range(rows.size()):
			var r: Dictionary = rows[idx]
			var vis: float = clampf(pow(float(r["score"]) / max_score, 0.72), 0.05, 1.0)
			var mom: float = 0.45 if idx == 0 else (-0.35 if idx >= 2 else 0.05)
			entries.append({
				"entity_id": r["entity_id"],
				"rank": idx + 1,
				"real_name": r["real_name"],
				"score": r["score"],
				"ai_visibility": snappedf(vis, 0.01),
				"trend_momentum": mom,
			})

		history_weeks.append({
			"week_start": ws,
			"methodology_version": ver,
			"is_major_break": is_major_break,
			"entries": entries,
		})

	return {
		"source_key": source_key,
		"status": "SIMULATION_FALLBACK",
		"attribution": "GenRank.com",
		"week_start": FALLBACK_DATES[0],
		"methodology_version": "v4.3",
		"entries": history_weeks[0]["entries"],
		"history_weeks": history_weeks,
	}


# === NEWER WEEKS ===
## The page the game runs on carries the same files, and gets a new week every Sunday. A corner that has more weeks there
## than were packed into the game takes them over. Weeks are only ever added at the end, so no day that began changes.
const FILES := {"audio": "", "gaming": "", "studio": "", "daily": "", "chicken": "chicken", "cafe": "coffee", "bakery": "bakery", "pizza": "pizza", "burger": "burger", "tteokbokki": "tteok", "hair": "hair", "gym": "gym"}

var _names: Dictionary = {}
var late := false # the page could not be asked
var asking := false


func _ready() -> void:
	ask_the_page()


## Also the button that asks again after the page could not be reached.
func ask_the_page() -> void:
	if OS.has_feature("web") and not asking:
		look_for_new_weeks(str(JavaScriptBridge.eval("new URL('data/', document.baseURI).href", true)))


func latest_week() -> String:
	return str(measured()["weeks"][-1]["week_start"])


## Real names for the source window; nothing else in the game may use them.
func names() -> Dictionary:
	if _names.is_empty():
		_names = Catalog._read("genrank_names.json")
	return _names


## How often an AI, asked the same again a week later, still had one of its first places: [kept, asked again].
## Real answers only; why a first place changes cannot be told from them.
func kept_firsts(corner: String) -> Array:
	var kept := 0
	var again := 0
	for c in names()["corners"]:
		if c["id"] != corner:
			continue
		for slug in c["said"]:
			for s in AI_SURFACES:
				var before: Array = []
				for w in c["weeks"]:
					var now: Array = c["said"][slug].get(w, {}).get(s["id"], []).filter(func(p): return int(p[1]) == 1).map(func(p): return p[0])
					if not before.is_empty() and not now.is_empty():
						again += 1
						kept += 1 if now.any(func(n): return before.has(n)) else 0
					before = now
	return [kept, again]


func kept_words(corner: String) -> String:
	var k := kept_firsts(corner)
	return "같은 AI에게 다음 주에 다시 물었을 때, 1위가 그대로였던 건 %d번 중 %d번이에요 (%d%%). AI의 1위만 보고 많이 사 두면 남을 수 있어요." % [k[1], k[0], roundi(100.0 * k[0] / maxf(1.0, k[1]))]


func look_for_new_weeks(folder: String) -> void:
	asking = true
	late = false
	var news = await _get_json(folder + "weeks.json")
	if not (news is Dictionary and news.get("latest") is String):
		late = true
	elif news["latest"] > latest_week():
		var got := {}
		for id in FILES.keys() + ["names"]:
			got[id] = await _get_json("%sgenrank_%s.json?week=%s" % [folder, id, news["latest"].uri_encode()])
			late = late or not (_sound_names(got[id]) if id == "names" else _continues(got[id], _packed(id)))
		if not late: # all or nothing: every corner stands in the same week
			for id in FILES:
				if FILES[id] == "":
					Catalog.corner(id)["answers"] = got[id]
				else:
					Diner.of(FILES[id]).renew(got[id])
			_names = got["names"]
			GameState.take_new_weeks()
	asking = false
	weeks_checked.emit()


func _packed(id: String) -> Dictionary:
	return Catalog.answers(id) if FILES[id] == "" else Diner.of(FILES[id]).real


## Whether a file has the same weeks as the one in the game, and more after them.
func _continues(fresh, old: Dictionary) -> bool:
	if not (fresh is Dictionary and fresh.get("weeks") is Array and fresh.get("answers") is Dictionary and fresh.get("questions") is Array):
		return false
	if fresh["weeks"].size() <= old["weeks"].size() or fresh["questions"].size() != old["questions"].size():
		return false
	for key in ["products", "groups"]:
		if old.has(key) and not (fresh.get(key) is Array and fresh[key].size() == old[key].size()):
			return false
	for i in range(old["weeks"].size()):
		if not fresh["weeks"][i] is Dictionary or fresh["weeks"][i].get("week_start") != old["weeks"][i]["week_start"]:
			return false
	return fresh["weeks"].all(func(w): return w is Dictionary and w.get("weights") is Dictionary and w["weights"].has_all(AI_SURFACES.map(func(s): return s["id"])))


func _sound_names(fresh) -> bool:
	return fresh is Dictionary and fresh.get("names") is Array and fresh.get("corners") is Array and fresh["corners"].size() == names()["corners"].size()


func _get_json(url: String):
	var req := HTTPRequest.new()
	req.timeout = 8.0
	add_child(req)
	var back: Array = [HTTPRequest.RESULT_CANT_CONNECT, 0]
	if req.request(url) == OK:
		back = await req.request_completed
	req.queue_free()
	return JSON.parse_string(back[3].get_string_from_utf8()) if back[0] == HTTPRequest.RESULT_SUCCESS and back[1] == 200 else null
