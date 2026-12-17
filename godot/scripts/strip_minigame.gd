# Cable stripping minigame (port of src/minigames/stripping.js): a torn paper sheet over the paused game.
# Hold the left mouse button and drag the knife along the cable; mouse height = cut depth. Keep the tip in the wavy
# band: too shallow leaves insulation (less copper), too deep nicks the copper (too many nicks = burnt copper).
# Esc cancels (finished is emitted with an empty dictionary, nothing consumed). The pure verdict maths lives in
# cellar_processing.gd; this file is the screen + the knife. Tests drive it with setup()/set_pointer()/step().
extends CanvasLayer

signal finished(result: Dictionary)  # {grade, quality, yieldMult}, or {} = cancelled

const Proc := preload("res://scripts/cellar_processing.gd")

const W := 640.0
const H := 300.0
const X0 := 40.0   # where the cable starts and ends on the board
const X1 := 540.0
const Y_MIN := 50.0   # mouse height range that maps to depth 0..1
const Y_MAX := 250.0
const CY := 150.0     # the cable's centre line
const RESULT_SECONDS := 1.4  # a moment to see the verdict

var cfg: Dictionary
var slices: Array = []  # "" (not cut yet) | "good" | "shallow" | "deep"
var knife_x := X0
var depth := 0.3
var pointer_x := X0
var held := false
var ended := false
var verdict: Dictionary = {}
var is_open := false
var _phase := 0.0
var _result_left := 0.0
var _closed := false
var _was_hud_visible := true
var _root: Control
var _board: Control
var _font: Font

# Sets up the cut for one cable (no nodes yet, so tests can run it headless).
func setup(gs: Node, item_id: String, phase := -1.0) -> void:
	cfg = Proc.strip_config(gs, item_id)
	_phase = phase if phase >= 0.0 else randf() * TAU
	slices.clear()
	slices.resize(int(cfg["segments"]))
	slices.fill("")

# Where the middle of the good band is, at position t (0..1) along the cable.
func centre(t: float) -> float:
	return 0.5 + float(cfg["wobble"]) * sin(TAU * float(cfg["waves"]) * t + _phase)

func zone_at(d: float, t: float) -> String:
	var c := centre(t)
	var half := float(cfg["sweetWidth"]) / 2.0
	return "shallow" if d < c - half else ("deep" if d > c + half else "good")

func set_pointer(x: float, y: float) -> void:
	pointer_x = x
	depth = clampf((y - Y_MIN) / (Y_MAX - Y_MIN), 0.0, 1.0)

# Moves the knife (it can't go faster than the cable's time allows) and judges every slice it passes.
func step(delta: float) -> void:
	if ended:
		_result_left -= delta
		if _result_left <= 0.0:
			_finish(verdict)
		return
	if held and pointer_x > knife_x:
		var speed := (X1 - X0) / float(cfg["seconds"])
		var new_x := minf(minf(pointer_x, knife_x + speed * delta), X1)
		var n := slices.size()
		var from := maxi(0, int(floorf((knife_x - X0) / (X1 - X0) * n)))
		var to := mini(n, int(floorf((new_x - X0) / (X1 - X0) * n)))
		for i in range(from, to):
			slices[i] = zone_at(depth, (i + 0.5) / n)
		knife_x = new_x
		if knife_x >= X1 - 0.01:
			ended = true
			held = false
			verdict = Proc.strip_verdict(slices)
			_result_left = RESULT_SECONDS

func cancel() -> void:
	_finish({})

# ---- screen ----

func open() -> void:
	if is_open:
		return
	is_open = true
	process_mode = Node.PROCESS_MODE_ALWAYS  # runs while the game is paused
	layer = 41  # over the stash sheet (40), under the menu (50)
	get_tree().paused = true
	var hud := _hud()
	if hud != null:
		_was_hud_visible = hud.visible
		hud.visible = false
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var hand := SystemFont.new()
	hand.font_names = PackedStringArray(["Segoe Print", "Ink Free", "Bradley Hand", "Marker Felt", "Comic Sans MS", "sans-serif"])
	hand.font_weight = 700
	_font = hand
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(Palette.FOG_CELLAR, 0.7)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(dim)
	var centre_box := CenterContainer.new()
	centre_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	centre_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(centre_box)
	var sheet := RaggedUI.paper_sheet(23)
	centre_box.add_child(sheet)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	sheet.add_child(col)
	col.add_child(RaggedUI.tape_label("ZDEJMIJ IZOLACJĘ", 5, 22, _font))
	_board = Control.new()
	_board.custom_minimum_size = Vector2(W, H)
	_board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_board.draw.connect(_draw_board)
	col.add_child(_board)
	col.add_child(_ink_label("Przytrzymaj lewy przycisk i przeciągaj nóż wzdłuż kabla. Wysokość myszy = głębokość cięcia."))
	col.add_child(_ink_label("Esc: anuluj (nic się nie zużyje)"))

func _ink_label(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", _font)
	l.add_theme_font_size_override("font_size", 15)
	l.add_theme_color_override("font_color", Palette.FOG_CELLAR)
	return l

func _hud() -> CanvasLayer:
	var scene := get_tree().current_scene
	return scene.find_child("InteractHud", true, false) as CanvasLayer if scene != null else null

func _input(event: InputEvent) -> void:
	if not is_open:
		return
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo \
			and (event as InputEventKey).physical_keycode == KEY_ESCAPE:
		cancel()
		get_viewport().set_input_as_handled()  # Esc must not also open the pause menu
	elif event is InputEventMouseMotion or event is InputEventMouseButton:
		if _board != null:
			var p := _board.get_local_mouse_position()
			set_pointer(p.x, p.y)
		if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			held = (event as InputEventMouseButton).pressed and not ended

func _process(delta: float) -> void:
	if not is_open:
		return
	step(minf(delta, 0.05))
	if _board != null:
		_board.queue_redraw()

func _finish(result: Dictionary) -> void:
	if _closed:
		return
	_closed = true
	if is_open:
		is_open = false
		if _root != null:
			_root.queue_free()
			_root = null
		var hud := _hud()
		if hud != null:
			hud.visible = _was_hud_visible
		get_tree().paused = false
		if DisplayServer.get_name() != "headless":
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	finished.emit(result)

func _exit_tree() -> void:
	if is_open:  # the place was left: close quietly, nothing consumed
		is_open = false
		if is_inside_tree():
			get_tree().paused = false

func _draw_board() -> void:
	var b := _board
	b.draw_rect(Rect2(0, 0, W, H), Palette.PANEL_DARK)
	var t_cab := float(cfg["thickness"])
	var top := CY - t_cab / 2.0
	var n := slices.size()
	var t := clampf((knife_x - X0) / (X1 - X0), 0.0, 1.0)
	var sw := (X1 - X0) / n
	# The cable: black insulation; cut slices show copper (or damage, or insulation still stuck on).
	for i in n:
		var x := X0 + i * sw
		var s := String(slices[i])
		b.draw_rect(Rect2(x, top, sw + 0.5, t_cab), Palette.FELT_BLACK)
		if s == "good" or s == "deep":
			b.draw_rect(Rect2(x, CY - t_cab * 0.22, sw + 0.5, t_cab * 0.44), Palette.COPPER)
			if s == "deep":
				b.draw_rect(Rect2(x, CY - t_cab * 0.22, sw + 0.5, t_cab * 0.12), Palette.BRICK)
		elif s == "shallow":
			b.draw_rect(Rect2(x, top, sw + 0.5, t_cab), Palette.FELT_GREY)
			b.draw_rect(Rect2(x + sw * 0.3, top + 2, sw * 0.4, 2), Palette.CONCRETE)
	b.draw_rect(Rect2(X0, top, X1 - X0, t_cab), Palette.CONCRETE_DARK, false, 2.0)
	# The wavy band where the knife tip should be (dashed).
	var half := float(cfg["sweetWidth"]) / 2.0
	for sign in [-1.0, 1.0]:
		for k in range(0, 60, 2):
			var u0 := k / 60.0
			var u1 := (k + 1) / 60.0
			b.draw_line(Vector2(X0 + u0 * (X1 - X0), top + (centre(u0) + sign * half) * t_cab),
				Vector2(X0 + u1 * (X1 - X0), top + (centre(u1) + sign * half) * t_cab), Palette.FLASHLIGHT, 1.5)
	# The knife: blade tip at the current depth, handle sticking up.
	var tip_y := top + depth * t_cab
	b.draw_colored_polygon(PackedVector2Array([Vector2(knife_x, tip_y), Vector2(knife_x - 5, tip_y - 22), Vector2(knife_x + 11, tip_y - 22)]), Palette.CONCRETE)
	b.draw_rect(Rect2(knife_x - 5, tip_y - 52, 16, 30), Palette.BRICK)
	# Depth gauge on the right: too shallow (top) / good / too deep (bottom).
	var gx := 585.0
	var gw := 26.0
	var c := centre(t)
	var gy := func(d: float) -> float: return Y_MIN + d * (Y_MAX - Y_MIN)
	b.draw_rect(Rect2(gx, Y_MIN, gw, Y_MAX - Y_MIN), Palette.FELT_GREY)
	b.draw_rect(Rect2(gx, gy.call(c - half), gw, gy.call(c + half) - gy.call(c - half)), Palette.GOOD_GREEN)
	b.draw_rect(Rect2(gx - 6, gy.call(depth) - 2, gw + 12, 4), Palette.FLASHLIGHT)
	b.draw_string(_font, Vector2(gx - 20, Y_MIN - 6), "PŁYTKO", HORIZONTAL_ALIGNMENT_CENTER, gw + 40, 11, Palette.CONCRETE)
	b.draw_string(_font, Vector2(gx - 20, Y_MAX + 16), "GŁĘBOKO", HORIZONTAL_ALIGNMENT_CENTER, gw + 40, 11, Palette.CONCRETE)
	# Live word: how the cut looks right now (red/green marker once it is over).
	var zone := zone_at(depth, t)
	var label := "DOBRZE" if zone == "good" else ("ZA GŁĘBOKO" if zone == "deep" else "ZA PŁYTKO")
	var col: Color = Palette.GOOD_GREEN if zone == "good" else (Palette.WARNING_RED if zone == "deep" else Palette.CONCRETE)
	if ended:
		var clean: bool = verdict["grade"] == "bright"
		label = "CZYSTA MIEDŹ!" if clean else "MIEDŹ NADCIĘTA"
		col = Palette.GOOD_GREEN if clean else Palette.WARNING_RED
		b.draw_polyline(PackedVector2Array([Vector2(X0, 44), Vector2(X0 + 150, 41), Vector2(X0 + 300, 45)]), Palette.WARNING_RED, 2.0)
	elif not held:
		label = "Przytrzymaj lewy przycisk myszy"
		col = Palette.TEXT_PAPER
	b.draw_string(_font, Vector2(X0, 36), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, col)
