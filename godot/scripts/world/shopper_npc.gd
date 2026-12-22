extends CharacterBody2D
class_name ShopperNpc
## In-World Shopper State Machine:
## ENTERING -> (ADMIRING) -> TO_SHELF -> BROWSING -> TO_COUNTER -> WAITING_CHECKOUT -> PAYING -> EXITING -> LEAVING

enum Phase { ENTERING, ADMIRING, TO_SHELF, BROWSING, TO_COUNTER, WAITING_CHECKOUT, PAYING, EXITING, LEAVING }

var event_data: Dictionary = {}
var phase: Phase = Phase.ENTERING
var shelf_pos: Vector2 = Vector2(200, 220)
var counter_pos: Vector2 = Vector2(480, 280)
var door_pos: Vector2 = Vector2(320, 145)
var sidewalk_y: float = 98.0
var exit_x: float = -24.0
var timer: float = 0.0
var second_shelf_pos := Vector2.INF # where they go after putting the first product back
var decor_pos := Vector2.INF # decoration to stop at on the way in
var find_path: Callable # ShopWorld.find_path: routes around the furniture as it is placed today
var shelf_of: Callable # ShopWorld._stand_for: where a product stands
var path: PackedVector2Array = []
var path_goal := Vector2.INF
var facing: String = "down"

var sprite: AnimatedSprite2D
var item_sprite: Sprite2D
var speech: PanelContainer
var speech_left := 0.0
var neighbours: Callable # ShopWorld.shopper_by_citizen
var vouch_by := "" # citizen id of the regular who is about to speak up
signal regular_moment
var bubble: Sprite2D
var waited: float = 0.0
var deciding := false # about to leave over the price: the shopkeeper can still talk to them


func setup(ev: Dictionary, target_shelf: Vector2, target_counter: Vector2, door: Vector2, start_left: bool) -> void:
	event_data = ev
	shelf_pos = target_shelf
	counter_pos = target_counter
	door_pos = door
	exit_x = 668.0 if start_left else -28.0
	position = Vector2(-18.0 if start_left else 658.0, sidewalk_y)


## The consulted customer is already standing in the shop.
func start_inside(pos: Vector2, buys: bool) -> void:
	position = pos
	phase = Phase.TO_SHELF if buys else Phase.EXITING


func _ready() -> void:
	sprite = AnimatedSprite2D.new()
	sprite.sprite_frames = PixelArt.get_character_frames(str(event_data["citizen_id"]))
	sprite.position = PixelArt.CHAR_OFFSET
	sprite.play("walk_right")
	add_child(sprite)

	item_sprite = Sprite2D.new()
	if event_data["kind"] == "buy":
		item_sprite.texture = PixelArt.get_item_texture(str(event_data["item_id"]).split("-", true, 1)[1])
	item_sprite.position = Vector2(0, -7)
	item_sprite.visible = false
	add_child(item_sprite)

	bubble = Sprite2D.new()
	bubble.position = Vector2(0, -38)
	bubble.visible = false
	add_child(bubble)


## A spoken line above the head. World text is laid out at 2x and scaled down, like every other sign.
func speak(line: String, seconds: float = 2.6) -> void:
	if line == "":
		return
	if speech != null:
		speech.queue_free()
	speech = PanelContainer.new()
	speech.add_theme_stylebox_override("panel", UiStyle.make_panel(Color("#fffdf0"), Color("#3a2430"), 4, 2, 5))
	speech.mouse_filter = Control.MOUSE_FILTER_IGNORE
	speech.scale = Vector2(0.5, 0.5)
	speech.z_index = 20
	var l := Label.new()
	l.text = line
	l.add_theme_color_override("font_color", Color("#3a2430"))
	UiStyle.set_font(l, 12)
	speech.add_child(l)
	add_child(speech)
	var size := speech.get_combined_minimum_size() * 0.5
	speech.position = Vector2(-size.x * 0.5, -50.0 - size.y)
	speech_left = seconds


func _place_speech(delta: float) -> void:
	if speech == null:
		return
	speech_left -= delta
	if speech_left <= 0.0:
		speech.queue_free()
		speech = null
		return
	# Keep the line on screen near the walls
	var half := speech.size.x * 0.25
	var view := get_viewport().get_canvas_transform().affine_inverse() * Rect2(Vector2.ZERO, UiStyle.screen())
	var left := maxf(0.0, view.position.x) + half + 4.0
	var right := minf(640.0, view.end.x) - half - 4.0
	if position.x > left - half and position.x < right + half: # somebody off screen keeps their words with them
		speech.position.x = clampf(position.x, left, maxf(left, right)) - position.x - half


func _say(content: String) -> void:
	bubble.texture = PixelArt.get_bubble_texture(content)
	if not bubble.visible:
		bubble.visible = true
		bubble.scale = Vector2(0.4, 0.4)
		create_tween().tween_property(bubble, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	if not GameState.is_open:
		queue_free()
		return
	if GameState.modal_paused or not GameState.active_consult.is_empty():
		sprite.play("idle_" + facing)
		return

	_place_speech(delta)
	var spd := 78.0 * float(GameState.sim_speed)

	match phase:
		Phase.ENTERING:
			if _move_toward(Vector2(door_pos.x, door_pos.y + 12.0), spd * delta):
				phase = Phase.TO_SHELF if decor_pos == Vector2.INF else Phase.ADMIRING
				speak(str(event_data.get("hello", "")) if str(event_data.get("hello", "")) != "" else str(event_data.get("says", "")))
				timer = 1.0 / float(GameState.sim_speed)
		Phase.ADMIRING:
			if _walk_to(decor_pos, spd * delta):
				sprite.play("idle_up")
				_say("emote_heart")
				timer -= delta
				if timer <= 0.0:
					bubble.visible = false
					phase = Phase.TO_SHELF
		Phase.TO_SHELF:
			if _walk_to(shelf_pos, spd * delta):
				phase = Phase.BROWSING
				if str(event_data.get("hello", "")) != "" and second_shelf_pos == Vector2.INF:
					speak(str(event_data.get("says", "")))
				var hesitates: bool = int(event_data.get("ask_place", 1)) != 1 # their AI did not put it first
				timer = (1.8 if hesitates else 1.1) / float(GameState.sim_speed)
				var looking_at := str(event_data["put_back_id"] if second_shelf_pos != Vector2.INF else event_data["item_id"])
				deciding = event_data["kind"] == "too_expensive" and second_shelf_pos == Vector2.INF
				if deciding:
					timer = MarketRules.HESITATE_SECONDS # not scaled: walking over takes the same time at any speed
					hesitates = true
					vouch_by = GameState.vouching_regular(event_data)
					speak("음... 살까 말까...", 3.0)
				_say("emote_dots" if hesitates else "item_" + looking_at.split("-", true, 1)[1])
				sprite.play("idle_up")
		Phase.BROWSING:
			timer -= delta
			if deciding and vouch_by != "" and timer < MarketRules.HESITATE_SECONDS - 1.8:
				var friend: ShopperNpc = neighbours.call(vouch_by)
				vouch_by = ""
				if friend != null:
					friend.speak("이 집 물건 괜찮아요. 저 단골이에요!")
					friend._say("emote_heart")
					hear_advice()
					return
			if timer <= 0.0:
				if second_shelf_pos != Vector2.INF:
					GameState.note_put_back(event_data)
					_say("emote_sad")
					shelf_pos = second_shelf_pos
					second_shelf_pos = Vector2.INF
					phase = Phase.TO_SHELF
				elif event_data["kind"] == "too_expensive":
					deciding = false
					GameState.leave_over_price(event_data)
					_say("emote_sad")
					phase = Phase.EXITING
				else:
					item_sprite.visible = true
					bubble.visible = false
					phase = Phase.TO_COUNTER
		Phase.TO_COUNTER:
			if _walk_to(counter_pos, spd * delta):
				phase = Phase.WAITING_CHECKOUT
				sprite.play("idle_down")
				GameState.enqueue_customer_at_counter(event_data)
		Phase.WAITING_CHECKOUT:
			var slot := GameState.checkout_queue.find(event_data)
			if slot >= 0:
				# Line up beside the counter
				if _walk_to(counter_pos + Vector2(-15.0 * slot, 0.0), spd * delta):
					sprite.play("idle_down")
			waited += delta
			if waited > 5.0 and not bubble.visible:
				_say("emote_dots")
			elif waited > MarketRules.QUEUE_PATIENCE * 0.65:
				_say("emote_sad")
			if waited > MarketRules.QUEUE_PATIENCE:
				GameState.leave_queue(event_data)
			if GameState.completed_checkout_ids.has(event_data["id"]):
				var empty_handed: bool = event_data.get("sold_out", false) or event_data.get("gave_up", false)
				if empty_handed:
					item_sprite.visible = false
				phase = Phase.PAYING
				timer = 0.9
				bubble.visible = false
				if empty_handed:
					_say("emote_sad")
				else:
					var mood := str(event_data.get("mood", "okay"))
					_say({"happy": "emote_heart", "sad": "emote_dots"}.get(mood, "emote_note"))
					if event_data.get("became_regular", false):
						timer = 2.0
						speak("여기, 앞으로 자주 올게요!", 2.4)
						regular_moment.emit()
					elif mood == "happy":
						_hop()
		Phase.PAYING:
			timer -= delta
			if timer <= 0.0:
				phase = Phase.EXITING
				bubble.visible = false
		Phase.EXITING:
			if _walk_to(Vector2(door_pos.x, door_pos.y + 12.0), spd * delta):
				phase = Phase.LEAVING
		Phase.LEAVING:
			if absf(position.y - sidewalk_y) > 1.0:
				_move_toward(Vector2(door_pos.x, sidewalk_y), spd * delta)
			elif _move_toward(Vector2(exit_x, sidewalk_y), spd * delta):
				queue_free()


func _hop() -> void:
	var tw := create_tween()
	for i in range(2):
		tw.tween_property(sprite, "position:y", PixelArt.CHAR_OFFSET.y - 6.0, 0.12).set_ease(Tween.EASE_OUT)
		tw.tween_property(sprite, "position:y", PixelArt.CHAR_OFFSET.y, 0.12).set_ease(Tween.EASE_IN)


## The shopkeeper came over in time, or a regular spoke up.
func hear_advice() -> void:
	deciding = false
	if not GameState.advise_shopper(event_data):
		GameState.leave_over_price(event_data)
		_say("emote_sad")
		phase = Phase.EXITING
		return
	var brand := str(event_data["item_id"]).split("-", true, 1)[1]
	item_sprite.texture = PixelArt.get_item_texture(brand)
	shelf_pos = shelf_of.call(event_data, str(event_data["item_id"]))
	_say("emote_heart")
	SoundFx.play_consult_chime()
	phase = Phase.TO_SHELF


func _walk_to(goal: Vector2, step: float) -> bool:
	if goal != path_goal:
		path_goal = goal
		path = find_path.call(position, goal)
	if path.is_empty():
		return true
	if _move_toward(path[0], step):
		path.remove_at(0)
	return path.is_empty()


func _move_toward(target: Vector2, step: float) -> bool:
	var diff := target - position
	var dist := diff.length()
	if dist <= step + 1.5:
		position = target
		return true
	var v := diff / dist
	position += v * step
	if absf(v.x) > absf(v.y):
		facing = "right" if v.x > 0.0 else "left"
	else:
		facing = "down" if v.y > 0.0 else "up"
	sprite.play("walk_" + facing)
	return false
