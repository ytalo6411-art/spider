class_name SpiderIK
extends RefCounted
## Constrained 2-bone IK. Knee always bends away from the body. No stretching.


static func solve2(origin: Vector2, target: Vector2, l1: float, l2: float, body_center: Vector2) -> PackedVector2Array:
	var pts := PackedVector2Array()
	pts.resize(3)
	var to := target - origin
	var d := to.length()
	if d < 0.001:
		to = Vector2(1, 0)
		d = 0.001
	var min_d := abs(l1 - l2) + 1.5
	var max_d := l1 + l2 - 1.2
	if d > max_d:
		to = to * (max_d / d)
		d = max_d
	elif d < min_d:
		to = to * (min_d / d)
		d = min_d
	var foot := origin + to
	var foot_ang := to.angle()
	var cos_a := clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0)
	var offset := acos(cos_a)
	var hip_a := foot_ang - offset
	var hip_b := foot_ang + offset
	var knee_a := origin + Vector2.from_angle(hip_a) * l1
	var knee_b := origin + Vector2.from_angle(hip_b) * l1
	var knee := knee_a
	if knee_b.distance_squared_to(body_center) > knee_a.distance_squared_to(body_center):
		knee = knee_b
	pts[0] = origin
	pts[1] = knee
	pts[2] = foot
	return pts


static func clamp_hip(origin: Vector2, knee: Vector2, l1: float, body_heading: float, side: float, hip_min: float, hip_max: float) -> Vector2:
	var rel := wrapf((knee - origin).angle() - body_heading, -PI, PI)
	if side < 0.0:
		rel = clampf(rel, -hip_max, -hip_min)
	else:
		rel = clampf(rel, hip_min, hip_max)
	return origin + Vector2.from_angle(body_heading + rel) * l1


static func apply_chain(bones: Array, pts: PackedVector2Array) -> void:
	var n: int = mini(bones.size(), pts.size() - 1)
	for i in n:
		var bone: Node2D = bones[i]
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		bone.global_position = a
		var dir := b - a
		if dir.length_squared() > 0.00001:
			bone.rotation = dir.angle()


static func verlet_step(pts: PackedVector2Array, vel: PackedVector2Array, lengths: PackedFloat32Array, origin: Vector2, gravity: Vector2, delta: float, damping: float = 0.86) -> void:
	var n := pts.size()
	if vel.size() != n:
		vel.resize(n)
	for i in range(1, n):
		vel[i] = (vel[i] + gravity * delta) * damping
		pts[i] = pts[i] + vel[i] * delta
	pts[0] = origin
	vel[0] = Vector2.ZERO
	for _k in 5:
		pts[0] = origin
		for i in lengths.size():
			if i + 1 >= n:
				break
			var d := pts[i + 1] - pts[i]
			var L := d.length()
			if L < 0.0001:
				continue
			var diff := (L - lengths[i]) / L
			if i == 0:
				pts[i + 1] = pts[i + 1] - d * diff
			else:
				pts[i] = pts[i] + d * 0.5 * diff
				pts[i + 1] = pts[i + 1] - d * 0.5 * diff
