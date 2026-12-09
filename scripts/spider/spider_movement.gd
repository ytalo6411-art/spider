class_name SpiderMovement
extends Node
## Alternating-tetrapod gait for the illustrated 2D spider.

enum Gait { IDLE, WALK, RUN, STALK, CLIMB }

var gait: Gait = Gait.IDLE
var heading: float = 0.0
var desired_heading: float = 0.0
var velocity: Vector2 = Vector2.ZERO
var crouch: float = 0.0
var gait_phase: float = 0.0

const WALK_SPEED := 78.0
const RUN_SPEED := 165.0
const STALK_SPEED := 28.0
const CLIMB_SPEED := 46.0
const TURN_RATE := 4.8

var _legs: Array = []
var _root: Node2D
var _bounds: Rect2 = Rect2(40, 40, 1200, 640)


func setup(root: Node2D, legs: Array) -> void:
	_root = root
	_legs = legs


func set_bounds(r: Rect2) -> void:
	_bounds = r.grow(-36)


func set_gait(g: Gait) -> void:
	gait = g


func max_speed() -> float:
	match gait:
		Gait.RUN:
			return RUN_SPEED
		Gait.STALK:
			return STALK_SPEED
		Gait.CLIMB:
			return CLIMB_SPEED
		Gait.WALK:
			return WALK_SPEED
		_:
			return 0.0


func steer_towards(world_point: Vector2, delta: float, speed_scale: float = 1.0) -> void:
	if _root == null:
		return
	var to := world_point - _root.global_position
	if to.length() < 1.0:
		velocity = velocity.lerp(Vector2.ZERO, min(delta * 6.0, 1.0))
		return
	desired_heading = to.angle()
	var spd := max_speed() * speed_scale
	var dir := Vector2.from_angle(heading)
	velocity = velocity.lerp(dir * spd, min(delta * 3.4, 1.0))


func stop(delta: float) -> void:
	velocity = velocity.lerp(Vector2.ZERO, min(delta * 5.0, 1.0))
	if velocity.length() < 3.0:
		velocity = Vector2.ZERO
		gait = Gait.IDLE


func face_towards(world_point: Vector2) -> void:
	if _root == null:
		return
	desired_heading = (world_point - _root.global_position).angle()


func jump_impulse(dir: Vector2, force: float) -> void:
	var d := dir
	if d.length() < 0.001:
		d = Vector2.from_angle(heading)
	velocity = d.normalized() * force


func tick(delta: float) -> void:
	if _root == null:
		return
	var dh := wrapf(desired_heading - heading, -PI, PI)
	heading += clampf(dh, -TURN_RATE * delta, TURN_RATE * delta)
	_root.rotation = heading
	var pos := _root.global_position + velocity * delta
	pos.x = clampf(pos.x, _bounds.position.x, _bounds.end.x)
	pos.y = clampf(pos.y, _bounds.position.y, _bounds.end.y)
	_root.global_position = pos
	var speed := velocity.length()
	var lift := 5.5
	if gait == Gait.STALK:
		lift = 4.0
		crouch = lerp(crouch, 0.55, delta * 4.0)
	elif gait == Gait.RUN:
		lift = 7.0
		crouch = lerp(crouch, 0.08, delta * 4.0)
	else:
		crouch = lerp(crouch, 0.12 if speed < 8.0 else 0.22, delta * 3.0)
	_update_gait(delta, speed, lift)


func _update_gait(delta: float, speed: float, lift: float) -> void:
	var predict := velocity * 0.11
	if speed < 5.5:
		gait_phase = 0.0
		for leg in _legs:
			leg.update_leg(delta, velocity, crouch)
		return
	var step_time := clampf(0.24 - speed * 0.00055, 0.08, 0.26)
	gait_phase = fmod(gait_phase + delta / (step_time * 2.0), 1.0)
	var a_window := gait_phase < 0.5
	for leg in _legs:
		var in_window: bool = (leg.group_a and a_window) or ((not leg.group_a) and (not a_window))
		var thresh := 6.0 + speed * 0.035
		if in_window and not leg.stepping and leg.needs_step(thresh, predict):
			leg.begin_step(leg.home_world(predict), step_time, lift)
		leg.update_leg(delta, velocity, crouch)


func screen_edge_normal(margin: float = 48.0) -> Vector2:
	if _root == null:
		return Vector2.ZERO
	var p := _root.global_position
	var n := Vector2.ZERO
	if p.x < _bounds.position.x + margin:
		n.x += 1.0
	if p.x > _bounds.end.x - margin:
		n.x -= 1.0
	if p.y < _bounds.position.y + margin:
		n.y += 1.0
	if p.y > _bounds.end.y - margin:
		n.y -= 1.0
	return n


func random_point_in_bounds() -> Vector2:
	return Vector2(
		randf_range(_bounds.position.x + 30, _bounds.end.x - 30),
		randf_range(_bounds.position.y + 30, _bounds.end.y - 30)
	)


func corner_point(index: int) -> Vector2:
	var m := 58.0
	match index % 4:
		0:
			return Vector2(_bounds.position.x + m, _bounds.position.y + m)
		1:
			return Vector2(_bounds.end.x - m, _bounds.position.y + m)
		2:
			return Vector2(_bounds.end.x - m, _bounds.end.y - m)
		_:
			return Vector2(_bounds.position.x + m, _bounds.end.y - m)
