extends Node
## GenRank Dynamic Market Provider (Godot 4.7)
## - Chronological weekly history (1 real week = 1 game day)
## - Deterministic TEST_SNAPSHOT with distinct Day 1 vs Day 2 #1 trends
## - Measured weeks shipped with the game (res://data/genrank_audio.json, built by scripts/build-godot-genrank.mjs)
## - Optional LIVE sync via existing Cloudflare Workers proxy (http://127.0.0.1:8787/api/market)
## - Zero API keys ever stored in Godot client

signal live_snapshot_received(source_key: String, snapshot: Dictionary)

const PROXY_BASE_URL := "http://127.0.0.1:8787"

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


func fetch_live_snapshot(source_key: String) -> void:
	var req := HTTPRequest.new()
	req.timeout = 4.0
	add_child(req)
	req.request_completed.connect(func(_res: int, code: int, _hdrs: PackedStringArray, body: PackedByteArray):
		req.queue_free()
		if code != 200:
			return
		var parsed = JSON.parse_string(body.get_string_from_utf8())
		if typeof(parsed) != TYPE_DICTIONARY or not parsed.has("rankings"):
			return
		var snap := _normalize_proxy_payload(source_key, parsed)
		live_snapshot_received.emit(source_key, snap)
	)
	var url := "%s/api/market?key=%s&type=category" % [PROXY_BASE_URL, source_key.uri_encode()]
	var err := req.request(url)
	if err != OK:
		req.queue_free()


func _normalize_proxy_payload(source_key: String, payload: Dictionary) -> Dictionary:
	var history_weeks: Array = []
	var raw_hist: Array = payload.get("historyWeeks", [])
	var prev_major := ""
	for hw in raw_hist:
		var ver: String = str(hw.get("methodology_version", "v7.2"))
		var major := ver.trim_prefix("v").split(".")[0]
		var is_break := (prev_major != "" and major != "" and major != prev_major)
		prev_major = major
		var raw_ranks: Array = hw.get("rankings", [])
		var max_s := 1.0
		for rr in raw_ranks:
			max_s = maxf(max_s, float(rr.get("score", 1.0)))
		var entries: Array = []
		for rr in raw_ranks:
			var vis := clampf(pow(maxf(0.0, float(rr.get("score", 0.0))) / max_s, 0.72), 0.05, 1.0)
			entries.append({
				"entity_id": str(rr.get("id", "")),
				"rank": int(rr.get("rank", 1)),
				"real_name": str(rr.get("name", "")),
				"score": float(rr.get("score", 0.0)),
				"ai_visibility": snappedf(vis, 0.01),
				"trend_momentum": 0.0,
			})
		history_weeks.append({
			"week_start": str(hw.get("week_start", "")),
			"methodology_version": ver,
			"is_major_break": is_break,
			"entries": entries,
		})

	if history_weeks.is_empty():
		return build_test_snapshot(source_key)

	return {
		"source_key": source_key,
		"status": str(payload.get("status", "LIVE")),
		"attribution": "GenRank.com",
		"week_start": str(payload.get("week_start", history_weeks[-1]["week_start"])),
		"methodology_version": str(payload.get("methodology_version", "v7.2")),
		"entries": history_weeks[-1]["entries"],
		"history_weeks": history_weeks,
	}
