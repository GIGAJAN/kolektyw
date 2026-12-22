# The bag counter in the top-right corner: "4.5 / 20 kg", a short brass flash when something goes in, and "Torba pełna" in red.
# Shown when the bag is not empty or the place has pickups. Added by player.gd next to the InteractHud.
# The game's own font in fat pixels, straight on the picture (hud_pixel.gd).
extends "res://scripts/hud_pixel.gd"

const FULL_SECONDS := 1.5
const BUMP_SECONDS := 0.35
const CORNER := Vector2(24, 20)    # screen px from the right and the top edge
const FULL_BELOW := 60.0           # screen px below the screen centre

var _label: Label
var _msg: Label
var _bump := 0.0
var _full := 0.0
var _gs: Node
var _bag_text := ""

func _ready() -> void:
	layer = 2
	_gs = get_node("/root/GameState")
	_label = words(Palette.TEXT_PAPER)
	_msg = words(Palette.WARNING_RED)
	_msg.visible = false
	_gs.bag_changed.connect(_on_changed)
	_gs.bag_refused.connect(func(_id: String) -> void: _full = FULL_SECONDS)
	_refresh()

func _on_changed() -> void:
	_bump = BUMP_SECONDS
	_refresh()

func _refresh() -> void:
	_bag_text = "%s / %s kg" % [_fmt(_gs.bag_weight()), _fmt(_gs.bag_capacity())]
	_lay_out()
	_label.visible = not (_gs.state["bag"] as Array).is_empty() or _place_has_pickups()

func _lay_out() -> void:
	var at := units(CORNER)
	put(_label, _bag_text, pic.x - at.x, at.y, 1)
	put(_msg, "Torba pełna", pic.x * 0.5, floorf(pic.y * 0.5) + units(Vector2(0, FULL_BELOW)).y)

func _fmt(kg: float) -> String:
	var r := snappedf(kg, 0.1)
	return str(int(r)) if is_equal_approx(r, roundf(r)) else str(r)  # "20", not "20.0" (as in JS)

func _place_has_pickups() -> bool:
	var scene := get_tree().current_scene
	return scene != null and scene.get_node_or_null("Pickups") != null

func _process(delta: float) -> void:
	if _bump > 0.0:
		_bump = maxf(0.0, _bump - delta)
	_label.add_theme_color_override("font_color", Palette.BRASS if _bump > 0.0 else Palette.TEXT_PAPER)
	_full = maxf(0.0, _full - delta)
	_msg.visible = _full > 0.0
