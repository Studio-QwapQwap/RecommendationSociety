class_name Catalog
## The corners of the electronics shop and everything they sell. All of it comes from data/corners.json and the files it names.

static var _corners: Array = []
static var _products: Array = []
static var _corner_of := {} # product id -> corner id


static func corners() -> Array:
	if _corners.is_empty():
		for c in _read("corners.json")["corners"]:
			add_corner(c, _read(c["products"])["products"], _read(c["genrank"]) if c["genrank"] != "" else {})
	return _corners


## Also used by tests, to try the shop with a corner that is not in the game yet.
static func add_corner(corner: Dictionary, goods: Array, answers: Dictionary) -> void:
	var c := corner.duplicate()
	c["answers"] = answers
	var first := _corners.is_empty()
	_corners.append(c)
	# The first corner fills stages 1 and 2, every later one is a stage of its own
	for b in goods:
		var p: Dictionary = b.duplicate()
		p["corner"] = c["id"]
		p["stage"] = int(b.get("stage", 1)) if first else _corners.size() + 1
		_products.append(p)
		_corner_of[b["id"]] = c["id"]


static func products() -> Array:
	corners()
	return _products


static func corner_of(product_id: String) -> String:
	corners()
	return str(_corner_of.get(product_id, ""))


static func corner(id: String) -> Dictionary:
	for c in corners():
		if c["id"] == id:
			return c
	return {}


## The corner a stage opens ({} for stages 1 and 2, and beyond the last corner).
static func opened_by(stage: int) -> Dictionary:
	return corners()[stage - 2] if stage >= 3 and stage - 2 < corners().size() else {}


## Real weekly answers for one corner ({} while there are none).
static func answers(id: String) -> Dictionary:
	return corner(id).get("answers", {})


static func _read(file: String) -> Dictionary:
	return (load("res://data/" + file) as JSON).data
