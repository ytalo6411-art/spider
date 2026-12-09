class_name SpiderMolt
extends Node
## Full molt sequence in 2D: nest, freeze, split, emerge, husk.

enum Phase { NONE, TRAVEL, FREEZE, SPLIT, EMERGE, RECOVER }

var phase: Phase = Phase.NONE
var t: float = 0.0
var husk: Node2D = null
var _ctrl: Node


func setup(ctrl: Node) -> void:
	_ctrl = ctrl


func begin() -> void:
	phase = Phase.TRAVEL
	t = 0.0
	if _ctrl.ai:
		_ctrl.ai.set_state(SpiderAI.State.MOLT)


func active() -> bool:
	return phase != Phase.NONE


func tick(delta: float) -> void:
	if phase == Phase.NONE or _ctrl == null:
		return
	t += delta
	match phase:
		Phase.TRAVEL:
			var nest: Vector2 = _ctrl.movement.corner_point(_ctrl.nest_corner)
			_ctrl.movement.set_gait(SpiderMovement.Gait.WALK)
			_ctrl.movement.steer_towards(nest, delta)
			if _ctrl.global_position.distance_to(nest) < 36.0 or t > 14.0:
				phase = Phase.FREEZE
				t = 0.0
				_ctrl.movement.stop(delta)
		Phase.FREEZE:
			_ctrl.movement.stop(delta)
			if t > 2.4:
				phase = Phase.SPLIT
				t = 0.0
				_spawn_husk()
				AudioManager.play("molt_crack")
		Phase.SPLIT:
			_ctrl.movement.stop(delta)
			if husk:
				husk.modulate.a = lerp(husk.modulate.a, 0.7, delta * 2.0)
			if t > 2.2:
				phase = Phase.EMERGE
				t = 0.0
		Phase.EMERGE:
			_ctrl.movement.stop(delta)
			_ctrl.global_position += Vector2.from_angle(_ctrl.movement.heading) * delta * 7.0
			_ctrl.model.set_fresh_molt(1.0)
			if t > 4.5:
				phase = Phase.RECOVER
				t = 0.0
				_ctrl.finish_molt()
				GameManager.take_photo("molt")
		Phase.RECOVER:
			_ctrl.movement.stop(delta)
			_ctrl.model.set_fresh_molt(clampf(1.0 - t / 6.0, 0.0, 1.0))
			if t > 3.0:
				phase = Phase.NONE
				if _ctrl.ai:
					_ctrl.ai.set_state(SpiderAI.State.IDLE)


func _spawn_husk() -> void:
	if husk and is_instance_valid(husk):
		husk.queue_free()
	husk = Node2D.new()
	husk.name = "Exuviae"
	var m := SpiderModel.new()
	m.name = "Model"
	husk.add_child(m)
	_ctrl.get_parent().add_child(husk)
	husk.global_transform = _ctrl.global_transform
	husk.modulate = Color(0.75, 0.66, 0.52, 0.85)
	m.set_husk_look()
	var timer := get_tree().create_timer(22.0)
	timer.timeout.connect(func():
		if is_instance_valid(husk):
			husk.queue_free()
			husk = null
	)
