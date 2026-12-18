# The "Gra ze znajomymi" screen of the title menu (#546): your name, make a room or join one by address.
# Built with the menu's own scraps and torn sheet (menu.gd helpers), so it looks like the rest of the menu.
# The state lives in the Net autoload; this only shows it and rebuilds itself when Net says something changed.
extends RefCounted

var _menu: Node
var _net: Node
var _name_text := ""
var _addr_text := ""
var _sheet: Control

func _init(menu: Node) -> void:
	_menu = menu
	_net = menu.get_node("/root/Net")
	_net.room_changed.connect(_on_net_changed)
	_net.address_changed.connect(_on_net_changed)
	_name_text = _net.local_name
	_addr_text = _net.last_address

## True while this screen is the one on show.
func _showing() -> bool:
	return _sheet != null and is_instance_valid(_sheet) and _sheet.is_inside_tree()

func _on_net_changed() -> void:
	if _showing():
		open()

func open() -> void:
	var m := _menu
	m._clear()
	m._in_sub = true   # Esc goes back to the title
	m._gap(8)
	m._note(_net.text("screen"), 28, "tape", -1.4, 14, 83)
	m._gap(8)
	_sheet = m._sheet(97)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	_sheet.add_child(v)
	var name_edit: LineEdit = null
	var addr_edit: LineEdit = null
	if not _net.online:
		_label(v, _net.text("nameLabel"), 15)
		name_edit = _edit(v, _name_text, "name")
		_label(v, _net.text("addressLabel"), 15)
		addr_edit = _edit(v, _addr_text, "addr")
	_label(v, _status_text(), 16)
	if _net.online:
		_label(v, _roster_text(), 15)
	if _net.is_host and _net.address_text() != "":
		_label(v, _net.address_text(), 16, true)
	m._gap(8)
	var first: Button
	if _net.online:
		if _net.is_host and _net.best_address() != "":
			first = m._button(_net.text("copy"), _copy, true)
			m._button(_net.text("leave"), func(): _net.leave(), false)
		else:
			first = m._button(_net.text("leave"), func(): _net.leave(), true)
	else:
		first = m._button(_net.text("host"), func(): _net.host(_name_text), true)
		m._button(_net.text("join"), func(): _net.join(_addr_text, _name_text), false)
	m._button(m._cfg["buttons"]["back"], m._home, false)
	if name_edit != null and _name_text == "":
		name_edit.grab_focus()
	else:
		first.grab_focus()

func _status_text() -> String:
	if _net.status == "" or _net.status == "hosting":
		return _net.text("hosting") if _net.is_host else _net.text("idle")
	return _net.text(_net.status)

func _roster_text() -> String:
	var lines: Array[String] = [_net.text("room")]
	for id in _net.players:
		lines.append("  " + String(_net.players[id]["name"]) + ("  (gospodarz)" if id == 1 else ""))
	return "\n".join(lines)

func _copy() -> void:
	DisplayServer.clipboard_set(_net.best_address())
	_net.status = "copied"
	_on_net_changed()

func _label(parent: Control, text: String, size: int, selectable := false) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", _menu._type_font if selectable else _menu._font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Palette.PANEL_DARK)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(520, 0)
	parent.add_child(l)

# A line to write on, drawn as a pencil underline on the paper (no clean widget frame).
func _edit(parent: Control, value: String, which: String) -> LineEdit:
	var e := LineEdit.new()
	e.text = value
	e.add_theme_font_override("font", _menu._type_font)
	e.add_theme_font_size_override("font_size", 20)
	e.add_theme_color_override("font_color", Palette.PANEL_DARK)
	e.add_theme_color_override("caret_color", Palette.RUST)
	e.add_theme_color_override("selection_color", Palette.BRASS)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Palette.PAPER.darkened(0.06)
	sb.border_color = Palette.PANEL_DARK
	sb.border_width_bottom = 2
	sb.content_margin_left = 8
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	e.add_theme_stylebox_override("normal", sb)
	e.add_theme_stylebox_override("focus", sb)
	e.custom_minimum_size = Vector2(520, 0)
	e.rotation = deg_to_rad(-0.4 if which == "name" else 0.5)
	e.text_changed.connect(func(t: String):
		if which == "name":
			_name_text = t
		else:
			_addr_text = t)
	parent.add_child(e)
	return e
