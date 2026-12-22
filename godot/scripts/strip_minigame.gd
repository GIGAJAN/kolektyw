# Cable stripping minigame (rules ported from src/minigames/stripping.js): the cable on the bench, over the paused game.
# Hold the left mouse button and drag the knife along the cable; mouse height = cut depth. Keep the edge in the sheath, on
# the pale stripe: too shallow leaves insulation (less copper), too deep nicks the copper (too many nicks = burnt copper).
# Esc cancels (finished is emitted with an empty dictionary, nothing consumed). The pure verdict maths lives in
# cellar_processing.gd; this file is the knife's rules; the picture is strip_bench_view.gd (#684). Tests drive it with setup()/set_pointer()/step().
extends CanvasLayer

signal finished(result: Dictionary)  # {grade, quality, yieldMult}, or {} = cancelled

const Proc := preload("res://scripts/cellar_processing.gd")
const View := preload("res://scripts/strip_bench_view.gd")

# The board the rules are counted on (the view turns the mouse into these).
const X0 := 40.0   # where the cable starts and ends
const X1 := 540.0
const Y_MIN := 50.0   # mouse height range that maps to depth 0..1
const Y_MAX := 250.0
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
var _item := ""
var _view: Control

# Sets up the cut for one cable (no nodes yet, so tests can run it headless).
func setup(gs: Node, item_id: String, phase := -1.0) -> void:
	_item = item_id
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

# `intro`: the view comes down to the bench top (the first cable of a job); the next cables are simply there.
func open(intro := true) -> void:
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
	_view = View.new()
	_view.setup(self, _item, intro)
	add_child(_view)
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CONFINED_HIDDEN  # the knife is the pointer
		get_viewport().warp_mouse(_view.start_point() * _view.size)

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
	elif event is InputEventMouse:
		var p: Vector2 = _view.to_board((_view.make_input_local(event) as InputEventMouse).position / _view.size)
		set_pointer(p.x, p.y)
		if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			held = (event as InputEventMouseButton).pressed and not ended

func _process(delta: float) -> void:
	if not is_open:
		return
	step(minf(delta, 0.05))
	if _view != null:
		_view.sync(delta)

func _finish(result: Dictionary) -> void:
	if _closed:
		return
	_closed = true
	if is_open:
		is_open = false
		if _view != null:
			_view.queue_free()
			_view = null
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
