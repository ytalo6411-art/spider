class_name ScreenSense
extends Node
## Privacy-first environment sense. Pixel sampling is OFF by default and discarded immediately.

var enabled: bool = false
var last_luma: float = -1.0
var luma_delta: float = 0.0
var fullscreen_suspected: bool = false
var focus_changed: bool = false
var _focus_id: int = 0
var _accum: float = 0.0


func _ready() -> void:
	enabled = bool(SaveManager.get_setting("screen_sense", false))


func set_enabled(on: bool) -> void:
	enabled = on
	SaveManager.set_setting("screen_sense", on)
	last_luma = -1.0


func tick(delta: float) -> void:
	_accum += delta
	if _accum < 0.8:
		return
	_accum = 0.0
	_check_fullscreen()
	if not enabled:
		luma_delta = 0.0
		return
	_sample_local()


func _check_fullscreen() -> void:
	fullscreen_suspected = false
	if OS.get_name() != "Linux":
		return
	if not bool(SaveManager.get_setting("auto_hide_fullscreen", true)):
		return
	# X11 hint via xprop; never capture pixels here.
	if DesktopManager.wayland:
		return
	if OS.execute("which", ["xprop"], [], true) != 0:
		return
	var out: Array = []
	OS.execute("xprop", ["-root", "_NET_ACTIVE_WINDOW"], out, true)
	if out.is_empty():
		return
	var line := str(out[0])
	var id := _extract_hex_id(line)
	if id == "":
		return
	var st: Array = []
	OS.execute("xprop", ["-id", id, "_NET_WM_STATE"], st, true)
	var text := "" if st.is_empty() else str(st[0])
	fullscreen_suspected = text.contains("_NET_WM_STATE_FULLSCREEN")
	var hid := id.hash()
	focus_changed = hid != _focus_id
	_focus_id = hid


func _extract_hex_id(line: String) -> String:
	var i := line.find("0x")
	if i < 0:
		return ""
	return line.substr(i).strip_edges().split(" ")[0]


func _sample_local() -> void:
	# Tiny optional sample near the spider, never the full desktop, never uploaded.
	if OS.get_name() != "Linux" or DesktopManager.wayland:
		return
	if GameManager.spider == null:
		return
	if OS.execute("which", ["import"], [], true) != 0:
		return
	var sp := DesktopManager.world_to_screen(GameManager.spider.global_position)
	var gp := DisplayServer.screen_get_position(0) + Vector2i(int(sp.x), int(sp.y))
	var path := OS.get_cache_dir().path_join("umbra_px.png")
	var geom := "8x8+%d+%d" % [gp.x, gp.y]
	var err := OS.execute("import", ["-silent", "-window", "root", "-crop", geom, path], [], true)
	if err != 0:
		return
	if not FileAccess.file_exists(path):
		return
	var img := Image.new()
	if img.load(path) != OK:
		DirAccess.remove_absolute(path)
		return
	var acc := 0.0
	var n := 0
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			acc += c.get_luminance()
			n += 1
	img = Image.new()  # drop
	DirAccess.remove_absolute(path)
	if n == 0:
		return
	var luma := acc / float(n)
	if last_luma >= 0.0:
		luma_delta = abs(luma - last_luma)
	last_luma = luma
	# Data already discarded.
