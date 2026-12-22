# Small cellar work UI (port of src/cellar/workUI.js): one message line on a strip of tape. No work bar (#682): the stations
# show their work themselves. Used by the stove, the cable bench and the elevator; own CanvasLayer under the bag window.
extends CanvasLayer

const MESSAGE_SECONDS := 5.0

var _msg_box: Control
var _msg_left := 0.0

func _ready() -> void:
	layer = 3
	_msg_box = Control.new()  # the message is a strip of masking tape, rebuilt per text
	_msg_box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_msg_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_msg_box.visible = false
	add_child(_msg_box)

func message(text: String, _ink: Color = Palette.TEXT_PAPER) -> void:
	for c in _msg_box.get_children():
		c.queue_free()
	var tape := RaggedUI.tape_label(text, text.length(), 20)  # dark marker ink on tape; the colour hint is dropped
	tape.position = Vector2(-tape.custom_minimum_size.x / 2.0, -150)
	tape.rotation = 0.015
	_msg_box.add_child(tape)
	_msg_box.visible = true
	_msg_left = MESSAGE_SECONDS

func _process(delta: float) -> void:
	if _msg_left > 0.0:
		_msg_left -= delta
		if _msg_left <= 0.0:
			_msg_box.visible = false
