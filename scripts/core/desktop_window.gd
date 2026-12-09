extends Node
## Main overlay scene: 2D world, photoreal spider, webs, insects, tray widget.

@onready var world: Node2D = $World2D
@onready var ui: CanvasLayer = $UI

var spider: SpiderController
var webs: WebManager
var insects: InsectManager
var tray: Control


func _ready() -> void:
	get_viewport().transparent_bg = true
	webs = WebManager.new()
	webs.name = "Webs"
	world.add_child(webs)
	insects = InsectManager.new()
	insects.name = "Insects"
	world.add_child(insects)
	spider = SpiderController.new()
	spider.name = "Spider"
	world.add_child(spider)
	DesktopManager.setup(get_window(), spider)
	GameManager.register_world(world, spider, webs, insects)
	_build_tray()
	_tint_windowed_bg()


func _tint_windowed_bg() -> void:
	if DesktopManager.mode == DesktopManager.Mode.WINDOWED:
		var bg := ColorRect.new()
		bg.color = Color(0.12, 0.18, 0.12, 1)
		bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ui.add_child(bg)
		ui.move_child(bg, 0)


func _build_tray() -> void:
	if not bool(SaveManager.get_setting("show_tray_widget", true)):
		return
	tray = Panel.new()
	tray.name = "TrayWidget"
	tray.custom_minimum_size = Vector2(36, 36)
	tray.size = Vector2(36, 36)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.12, 0.1, 0.08, 0.82)
	sb.corner_radius_top_left = 8
	sb.corner_radius_top_right = 8
	sb.corner_radius_bottom_right = 8
	sb.corner_radius_bottom_left = 8
	sb.border_width_left = 1
	sb.border_width_top = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 1
	sb.border_color = Color(0.72, 0.48, 0.28, 0.7)
	tray.add_theme_stylebox_override("panel", sb)
	var btn := Button.new()
	btn.text = "◉"
	btn.tooltip_text = "Umbra — clique para o menu"
	btn.set_anchors_preset(Control.PRESET_FULL_RECT)
	btn.flat = true
	btn.add_theme_color_override("font_color", Color(0.85, 0.7, 0.5))
	btn.pressed.connect(func(): GameManager.open_context_menu())
	tray.add_child(btn)
	ui.add_child(tray)
	_place_tray()


func _place_tray() -> void:
	if tray == null:
		return
	var sz := get_viewport().get_visible_rect().size
	tray.position = Vector2(sz.x - 48, sz.y - 48)
	GameManager.tray_rect = Rect2(tray.position, tray.size)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_SIZE_CHANGED:
		_place_tray()
	elif what == NOTIFICATION_WM_CLOSE_REQUEST:
		GameManager.quit_app()
