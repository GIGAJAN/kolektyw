# Title screen, pause menu, settings and credits (our own, PS1 mood; look rules: docs/MOODBOARD.md "Menus").
# Autoload "Menu". Built in code from Palette colours and data/menu.json. On purpose it looks hand-made and ragged:
# pinned-up scraps (menu_scrap.gd), torn sheets (menu_sheet.gd), a stencilled title (all drawn by menu_art.gd).
# Text stays sharp (layer 50 is above the retro pass, which only pixelates the 3D picture behind).
# The title sits on top of the live place (foggy first view) with the game paused; Esc during play opens the pause menu.
extends CanvasLayer

const GameData := preload("res://scripts/game_data.gd")
const MenuArt := preload("res://scripts/menu_art.gd")
const MenuScrap := preload("res://scripts/menu_scrap.gd")
const MenuSheet := preload("res://scripts/menu_sheet.gd")
const MenuKeys := preload("res://scripts/menu_keys.gd")
const NetLobby := preload("res://scripts/net_lobby.gd")
const ControlsScript := preload("res://scripts/controls.gd")
const SETTINGS_PATH := "user://settings.json"

var _cfg: Dictionary
var _set_cfg: Dictionary
var _root: Control
var _box: VBoxContainer
var _mode := ""  # "", "title", "pause"
var _settings := {}
var _font: Font      # handwriting (marker)
var _type_font: Font # typewriter
var _stencil: Font   # stencilled plate words
var _lobby: RefCounted  # the "Gra ze znajomymi" screen, made on first use
var _n := 0          # how many scraps are on this screen (picks the kind of scrap)

func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS  # must keep working while the game is paused
	var d := GameData.load_data("menu")
	_cfg = d["MENU"] as Dictionary
	_set_cfg = d["SETTINGS"] as Dictionary
	# System fonts only (nothing shipped, no licence): handwriting, typewriter and a heavy plate font, with plain fallbacks.
	var hand := SystemFont.new()
	hand.font_names = PackedStringArray(["Segoe Print", "Ink Free", "Bradley Hand", "Marker Felt", "Comic Sans MS", "sans-serif"])
	hand.font_weight = 700
	_font = hand
	var tw := SystemFont.new()
	tw.font_names = PackedStringArray(["Courier New", "Courier", "Consolas", "monospace"])
	tw.font_weight = 700
	_type_font = tw
	var st := SystemFont.new()
	st.font_names = PackedStringArray(["Impact", "Arial Black", "Haettenschweiler", "sans-serif"])
	var sv := FontVariation.new()
	sv.base_font = st
	sv.spacing_glyph = 3
	_stencil = sv
	_load_settings()
	ControlsScript.register(_settings["keys"] as Dictionary)  # all game keys live in the InputMap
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
		"invertY": bool(_set_cfg["invertY"]["def"]),
		"headBob": float(_set_cfg["headBob"]["def"]),
		"tilt": bool(_set_cfg["tilt"]["def"]),
		"sprintFov": bool(_set_cfg["sprintFov"]["def"]),
		"landDip": bool(_set_cfg["landDip"]["def"]),
		"fov": float(_set_cfg["fov"]["def"]),
		"dot": bool(_set_cfg["dot"]["def"]),
		"keys": {},  # own key choices: action id -> physical keycode (only those that differ from the defaults)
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
	# Comfort (motion sickness) options, read by player.gd and interact_hud.gd:
	Engine.set_meta("invert_y", bool(_settings["invertY"]))
	Engine.set_meta("bob_scale", float(_settings["headBob"]) / 100.0)
	Engine.set_meta("tilt_on", bool(_settings["tilt"]))
	Engine.set_meta("sprint_fov_on", bool(_settings["sprintFov"]))
	Engine.set_meta("dip_on", bool(_settings["landDip"]))
	Engine.set_meta("fov", float(_settings["fov"]))
	Engine.set_meta("center_dot", bool(_settings["dot"]))
	get_tree().call_group("center_dot", "refresh")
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
	get_tree().call_group("center_dot", "hide")  # no aiming dot over the menu
	get_tree().call_group("debug_hud", "hide")  # the debug line "WINDA, etap..." must not show over the menu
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
	gt.fill_from = Vector2(0.62, 0.5)  # the clear spot sits right of centre: the notes hang on the dark left
	gt.fill_to = Vector2(1.12, 0.5)
	gt.width = 256
	gt.height = 256
	var vig := TextureRect.new()
	vig.texture = gt
	vig.stretch_mode = TextureRect.STRETCH_SCALE
	vig.set_anchors_preset(Control.PRESET_FULL_RECT)
	vig.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(vig)
	var wall := Gradient.new()  # extra shade behind the notes so the text reads on any place
	wall.offsets = PackedFloat32Array([0.0, 1.0])
	wall.colors = PackedColorArray([_a(dark, 0.62), _a(dark, 0.0)])
	var wt := GradientTexture2D.new()
	wt.gradient = wall
	wt.fill_from = Vector2(0.0, 0.5)
	wt.fill_to = Vector2(0.62, 0.5)
	wt.width = 128
	wt.height = 8
	var shade := TextureRect.new()
	shade.texture = wt
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(shade)
	if not title:
		var dim := ColorRect.new()  # pause: the game behind is dimmed a bit more
		dim.color = _a(Palette.FOG_CELLAR, 0.45)
		dim.set_anchors_preset(Control.PRESET_FULL_RECT)
		dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_root.add_child(dim)
	else:
		_root.add_child(_tally())
	var margin := MarginContainer.new()  # pinned to the left like a notice on a wall, not centred
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 92)
	margin.add_theme_constant_override("margin_top", 40)
	margin.add_theme_constant_override("margin_right", 40)
	margin.add_theme_constant_override("margin_bottom", 30)
	_root.add_child(margin)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 0)
	margin.add_child(_box)

# Chalk tally marks scratched low on the right wall.
func _tally() -> Control:
	var d := Control.new()
	d.set_anchors_preset(Control.PRESET_FULL_RECT)
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	d.draw.connect(func():
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		var chalk := _a(Palette.TEXT_PAPER, 0.5)
		var o := Vector2(d.size.x - 250.0, d.size.y - 120.0)
		for g in 2:
			var gx := o.x + g * 96.0
			for i in 4:
				var x := gx + i * 15.0 + rng.randf_range(-2.0, 2.0)
				d.draw_polyline(PackedVector2Array([Vector2(x, o.y + rng.randf_range(-3, 3)), Vector2(x + rng.randf_range(-3, 3), o.y + 46.0)]), chalk, 3.0)
			d.draw_polyline(PackedVector2Array([Vector2(gx - 8.0, o.y + 40.0), Vector2(gx + 28.0, o.y + 22.0), Vector2(gx + 66.0, o.y + 4.0)]), chalk, 3.0))
	return d

func _close() -> void:
	_mode = ""
	if _root != null:
		_root.queue_free()
		_root = null
	get_tree().paused = false
	get_tree().call_group("debug_hud", "show")
	get_tree().call_group("center_dot", "refresh")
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
	_n = 0
	for c in _box.get_children():
		c.queue_free()
		_box.remove_child(c)

# Everything hangs from the left edge, only as wide as it needs to be.
func _add(c: Control) -> Control:
	c.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_box.add_child(c)
	return c

func _gap(h: float) -> void:
	var g := Control.new()
	g.custom_minimum_size = Vector2(0, h)
	_box.add_child(g)

func _home() -> void:
	_clear()
	var first: Button
	if _mode == "title":
		_heading()
		var gs := get_node("/root/GameState")
		var guest: bool = gs.net_guest   # a guest plays in the host's cellar: New game would wipe it (#567)
		var saved: bool = gs.has_save() or guest
		first = _button(_cfg["buttons"]["newGame"], _on_new, not saved)
		first.disabled = guest
		var cont := _button(_cfg["buttons"]["continue"], _on_continue, saved)
		cont.disabled = not saved
		if guest:
			_note(String(_cfg["texts"]["guestNoNew"]), 15, "paper", 1.2, 10, 61)
		_button(_cfg["buttons"]["friends"], _friends_screen, false)
		_button(_cfg["buttons"]["settings"], _settings_screen, false)
		_button(_cfg["buttons"]["keys"], _keys_screen, false)
		_button(_cfg["buttons"]["credits"], _credits_screen, false)
		_button(_cfg["buttons"]["quit"], func(): get_tree().quit(), false)
		if saved:
			first = cont
	else:
		_gap(70)
		_note(String(_cfg["texts"]["pause"]), 34, "tape", -2.5, 6, 31)
		_gap(14)
		first = _button(_cfg["buttons"]["resume"], _close, true)
		_button(_cfg["buttons"]["settings"], _settings_screen, false)
		_button(_cfg["buttons"]["keys"], _keys_screen, false)
		_button(_cfg["buttons"]["toMenu"], func():
			get_node("/root/GameState").save_game()
			open_title(), false)
	first.grab_focus()

# A piece of text on its own scrap (tape strip, paper...), tilted by `deg`, hung `indent` px from the left.
func _note(text: String, size: int, kind: String, deg: float, indent: float, rnd_seed: int, font: Font = null, ink: Color = Palette.PANEL_DARK) -> Control:
	var f: Font = font if font != null else _font
	var tw := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var art := MenuArt.scrap(kind, int(tw) + 44, size + 24, rnd_seed)
	var tex: ImageTexture = art["tex"]
	var holder := Control.new()
	holder.custom_minimum_size = tex.get_size() + Vector2(indent + 10.0, 14.0)
	var tr := TextureRect.new()
	tr.texture = tex
	tr.position = Vector2(indent, 7)
	tr.size = tex.get_size()
	tr.pivot_offset = tex.get_size() * 0.5
	tr.rotation = deg_to_rad(deg)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(tr)
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", ink)
	l.size = tex.get_size()
	l.position = Vector2.ZERO
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.add_child(l)
	var wear := TextureRect.new()
	wear.texture = art["wear"]
	wear.size = tex.get_size()
	wear.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.add_child(wear)
	_add(holder)
	return holder

func _heading() -> void:
	var plate := MenuArt.title_plate(String(_cfg["title"]), 4)
	var holder := Control.new()
	holder.custom_minimum_size = plate.get_size() + Vector2(24, 20)
	var tr := TextureRect.new()
	tr.texture = plate
	tr.position = Vector2(8, 10)
	tr.size = plate.get_size()
	tr.pivot_offset = plate.get_size() * 0.5
	tr.rotation = deg_to_rad(-1.6)  # the plate hangs a bit crooked
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(tr)
	_add(holder)
	_note(String(_cfg["subtitle"]), 20, "tape", 1.1, 150, 9, _type_font, Palette.FOG_CELLAR)
	_gap(16)

# "Gra ze znajomymi" (#546): the room screen lives in net_lobby.gd.
func _friends_screen() -> void:
	if _lobby == null:
		_lobby = NetLobby.new(self)
	_lobby.open()

func _on_new() -> void:
	var gs := get_node("/root/GameState")
	if gs.net_guest:
		return
	if gs.has_save():
		_confirm_new()
	else:
		_start_new()

func _confirm_new() -> void:
	_clear()
	_gap(60)
	_note(String(_cfg["texts"]["confirmNew"]), 22, "paper", -1.4, 8, 41)
	_gap(14)
	var yes := _button(_cfg["buttons"]["confirmYes"], _start_new, true)
	_button(_cfg["buttons"]["back"], _home, false)
	yes.grab_focus()

func _start_new() -> void:
	var gs := get_node("/root/GameState")
	if gs.net_guest:
		return   # never wipe the host's cellar from a guest's menu (net_state.gd would send "minus everything")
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
	_gap(14)
	_note(String(_cfg["texts"]["settings"]), 30, "tape", -1.8, 14, 51)
	_gap(10)
	var sheet := _sheet(91)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	sheet.add_child(v)
	var first := _slider(v, _set_cfg["volume"], "volume", 3)
	_slider(v, _set_cfg["mouse"], "mouse", 4)
	_toggle(v, "invertY", 5)
	var cb := _toggle(v, "retro", 8)
	_gap(10)
	_button(_cfg["buttons"]["comfort"], _comfort_screen, false)
	var back := _button(_cfg["buttons"]["back"], _home, true)
	first.grab_focus()
	back.focus_neighbor_top = back.get_path_to(cb)

# Comfort (against motion sickness): head bob, picture tilt, sprint FOV, camera dips, field of view, centre dot.
func _comfort_screen() -> void:
	_clear()
	_in_sub = true
	_gap(4)
	_note(String(_cfg["texts"]["comfort"]), 30, "tape", 1.4, 14, 53)
	_gap(6)
	var sheet := _sheet(93)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	sheet.add_child(v)
	var first := _slider(v, _set_cfg["headBob"], "headBob", 6)
	_slider(v, _set_cfg["fov"], "fov", 7)
	_toggle(v, "tilt", 9)
	_toggle(v, "sprintFov", 10)
	_toggle(v, "landDip", 11)
	var last := _toggle(v, "dot", 12)
	_gap(6)
	var back := _button(_cfg["buttons"]["back"], _settings_screen, true)
	first.grab_focus()
	back.focus_neighbor_top = back.get_path_to(last)

# Klawiszologia: all keys by group, click one and press the new key (menu_keys.gd).
func _keys_screen() -> void:
	_clear()
	_in_sub = true
	_gap(4)
	_note(String(_cfg["texts"]["keys"]), 28, "tape", -1.4, 16, 71)
	_gap(4)
	var sheet := _sheet(97)
	var kb := MenuKeys.new()
	kb.build(self, sheet, func():
		_settings["keys"] = ControlsScript.overrides()
		_save_settings())
	var back := _button(_cfg["buttons"]["back"], _home, true)
	kb.add_below(back)
	kb.first_focus().grab_focus()

# A hand-drawn tick box bound to a boolean setting.
func _toggle(parent: Control, key: String, rnd_seed: int) -> CheckBox:
	var cb := CheckBox.new()
	cb.text = String(_set_cfg[key]["label"])
	cb.button_pressed = bool(_settings[key])
	cb.add_theme_font_override("font", _font)
	cb.add_theme_font_size_override("font_size", 20)
	cb.add_theme_icon_override("unchecked", MenuArt.box_icon(false, rnd_seed))
	cb.add_theme_icon_override("checked", MenuArt.box_icon(true, rnd_seed))
	cb.add_theme_constant_override("h_separation", 14)
	for st in ["normal", "hover", "pressed", "hover_pressed"]:
		cb.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	cb.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	_focus_ring(cb, 5)
	for c in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		cb.add_theme_color_override(c, Palette.PANEL_DARK)
	cb.toggled.connect(func(on: bool):
		_settings[key] = on
		_apply_settings()
		_save_settings())
	parent.add_child(cb)
	return cb

# A torn sheet of paper the content sits on.
func _sheet(rnd_seed: int) -> Control:
	var sh := MenuSheet.new()
	sh.rnd_seed = rnd_seed
	_add(sh)
	return sh

# Loose red marker loop around the focused widget (drawn by us: the built-in focus outline hides without a key press).
func _focus_ring(c: Control, rnd_seed: int) -> void:
	var r := StyleBoxTexture.new()
	r.texture = MenuArt.scribble_ring(rnd_seed)
	r.texture_margin_left = 28
	r.texture_margin_right = 28
	r.texture_margin_top = 14
	r.texture_margin_bottom = 14
	r.draw_center = false
	c.draw.connect(func():
		if c.has_focus():
			r.draw(c.get_canvas_item(), Rect2(Vector2(-10, -8), c.size + Vector2(20, 16))))

func _slider(parent: Control, def: Dictionary, key: String, rnd_seed: int) -> HSlider:
	var row := VBoxContainer.new()
	row.add_theme_constant_override("separation", 2)
	parent.add_child(row)
	var lab := Label.new()
	lab.add_theme_font_override("font", _font)
	lab.add_theme_font_size_override("font_size", 19)
	lab.add_theme_color_override("font_color", Palette.PANEL_DARK)
	row.add_child(lab)
	var hold := Control.new()  # tape-measure track behind, transparent slider on top
	hold.custom_minimum_size = Vector2(340, 32)
	row.add_child(hold)
	var track := TextureRect.new()
	track.texture = MenuArt.tape_measure(340, 22, rnd_seed)
	track.position = Vector2(0, 5)
	track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hold.add_child(track)
	var sl := HSlider.new()
	sl.min_value = float(def["min"])
	sl.max_value = float(def["max"])
	sl.step = float(def["step"])
	sl.value = float(_settings[key])
	sl.set_anchors_preset(Control.PRESET_FULL_RECT)
	for st in ["slider", "grabber_area", "grabber_area_highlight", "focus"]:
		sl.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	_focus_ring(sl, rnd_seed + 10)
	var mark := MenuArt.slider_mark(32, rnd_seed)  # the handle is a red marker stroke
	for ic in ["grabber", "grabber_highlight", "grabber_disabled"]:
		sl.add_theme_icon_override(ic, mark)
	var upd := func(v: float): lab.text = "%s: %s" % [def["label"], String.num(v, 2).rstrip("0").rstrip(".")]
	upd.call(sl.value)
	sl.value_changed.connect(func(v: float):
		_settings[key] = v
		upd.call(v)
		_apply_settings()
		_save_settings())
	hold.add_child(sl)
	return sl

func _credits_screen() -> void:
	_clear()
	_in_sub = true
	_gap(4)
	_note(String(_cfg["texts"]["credits"]), 28, "tape", 1.6, 18, 61)
	var sheet := _sheet(95)
	var panel := VBoxContainer.new()
	panel.add_theme_constant_override("separation", 2)
	sheet.add_child(panel)
	for e in (GameData.load_data("credits")["CREDITS"] as Array):
		if e.has("big"):
			_text_in(panel, e["big"], 24, Palette.PANEL_DARK, _font)
		elif e.has("head"):
			_text_in(panel, e["head"], 17, Palette.RUST, _font)
		elif e.has("line"):
			_text_in(panel, e["line"], 14, Palette.PANEL_DARK, _font)
		elif e.has("small"):
			_text_in(panel, e["small"], 11, Palette.PANEL_DARK, _type_font)
		else:
			var g := Control.new()
			g.custom_minimum_size = Vector2(0, 2)
			panel.add_child(g)
	_button(_cfg["buttons"]["back"], _home, true).grab_focus()

func _text_in(parent: Control, text: String, size: int, col: Color, font: Font) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(500, 0)
	parent.add_child(l)

# ---- widgets ----

# A menu entry as a scrap. The main action is a rusty plate with stencilled letters; the rest rotate through
# paper, cardboard and tape, so no two neighbours match.
func _button(text: String, cb: Callable, primary: bool) -> Button:
	var kinds := ["paper", "card", "tape"]
	var kind: String = "plate" if primary else kinds[_n % 3]
	_n += 1
	var b := MenuScrap.new()
	var plate := kind == "plate"
	var label := text.to_upper() if plate else text
	var f: Font = _stencil if plate else _font
	b.setup(label, _cfg["scrap"], kind, absi(text.hash()), f, Palette.TEXT_PAPER.lerp(Palette.PAPER, 0.3) if plate else Palette.PANEL_DARK)
	b.pressed.connect(cb)
	_add(b)
	return b
