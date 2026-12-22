extends ShopperNpc
class_name NightGuest
## Somebody who comes by on the last night of the week, says one thing and stays with the others.

const NIGHT := Color("#7483b8") # the light everything stands in

var goal := Vector2.ZERO


## The words stay readable in the dark, and close to the head.
func speak(line: String, seconds: float = 2.6) -> void:
	super(line, seconds)
	speech.modulate = Color(1.0 / NIGHT.r, 1.0 / NIGHT.g, 1.0 / NIGHT.b)
	UiStyle.set_font(speech.get_child(0), 14)
	speech.reset_size()
	var size := speech.get_combined_minimum_size() * 0.5
	speech.position = Vector2(-size.x * 0.5, -32.0 - size.y)


func _process(delta: float) -> void:
	_place_speech(delta)
	if position != goal:
		_move_toward(goal, 92.0 * delta)
	else:
		sprite.play("idle_down")
