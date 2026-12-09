extends Node
## Local JSON save with backup and corrupt-file recovery. No network.

const SAVE_PATH := "user://save.json"
const BACKUP_PATH := "user://save.bak.json"
const SETTINGS_PATH := "user://settings.json"
const PHOTO_DIR := "user://photos"
const VERSION := 1

var data: Dictionary = {}
var settings: Dictionary = {}
var _dirty: bool = false
var _save_accum: float = 0.0


func _ready() -> void:
	_load_defaults()
	load_all()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(PHOTO_DIR))


func _process(delta: float) -> void:
	if not _dirty:
		return
	_save_accum += delta
	if _save_accum >= 8.0:
		_save_accum = 0.0
		save_now()


func _load_defaults() -> void:
	var f := FileAccess.open("res://data/settings/defaults.json", FileAccess.READ)
	if f:
		var parsed = JSON.parse_string(f.get_as_text())
		f.close()
		if parsed is Dictionary:
			settings = parsed.duplicate(true)
	data = {
		"version": VERSION,
		"created_at": _now_iso(),
		"spider": {},
		"calendar": {},
		"insects_found": [],
		"insects_caught": {},
		"exoskeletons": [],
		"photos": [],
		"webs": [],
		"play_seconds": 0.0,
	}


func load_all() -> void:
	settings = _read_json(SETTINGS_PATH, settings)
	var loaded := _read_json(SAVE_PATH, {})
	if loaded.is_empty():
		loaded = _read_json(BACKUP_PATH, {})
	if not loaded.is_empty() and int(loaded.get("version", 0)) <= VERSION:
		_merge(data, loaded)
	_dirty = false


func save_now() -> void:
	if GameManager.spider:
		data["spider"] = GameManager.spider.to_save()
		if GameManager.web_manager:
			data["webs"] = GameManager.web_manager.to_save()
	data["play_seconds"] = float(data.get("play_seconds", 0.0))
	data["version"] = VERSION
	data["saved_at"] = _now_iso()
	_atomic_write(SAVE_PATH, BACKUP_PATH, data)
	_write_json(SETTINGS_PATH, settings)
	_dirty = false


func mark_dirty() -> void:
	_dirty = true


func _atomic_write(path: String, backup: String, payload: Dictionary) -> void:
	if FileAccess.file_exists(path):
		var prev := FileAccess.get_file_as_string(path)
		var bf := FileAccess.open(backup, FileAccess.WRITE)
		if bf:
			bf.store_string(prev)
			bf.close()
	var tmp := path + ".tmp"
	_write_json(tmp, payload)
	# Godot has no rename over user:// portably; write final after tmp succeeded.
	if FileAccess.file_exists(tmp):
		var txt := FileAccess.get_file_as_string(tmp)
		var f := FileAccess.open(path, FileAccess.WRITE)
		if f:
			f.store_string(txt)
			f.close()
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp))


func _write_json(path: String, payload: Dictionary) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_warning("Cannot write %s" % path)
		return
	f.store_string(JSON.stringify(payload, "\t"))
	f.close()


func _read_json(path: String, fallback: Dictionary) -> Dictionary:
	if not FileAccess.file_exists(path):
		return fallback.duplicate(true)
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return fallback.duplicate(true)
	var txt := f.get_as_text()
	f.close()
	var parsed = JSON.parse_string(txt)
	if parsed is Dictionary:
		return parsed
	push_warning("Corrupt save at %s, using fallback." % path)
	return fallback.duplicate(true)


func _merge(dst: Dictionary, src: Dictionary) -> void:
	for k in src.keys():
		dst[k] = src[k]


func _now_iso() -> String:
	var d := Time.get_datetime_dict_from_system()
	return "%04d-%02d-%02dT%02d:%02d:%02d" % [d.year, d.month, d.day, d.hour, d.minute, d.second]


func today_key() -> String:
	var d := Time.get_datetime_dict_from_system()
	return "%04d-%02d-%02d" % [d.year, d.month, d.day]


func note_calendar(seconds: float, event: String = "") -> void:
	var cal: Dictionary = data.get("calendar", {})
	var k := today_key()
	var rec: Dictionary = cal.get(k, {"active_seconds": 0.0, "events": []})
	rec["active_seconds"] = float(rec.get("active_seconds", 0.0)) + seconds
	if event != "":
		var ev: Array = rec.get("events", [])
		ev.append({"t": _now_iso(), "e": event})
		rec["events"] = ev
	cal[k] = rec
	data["calendar"] = cal
	_dirty = true


func add_photo(path: String, tag: String) -> void:
	var photos: Array = data.get("photos", [])
	photos.append({"path": path, "tag": tag, "date": _now_iso()})
	data["photos"] = photos
	_dirty = true


func add_exoskeleton(level: int, tint: Color) -> void:
	var arr: Array = data.get("exoskeletons", [])
	arr.append({
		"level": level,
		"date": _now_iso(),
		"tint": [tint.r, tint.g, tint.b],
		"set": int(floor(float(arr.size()) / 7.0)),
	})
	data["exoskeletons"] = arr
	note_calendar(0.0, "molt:%d" % level)
	_dirty = true


func mark_insect_found(id: String) -> void:
	var found: Array = data.get("insects_found", [])
	if not found.has(id):
		found.append(id)
		data["insects_found"] = found
		_dirty = true


func mark_insect_caught(id: String) -> void:
	var caught: Dictionary = data.get("insects_caught", {})
	caught[id] = int(caught.get(id, 0)) + 1
	data["insects_caught"] = caught
	mark_insect_found(id)
	note_calendar(0.0, "catch:%s" % id)
	_dirty = true


func get_setting(key: String, fallback = null):
	return settings.get(key, fallback)


func set_setting(key: String, value) -> void:
	settings[key] = value
	_dirty = true
	save_now()
