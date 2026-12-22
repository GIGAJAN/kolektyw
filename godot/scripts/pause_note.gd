# What you can do in a pause (#675): written on a torn page of an exercise book, tucked under the strap of the raised
# wristwatch (wristwatch.gd). The torch in the other hand is the cursor, a red pencil marks the line it is on. The words are
# the game's font on the same fat pixels as the picture (hud_pixel.gd). Mouse, arrows and Enter; Esc belongs to menu.gd.
extends Control

const HudPixel := preload("res://scripts/hud_pixel.gd")
const WorldInk := preload("res://scripts/world_ink.gd")
const Kit := preload("res://scripts/prop_kit.gd")
const Art := preload("res://scripts/wristwatch_art.gd")
const Wristwatch := preload("res://scripts/wristwatch.gd")

var focused := ""
var _watch: Wristwatch
var _cfg: Dictionary
var _rows: Array = []      # [{id, text, call}]
var _minutes: Callable
var _runs: Callable        # does the world go on meanwhile?
var _runs_text := ""
var _page: Node3D
var _pic: HudPixel
var _ink: WorldInk
var _pencil: Control
var _at := {}              # id -> Rect2 in pixels of the picture

# rows: [{id, text, call}] top to bottom. minutes() = the time for the dial, runs() = true when nobody waits for you.
func setup(watch: Node3D, cfg: Dictionary, rows: Array, minutes: Callable, runs: Callable, runs_text: String) -> void:
	_watch = watch
	_cfg = cfg
	_rows = rows
	_minutes = minutes
	_runs = runs
	_runs_text = runs_text
	focused = rows[0]["id"]
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_page = Kit.node(_watch.hold, Wristwatch._v(_cfg["at"]), Wristwatch._v(_cfg["turn"]))
	_sheet()
	_watch.dress()
	_pic = HudPixel.new()
	_pic.layer = 4   # over the raid's own words
	add_child(_pic)
	_pencil = Control.new()
	_pencil.draw.connect(_scribble)
	_pic.add_child(_pencil)
	_ink = WorldInk.new()
	_pic.add_child(_ink)
	var words := []
	for r: Dictionary in _rows:
		words.append({"id": r["id"], "text": r["text"], "ink": Palette.GUARD_ARMBAND, "hug": Vector2(0.0, 0.5)})
	words.append({"id": "", "text": _runs_text, "ink": Palette.EYE_VEIN, "hug": Vector2(0.0, 0.5)})
	_ink.write(words)
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN   # the torch is the pointer
	_place()

func _exit_tree() -> void:
	if is_instance_valid(_page) and is_instance_valid(_watch) and not _watch.is_going_down():   # on the way down the page goes with the arm
		_page.queue_free()

# The page is folded and a little curled: a strip of facets, its top edge behind the wrist.
func _sheet() -> void:
	var size := _size()
	var s := Kit.st()
	var n := 8
	var bow := func(k: float) -> float: return -0.010 * sin(k * PI) - (0.004 if k > 0.5 else 0.0) * (k - 0.5)
	for i in n:
		var a := float(i) / n
		var b := float(i + 1) / n
		Kit.face(s, Vector3(size.x * a, 0.0, bow.call(a)), Vector3(size.x / n, 0.0, bow.call(b) - bow.call(a)), Vector3(0.0, -size.y, 0.004), Rect2(a, 0.0, 1.0 / n, 1.0))
	Kit.done(s, Kit.mat(Art.DIR + "page.png", true), _page)

func _size() -> Vector2:
	return Vector2(_cfg["size"][0], _cfg["size"][1])

func _line(i: int) -> Vector3:   # the middle of the left end of a line, on the page
	return Vector3(float(_cfg["margin"]), -float(_cfg["firstLine"]) - i * float(_cfg["step"]), 0.0)

func _spot(on_page: Vector3) -> Vector2:
	return Wristwatch.on_picture(_page.transform * on_page, float(_pic.pic.x) / _pic.pic.y) * Vector2(_pic.pic)

func _place() -> void:
	var up := _watch.is_up()
	var i := 0
	_at = {}
	for id: String in _rows.map(func(r: Dictionary) -> String: return r["id"]) + [""]:
		var a := _spot(_line(i))
		var b := _spot(_line(i) + Vector3(_size().x - float(_cfg["margin"]) - 0.008, 0.0, 0.0))
		var tall := _spot(_line(1)).y - _spot(_line(0)).y
		var r := Rect2(a.x, (a.y + b.y - tall) * 0.5, b.x - a.x, tall)
		_ink.place(id, r, up and (id != "" or _runs.call()))
		if id != "":
			_at[id] = r
		i += 1
	_pencil.visible = up
	_pencil.queue_redraw()

func _process(_delta: float) -> void:
	if not is_instance_valid(_watch):   # the place went with the arm; menu.gd closes the pause
		return
	_watch.show_time(_minutes.call())
	var i := _index(focused)
	var to := _page.transform * (_line(i) + Vector3(_size().x * 0.33, 0.0, 0.0))
	to = to.lerp(_watch.arm.position, float(_cfg["lightOnWatch"]))   # the watch stays in the edge of the beam
	_watch.aim = _watch.aim.lerp(to, 1.0 - exp(-10.0 * _delta))
	_place()

func _index(id: String) -> int:
	for i in _rows.size():
		if _rows[i]["id"] == id:
			return i
	return 0

# Red pencil: a tick in the margin and a line under the words, drawn twice by an impatient hand.
func _scribble() -> void:
	if not _at.has(focused):
		return
	var l: Label = _ink._labels[focused]
	var rng := RandomNumberGenerator.new()
	rng.seed = focused.hash()
	var y := l.position.y + l.size.y
	var long := l.size.x * 1.02
	for pass_no in 2:
		var off := rng.randf_range(-1.0, 1.0)
		for x in range(int(rng.randf_range(-3, 1)), int(long + rng.randf_range(0, 6)), 2):
			if rng.randf() < 0.06:
				off += signf(rng.randf_range(-1.0, 1.0))
			if rng.randf() > 0.12:
				_pencil.draw_rect(Rect2((l.position.x + x), y + pass_no * 2.0 + roundf(off + x * 0.012 * (1 - 2 * pass_no)), 2, 1), Palette.EYE_VEIN)
	var tick := Vector2(l.position.x - 13.0, l.position.y + l.size.y * 0.5).round()
	for p: Vector2 in [Vector2(0, 0), Vector2(1, 1), Vector2(2, 2), Vector2(3, 3), Vector2(4, 1), Vector2(5, -1), Vector2(6, -3), Vector2(7, -5), Vector2(8, -6)]:
		_pencil.draw_rect(Rect2(tick + p, Vector2(2, 2)), Palette.EYE_VEIN)

# ---- choosing ----

func _input(event: InputEvent) -> void:
	if not is_instance_valid(_watch) or not _watch.is_up():
		return
	if event is InputEventMouse:
		var hit := _under((event as InputEventMouse).position)
		if hit != "":
			focused = hit
			if event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
				_choose()
	elif event.is_action_pressed("ui_down", true):
		_step(1)
	elif event.is_action_pressed("ui_up", true):
		_step(-1)
	elif event.is_action_pressed("ui_accept"):
		_choose()

func _under(mouse: Vector2) -> String:
	var p := mouse / _pic.scale
	for id: String in _at:
		if (_at[id] as Rect2).grow_individual(16.0, 0.0, 0.0, 0.0).has_point(p):
			return id
	return ""

# The middle of a line on the screen (for tests).
func on_screen(id: String) -> Vector2:
	return (_at[id] as Rect2).get_center() * _pic.scale

func _step(by: int) -> void:
	get_viewport().set_input_as_handled()
	focused = _rows[posmod(_index(focused) + by, _rows.size())]["id"]

func _choose() -> void:
	get_viewport().set_input_as_handled()
	(_rows[_index(focused)]["call"] as Callable).call()
