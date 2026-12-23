# Small cellar work UI (port of src/cellar/workUI.js): one message line in the raid HUD's pixel letters (hud_pixel.gd, #951).
# No work bar (#682): the stations show their work themselves. Used by the stove, the cable bench and the elevator; own
# layer under the bag window.
extends "res://scripts/hud_pixel.gd"

const MESSAGE_SECONDS := 5.0
const ABOVE := 150.0  # screen px from the bottom of the window to the top of the line

var _line: Label
var _text := ""
var _msg_left := 0.0

func _ready() -> void:
	layer = 3
	_line = words(Palette.PAPER)  # the colour hint of message() is dropped: every work line reads the same
	_line.visible = false

func message(text: String, _ink: Color = Palette.TEXT_PAPER) -> void:
	_text = text
	_lay_out()
	_line.visible = true
	_msg_left = MESSAGE_SECONDS

func _lay_out() -> void:
	put(_line, _text, pic.x * 0.5, pic.y - units(Vector2(0, ABOVE)).y, 0, true)

func _process(delta: float) -> void:
	if _msg_left > 0.0:
		_msg_left -= delta
		if _msg_left <= 0.0:
			_line.visible = false
