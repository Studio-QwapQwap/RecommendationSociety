extends Node
## Watches everybody who walks by themselves, every frame: nobody goes through the wall beside the door, and nobody jumps.

var world: Node
var last := {} # who -> position a frame ago
var in_wall := {}
var jumps := {}
var frames := 0


func _process(delta: float) -> void:
	if world == null or not is_instance_valid(world):
		return
	for n in world.ysort_layer.get_children():
		if not n is Walker or not n.visible:
			continue
		var p: Vector2 = n.position
		var who: int = n.get_instance_id()
		frames += 1
		if p.y > ShopWorld.STREET_Y + 2.0 and p.y < 152.0 and absf(p.x - ShopWorld.DOOR_POS.x) > 6.0:
			in_wall[who] = p
		if last.has(who):
			var far: float = p.distance_to(last[who])
			if far > (Courier.PACE if n is Courier else Walker.WALK * GameState.sim_speed) * delta * 1.05 + 0.05:
				jumps[who] = [last[who], p]
		last[who] = p


func report() -> String:
	return "WALKS frames %d  in the wall %d %s  jumps %d %s" % [frames, in_wall.size(), in_wall.values().slice(0, 3), jumps.size(), jumps.values().slice(0, 4)]
