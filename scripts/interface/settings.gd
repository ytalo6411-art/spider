extends Window
## Independent settings window.

var _interval: SpinBox
var _interval_max: SpinBox
var _volume: HSlider
var _quality: OptionButton
var _overlay: CheckBox
var _sense: CheckBox
var _sound: CheckBox
var _fullscreen_hide: CheckBox
var _fps: SpinBox
var _tray: CheckBox


func _ready() -> void:
	title = "Umbra — Configurações"
	size = Vector2i(560, 620)
	UiTheme.apply_window(self)
	close_requested.connect(func(): queue_free())
	_build()
	popup_centered()


func _build() -> void:
	var root := Panel.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_stylebox_override("panel", UiTheme.flat(UiTheme.bg(), 0, false))
	add_child(root)
	var scroll := ScrollContainer.new()
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	scroll.offset_left = 18
	scroll.offset_top = 14
	scroll.offset_right = -18
	scroll.offset_bottom = -14
	root.add_child(scroll)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 10)
	scroll.add_child(v)
	v.add_child(UiTheme.heading("Desktop"))
	_overlay = _check("Janela transparente sobre o desktop (overlay)", str(SaveManager.get_setting("overlay_mode", "auto")) != "windowed")
	v.add_child(_overlay)
	_fullscreen_hide = _check("Esconder automaticamente em tela cheia (X11)", bool(SaveManager.get_setting("auto_hide_fullscreen", true)))
	v.add_child(_fullscreen_hide)
	_sense = _check("Detecção local de mudanças visuais (amostra 8×8, desligada por padrão)", bool(SaveManager.get_setting("screen_sense", false)))
	v.add_child(_sense)
	_tray = _check("Mostrar ícone no canto da tela", bool(SaveManager.get_setting("show_tray_widget", true)))
	v.add_child(_tray)
	v.add_child(UiTheme.heading("Sons"))
	_sound = _check("Ativar sons", bool(SaveManager.get_setting("sound_enabled", true)))
	v.add_child(_sound)
	v.add_child(UiTheme.label("Volume", 12, UiTheme.muted()))
	_volume = HSlider.new()
	_volume.min_value = 0
	_volume.max_value = 1
	_volume.step = 0.01
	_volume.value = float(SaveManager.get_setting("master_volume", 0.45))
	v.add_child(_volume)
	v.add_child(UiTheme.heading("Insetos"))
	var row := HBoxContainer.new()
	v.add_child(row)
	row.add_child(UiTheme.label("Intervalo mínimo (min)", 13))
	_interval = SpinBox.new()
	_interval.min_value = 1
	_interval.max_value = 120
	_interval.value = float(SaveManager.get_setting("insect_interval_min", 10))
	row.add_child(_interval)
	var row2 := HBoxContainer.new()
	v.add_child(row2)
	row2.add_child(UiTheme.label("Intervalo máximo (min)", 13))
	_interval_max = SpinBox.new()
	_interval_max.min_value = 2
	_interval_max.max_value = 180
	_interval_max.value = float(SaveManager.get_setting("insect_interval_max", 20))
	row2.add_child(_interval_max)
	v.add_child(UiTheme.heading("Desempenho"))
	_quality = OptionButton.new()
	_quality.add_item("Baixo (Intel HD)", 0)
	_quality.add_item("Médio", 1)
	_quality.add_item("Alto", 2)
	match str(SaveManager.get_setting("quality", "medium")):
		"low":
			_quality.select(0)
		"high":
			_quality.select(2)
		_:
			_quality.select(1)
	v.add_child(_quality)
	var row3 := HBoxContainer.new()
	v.add_child(row3)
	row3.add_child(UiTheme.label("FPS alvo quando ativa", 13))
	_fps = SpinBox.new()
	_fps.min_value = 10
	_fps.max_value = 60
	_fps.value = float(SaveManager.get_setting("target_fps", 30))
	row3.add_child(_fps)
	v.add_child(UiTheme.label("No modo baixo o pelo é reduzido, sombras continuam desligadas e o FPS cai quando ela está parada.", 12, UiTheme.muted()))
	var apply := UiTheme.button("Aplicar")
	apply.pressed.connect(_apply)
	v.add_child(apply)
	var reset := UiTheme.button("Reposicionar aranha no centro")
	reset.pressed.connect(func():
		if GameManager.spider:
			var b := DesktopManager.world_bounds()
			GameManager.spider.global_position = Vector2(b.size.x * 0.5, b.size.y * 0.5)
	)
	v.add_child(reset)
	var caps := DesktopManager.capabilities()
	v.add_child(UiTheme.label("Servidor: %s  sessão: %s  monitores: %s" % [
		caps.get("display_server", "?"), caps.get("session", "?"), str(caps.get("screens", 1))
	], 12, UiTheme.muted()))


func _check(txt: String, on: bool) -> CheckBox:
	var c := CheckBox.new()
	c.text = txt
	c.button_pressed = on
	c.add_theme_color_override("font_color", UiTheme.text())
	return c


func _apply() -> void:
	SaveManager.set_setting("overlay_mode", "auto" if _overlay.button_pressed else "windowed")
	DesktopManager.set_overlay(_overlay.button_pressed)
	SaveManager.set_setting("auto_hide_fullscreen", _fullscreen_hide.button_pressed)
	SaveManager.set_setting("screen_sense", _sense.button_pressed)
	if GameManager.sense:
		GameManager.sense.set_enabled(_sense.button_pressed)
	SaveManager.set_setting("show_tray_widget", _tray.button_pressed)
	SaveManager.set_setting("sound_enabled", _sound.button_pressed)
	SaveManager.set_setting("master_volume", _volume.value)
	AudioManager.apply_settings()
	SaveManager.set_setting("insect_interval_min", _interval.value)
	SaveManager.set_setting("insect_interval_max", max(_interval.value, _interval_max.value))
	var q := ["low", "medium", "high"][_quality.selected]
	SaveManager.set_setting("quality", q)
	SaveManager.set_setting("target_fps", _fps.value)
	PerformanceManager.apply_settings()
	SaveManager.save_now()
	queue_free()
