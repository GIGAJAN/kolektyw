# The cellar radio as a thing (#681): a 1960s table set in a varnished case, cloth over the speaker, a lit glass scale with a
# needle, a switch knob, a tuning knob, a third knob long lost, and a tuning eye that closes on a station. Only the set and
# where its controls are; what it says is radio_station.gd, the walk up to it walk_up_view.gd, the paint radio_set_art.gd.
# Local space: the middle of the case's bottom is 0, x right, y up, the front faces +z.
extends Node3D

const Art := preload("res://scripts/radio_set_art.gd")
const Kit := preload("res://scripts/prop_kit.gd")
const SIZE := Vector3(0.5, 0.29, 0.2)
const OUTLINE := [Vector2(-0.25, 0.0), Vector2(0.25, 0.0), Vector2(0.25, 0.245), Vector2(0.236, 0.274), Vector2(0.205, 0.29),
	Vector2(-0.205, 0.29), Vector2(-0.236, 0.274), Vector2(-0.25, 0.245)]
const RIM := 0.012        # the case stands this far over the front board
const FACE := 0.1 - RIM
const POWER := Vector3(-0.2, 0.066, FACE)
const TUNE := Vector3(0.2, 0.066, FACE)
const EYE := Vector3(0.196, 0.205, FACE)
const TURN := 130.0       # the tuning knob goes this far to each side

var on := false
var at := 0               # which mark the needle is on
var marks := 5
var _needle: Node3D
var _tune: Node3D
var _power: Node3D
var _glass: StandardMaterial3D
var _eye: MeshInstance3D
var _eye_mat: StandardMaterial3D
var _light: OmniLight3D
var _glow := 1.0
var _lamp := 1.0
var _signal := false
var _shown := 0.0         # where the needle is on its way to `at`
var _warm := 0.0          # valves need a moment

func build(cfg: Dictionary, own_stand: bool) -> void:
	marks = (cfg["stations"] as Array).size()
	_glow = float(cfg["lamp"]["glow"])
	_lamp = float(cfg["lamp"]["energy"])
	_case()
	_scale(cfg)
	_power = _knob(POWER, 0.026)
	_tune = _knob(TUNE, 0.03)
	Kit.turned(_m("metal"), [[FACE, 0.0045], [FACE + 0.017, 0.0045], [FACE + 0.018, 0.0]], 6, Kit.node(self, Vector3(-0.2, 0.136, 0.0)))  # the shaft of the lost knob
	Kit.quad(_m("doily", true), Vector3(-0.17, SIZE.y + 0.0012, -0.085), Vector3(0.235, 0, 0.02), Vector3(-0.012, 0, 0.187), self, Rect2(0, 0, 1, 0.72))
	Kit.quad(_m("doily", true), Vector3(-0.182, SIZE.y + 0.0012, 0.102), Vector3(0.235, 0, 0.004), Vector3(0.002, -0.066, 0.005), self, Rect2(0, 0.72, 1, 0.28))
	# The aerial: a bit of wire twisted onto the socket at the back, up and away
	var last := Vector3(0.12, 0.1, -0.1)
	for q: Vector3 in [Vector3(0.15, 0.16, -0.125), Vector3(0.17, 0.3, -0.12), Vector3(0.155, 0.41, -0.1), Vector3(0.185, 0.47, -0.09), Vector3(0.18, 0.44, -0.075)]:
		Kit.bar(_m("metal"), last, q, 0.0026, self)
		last = q
	if own_stand:
		_stand()
	Kit.merge(self, [_needle, _power, _tune, _eye])
	_pose()

func _m(n: String, see_through := false) -> StandardMaterial3D:
	return Kit.mat(Art.DIR + n + ".png", see_through)

func _case() -> void:
	var plane := Rect2(-SIZE.x * 0.5, 0, SIZE.x, SIZE.y)
	var outline := PackedVector2Array(OUTLINE)
	Kit.cut(_m("front"), outline, FACE, plane, self)
	Kit.cut(_m("back"), outline, -0.1, plane, self, true)
	# The shell goes round in one picture; it starts at the bottom right corner
	var s := Kit.st()
	var rim := Kit.st()
	var long := 0.0
	for i in range(1, OUTLINE.size()):
		long += OUTLINE[i].distance_to(OUTLINE[(i + 1) % OUTLINE.size()])
	var gone := 0.0
	for i in range(1, OUTLINE.size()):
		var a: Vector2 = OUTLINE[i]
		var b: Vector2 = OUTLINE[(i + 1) % OUTLINE.size()]
		var d := a.distance_to(b)
		Kit.face(s, Vector3(b.x, b.y, -0.1), Vector3(a.x - b.x, a.y - b.y, 0), Vector3(0, 0, 0.2), Rect2((gone + d) / long, 0, -d / long, 1))
		gone += d
		# the front edge of the shell and the step down to the board
		var ia := a * Vector2(0.952, 0.92) + Vector2(0, 0.0116)
		var ib := b * Vector2(0.952, 0.92) + Vector2(0, 0.0116)
		_edge(rim, [a, b, ib, ia], [0.1, 0.1, 0.1, 0.1], Vector3.BACK)
		_edge(rim, [ia, ib, ib, ia], [0.1, 0.1, FACE, FACE], Vector3(-(a + b).x, 0.15 - (a + b).y * 0.5, 0).normalized())
	_edge(rim, [OUTLINE[0], OUTLINE[1], Vector2(0.238, 0.0116), Vector2(-0.238, 0.0116)], [0.1, 0.1, 0.1, 0.1], Vector3.BACK)
	Kit.done(s, _m("case"), self)
	Kit.done(rim, _m("front"), self)
	for x: float in [-0.21, 0.21]:   # rubber feet, one gone: that is why it leans
		if x < 0.0:
			Kit.box(_m("knob"), Vector3(x, -0.004, 0.07), Vector3(0.03, 0.008, 0.03), self, Rect2(0.1, 0.8, 0.1, 0.1))
		Kit.box(_m("knob"), Vector3(x, -0.004, -0.07), Vector3(0.03, 0.008, 0.03), self, Rect2(0.1, 0.8, 0.1, 0.1))

func _edge(s: SurfaceTool, p: Array, z: Array, normal: Vector3) -> void:
	Kit.four(s, range(4).map(func(k: int) -> Array:
		return [Vector3(p[k].x, p[k].y, z[k]), Vector2(p[k].x / SIZE.x + 0.5, 1.0 - p[k].y / SIZE.y), normal]))

func _scale(cfg: Dictionary) -> void:
	var g := Art.GLASS
	_glass = _m("glass").duplicate()
	_glass.emission_texture = _glass.albedo_texture
	_glass.emission = Palette.TORCH_BULB
	_glass.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	Kit.quad(_glass, Vector3(g.position.x, g.end.y, FACE + 0.002), Vector3(g.size.x, 0, 0), Vector3(0, -g.size.y, 0), self)
	_needle = Kit.node(self, Vector3(0, g.position.y, FACE + 0.0035))
	var red := Kit.glow(Palette.EYE_VEIN)
	Kit.quad(red, Vector3(-0.0016, g.size.y * 0.93, 0), Vector3(0.0032, 0, 0), Vector3(0.0006, -g.size.y * 0.86, 0), _needle)
	_light = Kit.lamp(self, Vector3(0.0, g.get_center().y + 0.01, FACE + 0.11), Palette.TORCH_BULB, cfg["lamp"])
	_eye_mat = Kit.glow(Color.WHITE, load(Art.DIR + "eye.png"))
	_eye_mat.uv1_scale = Vector3(1.0 / 3.0, 1.0, 1.0)
	_eye = Kit.cut(_eye_mat, Kit.round_outline(0.0165, 10), 0.0, Rect2(-0.0165, -0.0165, 0.033, 0.033), Kit.node(self, EYE + Vector3(0, 0, 0.002)))
	Kit.turned(_m("metal"), [[0.0, 0.021], [0.006, 0.0205], [0.006, 0.0165], [0.001, 0.0162]], 10, Kit.node(self, EYE))

func _knob(pos: Vector3, radius: float) -> Node3D:
	var n := Kit.node(self, pos)
	Kit.turned(_m("knob"), [[0.0, radius * 1.12], [0.004, radius * 1.12], [0.005, radius], [0.02, radius * 0.93], [0.023, radius * 0.84]], 14, n, Rect2(0, 0.75, 1, 0.25))
	Kit.cut(_m("knob"), Kit.round_outline(radius * 0.84, 14), 0.023, Rect2(-radius * 0.84, -radius * (0.84 + 0.56), radius * 1.68, radius * 2.24), n)
	return n

# No school desk under it on this computer (a licensed prop, local_props.gd): it stands on an upended parcel crate.
func _stand() -> void:
	var n := Kit.node(self, Vector3(0.012, 0.0, -0.005), Vector3(0, -4.0, 0))
	var high := global_position.y - 0.008
	var w := Vector2(0.5, 0.34)
	for q: Array in [[Vector3(-w.x, high, w.y), Vector3(w.x * 2.0, 0, 0), 0.0, 0.6], [Vector3(w.x, high, -w.y), Vector3(-w.x * 2.0, 0, 0), 0.0, 0.6],
			[Vector3(w.x, high, w.y), Vector3(0, 0, -w.y * 2.0), 0.6, 0.4], [Vector3(-w.x, high, -w.y), Vector3(0, 0, w.y * 2.0), 0.6, 0.4]]:
		Kit.quad(_m("crate"), (q[0] as Vector3) * Vector3(0.5, 1, 0.5) + Vector3(0, -high - 0.008, 0), (q[1] as Vector3) * 0.5, Vector3(0, -high, 0), n, Rect2(q[2], 0, q[3], 0.85))
	Kit.quad(_m("crate"), Vector3(-w.x * 0.5, -0.008, -w.y * 0.5), Vector3(w.x, 0, 0), Vector3(0, 0, w.y), n, Rect2(0, 0.85, 1, 0.15))
	# Solid, so nobody walks through the crate.
	var solid := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(w.x, high, w.y)
	shape.shape = box
	shape.position = Vector3(0, -0.008 - high * 0.5, 0)
	solid.add_child(shape)
	n.add_child(solid)

# ---- what it shows ----

func show_power(yes: bool, now := false) -> void:
	on = yes
	if now:
		_warm = 1.0 if on else 0.0
	_pose()

func show_tuned(mark: int, heard: bool, now := false) -> void:
	at = mark
	_signal = heard
	if now:
		_shown = at
	_pose()

func needle_x(mark: float) -> float:
	var g := Art.GLASS
	return g.position.x + Art.station_x(mark, marks)

func _process(delta: float) -> void:
	var warm := move_toward(_warm, 1.0 if on else 0.0, delta * (1.4 if on else 5.0))
	if warm == _warm and _shown == at:
		return
	_warm = warm
	_shown = move_toward(lerpf(_shown, at, 1.0 - exp(-12.0 * delta)), at, delta * 0.4)
	_pose()

func _pose() -> void:
	_needle.position.x = needle_x(_shown)
	_tune.rotation_degrees.z = lerpf(TURN, -TURN, _shown / maxf(1.0, marks - 1))
	_power.rotation_degrees.z = -60.0 if on else 25.0
	_glass.emission_enabled = _warm > 0.0
	_glass.emission_energy_multiplier = _glow * _warm
	_light.visible = _warm > 0.0
	_light.light_energy = _lamp * _warm
	var close := _signal and absf(_shown - at) < 0.08
	_eye_mat.uv1_offset.x = 0.0 if _warm < 0.7 else (2.0 / 3.0 if close else 1.0 / 3.0)

# The controls as world_screen.gd wants them; the owner adds get and set.
func controls() -> Array:
	var along := PackedVector3Array()
	var round := PackedVector3Array()
	for i in marks:
		along.append(global_transform * Vector3(needle_x(i), Art.GLASS.get_center().y, FACE))
	for i in 17:
		var a := deg_to_rad(lerpf(-TURN, TURN, i / 16.0))
		round.append(global_transform * (TUNE + Vector3(sin(a), cos(a), 0) * 0.026 + Vector3(0, 0, 0.02)))
	return [
		{"id": "power", "kind": "toggle", "at": global_transform * (POWER + Vector3(0, 0, 0.02)), "half": Vector2(0.032, 0.032)},
		{"id": "scale", "kind": "dial", "at": along[marks / 2], "half": Art.GLASS.size * 0.5, "track": along, "grab": 0.06, "min": 0, "max": marks - 1, "step": 1},
		{"id": "knob", "kind": "dial", "at": global_transform * (TUNE + Vector3(0, 0, 0.02)), "half": Vector2(0.036, 0.036), "track": round, "grab": 0.04, "min": 0, "max": marks - 1, "step": 1},
	]
