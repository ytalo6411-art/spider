extends Node
## Overlay window, global cursor, multi-monitor bounds, click-through polygon.
## 2D: world coordinates = window pixels.

enum Mode { OVERLAY, WINDOWED }

var mode: Mode = Mode.OVERLAY
var display_name: String = ""
var session_type: String = ""
var overlay_ok: bool = false
var always_on_top_ok: bool = false
var passthrough_ok: bool = false
var wayland: bool = false
var mouse_pos: Vector2 = Vector2.ZERO
var mouse_vel: Vector2 = Vector2.ZERO
var _mouse_prev: Vector2 = Vector2.ZERO
var _window: Window
var _spider: Node2D
var _screen_rect: Rect2i = Rect2i(0, 0, 1280, 720)
var _world_bounds: Rect2 = Rect2(0, 0, 1280, 720)
var _last_size: Vector2i = Vector2i.ZERO
var _speed_ema: float = 0.0
var _fallback_reason: String = ""


func _ready() -> void:
	display_name = DisplayServer.get_name()
	session_type = OS.get_environment("XDG_SESSION_TYPE")
	wayland = display_name.to_lower().contains("wayland") or session_type.to_lower() == "wayland"
	_mouse_prev = Vector2(DisplayServer.mouse_get_position())


func setup(window: Window, spider: Node2D) -> void:
	_window = window
	_spider = spider
	var want_overlay := str(SaveManager.get_setting("overlay_mode", "auto")) != "windowed"
	if want_overlay:
		_apply_overlay()
	else:
		_apply_windowed("Usuário escolheu modo janela.")
	_layout_screens()


func _apply_overlay() -> void:
	mode = Mode.OVERLAY
	if _window:
		_window.borderless = true
		_window.always_on_top = true
		_window.unresizable = false
		_window.transparent = true
		_window.transparent_bg = true
		_window.unfocusable = true
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP, true)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_TRANSPARENT, true)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	var vp := get_viewport()
	if vp:
		vp.transparent_bg = true
	always_on_top_ok = DisplayServer.window_get_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP)
	overlay_ok = DisplayServer.window_get_flag(DisplayServer.WINDOW_FLAG_TRANSPARENT)
	passthrough_ok = true
	if wayland:
		_fallback_reason = "Wayland: transparência, always-on-top e clique-através dependem do compositor. Se a aranha aparecer numa caixa opaca, use o modo janela nas configurações."
	else:
		_fallback_reason = ""
	if not overlay_ok and display_name.to_lower() not in ["x11", "windows", "macos"]:
		_apply_windowed("O servidor de vídeo não ativou janela transparente.")


func _apply_windowed(reason: String) -> void:
	mode = Mode.WINDOWED
	_fallback_reason = reason
	overlay_ok = false
	passthrough_ok = false
	if _window:
		_window.borderless = false
		_window.always_on_top = bool(SaveManager.get_setting("always_on_top", false))
		_window.transparent = false
		_window.transparent_bg = false
		_window.unfocusable = false
		_window.size = Vector2i(960, 600)
		_window.title = "Umbra"
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_TRANSPARENT, false)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, false)
	var vp := get_viewport()
	if vp:
		vp.transparent_bg = false
	always_on_top_ok = DisplayServer.window_get_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP)


func set_overlay(on: bool) -> void:
	if on:
		_apply_overlay()
	else:
		_apply_windowed("Modo janela solicitado.")
	_layout_screens()
	SaveManager.set_setting("overlay_mode", "auto" if on else "windowed")


func _layout_screens() -> void:
	_screen_rect = _virtual_desktop()
	if mode == Mode.OVERLAY:
		DisplayServer.window_set_position(_screen_rect.position)
		DisplayServer.window_set_size(_screen_rect.size)
		if _window:
			_window.position = _screen_rect.position
			_window.size = _screen_rect.size
	_world_bounds = Rect2(Vector2.ZERO, Vector2(_screen_rect.size) if mode == Mode.OVERLAY else Vector2(DisplayServer.window_get_size()))
	_last_size = DisplayServer.window_get_size()


func _virtual_desktop() -> Rect2i:
	var count := DisplayServer.get_screen_count()
	if count <= 0:
		return Rect2i(Vector2i.ZERO, Vector2i(1280, 720))
	var r := Rect2i(DisplayServer.screen_get_position(0), DisplayServer.screen_get_size(0))
	for i in range(1, count):
		r = r.merge(Rect2i(DisplayServer.screen_get_position(i), DisplayServer.screen_get_size(i)))
	return r


func _process(delta: float) -> void:
	var gp := DisplayServer.mouse_get_position()
	var local := Vector2(gp) - Vector2(_screen_rect.position)
	if mode == Mode.WINDOWED and _window:
		local = Vector2(gp) - Vector2(_window.position)
	mouse_vel = (local - _mouse_prev) / max(delta, 0.0001)
	_speed_ema = lerp(_speed_ema, mouse_vel.length(), min(delta * 8.0, 1.0))
	_mouse_prev = local
	mouse_pos = local
	if _last_size != DisplayServer.window_get_size():
		_layout_screens()
	if mode == Mode.OVERLAY and _spider and passthrough_ok:
		_update_passthrough()


func _update_passthrough() -> void:
	if _spider == null or not _spider.visible:
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_MOUSE_PASSTHROUGH, true)
		return
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_MOUSE_PASSTHROUGH, false)
	if _spider.has_method("passthrough_polygon"):
		var poly: PackedVector2Array = _spider.passthrough_polygon()
		if GameManager.web_manager and GameManager.web_manager.has_method("passthrough_extras"):
			var extra: PackedVector2Array = GameManager.web_manager.passthrough_extras(mouse_pos)
			for p in extra:
				poly.append(p)
		if GameManager.tray_rect.size.length() > 1.0:
			var tr := GameManager.tray_rect
			poly.append(tr.position)
			poly.append(tr.position + Vector2(tr.size.x, 0))
			poly.append(tr.position + tr.size)
			poly.append(tr.position + Vector2(0, tr.size.y))
		DisplayServer.window_set_mouse_passthrough(poly)


func mouse_world() -> Vector2:
	return mouse_pos


func mouse_speed() -> float:
	return _speed_ema


func world_bounds() -> Rect2:
	return _world_bounds


func world_to_screen(w: Vector2) -> Vector2:
	return w


func capabilities() -> Dictionary:
	return {
		"display_server": display_name,
		"session": session_type,
		"os": OS.get_name(),
		"wayland": wayland,
		"mode": "overlay" if mode == Mode.OVERLAY else "windowed",
		"transparent": overlay_ok,
		"always_on_top": always_on_top_ok,
		"passthrough": passthrough_ok,
		"screens": DisplayServer.get_screen_count(),
		"screen_rect": {"x": _screen_rect.position.x, "y": _screen_rect.position.y, "w": _screen_rect.size.x, "h": _screen_rect.size.y},
		"fallback_reason": _fallback_reason,
		"global_mouse": true,
		"render": "2d",
	}


func hide_spider_window_clicks(hidden: bool) -> void:
	if mode != Mode.OVERLAY:
		return
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_MOUSE_PASSTHROUGH, hidden)
