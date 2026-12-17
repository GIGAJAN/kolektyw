# Heat on a strip of masking tape, bottom-left, cellar only (port of heat.js createHeatMeter, minimal): "Ciepło 45 · dozorca węszy...".
# Ink goes from dark to rust to warning red as the neighbours get suspicious. Baked by tools/bake_place.gd ("stations" -> "heat").
extends CanvasLayer

const HeatLogic := preload("res://scripts/heat_logic.gd")
const HudTape := preload("res://scripts/hud_tape.gd")

var _gs: Node
var _tape: TextureRect
var _shown := ""

func _ready() -> void:
	layer = 3
	_gs = get_node("/root/GameState")
	_tape = HudTape.make(16, 11, null, "left", -0.012)
	add_child(_tape)
	_tape.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_refresh()

func _process(_delta: float) -> void:
	_refresh()

func _refresh() -> void:
	var heat := int(roundf(HeatLogic.heat_of(_gs)))
	var m := HeatLogic.mood(float(heat))
	var text := "Ciepło %d · %s" % [heat, m["text"]]
	if text != _shown:
		_shown = text
		var ink: Color = [Palette.FOG_CELLAR, Palette.FOG_CELLAR, Palette.RUST, Palette.WARNING_RED][int(m["tier"])]
		HudTape.set_text(_tape, text, ink)
		_tape.offset_left = 12.0
		_tape.offset_bottom = -44.0  # above the key hints
		_tape.offset_right = 12.0 + _tape.custom_minimum_size.x
		_tape.offset_top = -44.0 - _tape.custom_minimum_size.y
	_tape.visible = not get_tree().paused  # hidden behind menus and panels
