# The bag counter in the top-right corner: "4.5 / 20 kg", a short bump when something goes in, and "Torba pełna".
# Shown when the bag is not empty or the place has pickups. Added by player.gd next to the InteractHud.
extends CanvasLayer

const PaletteScript := preload("res://scripts/palette.gd")
const FULL_SECONDS := 1.5
const BUMP_SECONDS := 0.35

var _label: Label
var _msg: Label
var _bump := 0.0
var _full := 0.0
var _gs: Node

func _ready() -> void:
	layer = 2
	_gs = get_node("/root/GameState")
	_label = _make_label(22)
	_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_label.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_label.position = Vector2(-24, 20)
	_msg = _make_label(22)
	_msg.set_anchors_preset(Control.PRESET_CENTER)
	_msg.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_msg.position.y = 60.0
	_msg.add_theme_color_override("font_color", PaletteScript.WARNING_RED)
	_msg.text = "Torba pełna"
	_msg.visible = false
	_gs.bag_changed.connect(_on_changed)
	_gs.bag_refused.connect(func(_id: String) -> void: _full = FULL_SECONDS)
	_refresh()

func _make_label(size: int) -> Label:
	var l := Label.new()
	l.add_theme_color_override("font_color", PaletteScript.TEXT_PAPER)
	l.add_theme_color_override("font_outline_color", PaletteScript.PANEL_DARK)
	l.add_theme_constant_override("outline_size", 6)
	l.add_theme_font_size_override("font_size", size)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	return l

func _on_changed() -> void:
	_bump = BUMP_SECONDS
	_refresh()

func _refresh() -> void:
	_label.text = "%s / %s kg" % [_fmt(_gs.bag_weight()), _fmt(_gs.bag_capacity())]
	_label.visible = not (_gs.state["bag"] as Array).is_empty() or _place_has_pickups()

func _fmt(kg: float) -> String:
	var r := snappedf(kg, 0.1)
	return str(int(r)) if is_equal_approx(r, roundf(r)) else str(r)  # "20", not "20.0" (as in JS)

func _place_has_pickups() -> bool:
	var scene := get_tree().current_scene
	return scene != null and scene.get_node_or_null("Pickups") != null

func _process(delta: float) -> void:
	if _bump > 0.0:
		_bump = maxf(0.0, _bump - delta)
	_label.add_theme_color_override("font_color", PaletteScript.BRASS if _bump > 0.0 else PaletteScript.TEXT_PAPER)
	_full = maxf(0.0, _full - delta)
	_msg.visible = _full > 0.0
