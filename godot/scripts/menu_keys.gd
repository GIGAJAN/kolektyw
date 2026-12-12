# The "Klawiszologia" sheet: every action by group (Ruch / Akcje / Inne) with what it does and its key.
# Click a row (or Enter / gamepad A), then press the new key. Esc cancels; a key already in use swaps places with the
# other action and a red line says so. Built by menu.gd on its torn paper sheet; look rules: docs/MOODBOARD.md "Menus".
extends VBoxContainer

const ControlsScript := preload("res://scripts/controls.gd")

var _menu: Node
var _on_change: Callable
var _listening := ""
var _rows := {}      # action id -> {"key": Label, "btn": Button}
var _warn: Label
var _first: Button
var _right: VBoxContainer

# `menu` is the Menu autoload (fonts, focus ring, scrap buttons); `on_change` saves the settings.
func build(menu: Node, parent: Control, on_change: Callable) -> void:
	_menu = menu
	_on_change = on_change
	process_mode = Node.PROCESS_MODE_ALWAYS
	parent.add_child(self)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 44)
	add_child(cols)
	var left := VBoxContainer.new()
	var right := VBoxContainer.new()
	left.add_theme_constant_override("separation", 0)
	right.add_theme_constant_override("separation", 0)
	cols.add_child(left)
	cols.add_child(right)
	var groups: Array = ControlsScript.groups()
	for g in groups:
		var col: VBoxContainer = left if g == groups[0] else right
		_text(col, String(g).to_upper(), 17, Palette.RUST, _menu._font)
		for d in ControlsScript.defs():
			if d["group"] == g:
				_row(col, d)
		for f in ControlsScript.fixed():  # keys that can't change (Esc)
			if f["group"] == g:
				var l := _text(col, "%s: [%s]" % [f["label"], f["key"]], 15, Palette.PANEL_DARK, _menu._font)
				l.modulate.a = 0.75
				_text(col, String(f["desc"]), 12, Palette.PANEL_DARK, _menu._type_font).modulate.a = 0.7
		_gap(col, 6)
	_warn = _text(self, "", 15, Palette.WARNING_RED.darkened(0.2), _menu._font)
	_warn.custom_minimum_size = Vector2(560, 22)
	var reset: Button = _menu._button("Przywróć domyślne", _on_reset, false)
	reset.get_parent().remove_child(reset)  # _button hangs it in the menu column: move it under the right-hand list
	right.add_child(reset)
	reset.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_right = right

# The menu moves its "Wróć" button here too, so everything fits on screen.
func add_below(btn: Control) -> void:
	btn.get_parent().remove_child(btn)
	_right.add_child(btn)
	btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN

func first_focus() -> Control:
	return _first

func _row(col: VBoxContainer, d: Dictionary) -> void:
	var id := String(d["id"])
	var b := Button.new()
	b.flat = true
	b.text = String(d["label"])
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(330, 22)
	b.add_theme_font_override("font", _menu._font)
	b.add_theme_font_size_override("font_size", 18)
	for c in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(c, Palette.PANEL_DARK)
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	_menu._focus_ring(b, 20 + _rows.size())
	var key := Label.new()  # the key itself, right-aligned on the same line
	key.add_theme_font_override("font", _menu._type_font)
	key.add_theme_font_size_override("font_size", 17)
	key.add_theme_color_override("font_color", Palette.RUST)
	key.set_anchors_preset(Control.PRESET_FULL_RECT)
	key.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	key.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	key.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(key)
	b.pressed.connect(_listen.bind(id))
	col.add_child(b)
	var desc := _text(col, String(d["desc"]), 12, Palette.PANEL_DARK, _menu._type_font)
	desc.modulate.a = 0.7
	_rows[id] = {"key": key, "btn": b}
	if _first == null:
		_first = b
	_refresh(id)

func _refresh(id: String) -> void:
	var key: Label = _rows[id]["key"]
	if id == _listening:
		key.text = "Naciśnij klawisz…"
		key.add_theme_color_override("font_color", Palette.WARNING_RED.darkened(0.2))
	else:
		key.text = "[%s]" % ControlsScript.label(id)
		key.add_theme_color_override("font_color", Palette.RUST)

func _refresh_all() -> void:
	for id in _rows:
		_refresh(id)

func _listen(id: String) -> void:
	var prev := _listening
	_listening = id
	_warn.text = ""
	if prev != "":
		_refresh(prev)
	_refresh(id)

func _on_reset() -> void:
	_listening = ""
	ControlsScript.reset()
	_warn.text = "Klawisze wróciły do domyślnych."
	_refresh_all()
	_on_change.call()

# Runs before the menu's own Esc handling (children get input first), so Esc here only cancels the listening.
func _input(event: InputEvent) -> void:
	if _listening == "":
		return
	if event is InputEventJoypadButton or (event is InputEventMouseButton and (event as InputEventMouseButton).pressed):
		var id := _listening  # a click or pad button elsewhere gives up (the row's own click re-arms it afterwards)
		_listening = ""
		_refresh(id)
		return
	if not (event is InputEventKey) or not (event as InputEventKey).pressed or (event as InputEventKey).echo:
		return
	get_viewport().set_input_as_handled()
	var code := int((event as InputEventKey).physical_keycode)
	var id := _listening
	_listening = ""
	if code != KEY_ESCAPE and code != 0:
		var other: String = ControlsScript.rebind(id, code)
		if other != "":
			_warn.text = "Ten klawisz miało „%s”: zamieniono miejscami." % ControlsScript.action_label(other)
		else:
			_warn.text = ""
		_on_change.call()
	_refresh_all()

func _text(parent: Control, text: String, size: int, col: Color, font: Font) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(330 if parent != self else 0, 0)
	parent.add_child(l)
	return l

func _gap(parent: Control, h: float) -> void:
	var g := Control.new()
	g.custom_minimum_size = Vector2(0, h)
	parent.add_child(g)
