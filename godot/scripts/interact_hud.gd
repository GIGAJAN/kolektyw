# The "[E] <name>" line under the crosshair and the hold ring around it. Reads the player's Interactor.
# Own CanvasLayer above the retro pass (layer 1) so the text stays crisp, like the old door prompt.
# Look: paper-warm text with a dark outline; the ring is a slightly wobbly scratched stroke on a dark under-stroke
# (no clean glossy circle). Only drawn while E is held on a hold-type thing.
extends CanvasLayer

const PaletteScript := preload("res://scripts/palette.gd")
const ControlsScript := preload("res://scripts/controls.gd")

const LABEL_OFFSET_Y := 28.0   # px below the screen centre (JS src/interact.js)
const RING_RADIUS := 14.0
const RING_STEPS := 48

var _interactor: Node
var _label: Label
var _ring: Control
var _dot: Control   # optional comfort dot at the screen centre (menu setting)

func setup(interactor: Node) -> void:
	_interactor = interactor

func _ready() -> void:
	layer = 2
	_label = Label.new()
	_label.add_theme_color_override("font_color", PaletteScript.TEXT_PAPER)
	_label.add_theme_color_override("font_outline_color", PaletteScript.PANEL_DARK)
	_label.add_theme_constant_override("outline_size", 6)
	_label.add_theme_font_size_override("font_size", 22)
	_label.set_anchors_preset(Control.PRESET_CENTER)
	_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_label.position.y = LABEL_OFFSET_Y
	_label.visible = false
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)
	_ring = Control.new()
	_ring.set_anchors_preset(Control.PRESET_CENTER)
	_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ring.draw.connect(_draw_ring)
	_ring.visible = false
	add_child(_ring)
	_dot = Control.new()
	_dot.set_anchors_preset(Control.PRESET_CENTER)
	_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dot.draw.connect(func():  # a small scuffed dot: dark under-stroke, paper-warm centre
		_dot.draw_circle(Vector2.ZERO, 3.0, Color(PaletteScript.PANEL_DARK, 0.8))
		_dot.draw_circle(Vector2.ZERO, 1.7, Color(PaletteScript.TEXT_PAPER, 0.85)))
	add_child(_dot)
	add_to_group("center_dot")  # Menu hides it while open and calls refresh() when the setting changes
	refresh()

func refresh() -> void:
	if _dot != null:
		_dot.visible = bool(Engine.get_meta("center_dot", false))

func _process(_delta: float) -> void:
	if _interactor == null:
		return
	var it: Node = _interactor.aimed
	var show_label := it != null
	if show_label:
		_label.text = "[%s] " % ControlsScript.label("interact") + String(it.prompt_text)
	_label.visible = show_label
	var holding: bool = _interactor.progress > 0.0
	_ring.visible = holding
	if holding:
		_ring.queue_redraw()

# A dark under-stroke, then the filled part in paper colour drawn twice with a small wobble, so it looks scratched.
func _draw_ring() -> void:
	var p: float = _interactor.progress
	var start := -PI * 0.5
	_ring.draw_arc(Vector2.ZERO, RING_RADIUS, 0.0, TAU, RING_STEPS, Color(PaletteScript.PANEL_DARK, 0.7), 5.0)
	for pass_i in 2:
		var pts := PackedVector2Array()
		var n := maxi(2, int(RING_STEPS * p))
		for i in n + 1:
			var a := start + TAU * p * float(i) / float(n)
			var wobble := sin(a * 7.0 + float(pass_i) * 2.3) * 0.9 + float(pass_i) * 0.8
			pts.append(Vector2(cos(a), sin(a)) * (RING_RADIUS + wobble))
		var col := PaletteScript.TEXT_PAPER if pass_i == 0 else Color(PaletteScript.BRASS, 0.8)
		_ring.draw_polyline(pts, col, 2.0 if pass_i == 0 else 1.2)
