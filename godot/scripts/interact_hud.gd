# The "[E] <name>" line under the crosshair and the hold ring around it. Reads the player's Interactor.
# Own layer above the retro pass, in the same fat pixels as the picture (hud_pixel.gd): paper-warm letters with a hard black edge;
# the ring is a circle of chunky pixels that light up clockwise, only while E is held on a hold-type thing.
extends "res://scripts/hud_pixel.gd"

const ControlsScript := preload("res://scripts/controls.gd")
const MoveProfile := preload("res://scripts/move_profile.gd")

const LABEL_BELOW := 28.0   # screen px below the screen centre (JS src/interact.js)
const RING_IN := 6.5        # units (fat pixels) from the crosshair
const RING_OUT := 9.0

var _interactor: Node
var _label: Label
var _grow := 1.5   # player.json promptScale: the prompt is one size up from the other words (#1084)
var _ring: Control
var _dot: Control   # optional comfort dot at the screen centre (menu setting)
var _ring_px: Array = []   # [corner of the pixel, 0..1 where on the way round]
var _edge_px: Array[Vector2] = []

func setup(interactor: Node) -> void:
	_interactor = interactor

func _ready() -> void:
	layer = 2
	_label = words(Palette.TEXT_PAPER)
	_label.visible = false
	_grow = float(MoveProfile.numbers()["promptScale"])
	for y in range(-11, 11):
		for x in range(-11, 11):
			var v := Vector2(x + 0.5, y + 0.5)
			if v.length() >= RING_IN and v.length() < RING_OUT:
				_ring_px.append([Vector2(x, y), fposmod(v.angle() + PI * 0.5, TAU) / TAU])
			elif v.length() >= RING_IN - 1.0 and v.length() < RING_OUT + 1.0:
				_edge_px.append(Vector2(x, y))
	_ring = _canvas(_draw_ring)
	_ring.visible = false
	_dot = _canvas(func() -> void:   # 2 x 2 paper pixels with a black edge, no round corners
		_dot.draw_rect(Rect2(-2, -1, 4, 2), Palette.NEAR_BLACK)
		_dot.draw_rect(Rect2(-1, -2, 2, 4), Palette.NEAR_BLACK)
		_dot.draw_rect(Rect2(-1, -1, 2, 2), Palette.TEXT_PAPER))
	add_to_group("center_dot")  # Menu hides it while open and calls refresh() when the setting changes
	_lay_out()
	refresh()

func _canvas(painter: Callable) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(painter)
	add_child(c)
	return c

func _lay_out() -> void:
	_ring.position = Vector2(pic / 2)
	_dot.position = _ring.position
	_write(_label.text)

func _write(text: String) -> void:
	put(_label, text, pic.x * 0.5, floorf(pic.y * 0.5) + units(Vector2(0, LABEL_BELOW)).y)
	# Bigger, but every dot of a letter still a whole number of screen pixels.
	var dot := maxf(1.0, roundf(float(get_window().size.x) / pic.x))
	_label.scale = Vector2.ONE * (maxf(dot, floorf(dot * _grow)) / dot)
	_label.position.x = floorf((pic.x - _label.size.x * _label.scale.x) * 0.5)

func refresh() -> void:
	if _dot != null:
		_dot.visible = bool(Engine.get_meta("center_dot", false))

func _process(_delta: float) -> void:
	if _interactor == null:
		return
	var it: Node = _interactor.aimed
	var show_label := it != null
	if show_label:
		var text := "[%s] " % ControlsScript.label("interact") + String(it.prompt_text)
		if text != _label.text:
			_write(text)
	_label.visible = show_label
	var holding: bool = _interactor.progress > 0.0
	_ring.visible = holding
	if holding:
		_ring.queue_redraw()

# A black circle, dark steel where it still has to go, paper (with a few worn brass pixels) where it is done.
func _draw_ring() -> void:
	var p: float = _interactor.progress
	for at in _edge_px:
		_ring.draw_rect(Rect2(at, Vector2.ONE), Palette.NEAR_BLACK)
	for i in _ring_px.size():
		var done: bool = _ring_px[i][1] < p
		var col := Palette.STEEL_DARK if not done else (Palette.BRASS if i * 7 % 5 == 0 else Palette.TEXT_PAPER)
		_ring.draw_rect(Rect2(_ring_px[i][0], Vector2.ONE), col)
