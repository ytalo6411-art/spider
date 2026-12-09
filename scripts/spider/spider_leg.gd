class_name SpiderLeg
extends Node2D
## One illustrated 2D leg: hip socket, femur, knee, tibia, tarsus. Constrained IK.

var leg_index: int = 0
var yaw: float = 0.0
var side: float = 1.0
var femur_len: float = 30.0
var tibia_len: float = 24.0
var tarsus_len: float = 14.0
var bones: Array = []
var sprites: Array = []
var foot: Vector2 = Vector2.ZERO
var stepping: bool = false
var dangling: bool = false
var step_from: Vector2 = Vector2.ZERO
var step_to: Vector2 = Vector2.ZERO
var step_t: float = 1.0
var step_dur: float = 0.18
var step_lift: float = 6.0
var idle_phase: float = 0.0
var attach_local: Vector2 = Vector2.ZERO
var reach: float = 50.0
var group_a: bool = true
var vel_pts: PackedVector2Array = PackedVector2Array()
var ik_pts: PackedVector2Array = PackedVector2Array()
var hip_min: float = 0.22
var hip_max: float = 2.82
var body_radius: float = 22.0

@onready var _body: Node2D = get_parent().get_parent()

const TEX := [
	"res://assets/sprites/leg_upper.png",
	"res://assets/sprites/leg_mid.png",
	"res://assets/sprites/leg_tip.png",
]


func setup(p_index: int, p_yaw: float, p_attach: Vector2, p_side: float, p_group_a: bool, l1: float, l2: float, l3: float) -> void:
	leg_index = p_index
	yaw = p_yaw
	side = p_side
	attach_local = p_attach
	group_a = p_group_a
	femur_len = l1
	tibia_len = l2
	tarsus_len = l3
	reach = (l1 + l2 + l3) * 0.86
	idle_phase = float(p_index) * 0.7
	_build()
	ik_pts.resize(3)
	vel_pts.resize(3)


func _build() -> void:
	var lens := [femur_len, tibia_len, tarsus_len]
	for i in 3:
		var bone := Node2D.new()
		bone.name = "Seg%d" % i
		add_child(bone)
		bones.append(bone)
		var spr := Sprite2D.new()
		spr.texture = load(TEX[i])
		spr.centered = true
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		var tw := float(spr.texture.get_width())
		var sc := lens[i] / max(tw, 1.0)
		spr.scale = Vector2(sc, sc)  # uniform — never squash
		spr.position = Vector2(lens[i] * 0.5, 0)
		if side < 0.0:
			spr.flip_v = true
		bone.add_child(spr)
		sprites.append(spr)


func attach_world() -> Vector2:
	if _body == null:
		return global_position
	return _body.to_global(attach_local)


func home_world(predict: Vector2 = Vector2.ZERO) -> Vector2:
	if _body == null:
		return foot
	var spread := Vector2.from_angle(yaw) * reach
	var p := _body.to_global(attach_local + spread) + predict
	return _keep_outside_body(p)


func begin_step(to: Vector2, duration: float, lift: float = 6.0) -> void:
	if dangling:
		return
	stepping = true
	step_from = foot
	step_to = _keep_outside_body(to)
	step_t = 0.0
	step_dur = max(duration, 0.08)
	step_lift = lift


func set_dangling(on: bool) -> void:
	dangling = on
	stepping = false
	if on:
		var origin := attach_world()
		ik_pts = PackedVector2Array([origin, origin + Vector2(0, femur_len), origin + Vector2(0, femur_len + tibia_len + tarsus_len)])
		vel_pts = PackedVector2Array([Vector2.ZERO, Vector2(side * 20.0, 40.0), Vector2(side * 10.0, 80.0)])


func _keep_outside_body(p: Vector2) -> Vector2:
	if _body == null:
		return p
	var c := _body.global_position
	var d := p - c
	var rad := body_radius * (_body.scale.x if _body else 1.0)
	if d.length() < rad:
		if d.length() < 0.01:
			d = Vector2.from_angle((_body.rotation if _body else 0.0) + yaw)
		return c + d.normalized() * rad
	return p


func _lower_len() -> float:
	return tibia_len + tarsus_len


func update_leg(delta: float, _body_vel: Vector2, crouch: float) -> void:
	var origin := attach_world()
	var sc := _body.scale.x if _body else 1.0
	var l1 := femur_len * sc
	var l2 := _lower_len() * sc
	var heading := _body.rotation if _body else 0.0
	var center := _body.global_position if _body else origin

	if dangling:
		var lens := PackedFloat32Array([l1, l2])
		SpiderIK.verlet_step(ik_pts, vel_pts, lens, origin, Vector2(0, 380), delta, 0.9)
		ik_pts[1] = SpiderIK.clamp_hip(origin, ik_pts[1], l1, heading, side, hip_min, hip_max)
		var low := ik_pts[2] - ik_pts[1]
		if low.length() > 0.001:
			ik_pts[2] = ik_pts[1] + low.normalized() * l2
		foot = ik_pts[2]
		_apply_visual(origin, ik_pts[1], ik_pts[2], sc)
		return

	if stepping:
		step_t += delta / step_dur
		var t := clampf(step_t, 0.0, 1.0)
		var s := t * t * (3.0 - 2.0 * t)
		var mid := step_from.lerp(step_to, s)
		var inward := origin - mid
		if inward.length_squared() > 0.01:
			mid += inward.normalized() * sin(t * PI) * step_lift
		foot = _keep_outside_body(mid)
		if t >= 1.0:
			stepping = false
			foot = step_to
			if AudioManager:
				AudioManager.footstep()
	else:
		idle_phase += delta * (1.2 + crouch * 0.4)
		var home := home_world()
		foot = foot.lerp(home, min(delta * 3.5, 1.0) * 0.35)
		var tang := Vector2.from_angle(heading + yaw + PI * 0.5)
		foot += tang * sin(idle_phase * 1.4 + float(leg_index)) * 0.35

	foot = _keep_outside_body(foot)
	ik_pts = SpiderIK.solve2(origin, foot, l1, l2, center)
	ik_pts[1] = SpiderIK.clamp_hip(origin, ik_pts[1], l1, heading, side, hip_min, hip_max)
	var low2 := foot - ik_pts[1]
	if low2.length() > 0.001:
		ik_pts[2] = ik_pts[1] + low2.normalized() * minf(low2.length(), l2)
	else:
		ik_pts[2] = ik_pts[1] + Vector2.from_angle(heading + yaw) * l2
	foot = ik_pts[2]
	_apply_visual(origin, ik_pts[1], ik_pts[2], sc)


func _apply_visual(origin: Vector2, knee: Vector2, tip: Vector2, sc: float) -> void:
	# femur origin -> knee
	# tibia knee -> (1 - tarsus/lower) along lower
	# tarsus rest -> tip
	var lower := tip - knee
	var ll := lower.length()
	if ll < 0.001:
		lower = Vector2(1, 0)
		ll = 1.0
	var nd := lower / ll
	var tibia_w := tibia_len * sc
	var mid := knee + nd * tibia_w
	if bones.size() >= 3:
		_place(bones[0], origin, knee)
		_place(bones[1], knee, mid)
		_place(bones[2], mid, tip)


func _place(bone: Node2D, a: Vector2, b: Vector2) -> void:
	bone.global_position = a
	var dir := b - a
	if dir.length_squared() > 0.00001:
		bone.global_rotation = dir.angle()


func needs_step(threshold: float, predict: Vector2) -> bool:
	if stepping or dangling:
		return false
	return foot.distance_to(home_world(predict)) > threshold
