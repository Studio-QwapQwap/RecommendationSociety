extends Node
## GenRank Dynamic Market Provider (Godot 4.7)
## - Chronological weekly history (1 real week = 1 game day)
## - Deterministic TEST_SNAPSHOT with distinct Day 1 vs Day 2 #1 trends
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
