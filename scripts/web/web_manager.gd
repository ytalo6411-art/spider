class_name WebManager
extends Node2D
## Progressive 2D silk: draglines, safety, corner retreats, capture strands.

var strands: Array = []
var nest_built: float = 0.0
var nest_corner: int = 0
const MAX_STRANDS := 48


func _ready() -> void:
	z_index = 5


func _process(_delta: float) -> void:
	var mouse := DesktopManager.mouse_world()
	var spd := DesktopManager.mouse_speed()
	if spd < 8.0:
		return
	for s in strands:
		if s is WebSegment and not s.broken and s.distance_to_point(mouse) < 14.0:
			s.tug(mouse, clampf(spd / 400.0, 0.05, 1.2))
			AudioManager.play_throttled("web_twang", 0.4)


func should_build() -> bool:
	return nest_built < 1.0 or live_count() < 6


func build_step(from: Vector2, corner: int) -> void:
	nest_corner = corner
	var b := DesktopManager.world_bounds()
	var c := _corner_pos(corner, b)
	nest_built = clampf(nest_built + 0.12, 0.0, 1.0)
	var kind := "corner"
	var target := c
	var roll := randf()
	if roll < 0.25:
		kind = "safety"
		target = from + Vector2(randf_range(-40, 40), randf_range(-40, 40))
	elif roll < 0.4:
		kind = "vertical"
		target = Vector2(from.x, c.y)
	elif roll < 0.55:
		kind = "capture"
		target = c + Vector2(randf_range(-50, 50), randf_range(-50, 50))
	elif roll < 0.7:
		kind = "travel"
		target = from + Vector2(randf_range(-80, 80), randf_range(-30, 30))
	else:
		var ang := randf() * TAU
		target = c + Vector2(cos(ang) * randf_range(18, 70), sin(ang) * randf_range(18, 70))
	target = _clamp_to_bounds(target, b)
	add_strand(from, target, kind, 1.05 if kind == "capture" else 1.2)


func add_dragline(from: Vector2, to: Vector2) -> void:
	add_strand(from, to, "drag", 0.9)


func add_strand(from: Vector2, to: Vector2, kind: String, thick: float) -> WebSegment:
	_cull_if_needed()
	var s := WebSegment.new()
	add_child(s)
	s.configure(from, to, kind, thick)
	strands.append(s)
	return s


func try_snare(insect: Node2D) -> bool:
	for s in strands:
		if s is WebSegment and not s.broken and s.kind in ["capture", "corner"]:
			if s.distance_to_point(insect.global_position) < 10.0 + s.thickness * 4.0:
				if randf() < 0.55:
					return true
	return false


func notify_break(_seg: WebSegment) -> void:
	if GameManager.spider and GameManager.spider.personality:
		GameManager.spider.personality.web_repairs += 1
	if GameManager.spider and GameManager.spider.ai:
		GameManager.spider.ai.notify_web_break()


func live_count() -> int:
	var n := 0
	for s in strands:
		if s is WebSegment and not s.broken:
			n += 1
	return n


func _live_count() -> int:
	return live_count()


func _cull_if_needed() -> void:
	if strands.size() < MAX_STRANDS:
		return
	for s in strands:
		if s is WebSegment and (s.broken or s.kind == "drag"):
			strands.erase(s)
			s.queue_free()
			return
	var oldest: WebSegment = strands[0]
	strands.erase(oldest)
	oldest.queue_free()


func _corner_pos(i: int, b: Rect2) -> Vector2:
	var m := 50.0
	match i % 4:
		0:
			return Vector2(b.position.x + m, b.position.y + m)
		1:
			return Vector2(b.end.x - m, b.position.y + m)
		2:
			return Vector2(b.end.x - m, b.end.y - m)
		_:
			return Vector2(b.position.x + m, b.end.y - m)


func _clamp_to_bounds(p: Vector2, b: Rect2) -> Vector2:
	p.x = clampf(p.x, b.position.x + 8, b.end.x - 8)
	p.y = clampf(p.y, b.position.y + 8, b.end.y - 8)
	return p


func to_save() -> Array:
	var arr: Array = []
	for s in strands:
		if s is WebSegment and not s.broken:
			arr.append(s.to_save())
	return arr


func from_save(arr: Array) -> void:
	for d in arr:
		if d is Dictionary:
			var aa: Array = d.get("a", [0, 0])
			var bb: Array = d.get("b", [0, 0])
			add_strand(Vector2(aa[0], aa[1]), Vector2(bb[0], bb[1]), str(d.get("kind", "drag")), float(d.get("thickness", 1.1)))


func passthrough_extras(mouse_screen: Vector2) -> PackedVector2Array:
	var extra := PackedVector2Array()
	for s in strands:
		if s is WebSegment and not s.broken:
			if mouse_screen.distance_to(s.a) < 40.0 or mouse_screen.distance_to(s.b) < 40.0:
				extra.append(s.a)
				extra.append(s.b)
	return extra
