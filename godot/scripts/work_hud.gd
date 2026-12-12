# Small cellar work UI (port of src/cellar/workUI.js): a progress bar with a title while something runs, and a message line.
# Used by the stove; own CanvasLayer under the bag window.
extends CanvasLayer

const MESSAGE_SECONDS := 5.0

var _bar_box: Control
var _bar_title: Label
var _bar_fill: ColorRect
var _msg: Label
var _msg_left := 0.0

func _ready() -> void:
	layer = 3
	_bar_box = Control.new()
	_bar_box.set_anchors_preset(Control.PRESET_CENTER)
	_bar_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar_box.visible = false
	add_child(_bar_box)
	_bar_title = _label(22, Palette.TEXT_PAPER)
	_bar_title.position = Vector2(-150, 70)
	_bar_title.size = Vector2(300, 30)
	_bar_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_bar_box.add_child(_bar_title)
	var back := ColorRect.new()
	back.color = Color(Palette.PANEL_DARK, 0.85)
	back.position = Vector2(-150, 106)
	back.size = Vector2(300, 14)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar_box.add_child(back)
	_bar_fill = ColorRect.new()
	_bar_fill.color = Palette.FIRE
	_bar_fill.position = back.position + Vector2(2, 2)
	_bar_fill.size = Vector2(0, 10)
	_bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar_box.add_child(_bar_fill)
	_msg = _label(22, Palette.TEXT_PAPER)
	_msg.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_msg.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_msg.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_msg.position.y = -120.0
	_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_msg.visible = false
	add_child(_msg)

func _label(size: int, ink: Color) -> Label:
	var l := Label.new()
	l.add_theme_color_override("font_color", ink)
	l.add_theme_color_override("font_outline_color", Palette.PANEL_DARK)
	l.add_theme_constant_override("outline_size", 6)
	l.add_theme_font_size_override("font_size", size)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func progress(title: String, fraction: float) -> void:
	_bar_box.visible = true
	_bar_title.text = title
	_bar_fill.size.x = 296.0 * clampf(fraction, 0.0, 1.0)

func hide_progress() -> void:
	_bar_box.visible = false

func message(text: String, ink: Color = Palette.TEXT_PAPER) -> void:
	_msg.text = text
	_msg.add_theme_color_override("font_color", ink)
	_msg.visible = true
	_msg_left = MESSAGE_SECONDS

func _process(delta: float) -> void:
	if _msg_left > 0.0:
		_msg_left -= delta
		if _msg_left <= 0.0:
			_msg.visible = false
