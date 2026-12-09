extends Window
## Independent Nest: calendar, personality, encyclopedia, photos, exuviae.

var _tabs: TabContainer
var _status: Label


func _ready() -> void:
	title = "Ninho — Umbra"
	size = Vector2i(940, 660)
	UiTheme.apply_window(self)
	close_requested.connect(func(): queue_free())
	_build()
	popup_centered()


func _build() -> void:
	var root := Panel.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_stylebox_override("panel", UiTheme.flat(UiTheme.bg(), 0, false))
	add_child(root)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.add_theme_constant_override("separation", 8)
	v.offset_left = 16
	v.offset_top = 12
	v.offset_right = -16
	v.offset_bottom = -12
	root.add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	var sp := GameManager.spider
	var name_s := sp.display_name if sp else "Umbra"
	var lvl := sp.level if sp else 1
	head.add_child(UiTheme.heading("%s  ·  Umbra minuta  ·  nível %d" % [name_s, lvl]))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(spacer)
	var photo_btn := UiTheme.button("Fotografar")
	photo_btn.pressed.connect(func(): GameManager.take_photo("manual"))
	head.add_child(photo_btn)
	_status = UiTheme.label(_status_line(), 13, UiTheme.muted())
	v.add_child(_status)
	_tabs = TabContainer.new()
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(_tabs)
	_tabs.add_child(_tab_home())
	_tabs.add_child(_tab_calendar())
	_tabs.add_child(_tab_personality())
	_tabs.add_child(_tab_bugs())
	_tabs.add_child(_tab_photos())
	_tabs.add_child(_tab_molts())
	_tabs.set_tab_title(0, "Casa")
	_tabs.set_tab_title(1, "Calendário")
	_tabs.set_tab_title(2, "Personalidade")
	_tabs.set_tab_title(3, "Insetos")
	_tabs.set_tab_title(4, "Álbum")
	_tabs.set_tab_title(5, "Exúvias")


func _status_line() -> String:
	var sp := GameManager.spider
	if sp == null or sp.ai == null:
		return "A aranha ainda não despertou."
	var h := int(sp.ai.hunger * 100.0)
	var e := int(sp.ai.energy * 100.0)
	var nut := sp.nutrition
	var need := sp.molt_threshold()
	var st := sp.ai.current_name()
	return "Estado %s    fome %d%%    energia %d%%    nutrição %.0f / %.0f    teias %d" % [
		st, h, e, nut, need, GameManager.web_manager.live_count() if GameManager.web_manager else 0
	]


func _tab_home() -> Control:
	var p := _panel()
	p.name = "Casa"
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 12)
	var sp := GameManager.spider
	v.add_child(UiTheme.label("Uma saltadora crepuscular original. Oito pernas com IK independente, teias de recuo e memória local.", 14, UiTheme.muted()))
	if sp:
		v.add_child(UiTheme.label("Nome", 12, UiTheme.muted()))
		var name_edit := LineEdit.new()
		name_edit.text = sp.display_name
		name_edit.placeholder_text = "Nome da aranha"
		name_edit.text_submitted.connect(func(t):
			sp.display_name = t
			SaveManager.set_setting("spider_name", t)
			SaveManager.mark_dirty()
		)
		v.add_child(name_edit)
		v.add_child(UiTheme.label(sp.personality.summary_line() if sp.personality else "", 15))
		var stats := HBoxContainer.new()
		stats.add_theme_constant_override("separation", 18)
		v.add_child(stats)
		stats.add_child(_stat_card("Nível", str(sp.level)))
		stats.add_child(_stat_card("Capturas", str(sp.personality.capture_count if sp.personality else 0)))
		stats.add_child(_stat_card("Saltos", str(sp.personality.jump_count if sp.personality else 0)))
		var days := 0
		var cal: Dictionary = SaveManager.data.get("calendar", {})
		days = cal.size()
		stats.add_child(_stat_card("Dias juntos", str(days)))
	var caps := DesktopManager.capabilities()
	v.add_child(UiTheme.label("Área de trabalho: %s  ·  %s  ·  transparência %s  ·  always-on-top %s" % [
		caps.get("os", "?"), caps.get("display_server", "?"),
		"sim" if caps.get("transparent", false) else "não",
		"sim" if caps.get("always_on_top", false) else "não",
	], 12, UiTheme.muted()))
	if str(caps.get("fallback_reason", "")) != "":
		v.add_child(UiTheme.label(str(caps["fallback_reason"]), 12, Color(0.85, 0.55, 0.35)))
	return p


func _stat_card(title: String, value: String) -> Panel:
	var p := Panel.new()
	p.custom_minimum_size = Vector2(140, 72)
	p.add_theme_stylebox_override("panel", UiTheme.flat(UiTheme.panel()))
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
	p.add_child(v)
	v.add_child(UiTheme.label(title, 11, UiTheme.muted()))
	v.add_child(UiTheme.label(value, 22, UiTheme.accent()))
	return p


func _tab_calendar() -> Control:
	var p := _panel()
	p.name = "Calendário"
	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
	p.add_child(scroll)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(v)
	v.add_child(UiTheme.label("Um registro por dia de convivência. Nada é enviado para a rede.", 13, UiTheme.muted()))
	var cal: Dictionary = SaveManager.data.get("calendar", {})
	var keys := cal.keys()
	keys.sort()
	keys.reverse()
	if keys.is_empty():
		v.add_child(UiTheme.label("Ainda não há dias registrados. Deixe a aranha viva no desktop."))
	for k in keys:
		var rec: Dictionary = cal[k]
		var secs := float(rec.get("active_seconds", 0.0))
		var mins := int(secs / 60.0)
		var ev: Array = rec.get("events", [])
		var line := "%s  —  %d min ativa" % [k, mins]
		if ev.size() > 0:
			line += "  ·  %d eventos" % ev.size()
		v.add_child(UiTheme.label(line, 14))
		for e in ev:
			v.add_child(UiTheme.label("    " + str(e.get("e", "")), 12, UiTheme.muted()))
	return p


func _tab_personality() -> Control:
	var p := _panel()
	p.name = "Personalidade"
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 12)
	v.add_theme_constant_override("separation", 8)
	p.add_child(v)
	v.add_child(UiTheme.label("Traços calculados a partir do comportamento real, não sorteados.", 13, UiTheme.muted()))
	var sp := GameManager.spider
	if sp == null or sp.personality == null:
		return p
	var scores: Dictionary = sp.personality.scores()
	for k in scores.keys():
		var row := HBoxContainer.new()
		v.add_child(row)
		var lab := UiTheme.label(str(k), 14)
		lab.custom_minimum_size = Vector2(130, 0)
		row.add_child(lab)
		var bar := ProgressBar.new()
		bar.min_value = 0
		bar.max_value = 1
		bar.value = float(scores[k])
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.show_percentage = false
		row.add_child(bar)
		row.add_child(UiTheme.label("%d%%" % int(float(scores[k]) * 100.0), 12, UiTheme.muted()))
	v.add_child(UiTheme.label(sp.personality.summary_line(), 16, UiTheme.accent()))
	var raw := sp.personality.to_dict()
	v.add_child(UiTheme.label("Olhou o cursor %d vezes · fugiu %d · capturou %d · teias %d" % [
		int(raw.get("look_count", 0)), int(raw.get("flee_count", 0)),
		int(raw.get("capture_count", 0)), int(raw.get("web_count", 0))
	], 12, UiTheme.muted()))
	return p


func _tab_bugs() -> Control:
	var p := _panel()
	p.name = "Insetos"
	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
	p.add_child(scroll)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(v)
	var found: Array = SaveManager.data.get("insects_found", [])
	var caught: Dictionary = SaveManager.data.get("insects_caught", {})
	for spec in GameManager.species_catalog:
		var sid := str(spec.get("id", ""))
		var seen: bool = found.has(sid)
		var n_caught := int(caught.get(sid, 0))
		var card := Panel.new()
		card.add_theme_stylebox_override("panel", UiTheme.flat(UiTheme.panel()))
		v.add_child(card)
		var cv := VBoxContainer.new()
		cv.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 10)
		card.add_child(cv)
		if seen:
			cv.add_child(UiTheme.label("%s  —  %s" % [spec.get("name", ""), spec.get("common_name", "")], 16, UiTheme.accent()))
			cv.add_child(UiTheme.label(str(spec.get("blurb", "")), 13))
			cv.add_child(UiTheme.label("Capturas: %d    nutrição %s    raridade %s" % [
				n_caught, str(spec.get("nutrition", 0)), str(spec.get("rarity", 0))
			], 12, UiTheme.muted()))
		else:
			cv.add_child(UiTheme.label("Silhueta desconhecida", 16, Color(0.25, 0.22, 0.2)))
			cv.add_child(UiTheme.label("Ainda não encontrada. Espécie %s." % str(spec.get("order", "")), 13, UiTheme.muted()))
	return p


func _tab_photos() -> Control:
	var p := _panel()
	p.name = "Álbum"
	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
	p.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(grid)
	var photos: Array = SaveManager.data.get("photos", [])
	if photos.is_empty():
		grid.add_child(UiTheme.label("Nenhuma fotografia ainda. Use F8 ou o botão Fotografar. Só a aranha e as teias entram no recorte — o desktop pessoal não é capturado."))
	var reversed: Array = photos.duplicate()
	reversed.reverse()
	for ph in reversed:
		var path := str(ph.get("path", ""))
		var box := VBoxContainer.new()
		grid.add_child(box)
		var tex_rect := TextureRect.new()
		tex_rect.custom_minimum_size = Vector2(240, 180)
		tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		if ResourceLoader.exists(path) or FileAccess.file_exists(path):
			var img := Image.new()
			var abs_path := ProjectSettings.globalize_path(path)
			if img.load(abs_path) == OK:
				tex_rect.texture = ImageTexture.create_from_image(img)
		box.add_child(tex_rect)
		box.add_child(UiTheme.label("%s  ·  %s" % [str(ph.get("tag", "")), str(ph.get("date", ""))], 11, UiTheme.muted()))
	return p


func _tab_molts() -> Control:
	var p := _panel()
	p.name = "Exúvias"
	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
	p.add_child(scroll)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(v)
	v.add_child(UiTheme.label("Cada troca de exoesqueleto vira uma peça. Conjuntos de sete mudam o material visual.", 13, UiTheme.muted()))
	var arr: Array = SaveManager.data.get("exoskeletons", [])
	if arr.is_empty():
		v.add_child(UiTheme.label("Nenhuma muda ainda. Alimente a aranha até a nutrição encher."))
	var i := 0
	var row: HBoxContainer
	for exo in arr:
		if i % 7 == 0:
			row = HBoxContainer.new()
			row.add_theme_constant_override("separation", 8)
			v.add_child(UiTheme.label("Conjunto %d" % int(exo.get("set", 0)), 14, UiTheme.accent()))
			v.add_child(row)
		var card := Panel.new()
		card.custom_minimum_size = Vector2(110, 90)
		var tint_a = exo.get("tint", [0.7, 0.6, 0.5])
		var col := Color(tint_a[0], tint_a[1], tint_a[2]) if tint_a is Array and tint_a.size() >= 3 else Color(0.6, 0.5, 0.4)
		var sb := UiTheme.flat(col.darkened(0.35))
		card.add_theme_stylebox_override("panel", sb)
		var cv := VBoxContainer.new()
		cv.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 6)
		card.add_child(cv)
		cv.add_child(UiTheme.label("Nível %s" % str(exo.get("level", "?")), 13))
		cv.add_child(UiTheme.label(str(exo.get("date", "")).substr(0, 10), 11, UiTheme.muted()))
		row.add_child(card)
		i += 1
	return p


func _panel() -> Panel:
	var p := Panel.new()
	p.add_theme_stylebox_override("panel", UiTheme.flat(Color(0.1, 0.09, 0.08, 0.5), 6, false))
	return p
