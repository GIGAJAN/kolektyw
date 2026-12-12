# Title screen, pause menu, settings and credits (our own, PS1 mood; look rules: docs/MOODBOARD.md "Menus").
# Autoload "Menu". Everything is built in code from Palette colours and data/menu.json; text stays sharp
# (layer 50 is above the retro pass, which only pixelates the 3D picture behind).
# The title sits on top of the live place (foggy first view) with the game paused; Esc during play opens the pause menu.
extends CanvasLayer

const GameData := preload("res://scripts/game_data.gd")
const SETTINGS_PATH := "user://settings.json"

var _cfg: Dictionary
var _set_cfg: Dictionary
var _root: Control
var _box: VBoxContainer
var _mode := ""  # "", "title", "pause"
var _settings := {}
var _font: SystemFont

func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS  # must keep working while the game is paused
	var d := GameData.load_data("menu")
	_cfg = d["MENU"] as Dictionary
	_set_cfg = d["SETTINGS"] as Dictionary
	_font = SystemFont.new()
	_font.font_names = PackedStringArray(["Consolas", "Courier New", "monospace"])
	_font.font_weight = 700
	_load_settings()
	_apply_settings()
	if DisplayServer.get_name() == "headless":
		return  # smoke tests play straight away
	# Wait until Places has put the saved place on screen, then show the title over it.
	await get_tree().process_frame
	await get_tree().process_frame
	open_title()

# ---- settings ----

func _load_settings() -> void:
	_settings = {
		"volume": float(_set_cfg["volume"]["def"]),
		"mouse": float(_set_cfg["mouse"]["def"]),
		"retro": bool(_set_cfg["retro"]["def"]),
	}
	if FileAccess.file_exists(SETTINGS_PATH):
		var p: Variant = JSON.parse_string(FileAccess.get_file_as_string(SETTINGS_PATH))
		if p is Dictionary:
			for k in _settings.keys():
				if p.has(k) and typeof(p[k]) == typeof(_settings[k]):
					_settings[k] = p[k]

func _save_settings() -> void:
	var f := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(_settings))
		f.close()

func _apply_settings() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(0.0001, float(_settings["volume"]))))
	Engine.set_meta("mouse_mult", float(_settings["mouse"]))  # read by player.gd
	Engine.set_meta("retro_on", bool(_settings["retro"]))  # read by retro_pass.gd
	for n in get_tree().get_nodes_in_group("retro_pass"):
		n.call("set_user_enabled", bool(_settings["retro"]))

# ---- open / close ----

func open_title() -> void:
	_mode = "title"
	_show_root(true)
	_home()

func open_pause() -> void:
	_mode = "pause"
	_show_root(false)
	_home()

func _show_root(title: bool) -> void:
	if _root != null:
		_root.queue_free()
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var v: Dictionary = _cfg["vignette"]
	var grad := Gradient.new()
	var dark := Palette.FOG_CELLAR.darkened(0.6)
	grad.offsets = PackedFloat32Array([0.0, float(v["midAt"]), 1.0])
	grad.colors = PackedColorArray([_a(dark, float(v["center"])), _a(dark, float(v["mid"])), _a(dark, float(v["edge"]))])
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)  # radial reaches the edge at the left/right middle, corners fall off fully
	gt.width = 256
	gt.height = 256
	var vig := TextureRect.new()
	vig.texture = gt
	vig.stretch_mode = TextureRect.STRETCH_SCALE
	vig.set_anchors_preset(Control.PRESET_FULL_RECT)
	vig.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(vig)
	if not title:
		var dim := ColorRect.new()  # pause: the game behind is dimmed a bit more
		dim.color = _a(Palette.FOG_CELLAR, 0.45)
		dim.set_anchors_preset(Control.PRESET_FULL_RECT)
		dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 10)
	_box.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(_box)

func _close() -> void:
	_mode = ""
	if _root != null:
		_root.queue_free()
		_root = null
	get_tree().paused = false
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED  # the game wants the mouse back

func _a(c: Color, a: float) -> Color:
	return Color(c.r, c.g, c.b, a)

func _input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not (event as InputEventKey).pressed or (event as InputEventKey).echo:
		return
	if (event as InputEventKey).physical_keycode != KEY_ESCAPE:
		return
	if _mode == "":
		var places := get_node_or_null("/root/Places")
		if places == null or not places.fading:
			open_pause()
	elif _mode == "pause":
		if _in_sub:
			_home()
		else:
			_close()
	elif _in_sub:
		_home()

# ---- screens ----

var _in_sub := false

func _clear() -> void:
	_in_sub = false
	for c in _box.get_children():
		c.queue_free()
		_box.remove_child(c)

func _home() -> void:
	_clear()
	var first: Button
	if _mode == "title":
		_heading()
		var saved: bool = get_node("/root/GameState").has_save()
		first = _button(_cfg["buttons"]["newGame"], _on_new, not saved)
		var cont := _button(_cfg["buttons"]["continue"], _on_continue, saved)
		cont.disabled = not saved
		_button(_cfg["buttons"]["settings"], _settings_screen, false)
		_button(_cfg["buttons"]["credits"], _credits_screen, false)
		_button(_cfg["buttons"]["quit"], func(): get_tree().quit(), false)
		if saved:
			first = cont
	else:
		_label(_cfg["texts"]["pause"], 30, Palette.BRASS)
		first = _button(_cfg["buttons"]["resume"], _close, true)
		_button(_cfg["buttons"]["settings"], _settings_screen, false)
		_button(_cfg["buttons"]["toMenu"], func():
			get_node("/root/GameState").save_game()
			open_title(), false)
	first.grab_focus()

func _heading() -> void:
	var t := _label(_cfg["title"], int(_cfg["titleSize"]), Palette.TEXT_PAPER)
	t.add_theme_constant_override("outline_size", 0)
	t.set_meta("spacing", int(_cfg["titleSpacing"]))
	# Wide letter-spacing: a font variation spaces every glyph.
	var fv := FontVariation.new()
	fv.base_font = _font
	fv.spacing_glyph = int(_cfg["titleSpacing"])
	t.add_theme_font_override("font", fv)
	var rule := ColorRect.new()
	rule.color = Palette.COPPER
	rule.custom_minimum_size = Vector2(420, 3)
	_box.add_child(rule)
	var sub := _label(String(_cfg["subtitle"]).to_upper(), 16, Palette.TEXT_PAPER)
	sub.modulate.a = 0.8
	var fv2 := FontVariation.new()
	fv2.base_font = _font
	fv2.spacing_glyph = 4
	sub.add_theme_font_override("font", fv2)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 18)
	_box.add_child(gap)

func _on_new() -> void:
	var gs := get_node("/root/GameState")
	if gs.has_save():
		_confirm_new()
	else:
		_start_new()

func _confirm_new() -> void:
	_clear()
	_label(_cfg["texts"]["confirmNew"], 18, Palette.BRASS)
	var yes := _button(_cfg["buttons"]["confirmYes"], _start_new, true)
	_button(_cfg["buttons"]["back"], _home, false)
	yes.grab_focus()

func _start_new() -> void:
	var gs := get_node("/root/GameState")
	DirAccess.remove_absolute(SAVE_PATH_ABS())
	gs.reset_state()
	_close()
	await get_node("/root/Places").go("cellar", "", true)

func SAVE_PATH_ABS() -> String:
	return "user://save.json"

func _on_continue() -> void:
	_close()  # Places already put the saved place on screen at launch

func _settings_screen() -> void:
	_clear()
	_in_sub = true
	_label(_cfg["texts"]["settings"], 30, Palette.BRASS)
	var panel := _panel()
	var s_vol: Dictionary = _set_cfg["volume"]
	var s_mouse: Dictionary = _set_cfg["mouse"]
	var first := _slider(panel, s_vol, "volume")
	_slider(panel, s_mouse, "mouse")
	var cb := CheckBox.new()
	cb.text = String(_set_cfg["retro"]["label"])
	cb.button_pressed = bool(_settings["retro"])
	cb.add_theme_font_override("font", _font)
	cb.add_theme_font_size_override("font_size", int(_cfg["fontSize"]))
	for c in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		cb.add_theme_color_override(c, Palette.BRASS if c != "font_color" else Palette.TEXT_PAPER)
	cb.toggled.connect(func(on: bool):
		_settings["retro"] = on
		_apply_settings()
		_save_settings())
	panel.add_child(cb)
	var back := _button(_cfg["buttons"]["back"], _home, true)
	first.grab_focus()
	back.focus_neighbor_top = back.get_path_to(cb)

func _slider(parent: Control, def: Dictionary, key: String) -> HSlider:
	var row := VBoxContainer.new()
	parent.add_child(row)
	var lab := Label.new()
	lab.add_theme_font_override("font", _font)
	lab.add_theme_font_size_override("font_size", int(_cfg["fontSize"]) - 2)
	lab.add_theme_color_override("font_color", Palette.TEXT_PAPER)
	row.add_child(lab)
	var sl := HSlider.new()
	sl.min_value = float(def["min"])
	sl.max_value = float(def["max"])
	sl.step = float(def["step"])
	sl.value = float(_settings[key])
	sl.custom_minimum_size = Vector2(300, 22)
	sl.add_theme_stylebox_override("slider", _flat(Palette.FLOOR_DARK, Palette.WOOD, 0, 6))
	sl.add_theme_stylebox_override("grabber_area", _flat(Palette.BRASS, Palette.BRASS, 0, 6))
	sl.add_theme_stylebox_override("grabber_area_highlight", _flat(Palette.BRASS, Palette.BRASS, 0, 6))
	var upd := func(v: float): lab.text = "%s: %s" % [def["label"], String.num(v, 2).rstrip("0").rstrip(".")]
	upd.call(sl.value)
	sl.value_changed.connect(func(v: float):
		_settings[key] = v
		upd.call(v)
		_apply_settings()
		_save_settings())
	row.add_child(sl)
	return sl

func _credits_screen() -> void:
	_clear()
	_in_sub = true
	_label(_cfg["texts"]["credits"], 30, Palette.BRASS)
	var panel := _panel()
	for e in (GameData.load_data("credits")["CREDITS"] as Array):
		if e.has("big"):
			_text_in(panel, e["big"], 26, Palette.BRASS)
		elif e.has("head"):
			_text_in(panel, e["head"], 18, Palette.BRASS)
		elif e.has("line"):
			_text_in(panel, e["line"], 15, Palette.TEXT_PAPER)
		elif e.has("small"):
			_text_in(panel, e["small"], 12, Palette.TEXT_PAPER)
		else:
			var g := Control.new()
			g.custom_minimum_size = Vector2(0, 6)
			panel.add_child(g)
	_button(_cfg["buttons"]["back"], _home, true).grab_focus()

func _text_in(parent: Control, text: String, size: int, col: Color) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", _font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(520, 0)
	parent.add_child(l)

# ---- widgets ----

func _panel() -> VBoxContainer:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", _flat(Palette.PANEL_DARK, Palette.WOOD, 2, 0, 18))
	_box.add_child(pc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	pc.add_child(v)
	return v

func _flat(fill: Color, border: Color, bw: int, minh := 0, pad := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()  # square corners, no gloss, no shadow
	s.bg_color = fill
	s.border_color = border
	s.set_border_width_all(bw)
	if minh > 0:
		s.content_margin_top = minh / 2.0
		s.content_margin_bottom = minh / 2.0
	if pad > 0:
		s.set_content_margin_all(pad)
	return s

func _label(text: String, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", _font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_box.add_child(l)
	return l

# Flat dark button; the main action is brass. Hover/focus only changes the colour.
func _button(text: String, cb: Callable, primary: bool) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(float(_cfg["buttonWidth"]), float(_cfg["buttonHeight"]))
	b.add_theme_font_override("font", _font)
	b.add_theme_font_size_override("font_size", int(_cfg["fontSize"]))
	var fill := Palette.BRASS if primary else Palette.PANEL_DARK
	var txt := Palette.PANEL_DARK if primary else Palette.TEXT_PAPER
	var hover_fill := Palette.BRASS if not primary else Palette.TORCH_BULB
	var hover_txt := Palette.PANEL_DARK
	b.add_theme_stylebox_override("normal", _flat(fill, Palette.WOOD, 2))
	b.add_theme_stylebox_override("hover", _flat(hover_fill, Palette.BRASS, 2))
	b.add_theme_stylebox_override("focus", _flat(hover_fill, Palette.BRASS, 2))
	b.add_theme_stylebox_override("pressed", _flat(hover_fill, Palette.BRASS, 2))
	b.add_theme_stylebox_override("disabled", _flat(Palette.PANEL_DARK, Palette.WOOD_DARK, 2))
	for c in ["font_color", "font_pressed_color"]:
		b.add_theme_color_override(c, txt)
	for c in ["font_hover_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(c, hover_txt)
	b.add_theme_color_override("font_disabled_color", Palette.CONCRETE_DARK)
	b.pressed.connect(cb)
	_box.add_child(b)
	return b
