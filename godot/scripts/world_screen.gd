# "Walk up to a thing" (#671, #655): a screen that is a thing in the world. The camera walks from its home pose to a pose in
# front of the thing; the thing's controls are picked by where they are on the picture (no physics), the torch is the cursor.
# Knows nothing about what the thing is. The owner feeds it events (point / key), reads `goal` for its torch, and draws the values.
# A control is a Dictionary, all points in world space:
#   id, kind ("toggle" | "dial" | "button"), at: Vector3 (its middle), half: Vector2 (half its size in metres, label included),
#   get: Callable -> value, set: Callable(value)          (toggle, dial)
#   min, max, step, track: PackedVector3Array (where the pointer sits from min to max), grab: metres round the track (dial)
#   plate: {at: Vector3, half: Vector2, text: String}     (optional: ink written on a painted label)
extends Node

const WorldInk := preload("res://scripts/world_ink.gd")

signal focus_changed(id: String)
signal changed(id: String)
signal pressed(id: String)
signal arrived
signal left

var camera: Camera3D
var goal := Vector3.ZERO   # where the torch should point
var focused := ""
var k := 0.0               # 0 = home, 1 = in front of the thing
var controls: Array = []

var _cfg: Dictionary       # seconds, pickRadius (part of the picture's height), magnet 0..1; optional roam: true + sideways (#680, see neighbour)
var _home: Dictionary      # {pos: Vector3, rot: Vector3 in degrees, fov: float, wide: float = the narrowest shape (width / height) it was framed for}
var _there: Dictionary     # the same, plus look: Vector3 (what the torch rests on)
var _dir := 0
var _drag := ""
var _ink: Node             # world_ink.gd: the words on the painted labels

func setup(cam: Camera3D, home: Dictionary, cfg: Dictionary, labels_in: Node) -> void:
	camera = cam
	_home = home
	_there = home
	_cfg = cfg
	_ink = WorldInk.new()
	labels_in.add_child(_ink)
	place()

# ---- the walk ----

func enter(pose: Dictionary, list: Array, first := "", instant := false) -> void:
	_there = pose
	controls = list
	_ink.write(controls)
	_dir = 1
	_drag = ""
	focus(first)
	if instant or k >= 1.0:
		_finish(1.0)

func leave(instant := false) -> void:
	_drag = ""
	if k <= 0.0:
		return
	_dir = -1
	if instant:
		_finish(0.0)

func is_open() -> bool:   # in front of the thing, or on the way to it
	return _dir > 0 or (_dir == 0 and k > 0.0)

func is_moving() -> bool:
	return _dir != 0

func _process(delta: float) -> void:
	if _dir == 0:
		return
	var to := 1.0 if _dir > 0 else 0.0
	k = move_toward(k, to, delta / float(_cfg["seconds"]))
	if k == to:
		_finish(to)
	else:
		place()

func _finish(to: float) -> void:
	k = to
	_dir = 0
	place()
	if to > 0.0:
		arrived.emit()
	else:
		_ink.clear()
		controls = []
		focused = ""
		left.emit()

# Puts the camera where it belongs; call it again when the picture changes size.
func place() -> void:
	var e := smoothstep(0.0, 1.0, k)
	camera.position = (_home["pos"] as Vector3).lerp(_there["pos"], e)
	camera.rotation_degrees = (_home["rot"] as Vector3).lerp(_there["rot"], e)
	camera.fov = _fit_fov(lerpf(_home["fov"], _there["fov"], e), lerpf(_home["wide"], _there["wide"], e))
	for c: Dictionary in controls:
		if c.has("plate"):  # words only once we stand there: their pixels cannot grow smoothly
			_ink.place(c["id"], _rect(c["plate"]["at"], c["plate"]["half"]), k >= 1.0)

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
		if along + side * float(_cfg["sideways"]) < score:
			score = along + side * float(_cfg["sideways"])
			best = c["id"]
	return best

func pick_at_any(p: Vector2) -> String:  # the nearest control, however far
	var ids := controls.map(func(c: Dictionary) -> String: return c["id"])
	ids.sort_custom(func(a: String, b: String) -> bool: return on_picture(a).distance_to(p) < on_picture(b).distance_to(p))
	return ids[0] if not ids.is_empty() else ""

# ---- focus and values ----

func focus(id: String) -> void:
	focused = id
	goal = control(id)["at"] if id != "" else _there["look"]
	focus_changed.emit(id)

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

# ---- events; `p` = the pointer in pixels of the small picture ----

func point(event: InputEventMouse, p: Vector2) -> void:
	if k < 1.0 or is_moving():
		return
	var b := event as InputEventMouseButton
	if b != null and not b.pressed:
		if b.button_index == MOUSE_BUTTON_LEFT:
			_drag = ""
		return
	if _drag == "":
		var id := pick_at(p)
		if id != focused:
			focus(id)
	# The beam follows the hand, pulled a little towards the thing it is on
	var ray := camera.project_position(p, camera.global_position.distance_to(_there["look"]))
	goal = ray if focused == "" else ray.lerp(control(focused)["at"], float(_cfg["magnet"]) if _drag == "" else 0.0)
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

# Up / down: the next control of the list; left / right: its value; Enter: flip or press. True = the key was for us.
func key(event: InputEvent) -> bool:
	var ours := true
	var ready := k >= 1.0 and not is_moving()
	if _cfg.get("roam", false):
		for a: Array in [["ui_up", Vector2.UP], ["ui_down", Vector2.DOWN], ["ui_left", Vector2.LEFT], ["ui_right", Vector2.RIGHT]]:
			if event.is_action_pressed(a[0], true):
				if ready:
					focus(neighbour(focused, a[1]))
				return true
	if event.is_action_pressed("ui_up", true) or event.is_action_pressed("ui_down", true):
		if ready:
			var ids := controls.map(func(c: Dictionary) -> String: return c["id"])
			var step := -1 if event.is_action_pressed("ui_up", true) else 1
			focus(ids[posmod(ids.find(focused) + step, ids.size())] if focused != "" else ids[0])
	elif event.is_action_pressed("ui_left", true) or event.is_action_pressed("ui_right", true):
		if ready and focused != "":
			nudge(focused, -1 if event.is_action_pressed("ui_left", true) else 1)
	elif event.is_action_pressed("ui_accept"):
		if ready and focused != "":
			activate(focused)
	else:
		ours = false
	return ours
