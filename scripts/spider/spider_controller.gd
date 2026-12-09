class_name SpiderController
extends Node2D
## Illustrated 2D jumping spider: one body sheet + eight constrained IK legs.

# Same rig as preview/assets/spider/anatomy.json — do not drift.
const LEG_YAW := [-0.48, -1.18, -2.05, -2.58, 0.48, 1.18, 2.05, 2.58]
const LEG_SIDE := [-1.0, -1.0, -1.0, -1.0, 1.0, 1.0, 1.0, 1.0]
const LEG_GROUP_A := [true, false, true, false, false, true, false, true]
const ATTACH := [
	Vector2(16, -14),
	Vector2(5, -19),
	Vector2(-8, -17),
	Vector2(-17, -12),
	Vector2(16, 14),
	Vector2(5, 19),
	Vector2(-8, 17),
	Vector2(-17, 12),
]
const FEMUR := 30.0
const TIBIA := 24.0
const TARSUS := 14.0

var model: SpiderModel
var movement: SpiderMovement
var ai: SpiderAI
var personality: SpiderPersonality
var molt: SpiderMolt
var webs: Node
var legs: Array = []
var nest_corner: int = 0
var dragged: bool = false
var hop: float = 0.0
var hanging: bool = false
var hang_anchor: Vector2 = Vector2.ZERO
var silk_drag: Line2D
var nutrition: float = 0.0
var nutrition_total: float = 0.0
var level: int = 1
var diet_tint: Color = Color(1, 1, 1)
var eating_prey: Node = null
var display_name: String = "Umbra"
var visible_to_user: bool = true
var _last_ground: Vector2 = Vector2.ZERO
var _scale: float = 1.0


func _ready() -> void:
	model = SpiderModel.new()
	model.name = "Model"
	add_child(model)
	movement = SpiderMovement.new()
	movement.name = "Movement"
	add_child(movement)
	ai = SpiderAI.new()
	ai.name = "AI"
	add_child(ai)
	personality = SpiderPersonality.new()
	personality.name = "Personality"
	add_child(personality)
	molt = SpiderMolt.new()
	molt.name = "Molt"
	add_child(molt)
	var legs_root := Node2D.new()
	legs_root.name = "Legs"
	legs_root.z_index = -1
	add_child(legs_root)
	for i in 8:
		var leg := SpiderLeg.new()
		leg.name = "Leg%d" % i
		legs_root.add_child(leg)
		leg.setup(i, LEG_YAW[i], ATTACH[i], LEG_SIDE[i], LEG_GROUP_A[i], FEMUR, TIBIA, TARSUS)
		leg.foot = leg.home_world()
		legs.append(leg)
	movement.setup(self, legs)
	ai.setup(self)
	molt.setup(self)
	_make_silk_drag()
	_apply_scale()
	_last_ground = global_position
	z_as_relative = false
	z_index = 20


func _make_silk_drag() -> void:
	silk_drag = Line2D.new()
	silk_drag.name = "Dragline"
	silk_drag.width = 1.2
	silk_drag.default_color = Color(0.92, 0.9, 0.82, 0.45)
	silk_drag.antialiased = true
	silk_drag.visible = false
	silk_drag.z_index = -2
	add_child(silk_drag)
	silk_drag.top_level = true


func configure_from_save(data: Dictionary) -> void:
	display_name = str(data.get("name", "Umbra"))
	level = int(data.get("level", 1))
	nutrition = float(data.get("nutrition", 0.0))
	nutrition_total = float(data.get("nutrition_total", 0.0))
	if data.has("hunger") and ai:
		ai.hunger = float(data["hunger"])
		ai.energy = float(data.get("energy", 0.8))
	nest_corner = int(data.get("nest_corner", 0))
	var pos = data.get("position", null)
	if pos is Array and pos.size() >= 2:
		global_position = Vector2(float(pos[0]), float(pos[1]))
	var dt = data.get("diet_tint", [1, 1, 1])
	if dt is Array and dt.size() >= 3:
		diet_tint = Color(dt[0], dt[1], dt[2])
		if model:
			model.apply_diet_tint(diet_tint)
	_scale = min(1.0 + 0.045 * float(level - 1), 2.4)
	_apply_scale()
	if data.has("personality") and personality:
		personality.from_dict(data["personality"])


func to_save() -> Dictionary:
	return {
		"name": display_name,
		"level": level,
		"nutrition": nutrition,
		"nutrition_total": nutrition_total,
		"hunger": ai.hunger if ai else 0.4,
		"energy": ai.energy if ai else 0.8,
		"nest_corner": nest_corner,
		"position": [global_position.x, global_position.y],
		"heading": movement.heading if movement else 0.0,
		"diet_tint": [diet_tint.r, diet_tint.g, diet_tint.b],
		"personality": personality.to_dict() if personality else {},
		"species": "Umbra minuta",
	}


func _apply_scale() -> void:
	scale = Vector2.ONE * _scale


func molt_threshold() -> float:
	return 36.0 * pow(1.32, float(level - 1))


func needs_molt() -> bool:
	return nutrition >= molt_threshold() and (ai == null or ai.state != SpiderAI.State.MOLT)


func finish_molt() -> void:
	nutrition = 0.0
	level += 1
	_scale = min(1.0 + 0.045 * float(level - 1), 2.4)
	_apply_scale()
	GameManager.record_exoskeleton(level - 1, diet_tint)
	if model:
		model.set_fresh_molt(1.0)


func begin_eat(prey: Node) -> void:
	eating_prey = prey
	if prey and prey.has_method("begin_captured"):
		prey.begin_captured(self)
	AudioManager.play("eat_soft")


func finish_eat() -> void:
	if eating_prey and is_instance_valid(eating_prey):
		var nut := 10.0
		var tint_add := Color(1, 1, 1)
		if eating_prey.has_method("nutrition_value"):
			nut = eating_prey.nutrition_value()
		if eating_prey.has_method("diet_tint"):
			tint_add = eating_prey.diet_tint()
		nutrition += nut
		nutrition_total += nut
		diet_tint = diet_tint.lerp(tint_add, 0.08)
		if model:
			model.apply_diet_tint(diet_tint)
		if personality:
			personality.capture_count += 1
		GameManager.record_capture(eating_prey)
		GameManager.take_photo("hunt")
		if eating_prey.has_method("finish_eaten"):
			eating_prey.finish_eaten()
		else:
			eating_prey.queue_free()
	eating_prey = null


func silk_jump_line() -> void:
	if webs and webs.has_method("add_dragline"):
		webs.add_dragline(_last_ground, global_position)
	_last_ground = global_position


func tick_hang(delta: float) -> void:
	hanging = true
	var to := hang_anchor - global_position
	global_position += to * delta * 1.4
	global_position.y += 18.0 * delta
	_draw_silk(hang_anchor, global_position)
	for leg in legs:
		if not leg.dangling:
			leg.set_dangling(true)
		leg.update_leg(delta, Vector2.ZERO, 0.2)


func _physics_process(delta: float) -> void:
	if not visible_to_user:
		return
	if movement:
		movement.set_bounds(DesktopManager.world_bounds())
	var mouse := DesktopManager.mouse_world()
	var mdist := global_position.distance_to(mouse)
	var mspeed := DesktopManager.mouse_speed()
	if personality:
		personality.note_time(delta, GameManager.is_night(), mdist < 110.0)
	if dragged:
		_tick_drag(delta)
		return
	if mspeed > 880.0 and mdist < 130.0 * _scale:
		if ai:
			ai.notify_startle(mouse)
	elif mdist < 80.0 * _scale and mspeed < 55.0 and ai and ai.state == SpiderAI.State.IDLE:
		ai.look_target = mouse
		ai.set_state(SpiderAI.State.LOOK)
		personality.look_count += 1
	if ai:
		ai.tick(delta)
	if movement and ai and ai.state != SpiderAI.State.HANG:
		movement.tick(delta)
	if ai == null or ai.state != SpiderAI.State.POUNCE:
		hop = 0.0
	if model:
		var looking := ai and ai.state == SpiderAI.State.LOOK
		var grooming := ai and ai.state == SpiderAI.State.GROOM
		var eating := ai and ai.state == SpiderAI.State.EAT
		var startled := ai and ai.state == SpiderAI.State.STARTLED
		model.set_hop(hop)
		model.animate_idle(delta, looking, grooming, eating, startled)
	if not hanging:
		_last_ground = global_position


func _tick_drag(delta: float) -> void:
	global_position = DesktopManager.mouse_world()
	for leg in legs:
		if not leg.dangling:
			leg.set_dangling(true)
		leg.update_leg(delta, Vector2.ZERO, 0.0)
	_draw_silk(_last_ground, global_position)
	if model:
		model.animate_idle(delta, false, false, false, true)


func start_drag() -> void:
	dragged = true
	hanging = false
	if ai:
		ai.notify_dragged(true)
	for leg in legs:
		leg.set_dangling(true)
	silk_drag.visible = true


func end_drag() -> void:
	dragged = false
	if ai:
		ai.notify_dragged(false)
	for leg in legs:
		leg.set_dangling(false)
		leg.foot = leg.home_world()
	silk_drag.visible = false
	var b := DesktopManager.world_bounds()
	if global_position.y > b.end.y - 24.0:
		hanging = true
		hang_anchor = Vector2(global_position.x, b.end.y - 8.0)
		if ai:
			ai.set_state(SpiderAI.State.HANG)
	else:
		hanging = false


func _draw_silk(a: Vector2, b: Vector2) -> void:
	if silk_drag == null:
		return
	silk_drag.visible = true
	silk_drag.points = PackedVector2Array([a, b])


func contains_screen_point(pt: Vector2, pad: float = 28.0) -> bool:
	return pt.distance_to(global_position) < (52.0 * _scale + pad)


func passthrough_polygon() -> PackedVector2Array:
	var c := global_position
	var r := 58.0 * _scale
	var pts := PackedVector2Array()
	for i in 10:
		var a := float(i) / 10.0 * TAU
		pts.append(c + Vector2(cos(a) * r * 1.2, sin(a) * r * 0.95))
	return pts


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed and contains_screen_point(mb.position):
				start_drag()
				get_viewport().set_input_as_handled()
			elif not mb.pressed and dragged:
				end_drag()
				get_viewport().set_input_as_handled()
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed and contains_screen_point(mb.position):
			GameManager.open_context_menu()
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and dragged:
		get_viewport().set_input_as_handled()
