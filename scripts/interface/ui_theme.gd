class_name UiTheme
extends RefCounted
## Shared dark bronze theme for Nest and Settings.


static func accent() -> Color:
	return Color(0.78, 0.54, 0.32)


static func bg() -> Color:
	return Color(0.08, 0.07, 0.06, 0.98)


static func panel() -> Color:
	return Color(0.13, 0.11, 0.09, 0.94)


static func text() -> Color:
	return Color(0.93, 0.89, 0.82)


static func muted() -> Color:
	return Color(0.58, 0.52, 0.46)


static func apply_window(w: Window) -> void:
	w.min_size = Vector2i(720, 480)
	w.unresizable = false
	w.always_on_top = true
	w.transient = true
	w.exclusive = false
	w.popup_window = true
	var theme := Theme.new()
	theme.set_color("font_color", "Label", text())
	theme.set_color("font_color", "Button", text())
	w.theme = theme


static func flat(color: Color, radius: int = 8, border: bool = true) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_right = radius
	sb.corner_radius_bottom_left = radius
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	if border:
		sb.border_width_left = 1
		sb.border_width_top = 1
		sb.border_width_right = 1
		sb.border_width_bottom = 1
		sb.border_color = Color(0.72, 0.48, 0.28, 0.35)
	return sb


static func label(txt: String, size: int = 14, color: Color = Color(0.93, 0.89, 0.82)) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_color_override("font_color", color)
	l.add_theme_font_size_override("font_size", size)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


static func heading(txt: String) -> Label:
	return label(txt, 22, accent())


static func button(txt: String) -> Button:
	var b := Button.new()
	b.text = txt
	b.add_theme_stylebox_override("normal", flat(Color(0.18, 0.14, 0.11)))
	b.add_theme_stylebox_override("hover", flat(Color(0.26, 0.18, 0.12)))
	b.add_theme_stylebox_override("pressed", flat(Color(0.32, 0.22, 0.14)))
	b.add_theme_color_override("font_color", text())
	return b
