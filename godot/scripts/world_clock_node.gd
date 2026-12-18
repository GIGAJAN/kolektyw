# Autoload "WorldClock": ticks the world clock while the game runs (stops when the tree is paused: title / Esc menu)
# and shows it as a strip of tape in the top-left corner (top-right = bag, top-centre = raid timer).
extends CanvasLayer

const Logic := preload("res://scripts/world_clock.gd")
const HudTape := preload("res://scripts/hud_tape.gd")
const PaletteScript := preload("res://scripts/palette.gd")

var _gs: Node
var _tape: TextureRect
var _shown := ""

func _ready() -> void:
	layer = 3
	_gs = get_node("/root/GameState")
	_tape = HudTape.make(18, 7, null, "left", 0.015)
	add_child(_tape)
	_tape.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_tape.offset_left = 12.0
	_tape.offset_top = 10.0
	_refresh()

func _process(delta: float) -> void:
	Logic.advance(_gs, delta * Logic.minutes_per_second())
	_refresh()

# Trips and the like: add minutes by hand.
func add_minutes(minutes: float) -> void:
	Logic.advance(_gs, minutes)
	_refresh()

func _refresh() -> void:
	if _tape == null:
		return
	var text := "%s · %s" % [Logic.time_text(float(_gs.state["minutes"])), Logic.date_text(int(_gs.state["day"]))]
	if text != _shown:
		_shown = text
		HudTape.set_text(_tape, text, PaletteScript.FOG_CELLAR)
	_tape.visible = not get_tree().paused  # hidden behind the title / pause menu
