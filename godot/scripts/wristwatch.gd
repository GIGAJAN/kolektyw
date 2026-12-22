# The left forearm with the watch (#675): a worn mechanical watch on a cracked strap, the wrist and fist of the pack's rig
# (props/fp_arms, the same arms as fp_arms.gd) with our own skin, a sweater cuff and a frayed jacket sleeve of our own round it.
# Only the thing and what its hands show. Who holds it up: wristwatch_view.gd. Paint: wristwatch_art.gd. Numbers: data/wristwatch.json.
# Local space, metres: the wrist joint is 0, +x towards the hand (3 o'clock), +y = 12 o'clock, +z out of the back of the wrist.
#   show_time(minutes since midnight)   the two black hands
#   show_second(0..60)                  the thin red hand
#   show_left(seconds, minutes)        a raid (#676): the minute hand (and the red one) runs towards 12, there the time is up; the red
#                                       band covers what is left; the hour hand keeps the real hour. The last minute: the band is seconds
#   show_sector(from, to)               a red band on the minute ring from one minute mark to another (0..60, clockwise): how much
#                                       time is left, for the raid (#676); clear_sector() takes it off
extends Node3D

const Art := preload("res://scripts/wristwatch_art.gd")
const Kit := preload("res://scripts/prop_kit.gd")
const RIG := "res://props/fp_arms/arms_rig.glb"
const WATCH := Vector3(-0.019, 0.0, 0.0285)   # the back of the case
const R := 0.021
const DIAL_Z := 0.0071
const WRIST := Vector2(0.0405, 0.0315)         # half the strap's loop, across and through the wrist
const SIDES := 18

var _watch: Node3D
var _hour: Node3D
var _minute: Node3D
var _second: Node3D
var _sector: MeshInstance3D
var _band := Vector2(-1, -1)   # what the band shows, so it is built only when it changes

func build(cfg: Dictionary) -> void:
	_arm(cfg)
	_sleeve()
	_watch = Kit.node(self, WATCH, Vector3(1.5, 0.0, -2.0))   # never quite straight on the wrist
	_case()
	_strap()
	Kit.merge(_watch, [_hour, _minute, _second])

static func _m(n: String, cut := false) -> StandardMaterial3D:
	return Kit.mat(Art.DIR + n + ".png", cut)

# ---- what it shows ----

func show_time(minutes: float) -> void:
	_hour.rotation.z = -fposmod(minutes / 60.0, 12.0) / 12.0 * TAU
	_minute.rotation.z = -fposmod(minutes, 60.0) / 60.0 * TAU

func show_second(seconds: float) -> void:
	_second.rotation.z = -floorf(fposmod(seconds, 60.0)) / 60.0 * TAU   # it ticks

func show_left(seconds: float, minutes: float) -> void:
	var left := maxf(0.0, seconds)
	show_time(minutes)
	_minute.rotation.z = fposmod(left / 60.0, 60.0) / 60.0 * TAU
	var whole := ceili(left)   # as raid_run.gd clock_text() counts
	show_second(-whole)
	var marks := float(whole) if whole <= 60 else ceilf(minf(left / 60.0, 60.0) * 6.0) / 6.0
	show_sector(60.0 - marks, 60.0)

func show_sector(from: float, to: float) -> void:
	if _band == Vector2(from, to):
		return
	clear_sector()
	_band = Vector2(from, to)
	var long := clampf(to - from, 0.0, 60.0)
	if long <= 0.0:
		return
	var s := Kit.st()
	var steps := maxi(1, ceili(long))
	for i in steps:
		var p: Array = []
		for k: Vector2 in Kit.ROUND:
			var a := (from + long * (i + k.x) / steps) / 60.0 * TAU
			p.append([Vector3(sin(a), cos(a), 0.0) * lerpf(0.0174, 0.0152, k.y) + Vector3.BACK * (DIAL_Z + 0.0002), Vector2(0.7 + 0.28 * fposmod(i * 0.37, 1.0), k.y), Vector3.BACK])
		Kit.four(s, p)
	_sector = Kit.done(s, _m("hands"), _watch)
	_sector.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sector.layers = _hour_mesh().layers

# From which minute mark to which the band lies (for tests).
func band() -> Vector2:
	return _band

func clear_sector() -> void:
	_band = Vector2(-1, -1)
	if _sector != null:
		_sector.free()
		_sector = null

# Where the hands point now: hours 0..12, minutes 0..60, seconds 0..60 (for tests).
func reads() -> Vector3:
	return Vector3(fposmod(-_hour.rotation.z, TAU) / TAU * 12.0, fposmod(-_minute.rotation.z, TAU) / TAU * 60.0, fposmod(-_second.rotation.z, TAU) / TAU * 60.0)

# The middle of the dial and a point on the rim of the case, in the space of this node.
func dial() -> Vector3:
	return _watch.transform * Vector3(0, 0, DIAL_Z)

func rim(angle: float) -> Vector3:   # counted clockwise from 12
	return _watch.transform * Vector3(sin(angle) * R, cos(angle) * R, DIAL_Z)

func _hour_mesh() -> MeshInstance3D:
	return _hour.get_child(0) as MeshInstance3D

# ---- the watch ----

func _case() -> void:
	var m := _m("case")
	Kit.turned(m, [[0.0006, 0.0192], [0.0022, 0.0206], [0.0058, R], [0.0072, 0.0206], [0.0088, 0.0192], [0.0091, 0.0183], [DIAL_Z, 0.0178]], 28, _watch)
	Kit.cut(_m("face"), Kit.round_outline(0.018, 28), DIAL_Z, Rect2(-Art.FACE * 0.5, -Art.FACE * 0.5, Art.FACE, Art.FACE), _watch).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Kit.cut(_m("glass", true), Kit.round_outline(0.0179, 28), 0.0092, Rect2(-Art.FACE * 0.5, -Art.FACE * 0.5, Art.FACE, Art.FACE), _watch).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for x: float in [-1.0, 1.0]:
		for y: float in [-1.0, 1.0]:   # lugs, bent down to the strap
			var part := Rect2(0.2 + 0.2 * x, 0.5 + 0.2 * y, 0.12, 0.25)
			Kit.bar(m, Vector3(x * 0.0112, y * 0.0165, 0.0036), Vector3(x * 0.0112, y * 0.0232, 0.0018), 0.0037, _watch, part)
			Kit.bar(m, Vector3(x * 0.0112, y * 0.0228, 0.0021), Vector3(x * 0.0112, y * 0.0256, -0.0014), 0.0033, _watch, part)
	var crown := Kit.node(_watch, Vector3(R - 0.0006, 0.0, 0.0044), Vector3(0, 90, 0))
	Kit.turned(m, [[0.0, 0.0012], [0.0011, 0.0013], [0.0012, 0.003], [0.0036, 0.003], [0.0041, 0.0023], [0.0041, 0.0]], 9, crown, Rect2(0.1, 0.35, 0.4, 0.3))
	# Hands: blued steel with a slit of dead lume, and a thin red one for the seconds
	_hour = _hand([Vector2(-0.0009, -0.003), Vector2(-0.0009, 0.003), Vector2(-0.00165, 0.0045), Vector2(-0.00125, 0.0088), Vector2(0, 0.0109), Vector2(0.00125, 0.0088), Vector2(0.00165, 0.0045), Vector2(0.0009, 0.003), Vector2(0.0009, -0.003)], 0.0076)
	_slit(_hour, 0.0049, 0.0085, 0.00062, 0.0077)
	_minute = _hand([Vector2(-0.0008, -0.0034), Vector2(-0.00075, 0.004), Vector2(-0.00125, 0.0062), Vector2(-0.0009, 0.0135), Vector2(0, 0.0162), Vector2(0.0009, 0.0135), Vector2(0.00125, 0.0062), Vector2(0.00075, 0.004), Vector2(0.0008, -0.0034)], 0.0080)
	_slit(_minute, 0.0066, 0.0132, 0.00045, 0.0081)
	_second = _hand([Vector2(-0.0007, -0.0052), Vector2(-0.0002, -0.002), Vector2(-0.0002, 0.0158), Vector2(0.0002, 0.0158), Vector2(0.0002, -0.002), Vector2(0.0007, -0.0052)], 0.0084, 0.72)
	Kit.turned(m, [[0.0078, 0.0011], [0.0087, 0.001], [0.0088, 0.0]], 8, _watch, Rect2(0.3, 0.4, 0.2, 0.2))

func _hand(shape: Array, z: float, paint := 0.04) -> Node3D:
	var n := Kit.node(_watch, Vector3.ZERO)
	var wide := 0.004   # one third of the picture is one paint
	Kit.cut(_m("hands"), PackedVector2Array(shape), z, Rect2(-0.002 - paint * wide * 3.6, -0.006, wide * 3.6, 0.024), n).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n

func _slit(hand: Node3D, from: float, to: float, half: float, z: float) -> void:
	Kit.quad(_m("hands"), Vector3(-half, to, z), Vector3(half * 2.0, 0, 0), Vector3(0, from - to, 0), hand, Rect2(0.36, 0.0, 0.1, 1.0)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _strap() -> void:
	var path: Array[Vector2] = [Vector2(0.0212, 0.0002), Vector2(0.0252, -0.0012)]   # (12 o'clock side, height), then round the wrist
	var o := Vector2(0.0, -WATCH.z)
	var turns := 13
	for i in turns + 1:
		var a := lerpf(0.86, TAU - 0.86, float(i) / turns)
		path.append(o + Vector2(sin(a) * WRIST.x, cos(a) * WRIST.y))
	path.append(Vector2(-0.0252, -0.0012))
	path.append(Vector2(-0.0212, 0.0002))
	var long := [0.0]
	for i in path.size() - 1:
		long.append(long[i] + path[i].distance_to(path[i + 1]))
	var s := Kit.st()
	var half := Art.STRAP.x * 0.5
	for i in path.size() - 1:
		var p: Array = []
		var q: Array = [[], []]
		for k: Vector2 in Kit.ROUND:
			var j := i + int(k.y)
			var on := (path[mini(j + 1, path.size() - 1)] - path[maxi(j - 1, 0)]).normalized()
			var out := Vector3(0.0, -on.y, on.x)
			if out.dot(Vector3(0, path[j].x - o.x, path[j].y - o.y)) < 0.0:
				out = -out
			var at := Vector3(0.0, path[j].x, path[j].y) + out * 0.0012
			var v: float = long[j] / long[-1]
			p.append([at + Vector3.RIGHT * lerpf(-half, half, k.x), Vector2(k.x, v), out])
			for side in 2:
				var x := half * (side * 2.0 - 1.0)
				q[side].append([at + Vector3.RIGHT * x - out * 0.0024 * k.x, Vector2(0.03 + side * 0.94, v), Vector3.RIGHT * signf(x)])
		Kit.four(s, p)
		Kit.four(s, q[0])
		Kit.four(s, q[1])
	Kit.done(s, _m("strap"), _watch)

# ---- the arm ----

func _arm(cfg: Dictionary) -> void:
	var rig := (load(RIG) as PackedScene).instantiate() as Node3D
	for a in rig.find_children("*", "AnimationPlayer", true, false):
		a.free()
	add_child(rig)
	var sk := rig.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	sk.reset_bone_poses()
	for mi: MeshInstance3D in rig.find_children("*", "MeshInstance3D", true, false):
		mi.material_override = _m("skin")
		mi.mesh = _bare_hand(mi, sk)
	var at := func(n: String) -> Vector3: return sk.get_bone_global_pose(sk.find_bone(n)).origin
	var wrist: Vector3 = at.call("hand.L")
	var along: Vector3 = (wrist - at.call("forearm.L")).normalized()
	var back := Vector3.BACK.cross(along).normalized()   # out of the back of the hand
	var thumb := along.cross(back)
	# A loose fist: every finger joint closes round the axis across the palm, the last fingers a little more
	var bend := func(bone: String, deg: float) -> void:
		var b := sk.find_bone(bone)
		var axis := (sk.get_bone_global_pose(b).basis.orthonormalized().inverse() * thumb).normalized()
		sk.set_bone_pose_rotation(b, sk.get_bone_pose_rotation(b) * Quaternion(axis, -deg_to_rad(deg)))
	bend.call("hand.L", float(cfg["handDrop"]))
	var fingers := ["index", "middle", "ring", "pinky"]
	for f in 4:
		for j in 3:
			bend.call("f_%s.0%d.L" % [fingers[f], j + 1], float(cfg["curl"][j]) * (1.0 - 0.09 * f))
	# Pack space -> ours: along the arm = +x, back of the wrist = +z, the thumb is on the 6 o'clock side
	var turn := Basis(along, -thumb, back).inverse()
	rig.transform = Transform3D(turn, turn * -wrist)

# The pack's mesh holds two whole arms; we draw only what is not under the sleeve.
func _bare_hand(mi: MeshInstance3D, sk: Skeleton3D) -> ArrayMesh:
	var a := mi.mesh.surface_get_arrays(0)
	var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var much: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var per: int = bones.size() / a[Mesh.ARRAY_VERTEX].size()
	var ours := func(v: int) -> bool:
		for k in per:
			if much[v * per + k] > 0.0:
				var b := mi.skin.get_bind_bone(bones[v * per + k])
				var n := String(mi.skin.get_bind_name(bones[v * per + k])) if b < 0 else sk.get_bone_name(b)
				if n.ends_with(".L") and not n in ["shoulder.L", "upper_arm.L"]:
					return true
		return false
	var kept := PackedInt32Array()
	var all: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	for i in range(0, all.size(), 3):
		if ours.call(all[i]) or ours.call(all[i + 1]) or ours.call(all[i + 2]):
			kept.append_array(all.slice(i, i + 3))
	a[Mesh.ARRAY_INDEX] = kept
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if per == 8 else 0)
	return out

# A tube round the arm from rings [x, half across (y), half through (z), sag]; u goes round, v along it.
func _tube(m: Material, rings: Array, r := Rect2(0, 0, 1, 1), crumple := 0.0) -> MeshInstance3D:
	var n := FastNoiseLite.new()
	n.seed = 675
	n.frequency = 1.0
	var at := func(i: int, j: int) -> Vector3:
		var g: Array = rings[clampi(i, 0, rings.size() - 1)]
		var a := TAU * j / SIDES
		var out := Vector2(-sin(a), -cos(a))   # u = 0 underneath, 0.5 on the back of the arm
		var k := 1.0 + crumple * n.get_noise_3d(float(g[0]) * 38.0, out.x * 0.9, out.y * 0.9) * smoothstep(0.0, 2.0, float(i))
		return Vector3(g[0], out.x * float(g[1]) * k, out.y * float(g[2]) * k - float(g[3]))
	var first: float = rings[0][0]
	var last: float = rings[-1][0]
	var s := Kit.st()
	for i in rings.size() - 1:
		for j in SIDES:
			Kit.four(s, Kit.ROUND.map(func(k: Vector2) -> Array:
				var y := i + int(k.y)
				var x := j + int(k.x)
				var p: Vector3 = at.call(y, x)
				var out: Vector3 = (at.call(y, x + 1) - at.call(y, x - 1)).cross(at.call(mini(y + 1, rings.size() - 1), x) - at.call(maxi(y - 1, 0), x)).normalized()
				if out.dot(Vector3(0, p.y, p.z)) < 0.0:
					out = -out
				return [p, r.position + r.size * Vector2(float(x) / SIDES, (float(rings[y][0]) - first) / (last - first)), out]))
	return Kit.done(s, m, self)

func _sleeve() -> void:
	_tube(_m("knit"), [[-0.0405, 0.0395, 0.031, 0.0], [-0.0415, 0.0425, 0.0345, 0.0], [-0.05, 0.0435, 0.0355, 0.0], [-0.062, 0.0445, 0.0365, 0.0], [-0.085, 0.046, 0.038, 0.0]])
	# The cuff is folded over (thick edge), then the cloth lies in rolls pushed up the arm
	_tube(_m("sleeve"), [
		[-0.056, 0.0475, 0.0405, 0.002], [-0.0535, 0.0515, 0.0445, 0.0025], [-0.0555, 0.0535, 0.0465, 0.003], [-0.066, 0.0545, 0.0475, 0.0035], [-0.0765, 0.0545, 0.047, 0.0035],
		[-0.079, 0.0505, 0.044, 0.003], [-0.088, 0.0575, 0.0505, 0.005], [-0.098, 0.0535, 0.0465, 0.004], [-0.109, 0.0605, 0.0525, 0.006], [-0.121, 0.0555, 0.0485, 0.005],
		[-0.136, 0.0615, 0.054, 0.006], [-0.155, 0.059, 0.052, 0.006], [-0.2, 0.0645, 0.056, 0.007], [-0.325, 0.07, 0.063, 0.008]],
		Rect2(0, 0, 1, 1), 0.16)
	_tube(_m("fray", true), [[-0.0445, 0.0498, 0.0428, 0.0026], [-0.0545, 0.0522, 0.0452, 0.0027]]).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
