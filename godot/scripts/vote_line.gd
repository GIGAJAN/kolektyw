# The one line on the screen while friends vote about a joint raid (#953), in the raid HUD's letters, so nobody misses it whatever
# he is doing: the keys and the seconds left. The vote itself is written on the cellar wall (chalk_board.gd); where there is no such
# wall (the yard, a shop), the line says where to as well.
extends "res://scripts/hud_pixel.gd"

var text := ""
var _label: Label
var _top := 0.0

func _init() -> void:
	_top = float(GameData.load_data("chalk_board")["LINE"]["top"])

func say(now: String) -> void:
	if _label == null:
		_label = words(Palette.TEXT_PAPER)
	if now != text:
		text = now
		_lay_out()

func _lay_out() -> void:
	if _label != null:
		put(_label, text, pic.x * 0.5, _top, 0, true)
