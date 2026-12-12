# The bag counter in the top-right corner: "4.5 / 20 kg", a short bump when something goes in, and "Torba pełna".
# Shown when the bag is not empty or the place has pickups. Added by player.gd next to the InteractHud.
extends CanvasLayer

const PaletteScript := preload("res://scripts/palette.gd")
const FULL_SECONDS := 1.5
const BUMP_SECONDS := 0.35

const HudTape := preload("res://scripts/hud_tape.gd")
var _tape: TextureRect
var _msgtape: TextureRect
var _label: Label
var _msg: Label
var _bump := 0.0
var _full := 0.0
var _gs: Node
var _bag_text := ""

func _ready() -> void:
	layer = 2
	_gs = get_node("/root/GameState")
	# Marker on a crooked strip of tape, top-right; "Torba pelna" in red marker on its own strip.
	_tape = HudTape.make(22, 7, null, "right", 0.025)
	add_child(_tape)
	_tape.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_tape.offset_right = -24.0
	_tape.offset_top = 20.0
	_tape.offset_bottom = 20.0
	_label = HudTape.label_of(_tape)
	_msgtape = HudTape.make(22, 11, null, "center", -0.03)
	add_child(_msgtape)
	_msgtape.set_anchors_preset(Control.PRESET_CENTER)
	_msgtape.offset_top = 60.0
	_msgtape.offset_bottom = 60.0
	_msg = HudTape.label_of(_msgtape)
	HudTape.set_text(_msgtape, "Torba pełna", PaletteScript.WARNING_RED)
	_msgtape.visible = false
	_gs.bag_changed.connect(_on_changed)
	_gs.bag_refused.connect(func(_id: String) -> void: _full = FULL_SECONDS)
	_refresh()

func _on_changed() -> void:
	_bump = BUMP_SECONDS
	_refresh()

func _refresh() -> void:
	_bag_text = "%s / %s kg" % [_fmt(_gs.bag_weight()), _fmt(_gs.bag_capacity())]
	HudTape.set_text(_tape, _bag_text, PaletteScript.RUST if _bump > 0.0 else PaletteScript.FOG_CELLAR)
	_tape.visible = not (_gs.state["bag"] as Array).is_empty() or _place_has_pickups()

func _fmt(kg: float) -> String:
	var r := snappedf(kg, 0.1)
	return str(int(r)) if is_equal_approx(r, roundf(r)) else str(r)  # "20", not "20.0" (as in JS)

func _place_has_pickups() -> bool:
	var scene := get_tree().current_scene
	return scene != null and scene.get_node_or_null("Pickups") != null

func _process(delta: float) -> void:
	if _bump > 0.0:
		_bump = maxf(0.0, _bump - delta)
	_label.add_theme_color_override("font_color", PaletteScript.RUST if _bump > 0.0 else PaletteScript.FOG_CELLAR)
	_full = maxf(0.0, _full - delta)
	_msgtape.visible = _full > 0.0
