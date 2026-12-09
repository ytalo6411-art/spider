extends Node
## Quiet original SFX with master mute and throttle.

var muted: bool = false
var volume: float = 0.45
var _streams: Dictionary = {}
var _last_played: Dictionary = {}
var _player: AudioStreamPlayer


func _ready() -> void:
	_player = AudioStreamPlayer.new()
	_player.bus = "Master"
	add_child(_player)
	var names := [
		"foot_tick", "silk_rub", "web_twang", "web_break", "wing_buzz",
		"wing_light", "eat_soft", "molt_crack", "startle", "groom",
	]
	for n in names:
		var p := "res://assets/sounds/%s.wav" % n
		if ResourceLoader.exists(p):
			_streams[n] = load(p)
	apply_settings()


func apply_settings() -> void:
	muted = not bool(SaveManager.get_setting("sound_enabled", true))
	volume = float(SaveManager.get_setting("master_volume", 0.45))
	var db := linear_to_db(clampf(volume, 0.0001, 1.0))
	AudioServer.set_bus_volume_db(0, db)
	AudioServer.set_bus_mute(0, muted)


func play(name: String) -> void:
	if muted:
		return
	if not _streams.has(name):
		return
	_player.stream = _streams[name]
	_player.volume_db = -6.0
	_player.play()
	_last_played[name] = Time.get_ticks_msec()


func play_throttled(name: String, min_interval: float) -> void:
	var last := int(_last_played.get(name, 0))
	if Time.get_ticks_msec() - last < int(min_interval * 1000.0):
		return
	play(name)


var _foot_gate: int = 0


func footstep() -> void:
	_foot_gate += 1
	if _foot_gate % 4 == 0:
		play_throttled("foot_tick", 0.12)
