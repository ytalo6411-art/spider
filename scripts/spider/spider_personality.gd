class_name SpiderPersonality
extends Node
## Personality is derived from recorded behaviour, never rolled at random.

var look_count: int = 0
var flee_count: int = 0
var capture_count: int = 0
var insects_seen: int = 0
var explore_seconds: float = 0.0
var rest_seconds: float = 0.0
var web_count: int = 0
var web_repairs: int = 0
var night_seconds: float = 0.0
var day_seconds: float = 0.0
var cursor_near_seconds: float = 0.0
var startle_count: int = 0
var groom_seconds: float = 0.0
var hunt_seconds: float = 0.0
var jump_count: int = 0
var play_seconds: float = 0.0


func to_dict() -> Dictionary:
	return {
		"look_count": look_count,
		"flee_count": flee_count,
		"capture_count": capture_count,
		"insects_seen": insects_seen,
		"explore_seconds": explore_seconds,
		"rest_seconds": rest_seconds,
		"web_count": web_count,
		"web_repairs": web_repairs,
		"night_seconds": night_seconds,
		"day_seconds": day_seconds,
		"cursor_near_seconds": cursor_near_seconds,
		"startle_count": startle_count,
		"groom_seconds": groom_seconds,
		"hunt_seconds": hunt_seconds,
		"jump_count": jump_count,
		"play_seconds": play_seconds,
	}


func from_dict(d: Dictionary) -> void:
	for k in to_dict().keys():
		if d.has(k):
			set(k, d[k])


func note_time(delta: float, is_night: bool, cursor_near: bool) -> void:
	play_seconds += delta
	if is_night:
		night_seconds += delta
	else:
		day_seconds += delta
	if cursor_near:
		cursor_near_seconds += delta


func scores() -> Dictionary:
	var minutes := max(play_seconds / 60.0, 0.25)
	var curious := clampf(float(look_count) / (minutes * 4.0), 0.0, 1.0)
	var shy := clampf(float(flee_count + startle_count) / max(float(look_count + flee_count + 1), 1.0), 0.0, 1.0)
	var explorer := clampf(explore_seconds / max(play_seconds, 1.0) * 2.2, 0.0, 1.0)
	var hunter := clampf(float(capture_count) / max(float(insects_seen), 1.0), 0.0, 1.0)
	var nocturnal := clampf(night_seconds / max(night_seconds + day_seconds, 1.0) * 1.6, 0.0, 1.0)
	var social := clampf(cursor_near_seconds / max(play_seconds, 1.0) * 3.5, 0.0, 1.0)
	var territorial := clampf((float(web_count) * 0.15 + float(web_repairs) * 0.08), 0.0, 1.0)
	var tidy := clampf(groom_seconds / max(play_seconds, 1.0) * 8.0, 0.0, 1.0)
	return {
		"Curiosa": curious,
		"Tímida": shy,
		"Exploradora": explorer,
		"Caçadora": hunter,
		"Noturna": nocturnal,
		"Sociável": social,
		"Territorial": territorial,
		"Cuidadosa": tidy,
	}


func top_traits(n: int = 3) -> Array:
	var s := scores()
	var arr: Array = []
	for k in s.keys():
		arr.append({"name": k, "value": s[k]})
	arr.sort_custom(func(a, b): return a["value"] > b["value"])
	return arr.slice(0, mini(n, arr.size()))


func summary_line() -> String:
	var top := top_traits(3)
	if top.is_empty() or play_seconds < 30.0:
		return "Ainda está revelando quem é."
	var parts: PackedStringArray = PackedStringArray()
	for t in top:
		if t["value"] >= 0.18:
			parts.append("%s (%.0f%%)" % [t["name"], t["value"] * 100.0])
	if parts.is_empty():
		return "Comportamento ainda equilibrado."
	return " · ".join(parts)
