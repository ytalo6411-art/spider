class_name InsectManager
extends Node2D
## Spawns original insect visitors on a configurable interval.

var species: Array = []
var interval_min: float = 600.0
var interval_max: float = 1200.0
var max_insects: int = 3
var _timer: float = 30.0  # first visitor arrives sooner so the sim feels alive
var _demo_boost: bool = true


func _ready() -> void:
	_load_species()
	_apply_settings()
	# First insect after a short delay so the spider can be seen hunting during a session.
	_timer = randf_range(12.0, 25.0)


func _load_species() -> void:
	var f := FileAccess.open("res://data/insects/species.json", FileAccess.READ)
	if f == null:
		push_warning("species.json missing")
		return
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if parsed is Dictionary and parsed.has("species"):
		species = parsed["species"]


func _apply_settings() -> void:
	var s: Dictionary = SaveManager.settings
	interval_min = float(s.get("insect_interval_min", 10)) * 60.0
	interval_max = float(s.get("insect_interval_max", 20)) * 60.0
	max_insects = int(s.get("max_insects", 3))


func _process(delta: float) -> void:
	if GameManager.ai_paused:
		return
	_timer -= delta
	if _timer <= 0.0:
		_apply_settings()
		_timer = randf_range(interval_min, interval_max)
		if _demo_boost:
			# After the first spawn, honor the real 10–20 minute cadence.
			_demo_boost = false
		try_spawn()


func try_spawn() -> void:
	if get_child_count() >= max_insects:
		return
	if species.is_empty():
		return
	var night := GameManager.is_night()
	var pool: Array = []
	var weights: Array = []
	for sp in species:
		if sp.get("night_only", false) and not night:
			continue
		pool.append(sp)
		weights.append(max(0.001, float(sp.get("rarity", 0.1))))
	if pool.is_empty():
		return
	var total := 0.0
	for w in weights:
		total += w
	var r := randf() * total
	var chosen: Dictionary = pool[0]
	for i in pool.size():
		r -= weights[i]
		if r <= 0.0:
			chosen = pool[i]
			break
	var b := DesktopManager.world_bounds()
	var edge := randi() % 4
	var spawn := Vector2.ZERO
	match edge:
		0:
			spawn = Vector2(b.position.x + 4, randf_range(b.position.y, b.end.y))
		1:
			spawn = Vector2(b.end.x - 4, randf_range(b.position.y, b.end.y))
		2:
			spawn = Vector2(randf_range(b.position.x, b.end.x), b.position.y + 4)
		_:
			spawn = Vector2(randf_range(b.position.x, b.end.x), b.end.y - 4)
	var bug := Insect.new()
	add_child(bug)
	bug.setup(chosen, spawn)
	var snd := str(chosen.get("sound", "wing_light"))
	AudioManager.play(snd)


func nearest(from: Vector2) -> Insect:
	var best: Insect = null
	var best_d := 1e12
	for c in get_children():
		if c is Insect and c.phase != Insect.Phase.EATEN:
			var d: float = from.distance_to(c.global_position)
			if d < best_d:
				best_d = d
				best = c
	return best


func live_count() -> int:
	var n := 0
	for c in get_children():
		if c is Insect:
			n += 1
	return n
