# Small cellar work UI (port of src/cellar/workUI.js): a progress bar with a title while something runs, and a message line.
# Used by the stove; own CanvasLayer under the bag window.
extends CanvasLayer

const MESSAGE_SECONDS := 5.0

var _bar_box: Control
var _bar_slot: Control  # holds the tape label + tape measure, rebuilt when the fraction changes
var _msg_box: Control
var _last_title := ""
var _last_step := -1
var _msg_left := 0.0

func _ready() -> void:
	layer = 3
	_bar_box = Control.new()
	_bar_box.set_anchors_preset(Control.PRESET_CENTER)
	_bar_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar_box.visible = false
	add_child(_bar_box)
	_msg_box = Control.new()  # the message is a strip of masking tape, rebuilt per text
	_msg_box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_msg_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_msg_box.visible = false
	add_child(_msg_box)

func progress(title: String, fraction: float) -> void:
	_bar_box.visible = true
	var step := int(clampf(fraction, 0.0, 1.0) * 100.0)
	if step == _last_step and title == _last_title:
		return
	_last_step = step
	_last_title = title
	if _bar_slot != null:
		_bar_slot.queue_free()
	_bar_slot = Control.new()
	_bar_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar_box.add_child(_bar_slot)
	var tape := RaggedUI.tape_label(title, 4, 20)
	tape.position = Vector2(-tape.custom_minimum_size.x / 2.0, 60)
	tape.rotation = -0.02
	_bar_slot.add_child(tape)
	var bar := RaggedUI.tape_measure_bar(fraction, 300, 22, 8)  # red marker slides along a yellowed tape measure
	bar.position = Vector2(-150, 106)
	_bar_slot.add_child(bar)

func hide_progress() -> void:
	_bar_box.visible = false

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
