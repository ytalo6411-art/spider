class_name SpiderAI
extends Node
## Autonomous state machine. Decisions use needs, clock, cursor, prey and webs.

enum State {
	IDLE, REST, EXPLORE, WALK, LOOK, GROOM, BUILD_WEB,
	HUNT, STALK, POUNCE, EAT, FLEE, STARTLED, HANG, CLIMB, MOLT, DRAGGED, SLEEP_LONG,
}

var state: State = State.IDLE
var state_time: float = 0.0
var hunger: float = 0.35
var energy: float = 0.85
var target_point: Vector2 = Vector2.ZERO
var prey: Node2D = null
var look_target: Vector2 = Vector2.ZERO
var paused: bool = false

var _ctrl: Node
var _next_decision: float = 1.2
var _wander: Vector2 = Vector2.ZERO
var _startle_dir: Vector2 = Vector2.ZERO
var _variation: float = 1.0


func setup(ctrl: Node) -> void:
	_ctrl = ctrl
	_variation = randf_range(0.85, 1.15)
	_pick_wander()


func current_name() -> String:
	return State.keys()[state]


func set_state(s: State) -> void:
	if state == State.MOLT and s != State.MOLT and s != State.DRAGGED:
		return
	state = s
	state_time = 0.0


func notify_dragged(on: bool) -> void:
	if on:
		set_state(State.DRAGGED)
	elif state == State.DRAGGED:
		set_state(State.IDLE)


func notify_prey(node: Node2D) -> void:
	if node == null:
		return
	if _ctrl and _ctrl.personality:
		_ctrl.personality.insects_seen += 1
	if state in [State.MOLT, State.DRAGGED, State.EAT, State.SLEEP_LONG]:
		return
	if hunger > 0.28 * _variation:
		prey = node
		set_state(State.HUNT)


func notify_startle(from: Vector2) -> void:
	if state in [State.MOLT, State.DRAGGED, State.EAT]:
		return
	_startle_dir = _ctrl.global_position - from
	if _startle_dir.length() < 0.1:
		_startle_dir = Vector2(randf_range(-1, 1), randf_range(-1, 1))
	set_state(State.STARTLED)
	if _ctrl.personality:
		_ctrl.personality.startle_count += 1
	AudioManager.play("startle")


func notify_web_break() -> void:
	if state in [State.MOLT, State.DRAGGED, State.EAT, State.POUNCE]:
		return
	if randf() < 0.7:
		set_state(State.BUILD_WEB)


func begin_molt() -> void:
	set_state(State.MOLT)


func tick(delta: float) -> void:
	if paused or _ctrl == null:
		return
	if state == State.DRAGGED:
		return
	state_time += delta
	hunger = clampf(hunger + delta * 0.0035, 0.0, 1.0)
	var moving := state in [State.EXPLORE, State.WALK, State.HUNT, State.STALK, State.FLEE, State.CLIMB]
	if moving:
		energy = clampf(energy - delta * 0.018, 0.0, 1.0)
		if _ctrl.personality:
			_ctrl.personality.explore_seconds += delta
	else:
		energy = clampf(energy + delta * 0.027, 0.0, 1.0)
		if state in [State.REST, State.SLEEP_LONG, State.IDLE]:
			if _ctrl.personality:
				_ctrl.personality.rest_seconds += delta
	if state == State.GROOM and _ctrl.personality:
		_ctrl.personality.groom_seconds += delta
	if state in [State.HUNT, State.STALK, State.POUNCE] and _ctrl.personality:
		_ctrl.personality.hunt_seconds += delta
	match state:
		State.IDLE:
			_tick_idle(delta)
		State.REST:
			_ctrl.movement.stop(delta)
			_ctrl.movement.set_gait(SpiderMovement.Gait.IDLE)
			if state_time > randf_range(3.5, 8.0) or energy > 0.8:
				set_state(State.IDLE)
		State.EXPLORE, State.WALK:
			_tick_explore(delta)
		State.LOOK:
			_tick_look(delta)
		State.GROOM:
			_ctrl.movement.stop(delta)
			_ctrl.model.animate_idle(delta, false, true, false, false)
			if state_time > randf_range(2.4, 5.0):
				set_state(State.IDLE)
				AudioManager.play("groom")
		State.BUILD_WEB:
			_tick_build(delta)
		State.HUNT:
			_tick_hunt(delta)
		State.STALK:
			_tick_stalk(delta)
		State.POUNCE:
			_tick_pounce(delta)
		State.EAT:
			_ctrl.movement.stop(delta)
			_ctrl.model.animate_idle(delta, false, false, true, false)
			if state_time > 5.5:
				_ctrl.finish_eat()
				prey = null
				hunger = clampf(hunger - 0.45, 0.0, 1.0)
				energy = clampf(energy + 0.2, 0.0, 1.0)
				set_state(State.IDLE)
		State.FLEE:
			_ctrl.movement.set_gait(SpiderMovement.Gait.RUN)
			_ctrl.movement.steer_towards(target_point, delta)
			if state_time > 1.8 or _ctrl.global_position.distance_to(target_point) < 24.0:
				set_state(State.IDLE)
		State.STARTLED:
			if state_time < 0.18:
				_ctrl.movement.stop(delta)
			else:
				target_point = _ctrl.global_position + _startle_dir.normalized() * 160.0
				if _ctrl.personality:
					_ctrl.personality.flee_count += 1
				set_state(State.FLEE)
		State.HANG:
			_ctrl.tick_hang(delta)
			if state_time > 4.0:
				set_state(State.CLIMB)
		State.CLIMB:
			_tick_climb(delta)
		State.MOLT:
			_ctrl.molt.tick(delta)
		State.SLEEP_LONG:
			_ctrl.movement.stop(delta)
			if state_time > randf_range(9.0, 18.0) or energy > 0.92:
				set_state(State.IDLE)


func _tick_idle(delta: float) -> void:
	_ctrl.movement.stop(delta)
	_ctrl.movement.set_gait(SpiderMovement.Gait.IDLE)
	_ctrl.model.reset_look()
	_next_decision -= delta
	if _next_decision > 0.0:
		return
	_decide()


func _decide() -> void:
	_next_decision = randf_range(1.6, 4.2) * _variation
	var night := GameManager.is_night()
	var cursor := DesktopManager.mouse_world()
	var cdist := _ctrl.global_position.distance_to(cursor)
	if cdist < 90.0 and DesktopManager.mouse_speed() < 50.0:
		look_target = cursor
		set_state(State.LOOK)
		if _ctrl.personality:
			_ctrl.personality.look_count += 1
		return
	if energy < 0.28:
		set_state(State.REST if energy > 0.12 else State.SLEEP_LONG)
		return
	if _ctrl.needs_molt():
		set_state(State.MOLT)
		_ctrl.molt.begin()
		return
	var insect := GameManager.nearest_insect(_ctrl.global_position)
	if insect and hunger > 0.32:
		prey = insect
		set_state(State.HUNT)
		return
	var roll := randf()
	if roll < 0.10:
		set_state(State.GROOM)
	elif roll < 0.22 and _ctrl.webs and _ctrl.webs.should_build():
		set_state(State.BUILD_WEB)
	elif roll < 0.30 and night and energy < 0.6:
		set_state(State.SLEEP_LONG)
	elif roll < 0.38:
		set_state(State.REST)
	elif roll < 0.48 and _ctrl.movement.screen_edge_normal().length() > 0.2:
		set_state(State.CLIMB)
	else:
		_pick_wander()
		set_state(State.EXPLORE)


func _pick_wander() -> void:
	_wander = _ctrl.movement.random_point_in_bounds()
	target_point = _wander


func _tick_explore(delta: float) -> void:
	_ctrl.movement.set_gait(SpiderMovement.Gait.WALK if energy > 0.45 else SpiderMovement.Gait.STALK)
	_ctrl.movement.steer_towards(target_point, delta)
	if _ctrl.global_position.distance_to(target_point) < 28.0 or state_time > 9.0:
		if randf() < 0.35:
			set_state(State.IDLE)
		else:
			_pick_wander()
			state_time = 0.0
	var insect := GameManager.nearest_insect(_ctrl.global_position)
	if insect and hunger > 0.3:
		prey = insect
		set_state(State.HUNT)


func _tick_look(delta: float) -> void:
	_ctrl.movement.stop(delta)
	look_target = DesktopManager.mouse_world()
	_ctrl.movement.face_towards(look_target)
	_ctrl.model.look_towards(_ctrl.to_local(look_target))
	if _ctrl.global_position.distance_to(look_target) > 140.0 or DesktopManager.mouse_speed() > 420.0:
		set_state(State.IDLE)
	elif state_time > 5.5:
		if hunger > 0.55 and DesktopManager.mouse_speed() > 40.0 and DesktopManager.mouse_speed() < 160.0:
			target_point = look_target
			set_state(State.STALK)
			prey = null
		else:
			set_state(State.IDLE)


func _tick_build(delta: float) -> void:
	var nest := _ctrl.movement.corner_point(_ctrl.nest_corner)
	if _ctrl.global_position.distance_to(nest) > 40.0:
		_ctrl.movement.set_gait(SpiderMovement.Gait.WALK)
		_ctrl.movement.steer_towards(nest, delta)
	else:
		_ctrl.movement.stop(delta)
		_ctrl.model.spinneret_pulse(state_time)
		if fmod(state_time, 0.55) < delta:
			_ctrl.webs.build_step(_ctrl.global_position, _ctrl.nest_corner)
			AudioManager.play("silk_rub")
		if state_time > 6.5:
			if _ctrl.personality:
				_ctrl.personality.web_count += 1
			set_state(State.IDLE)


func _tick_hunt(delta: float) -> void:
	if prey == null or not is_instance_valid(prey):
		prey = GameManager.nearest_insect(_ctrl.global_position)
		if prey == null:
			set_state(State.IDLE)
			return
	var p: Vector2 = prey.global_position
	var dist := _ctrl.global_position.distance_to(p)
	_ctrl.movement.face_towards(p)
	if dist > 90.0:
		_ctrl.movement.set_gait(SpiderMovement.Gait.RUN)
		_ctrl.movement.steer_towards(p, delta)
	else:
		set_state(State.STALK)


func _tick_stalk(delta: float) -> void:
	var p := look_target
	if prey and is_instance_valid(prey):
		p = prey.global_position
	else:
		p = DesktopManager.mouse_world()
	var dist := _ctrl.global_position.distance_to(p)
	_ctrl.movement.set_gait(SpiderMovement.Gait.STALK)
	_ctrl.movement.face_towards(p)
	_ctrl.model.look_towards(_ctrl.to_local(p))
	_ctrl.movement.steer_towards(p, delta, 0.7)
	if dist < 42.0 and state_time > 0.6:
		target_point = p
		set_state(State.POUNCE)
	elif dist > 220.0:
		set_state(State.IDLE)


func _tick_pounce(delta: float) -> void:
	if state_time < 0.08:
		var dir := target_point - _ctrl.global_position
		_ctrl.movement.jump_impulse(dir, 210.0)
		_ctrl.silk_jump_line()
		if _ctrl.personality:
			_ctrl.personality.jump_count += 1
	_ctrl.movement.set_gait(SpiderMovement.Gait.RUN)
	var t := clampf(state_time / 0.38, 0.0, 1.0)
	_ctrl.hop = sin(t * PI) * 18.0
	if state_time > 0.4:
		_ctrl.hop = 0.0
		if prey and is_instance_valid(prey) and _ctrl.global_position.distance_to(prey.global_position) < 36.0:
			_ctrl.begin_eat(prey)
			set_state(State.EAT)
		else:
			set_state(State.IDLE)


func _tick_climb(delta: float) -> void:
	_ctrl.movement.set_gait(SpiderMovement.Gait.CLIMB)
	var n := _ctrl.movement.screen_edge_normal()
	if n.length() < 0.1:
		_pick_wander()
		set_state(State.EXPLORE)
		return
	var along := Vector2(-n.y, n.x)
	if along.dot(Vector2.from_angle(_ctrl.movement.heading)) < 0.0:
		along = -along
	target_point = _ctrl.global_position + along * 80.0 + n * 8.0
	_ctrl.movement.steer_towards(target_point, delta)
	if state_time > 5.0:
		set_state(State.IDLE)
