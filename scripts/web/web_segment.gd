class_name WebSegment
extends Node2D
## A single 2D silk strand with elasticity and rupture.

var a: Vector2 = Vector2.ZERO
var b: Vector2 = Vector2.ZERO
var thickness: float = 1.15
var broken: bool = false
var kind: String = "drag"
var pull: Vector2 = Vector2.ZERO
var rest_length: float = 1.0
var max_stretch: float = 48.0
var _line: Line2D


func _ready() -> void:
	_line = Line2D.new()
	_line.antialiased = true
	_line.joint_mode = Line2D.LINE_JOINT_ROUND
	_line.begin_cap_mode = Line2D.LINE_CAP_ROUND
	_line.end_cap_mode = Line2D.LINE_CAP_ROUND
	add_child(_line)
	z_index = 5


func configure(p_a: Vector2, p_b: Vector2, p_kind: String, p_thick: float = 1.1) -> void:
	a = p_a
	b = p_b
	kind = p_kind
	thickness = p_thick
	rest_length = a.distance_to(b)
	max_stretch = rest_length * 1.65 + 18.0
	match kind:
		"capture":
			_line.default_color = Color(0.93, 0.91, 0.84, 0.55)
		"corner":
			_line.default_color = Color(0.9, 0.88, 0.8, 0.6)
		"vertical":
			_line.default_color = Color(0.88, 0.86, 0.78, 0.42)
		_:
			_line.default_color = Color(0.91, 0.89, 0.81, 0.38)
	_line.width = thickness
	_rebuild()


func _process(delta: float) -> void:
	if broken:
		visible = false
		return
	pull = pull.lerp(Vector2.ZERO, min(delta * 6.0, 1.0))
	_rebuild()


func tug(world_point: Vector2, strength: float) -> void:
	if broken:
		return
	var closest := _closest(world_point)
	pull = (world_point - closest) * strength
	if pull.length() > max_stretch * 0.55:
		break_strand()


func break_strand() -> void:
	if broken:
		return
	broken = true
	visible = false
	AudioManager.play("web_break")
	GameManager.notify_web_break(self)


func distance_to_point(p: Vector2) -> float:
	return p.distance_to(_closest(p))


func _closest(p: Vector2) -> Vector2:
	var ab := b - a
	var l2 := ab.length_squared()
	if l2 < 0.0001:
		return a
	var t := clampf((p - a).dot(ab) / l2, 0.0, 1.0)
	return a + ab * t


func _rebuild() -> void:
	if _line == null:
		return
	var mid := (a + b) * 0.5 + pull * 0.45
	_line.points = PackedVector2Array([a, mid, b])
	_line.global_position = Vector2.ZERO


func to_save() -> Dictionary:
	return {
		"a": [a.x, a.y],
		"b": [b.x, b.y],
		"kind": kind,
		"thickness": thickness,
		"broken": broken,
	}
