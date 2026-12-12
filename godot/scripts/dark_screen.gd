# Base of the dark 2D screens (the scrapyard "Skup złomu" and the elevator build panel). Same way of working as stash_panel.gd:
# the game is paused while open, Esc / the close button closes (and does not open the pause menu), the mouse is free
# and captured again afterwards. Look: the usual dark panel (#26221b), brass title, wooden frame (docs/MOODBOARD.md, the
# space elevator + scrapyard notes). Children only write _fill() (rebuild the content) and call refill() after a change.
extends Node

@export var panel_width := 640.0

var is_open := false
var _layer: CanvasLayer
var _root: Control
var _content: VBoxContainer
var _font: Font
var _was_hud_visible := true

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # keeps working while the game is paused
	var mono := SystemFont.new()
	mono.font_names = PackedStringArray(["Courier New", "Courier", "Consolas", "monospace"])
	mono.font_weight = 700
	_font = mono
	_layer = CanvasLayer.new()
	_layer.layer = 40  # same as the bag window: above the HUDs, under the menu (50)
	add_child(_layer)

func _input(event: InputEvent) -> void:
	if not is_open:
		return
	if event is InputEventKey and (event as InputEventKey).echo:
		return
	if event is InputEventKey and (event as InputEventKey).pressed and (event as InputEventKey).physical_keycode == KEY_ESCAPE:
		close()
		get_viewport().set_input_as_handled()  # Esc must not also open the pause menu

func open() -> void:
	if is_open:
		return
	is_open = true
	get_tree().paused = true
	var hud := _hud()
	if hud != null:
		_was_hud_visible = hud.visible
		hud.visible = false
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_layer.add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(Palette.FOG_CELLAR, 0.8)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(dim)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(centre)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _box(Palette.PANEL_DARK, Palette.WOOD, 2, 18))
	centre.add_child(panel)
	_content = VBoxContainer.new()
	_content.custom_minimum_size = Vector2(panel_width, 0)
	_content.add_theme_constant_override("separation", 6)
	panel.add_child(_content)
	refill()

func close() -> void:
	if not is_open:
		return
	is_open = false
	if _root != null:
		_root.queue_free()
		_root = null
	var hud := _hud()
	if hud != null:
		hud.visible = _was_hud_visible
	get_tree().paused = false
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _exit_tree() -> void:
	if is_open:
		close()

func _hud() -> CanvasLayer:
	var scene := get_tree().current_scene
	return scene.find_child("InteractHud", true, false) as CanvasLayer if scene != null else null

func refill() -> void:
	if _content == null:
		return
	for c in _content.get_children():
		_content.remove_child(c)
		c.queue_free()
	_fill()

# Children override: add the screen's widgets to _content.
func _fill() -> void:
	pass

# ---- small widget helpers ----

func _box(fill: Color, border: Color, border_w: int, margin: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_content_margin_all(margin)
	return sb

func _label(text: String, size: int, ink: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_override("font", _font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", ink)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

# A flat brass (or grey) button, as the map panel's buttons.
func _button(text: String, colour: Color = Palette.BRASS, disabled := false) -> Button:
	var b := Button.new()
	b.text = text
	b.disabled = disabled
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", _font)
	b.add_theme_font_size_override("font_size", 15)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color"]:
		b.add_theme_color_override(c, Palette.PANEL_DARK)
	for state in ["normal", "hover", "pressed", "disabled"]:
		var fill := colour if state != "disabled" else colour.darkened(0.55)
		if state == "hover":
			fill = colour.lightened(0.15)
		var sb := _box(fill, fill, 0, 6)
		sb.content_margin_left = 14
		sb.content_margin_right = 14
		sb.set_corner_radius_all(3)
		b.add_theme_stylebox_override(state, sb)
	return b

# A progress bar: dark trough, filled part in `colour`, fraction 0..1.
func _bar(fraction: float, colour: Color, width: float) -> Control:
	var trough := Panel.new()
	trough.custom_minimum_size = Vector2(width, 12)
	trough.add_theme_stylebox_override("panel", _box(Palette.FOG_CELLAR, Palette.WOOD, 1, 0))
	trough.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fill := ColorRect.new()
	fill.color = colour
	fill.position = Vector2(1, 1)
	fill.size = Vector2((width - 2.0) * clampf(fraction, 0.0, 1.0), 10)
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	trough.add_child(fill)
	return trough

# A row of children at the right edge.
func _row_right() -> HBoxContainer:
	var r := HBoxContainer.new()
	r.alignment = BoxContainer.ALIGNMENT_END
	r.add_theme_constant_override("separation", 10)
	return r
