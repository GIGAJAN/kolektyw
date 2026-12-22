# "Walk up to a thing" (#671, #655): a screen that is a thing in the world. The camera walks from its home pose to a pose in
# front of the thing; the thing's controls are picked by where they are on the picture (no physics), the torch is the cursor.
# Knows nothing about what the thing is. The owner feeds it events (point / key), reads `goal` for its torch, and draws the values.
# A control is a Dictionary, all points in world space:
#   id, kind ("toggle" | "dial" | "button" | "key" | "text" | "still"), at: Vector3 (its middle), half: Vector2 (half its size in metres, label included),
#   aim: Vector3 (optional: where the torch rests on it, if not in its middle)
#   get: Callable -> value, set: Callable(value)          (toggle, dial)
#   min, max, step, track: PackedVector3Array (where the pointer sits from min to max), grab: metres round the track (dial)
#   catch: Callable(physical keycode)                     (key: picking it waits for the next key press; Esc or a click gives up)
#   get: Callable -> String, set: Callable(String), max: int = most letters, letters: String = the only ones allowed (optional),
#     enter: id of the button that Enter presses (optional)          (text: whatever is typed goes to the last one the torch was on;
#     Backspace rubs out, Ctrl+V pastes. The owner writes the words: `changed` tells it when)
#   plate: {at: Vector3, half: Vector2, text: String}     (optional: ink written on a painted label; it may also have
#     ink: Color, hug: Vector2 = where the words sit in it, tail: String = typed at the right end after dots, tail_ink,
#     lines: int = room to keep for this many lines, so a short text is not written bigger)
# "still" does nothing, it can only be looked at. `notes` are plates with an id that belong to no control.
# A pose may bring its own seconds, roam and sideways (else the ones of setup() count), and also (#673):
#   lean: Vector2 = half the size of a thing bigger than the picture: the view slides over it after the pointer or the focus
#   across: true = left / right walk the list too, for a choice between things that have no value to turn
# enter() with another pose while you already stand in front of the thing moves the camera from one part of it to the other.
extends Node

const WorldInk := preload("res://scripts/world_ink.gd")

signal focus_changed(id: String)
signal changed(id: String)
signal pressed(id: String)
signal waiting_changed(id: String)   # a "key" control waits for a key press; "" = no longer
signal arrived
signal left

var camera: Camera3D
var goal := Vector3.ZERO   # where the torch should point
var focused := ""
var k := 0.0               # 0 = home, 1 = in front of the thing
var turn := 1.0            # from the part of the thing you looked at before (0) to this one (1)
var waiting := ""          # the "key" control that waits for a key press
var writing := ""          # the "text" control that gets the typed letters
var controls: Array = []

var _cfg: Dictionary       # seconds, pickRadius (part of the picture's height), magnet 0..1; optional roam: true + sideways (#680, see neighbour)
var _home: Dictionary      # {pos: Vector3, rot: Vector3 in degrees, fov: float, wide: float = the narrowest shape (width / height) it was framed for}
var _there: Dictionary     # the same, plus look: Vector3 (what the torch rests on)
var _from: Dictionary      # the pose we came from inside the thing
var _plates: Array = []    # everything written: {id, at, half, text ...}
var _dir := 0
var _drag := ""
var _ink: Node             # world_ink.gd: the words on the painted labels
var _lean := Vector2.ZERO  # how far the view has slid over the thing, in metres
var _lean_to := Vector2.ZERO
var _hand := Vector2.INF   # where the pointer was last seen; INF = the keyboard has the torch

func setup(cam: Camera3D, home: Dictionary, cfg: Dictionary, labels_in: Node) -> void:
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF  # moved per drawn frame; pointing must use where it is now (#701)
	camera = cam
	_home = home
	_there = home
	_from = home
	_cfg = cfg
	_ink = WorldInk.new()
	labels_in.add_child(_ink)
	place()

# ---- the walk ----

func enter(pose: Dictionary, list: Array, first := "", instant := false, notes: Array = []) -> void:
	_from = _pose() if k > 0.0 else pose
	turn = 1.0 if _from == pose else 0.0
	_there = pose
	controls = list
	_plates = notes.duplicate()
	for c: Dictionary in list:
		if c.has("plate"):
			_plates.append((c["plate"] as Dictionary).merged({"id": c["id"]}))
	_ink.write(_plates)
	_dir = 1
	_drag = ""
	_hand = Vector2.INF
	_wait("")
	if control(writing).is_empty():
		writing = ""
	focus(first)
	_lean_to = _lean_at_focus()
	_lean = _lean_to
	if instant or (k >= 1.0 and turn >= 1.0):
		_finish(1.0)

func leave(instant := false) -> void:
	_drag = ""
	_wait("")
	if k <= 0.0:
		if _dir > 0:  # changed your mind before the first step
			_finish(0.0)
		return
	_dir = -1
	if instant:
		_finish(0.0)

func is_open() -> bool:   # in front of the thing, or on the way to it
	return _dir > 0 or (_dir == 0 and k > 0.0)

func is_moving() -> bool:
	return _dir != 0

# What this pose says about it, or what was given to setup().
func _opt(what: String, otherwise: Variant = null) -> Variant:
	return _there.get(what, _cfg.get(what, otherwise))

func _process(delta: float) -> void:
	if _dir == 0:
		_slide(delta)
		return
	var to := 1.0 if _dir > 0 else 0.0
	var step := delta / float(_opt("seconds"))
	k = move_toward(k, to, step)
	turn = minf(1.0, turn + step)
	if k == to and (to == 0.0 or turn >= 1.0):
		_finish(to)
	else:
		place()

func _finish(to: float) -> void:
	k = to
	turn = 1.0
	_dir = 0
	place()
	if to > 0.0:
		arrived.emit()
	else:
		_ink.clear()
		controls = []
		_plates = []
		focused = ""
		writing = ""
		left.emit()

# Where you stand in front of the thing, or between two of its parts.
func _pose() -> Dictionary:
	if turn >= 1.0:
		return _there
	var e := smoothstep(0.0, 1.0, turn)
	var p := _there.duplicate()
	for part: String in ["pos", "rot", "fov", "wide"]:
		p[part] = lerp(_from[part], _there[part], e)
	return p

# Puts the camera where it belongs; call it again when the picture changes size.
func place() -> void:
	var e := smoothstep(0.0, 1.0, k)
	var there := _pose()
	camera.position = (_home["pos"] as Vector3).lerp(there["pos"], e)
	camera.rotation_degrees = (_home["rot"] as Vector3).lerp(there["rot"], e)
	camera.fov = _fit_fov(lerpf(_home["fov"], there["fov"], e), lerpf(_home["wide"], there["wide"], e))
	if there.has("lean"):
		_lean = _lean.clamp(-_room(), _room())
		camera.position += camera.basis * Vector3(_lean.x, _lean.y, 0.0) * e
	for p: Dictionary in _plates:  # words only once we stand there: their pixels cannot grow smoothly
		_place_words(p)

func _place_words(p: Dictionary) -> void:
	_ink.place(p["id"], _rect(p["at"], p["half"]), k >= 1.0 and turn >= 1.0)

# ---- a thing bigger than the picture (pose "lean") ----

func _room() -> Vector2:  # how far the view may slide to each side until the edge of the thing is in the picture
	var s := camera.get_viewport().get_visible_rect().size
	var far := ((_there["look"] as Vector3) - (_there["pos"] as Vector3)).length()
	var half := tan(deg_to_rad(_fit_fov(_there["fov"], _there["wide"])) * 0.5) * far
	return ((_there["lean"] as Vector2) - Vector2(half * s.x / maxf(1.0, s.y), half)).max(Vector2.ZERO)

func _lean_at_focus() -> Vector2:  # the focused thing as near the middle as it goes
	if not _there.has("lean") or focused == "":
		return Vector2(0.0, _there["lean"].y) if _there.has("lean") else Vector2.ZERO  # you start reading at the top
	var d: Vector3 = Basis.from_euler((_there["rot"] as Vector3) * PI / 180.0).inverse() * ((control(focused)["at"] as Vector3) - (_there["look"] as Vector3))
	return Vector2(d.x, d.y)

func _slide(delta: float) -> void:
	if k < 1.0 or not _there.has("lean"):
		return
	var to := _lean_to.clamp(-_room(), _room())
	if _lean.distance_to(to) < 0.0002:
		return
	_lean = _lean.lerp(to, 1.0 - exp(-7.0 * delta))
	place()
	if _hand != Vector2.INF:
		_hover(_hand)  # the pointer lies still, the thing moved under it

# New words (or ink) on a label or a note.
func say(id: String, more: Dictionary) -> void:
	for p: Dictionary in _plates:
		if p["id"] == id:
			_ink.say(id, more)
			_place_words(p)

# On a squarer picture than the pose was framed for look wider, so the things at the sides stay in it.
func _fit_fov(fov: float, wide: float) -> float:
	var s := camera.get_viewport().get_visible_rect().size
	return rad_to_deg(2.0 * atan(tan(deg_to_rad(fov) * 0.5) * maxf(1.0, wide * s.y / maxf(1.0, s.x))))

# ---- where things are on the picture ----

func control(id: String) -> Dictionary:
	for c: Dictionary in controls:
		if c["id"] == id:
			return c
	return {}

func on_picture(id: String) -> Vector2:
	return camera.unproject_position(control(id)["at"])

func _rect(at: Vector3, half: Vector2) -> Rect2:
	var side := camera.global_basis * Vector3(half.x, half.y, 0.0)
	var r := Rect2(camera.unproject_position(at - side), Vector2.ZERO)
	return r.expand(camera.unproject_position(at + side))

# The nearest control whose outline is under the pointer or close to it.
func pick_at(p: Vector2) -> String:
	var best := ""
	var d := float(_cfg["pickRadius"]) * camera.get_viewport().get_visible_rect().size.y
	for c: Dictionary in controls:
		var r := _rect(c["at"], c["half"])
		var e := p.distance_to(p.clamp(r.position, r.end))
		if e < d or (e == 0.0 and p.distance_to(r.get_center()) < p.distance_to(on_picture(best))):
			d = e
			best = c["id"]
	return best

# Where along its track (0..1) a dial would point at p, and how far off the track p is.
func _on_track(c: Dictionary, p: Vector2) -> Vector2:
	var pts: PackedVector3Array = c["track"]
	var best := Vector2(0.0, INF)
	for i in pts.size() - 1:
		var a := camera.unproject_position(pts[i])
		var b := camera.unproject_position(pts[i + 1])
		var q := Geometry2D.get_closest_point_to_segment(p, a, b)
		if q.distance_to(p) < best.y:
			best = Vector2((i + a.distance_to(q) / maxf(0.001, a.distance_to(b))) / (pts.size() - 1), q.distance_to(p))
	return best

# The point of the picture where a dial stands at value v.
func track_point(id: String, v: float) -> Vector2:
	var c := control(id)
	var pts: PackedVector3Array = c["track"]
	var t := inverse_lerp(float(c["min"]), float(c["max"]), v) * (pts.size() - 1)
	var i := clampi(int(t), 0, pts.size() - 2)
	return camera.unproject_position(pts[i].lerp(pts[i + 1], t - i))

# Things scattered about, not in a list (cfg roam): the next one in the arrow's direction; `sideways` = how much a miss to the side costs.
func neighbour(id: String, dir: Vector2) -> String:
	if id == "":
		return pick_at_any(camera.unproject_position(_there["look"]))
	var best := id
	var score := INF
	for c: Dictionary in controls:
		var d := on_picture(c["id"]) - on_picture(id)
		var along := d.dot(dir)
		var side := absf(d.dot(dir.orthogonal()))
		if c["id"] == id or along < 4.0 or side > along * 3.0:
			continue
		if along + side * float(_opt("sideways")) < score:
			score = along + side * float(_opt("sideways"))
			best = c["id"]
	return best

func pick_at_any(p: Vector2) -> String:  # the nearest control, however far
	var ids := controls.map(func(c: Dictionary) -> String: return c["id"])
	ids.sort_custom(func(a: String, b: String) -> bool: return on_picture(a).distance_to(p) < on_picture(b).distance_to(p))
	return ids[0] if not ids.is_empty() else ""

# ---- focus and values ----

func focus(id: String) -> void:
	focused = id
	if control(id).get("kind", "") == "text":
		writing = id
	goal = _aim_at(id) if id != "" else _there["look"]
	focus_changed.emit(id)

func _aim_at(id: String) -> Vector3:
	return control(id).get("aim", control(id)["at"])

func set_value(id: String, v: Variant) -> void:
	var c := control(id)
	if c["kind"] == "dial":
		var lo := float(c["min"])
		v = clampf(lo + snappedf(float(v) - lo, float(c["step"])), lo, float(c["max"]))
	if v != c["get"].call():
		c["set"].call(v)
		changed.emit(id)

func nudge(id: String, dir: int) -> void:
	var c := control(id)
	match c.get("kind", ""):
		"dial": set_value(id, float(c["get"].call()) + dir * float(c["step"]))
		"toggle": set_value(id, dir > 0)

func activate(id: String) -> void:
	var c := control(id)
	match c.get("kind", ""):
		"toggle": set_value(id, not c["get"].call())
		"button": pressed.emit(id)
		"key": _wait(id)

func _wait(id: String) -> void:
	if waiting != id:
		waiting = id
		waiting_changed.emit(id)

# The next key goes to the control that waits for it, whatever that key does elsewhere.
func _catch(event: InputEvent) -> bool:
	if event is InputEventJoypadButton and event.is_pressed():
		_wait("")
		return true
	var e := event as InputEventKey
	if e == null:
		return false
	if e.pressed and not e.echo:
		var c := control(waiting)
		_wait("")
		if e.physical_keycode != KEY_ESCAPE and e.physical_keycode != 0:
			c["catch"].call(int(e.physical_keycode))
	return true

# Typing. The torch comes back to the words, so that Enter never presses the thing the pointer was left on.
func _type(e: InputEventKey) -> bool:
	if e == null or not e.pressed or writing == "" or k < 1.0 or is_moving():
		return false
	var c := control(writing)
	var on_words := focused in ["", writing]
	if e.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		if on_words and c.has("enter") and not e.echo:
			activate(c["enter"])
		return on_words
	var words: String = c["get"].call()
	var typed := ""
	if e.keycode == KEY_BACKSPACE:
		words = words.left(-1)
	elif e.is_command_or_control_pressed() and not e.alt_pressed:
		if e.keycode != KEY_V:
			return false
		typed = DisplayServer.clipboard_get().strip_edges().get_slice("\n", 0).strip_edges()
	elif e.unicode >= 32 and e.unicode != 127 and (on_words or e.keycode != KEY_SPACE):  # on a button the space bar presses it
		typed = char(e.unicode)
	else:
		return false
	if focused != writing:
		_walk_to(writing)
	for l in typed:
		if words.length() < int(c["max"]) and (not c.has("letters") or (c["letters"] as String).contains(l)):
			words += l
	set_value(writing, words)
	return true

# ---- events; `p` = the pointer in pixels of the small picture ----

func point(event: InputEventMouse, p: Vector2) -> void:
	if k < 1.0 or is_moving():
		return
	var b := event as InputEventMouseButton
	if waiting != "":
		if b == null or not b.pressed:
			return
		_wait("")  # a click gives up; on a line it asks for that one
	if b != null and not b.pressed:
		if b.button_index == MOUSE_BUTTON_LEFT:
			_drag = ""
		return
	_hand = p
	if _there.has("lean"):  # the head follows the hand; it is at the end of its way a bit before the edge of the picture
		var n := (p / camera.get_viewport().get_visible_rect().size * 2.0 - Vector2.ONE) * 1.3
		_lean_to = n.clampf(-1.0, 1.0) * Vector2(1.0, -1.0) * _room()
	_hover(p)
	if focused == "":
		return
	if b != null and b.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		if control(focused)["kind"] == "dial":
			nudge(focused, 1 if b.button_index == MOUSE_BUTTON_WHEEL_UP else -1)
	elif b != null and b.button_index == MOUSE_BUTTON_LEFT:
		if control(focused)["kind"] != "dial":
			activate(focused)
		elif _on_track(control(focused), p).y <= _rect(goal, Vector2(control(focused)["grab"], 0.0)).size.x * 0.5:
			_drag = focused
	if _drag != "":
		var c := control(_drag)
		set_value(_drag, lerpf(float(c["min"]), float(c["max"]), _on_track(c, p).x))

func _hover(p: Vector2) -> void:
	if _drag == "":
		var id := pick_at(p)
		if id != focused:
			focus(id)
	# The beam follows the hand, pulled a little towards the thing it is on
	var ray := camera.project_position(p, camera.global_position.distance_to(_there["look"]))
	goal = ray if focused == "" else ray.lerp(_aim_at(focused), float(_cfg["magnet"]) if _drag == "" else 0.0)

# Up / down: the next control of the list; left / right: its value; Enter: flip or press. True = the key was for us.
func key(event: InputEvent) -> bool:
	if waiting != "":
		return _catch(event)
	if _type(event as InputEventKey):
		return true
	var ours := true
	var ready := k >= 1.0 and not is_moving()
	if _opt("roam", false):
		for a: Array in [["ui_up", Vector2.UP], ["ui_down", Vector2.DOWN], ["ui_left", Vector2.LEFT], ["ui_right", Vector2.RIGHT]]:
			if event.is_action_pressed(a[0], true):
				if ready:
					_walk_to(neighbour(focused, a[1]))
				return true
	var across: bool = _opt("across", false)
	var back := event.is_action_pressed("ui_up", true) or (across and event.is_action_pressed("ui_left", true))
	if back or event.is_action_pressed("ui_down", true) or (across and event.is_action_pressed("ui_right", true)):
		if ready:
			var ids := controls.map(func(c: Dictionary) -> String: return c["id"])
			_walk_to(ids[posmod(ids.find(focused) + (-1 if back else 1), ids.size())] if focused != "" else ids[0])
	elif event.is_action_pressed("ui_left", true) or event.is_action_pressed("ui_right", true):
		if ready and focused != "":
			nudge(focused, -1 if event.is_action_pressed("ui_left", true) else 1)
	elif event.is_action_pressed("ui_accept"):
		if ready and focused != "":
			activate(focused)
	else:
		ours = false
	return ours

func _walk_to(id: String) -> void:  # by the keyboard
	_hand = Vector2.INF
	focus(id)
	_lean_to = _lean_at_focus()
