extends Node
## Keeps Umbra usable on Intel HD 4400 / 6 GB machines.

var quality: String = "medium"
var target_fps: int = 30
var idle_fps: int = 12
var hidden_fps: int = 6
var hair_count: int = 180
var _idle_time: float = 0.0


func _ready() -> void:
	apply_settings()
	Engine.max_fps = target_fps
	OS.low_processor_usage_mode = true
	OS.low_processor_usage_mode_sleep_usec = 8000


func apply_settings() -> void:
	quality = str(SaveManager.get_setting("quality", "medium"))
	target_fps = int(SaveManager.get_setting("target_fps", 30))
	idle_fps = int(SaveManager.get_setting("idle_fps", 12))
	hidden_fps = int(SaveManager.get_setting("hidden_fps", 6))
	match quality:
		"low":
			hair_count = 70
			target_fps = mini(target_fps, 24)
		"high":
			hair_count = 300
		_:
			hair_count = 180
	if GameManager.spider and GameManager.spider.model:
		GameManager.spider.model.set_hair_count(hair_count)


func _process(delta: float) -> void:
	if not GameManager.spider_visible:
		Engine.max_fps = hidden_fps
		OS.low_processor_usage_mode = true
		OS.low_processor_usage_mode_sleep_usec = 25000
		return
	var busy := false
	if GameManager.spider:
		var st = GameManager.spider.ai.state if GameManager.spider.ai else SpiderAI.State.IDLE
		busy = st in [
			SpiderAI.State.WALK, SpiderAI.State.EXPLORE, SpiderAI.State.HUNT,
			SpiderAI.State.POUNCE, SpiderAI.State.FLEE, SpiderAI.State.MOLT, SpiderAI.State.DRAGGED,
		]
		if GameManager.spider.movement and GameManager.spider.movement.velocity.length() > 12.0:
			busy = true
	if GameManager.insect_manager and GameManager.insect_manager.live_count() > 0:
		busy = true
	if busy:
		_idle_time = 0.0
		Engine.max_fps = target_fps
		OS.low_processor_usage_mode = false
	else:
		_idle_time += delta
		if _idle_time > 1.2:
			Engine.max_fps = idle_fps
			OS.low_processor_usage_mode = true
			OS.low_processor_usage_mode_sleep_usec = 12000
