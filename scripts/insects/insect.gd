class_name Insect
extends Node2D
## Photoreal PNG visitor. Capture is a wrap sequence, not a vanish.

enum Phase { FLY, LAND, TRAPPED, CAPTURED, EATEN }

var spec: Dictionary = {}
var phase: Phase = Phase.FLY
var velocity: Vector2 = Vector2.ZERO
var wing_t: float = 0.0
var life: float = 0.0
var max_life: float = 90.0
var land_timer: float = 0.0
var _sprite: Sprite2D
var _wrap: Sprite2D
var _bounds: Rect2
var _captor: Node2D
var _eat_t: float = 0.0
var _base_scale: float = 0.04


func setup(p_spec: Dictionary, spawn: Vector2) -> void:
	spec = p_spec
	global_position = spawn
	max_life = randf_range(50.0, 110.0)
	_bounds = DesktopManager.world_bounds()
	_build()
	var spd := float(spec.get("speed", 50.0))
	velocity = Vector2(randf_range(-1, 1), randf_range(-1, 1)).normalized() * spd
	GameManager.mark_insect_seen(str(spec.get("id", "")))
	z_index = 12


func species_id() -> String:
	return str(spec.get("id", "unknown"))


func nutrition_value() -> float:
	return float(spec.get("nutrition", 10.0))


func diet_tint() -> Color:
	var c = spec.get("color", [0.4, 0.3, 0.2])
	if c is Array and c.size() >= 3:
		return Color(0.85 + float(c[0]) * 0.2, 0.85 + float(c[1]) * 0.15, 0.8 + float(c[2]) * 0.1)
	return Color(1, 0.95, 0.9)


func _build() -> void:
	var path := str(spec.get("sprite", "res://assets/sprites/insect_vineta.png"))
	_sprite = Sprite2D.new()
	_sprite.texture = load(path)
	_sprite.centered = true
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var L := float(spec.get("body_length", 8.0))
	_base_scale = clampf(L / 180.0, 0.028, 0.07)
	_sprite.scale = Vector2(_base_scale, _base_scale)
	add_child(_sprite)
	if spec.has("glow"):
		var g = spec["glow"]
		_sprite.modulate = Color(0.7 + g[0] * 0.3, 0.85 + g[1] * 0.15, 0.5, 1)


func _process(delta: float) -> void:
	life += delta
	wing_t += delta * float(spec.get("flutter", 12.0))
	_sprite.rotation = sin(wing_t * 3.0) * 0.08
	match phase:
		Phase.FLY:
			_tick_fly(delta)
		Phase.LAND:
			_tick_land(delta)
		Phase.TRAPPED:
			global_position += Vector2(sin(life * 18.0), cos(life * 14.0)) * delta * 8.0
			if randf() < 0.08 * delta:
				phase = Phase.FLY
			GameManager.alert_spider_prey(self)
		Phase.CAPTURED:
			if _captor and is_instance_valid(_captor):
				global_position = global_position.lerp(_captor.global_position + Vector2(0, -10), min(delta * 6.0, 1.0))
			if _wrap == null:
				_wrap = Sprite2D.new()
				_wrap.texture = load("res://assets/sprites/shadow.png")
				_wrap.modulate = Color(0.92, 0.9, 0.82, 0.55)
				_wrap.scale = Vector2(0.35, 0.35)
				add_child(_wrap)
			_wrap.rotate(delta * 2.0)
		Phase.EATEN:
			_eat_t += delta
			scale = Vector2.ONE * clampf(1.0 - _eat_t / 3.5, 0.05, 1.0)
			if _eat_t > 3.6:
				queue_free()
	if life > max_life and phase == Phase.FLY:
		queue_free()


func _tick_fly(delta: float) -> void:
	_bounds = DesktopManager.world_bounds()
	var spd := float(spec.get("speed", 50.0))
	var n := Vector2(sin(life * 1.3 + global_position.y * 0.02), cos(life * 1.1 + global_position.x * 0.02))
	velocity = velocity.lerp(n.normalized() * spd, min(delta * 1.6, 1.0))
	if randf() < 0.015:
		velocity = Vector2(randf_range(-1, 1), randf_range(-1, 1)).normalized() * spd
	global_position += velocity * delta
	if global_position.x < _bounds.position.x:
		velocity.x = abs(velocity.x)
	if global_position.x > _bounds.end.x:
		velocity.x = -abs(velocity.x)
	if global_position.y < _bounds.position.y:
		velocity.y = abs(velocity.y)
	if global_position.y > _bounds.end.y:
		velocity.y = -abs(velocity.y)
	if velocity.length() > 1.0:
		rotation = velocity.angle()
	if randf() < float(spec.get("land_chance", 0.2)) * delta * 0.15:
		phase = Phase.LAND
		land_timer = randf_range(1.5, 4.0)
	var wm = GameManager.web_manager
	if wm and wm.has_method("try_snare"):
		if wm.try_snare(self):
			phase = Phase.TRAPPED
			velocity = Vector2.ZERO


func _tick_land(delta: float) -> void:
	velocity = velocity.lerp(Vector2.ZERO, min(delta * 5.0, 1.0))
	land_timer -= delta
	if land_timer <= 0.0:
		phase = Phase.FLY


func begin_captured(captor: Node2D) -> void:
	phase = Phase.CAPTURED
	_captor = captor
	velocity = Vector2.ZERO
	AudioManager.play("silk_rub")


func finish_eaten() -> void:
	phase = Phase.EATEN
	_eat_t = 0.0
	_captor = null
