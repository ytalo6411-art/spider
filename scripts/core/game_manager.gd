extends Node
## Session hub: world, spider, insects, nest, photos, quit.

var spider: SpiderController
var web_manager: WebManager
var insect_manager: InsectManager
var world: Node2D
var main_window: Window
var nest_window: Window
var settings_window: Window
var menu_popup: PopupMenu
var sense: ScreenSense
var spider_visible: bool = true
var ai_paused: bool = false
var tray_rect: Rect2 = Rect2()
var _cal_accum: float = 0.0
var _hide_until: float = 0.0
var _photo_busy: bool = false
var species_catalog: Array = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	sense = ScreenSense.new()
	add_child(sense)
	_load_catalog()
	ai_paused = bool(SaveManager.get_setting("ai_paused", false))
	spider_visible = bool(SaveManager.get_setting("spider_visible", true))
	_hide_until = float(SaveManager.get_setting("hide_until", 0))


func _load_catalog() -> void:
	var f := FileAccess.open("res://data/insects/species.json", FileAccess.READ)
	if f:
		var p = JSON.parse_string(f.get_as_text())
		f.close()
		if p is Dictionary:
			species_catalog = p.get("species", [])


func register_world(p_world: Node2D, p_spider: SpiderController, p_webs: WebManager, p_insects: InsectManager) -> void:
	world = p_world
	spider = p_spider
	web_manager = p_webs
	insect_manager = p_insects
	main_window = get_tree().root
	spider.webs = web_manager
	var saved: Dictionary = SaveManager.data.get("spider", {})
	if not saved.is_empty():
		spider.configure_from_save(saved)
	else:
		spider.display_name = str(SaveManager.get_setting("spider_name", "Umbra"))
		var b := DesktopManager.world_bounds()
		spider.global_position = Vector2(b.size.x * 0.5, b.size.y * 0.45)
	var webs_saved: Array = SaveManager.data.get("webs", [])
	if webs_saved.size() > 0:
		web_manager.from_save(webs_saved)
	spider.visible = spider_visible
	PerformanceManager.apply_settings()
	_build_menu()


func _process(delta: float) -> void:
	_cal_accum += delta
	if _cal_accum >= 5.0:
		SaveManager.note_calendar(_cal_accum)
		SaveManager.data["play_seconds"] = float(SaveManager.data.get("play_seconds", 0.0)) + _cal_accum
		SaveManager.mark_dirty()
		_cal_accum = 0.0
	if _hide_until > 0.0 and Time.get_unix_time_from_system() > _hide_until:
		_hide_until = 0.0
		set_spider_visible(true)
		SaveManager.set_setting("hide_until", 0)
	if sense:
		sense.tick(delta)
		if sense.fullscreen_suspected and bool(SaveManager.get_setting("auto_hide_fullscreen", true)):
			if spider_visible:
				set_spider_visible(false)
		if sense.luma_delta > 0.18 and spider and spider.ai:
			# Sudden local brightness change near the spider.
			if randf() < 0.4:
				spider.ai.notify_startle(spider.global_position + Vector2(randf_range(-20, 20), 30))
	if spider and spider.ai:
		spider.ai.paused = ai_paused


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_F9:
				open_nest()
			KEY_F10:
				set_spider_visible(not spider_visible)
			KEY_F8:
				take_photo("manual")
			KEY_F1:
				open_settings()
			KEY_ESCAPE:
				open_context_menu()


func is_night() -> bool:
	var h := Time.get_datetime_dict_from_system().hour
	return h >= 20 or h < 6


func nearest_insect(from: Vector2) -> Insect:
	if insect_manager:
		return insect_manager.nearest(from)
	return null


func alert_spider_prey(node: Node2D) -> void:
	if spider and spider.ai:
		spider.ai.notify_prey(node)


func mark_insect_seen(id: String) -> void:
	SaveManager.mark_insect_found(id)


func record_capture(prey: Node) -> void:
	if prey and prey.has_method("species_id"):
		SaveManager.mark_insect_caught(prey.species_id())


func record_exoskeleton(level: int, tint: Color) -> void:
	SaveManager.add_exoskeleton(level, tint)


func notify_web_break(seg: Node) -> void:
	if web_manager:
		web_manager.notify_break(seg)


func set_spider_visible(v: bool) -> void:
	spider_visible = v
	if spider:
		spider.visible = v
		spider.visible_to_user = v
	SaveManager.set_setting("spider_visible", v)
	DesktopManager.hide_spider_window_clicks(not v)


func hide_for_minutes(m: int) -> void:
	_hide_until = Time.get_unix_time_from_system() + float(m * 60)
	SaveManager.set_setting("hide_until", _hide_until)
	set_spider_visible(false)


func set_ai_paused(v: bool) -> void:
	ai_paused = v
	SaveManager.set_setting("ai_paused", v)


func take_photo(tag: String) -> void:
	if _photo_busy:
		return
	_photo_busy = true
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img:
		if spider:
			var c := DesktopManager.world_to_screen(spider.global_position)
			var r := 160
			var x := clampi(int(c.x) - r, 0, img.get_width() - 1)
			var y := clampi(int(c.y) - r, 0, img.get_height() - 1)
			var w := clampi(r * 2, 1, img.get_width() - x)
			var h := clampi(r * 2, 1, img.get_height() - y)
			img = img.get_region(Rect2i(x, y, w, h))
		var dir := ProjectSettings.globalize_path("user://photos")
		DirAccess.make_dir_recursive_absolute(dir)
		var fname := "%s_%d.png" % [tag, Time.get_unix_time_from_system()]
		var path := dir.path_join(fname)
		img.save_png(path)
		SaveManager.add_photo("user://photos/%s" % fname, tag)
	_photo_busy = false


func _build_menu() -> void:
	menu_popup = PopupMenu.new()
	menu_popup.name = "UmbraMenu"
	add_child(menu_popup)
	menu_popup.add_item("Abrir ninho", 1)
	menu_popup.add_item("Mostrar / esconder aranha", 2)
	menu_popup.add_item("Esconder 5 minutos", 3)
	menu_popup.add_item("Esconder 15 minutos", 4)
	menu_popup.add_separator()
	menu_popup.add_check_item("Pausar comportamento", 5)
	menu_popup.add_check_item("Sons", 6)
	menu_popup.add_check_item("Detecção de tela", 7)
	menu_popup.add_separator()
	menu_popup.add_item("Configurações", 8)
	menu_popup.add_item("Fotografar", 9)
	menu_popup.add_separator()
	menu_popup.add_item("Fechar Umbra", 10)
	menu_popup.id_pressed.connect(_on_menu)


func open_context_menu() -> void:
	if menu_popup == null:
		_build_menu()
	menu_popup.set_item_checked(menu_popup.get_item_index(5), ai_paused)
	menu_popup.set_item_checked(menu_popup.get_item_index(6), bool(SaveManager.get_setting("sound_enabled", true)))
	menu_popup.set_item_checked(menu_popup.get_item_index(7), bool(SaveManager.get_setting("screen_sense", false)))
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, false)
	menu_popup.position = DisplayServer.mouse_get_position()
	menu_popup.popup()
	if not menu_popup.popup_hide.is_connected(_restore_no_focus):
		menu_popup.popup_hide.connect(_restore_no_focus)


func _restore_no_focus() -> void:
	if DesktopManager.mode == DesktopManager.Mode.OVERLAY:
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)


func _on_menu(id: int) -> void:
	match id:
		1:
			open_nest()
		2:
			set_spider_visible(not spider_visible)
		3:
			hide_for_minutes(5)
		4:
			hide_for_minutes(15)
		5:
			set_ai_paused(not ai_paused)
		6:
			SaveManager.set_setting("sound_enabled", not bool(SaveManager.get_setting("sound_enabled", true)))
			AudioManager.apply_settings()
		7:
			sense.set_enabled(not sense.enabled)
		8:
			open_settings()
		9:
			take_photo("manual")
		10:
			quit_app()


func open_nest() -> void:
	if nest_window and is_instance_valid(nest_window):
		nest_window.popup()
		return
	var n := preload("res://scenes/interface/nest.tscn").instantiate()
	get_tree().root.add_child(n)
	nest_window = n
	n.visible = true


func open_settings() -> void:
	if settings_window and is_instance_valid(settings_window):
		settings_window.popup()
		return
	var s := preload("res://scenes/interface/settings.tscn").instantiate()
	get_tree().root.add_child(s)
	settings_window = s
	s.visible = true


func quit_app() -> void:
	SaveManager.save_now()
	get_tree().quit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		quit_app()
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		# Keep simulating while the user works in other programs.
		pass
