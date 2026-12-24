extends Node
## The walled kitchen: what may stand where, and what becomes of shops saved before it had walls.

var failures := 0


func _ready() -> void:
	Diner.start("시험", false)
	var gs := GameState
	for o in gs.data["layout"]["objects"]:
		_check(gs.placement_error(o["def_id"], o["tx"], o["ty"], 0, o["id"]) == "", "%s stands well: %s" % [o["id"], gs.placement_error(o["def_id"], o["tx"], o["ty"], 0, o["id"])])
	for w in [["kit_fryer", 8, 0, true], ["kit_fryer", 20, 5, false], ["kit_fryer", 12, 0, false], ["kit_prep", 3, 2, true], ["table_set", 3, 2, false], ["table_set", 5, 7, true],
			["table_set", 12, 3, false], ["kit_pass", 8, 4, true], ["kit_pass", 20, 5, false], ["kit_pass", 12, 4, false], ["monstera_plant", 12, 5, false], ["warm_rug", 2, 2, false]]:
		var err: String = gs.placement_error(w[0], w[1], w[2], 0)
		_check((err == "") == w[3], "%s at %d,%d: %s" % [w[0], w[1], w[2], err])
	# An old save, with things bought later
	gs.data["layout"].erase("plan")
	gs.data["layout"]["floor_theme"] = "warm_oak"
	gs.data["layout"]["unlocked_themes"] = ["warm_oak"]
	var old: Array = []
	for p in [["kit_fridge", 1, 1], ["kit_prep", 4, 1], ["kit_fryer", 8, 1], ["kit_fryer", 10, 1], ["kit_pass", 7, 5], ["table_set", 15, 2], ["table_set", 21, 2], ["table_set", 15, 6], ["table_set", 21, 6],
			["table_set", 27, 2], ["table_set", 2, 7], ["monstera_plant", 32, 2], ["neon_lamp", 12, 3], ["counter", 28, 6]]:
		old.append(Diner._piece("old-%d" % old.size(), p[0], p[1], p[2]))
	gs.data["layout"]["objects"] = old.duplicate(true)
	var cash: int = gs.data["cash"]
	Diner.fit_layout()
	var now: Array = gs.data["layout"]["objects"]
	_check(now.size() == old.size() and int(gs.data["cash"]) == cash, "everything found a place (%d of %d)" % [now.size(), old.size()])
	for o in now:
		_check(gs.placement_error(o["def_id"], o["tx"], o["ty"], 0, o["id"]) == "", "%s moved to %d,%d" % [o["def_id"], o["tx"], o["ty"]])
	_check(gs.data["layout"]["floor_theme"] == "red_oak", "the floor suits a chicken shop")
	var same := str(now)
	Diner.fit_layout()
	_check(str(gs.data["layout"]["objects"]) == same, "only once")
	print("VERIFY_KITCHEN failures=%d" % failures)
	get_tree().quit(failures)


func _check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	failures += 0 if ok else 1
