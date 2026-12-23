# The shape of the new first-person hands (#837, look sample): a working man's hand and jacket cuff, lofted in code from a short list of
# rings: the palm is a row of loops from the wrist to the knuckles, every finger and the thumb a six-sided tube welded into it, so the skin
# is one closed piece in every pose. A pose bends the rings before the mesh is made; no skeleton runs.
# Space: the hand's own frame as in fp_left_hand.gd: the middle knuckle is 0, x to the thumb, y out of the palm, z along the fingers.
# Paint: tools/bake_fp_hands.gd, over the same faces laid flat (faces(REST)). Used by fp_hand_new.gd.
extends RefCounted

const SHEET := 512.0
const PX := 1430.0                        # pixels of the sheet per metre of skin
# On the sheet (pixels): the four fingers and the thumb unrolled, the back of the hand, the palm, the sleeve.
const FINGER_AT := [Rect2(2, 2, 92, 138), Rect2(96, 2, 96, 138), Rect2(194, 2, 92, 138), Rect2(288, 2, 84, 138), Rect2(376, 2, 132, 138)]
const BACK_AT := Rect2(2, 144, 152, 254)
const PALM_AT := Rect2(158, 144, 152, 254)
const CLOTH_AT := Rect2(314, 144, 196, 366)   # along the arm from left (the cuff's edge) to right, round it downwards

const KNUCKLE := [Vector3(0.0245, 0.002, -0.001), Vector3(0.0, 0.0, 0.002), Vector3(-0.0225, 0.002, -0.004), Vector3(-0.0425, 0.006, -0.015)]
const BONES := [[0.044, 0.026, 0.023], [0.049, 0.030, 0.024], [0.045, 0.028, 0.024], [0.035, 0.021, 0.021]]
const THICK := [1.0, 1.04, 0.98, 0.86]
# A finger's rings: [how far along which bone, half width, back, pad] (metres); whole numbers are joints, where the ring stands halfway in the bend.
const RINGS := [[0.45, 0.0115, 0.0104, 0.0122], [0.78, 0.0102, 0.0094, 0.0112], [1.0, 0.0121, 0.0120, 0.0098], [1.38, 0.0107, 0.0093, 0.0117],
	[2.0, 0.0109, 0.0093, 0.0089], [2.50, 0.0106, 0.0074, 0.0104], [2.84, 0.0086, 0.0052, 0.0080]]
const THUMB_BASE := Vector3(0.024, 0.010, -0.084)
const THUMB_BONES := [0.047, 0.033, 0.029]
const THUMB_RINGS := [[0.55, 0.0165, 0.0130, 0.0165], [1.0, 0.0142, 0.0142, 0.0130], [1.5, 0.0122, 0.0106, 0.0124], [2.0, 0.0136, 0.0118, 0.0106],
	[2.5, 0.0138, 0.0080, 0.0120], [2.84, 0.0112, 0.0058, 0.0092]]
const THUMB_AHEAD := Vector3(0.50, 0.26, 0.82)
const THUMB_PAD := Vector3(-0.62, 0.74, 0.12)
const WRIST := Vector3(0.0, 0.0, -0.113)
# Loops across the palm: half of them seen from the back (thumb side first), then the palm (little finger first).
const LOOP_WRIST := [Vector3(0.030, 0.0, 0), Vector3(0.021, -0.015, 0), Vector3(0.004, -0.0185, 0), Vector3(-0.012, -0.0190, 0), Vector3(-0.024, -0.016, 0),
	Vector3(-0.0315, 0.0, 0), Vector3(-0.023, 0.016, 0), Vector3(-0.006, 0.0185, 0), Vector3(0.008, 0.0190, 0), Vector3(0.022, 0.0155, 0)]
const LOOP_HEEL := [Vector3(0.037, 0.004, -0.082), Vector3(0.028, -0.013, -0.078), Vector3(0.010, -0.0185, -0.076), Vector3(-0.010, -0.0180, -0.076), Vector3(-0.030, -0.012, -0.078),
	Vector3(-0.0445, 0.006, -0.080), Vector3(-0.036, 0.0245, -0.078), Vector3(-0.012, 0.0175, -0.078), Vector3(0.009, 0.0190, -0.080), Vector3(0.024, 0.0275, -0.086)]
const LOOP_HAND := [Vector3(0.037, 0.005, -0.037), Vector3(0.029, -0.0090, -0.034), Vector3(0.010, -0.0145, -0.028), Vector3(-0.013, -0.0130, -0.031), Vector3(-0.036, -0.006, -0.036),
	Vector3(-0.0475, 0.008, -0.040), Vector3(-0.037, 0.0215, -0.038), Vector3(-0.014, 0.0150, -0.034), Vector3(0.009, 0.0155, -0.032), Vector3(0.024, 0.0245, -0.044)]
const PALM_EDGE := [Vector3(-0.043, 0.0215, -0.017), Vector3(-0.026, 0.0180, -0.012), Vector3(-0.006, 0.0172, -0.008), Vector3(0.012, 0.0172, -0.007), Vector3(0.027, 0.0165, -0.009)]
# The jacket sleeve: [metres from the wrist up the arm, half width, half depth, how crumpled]. A turned-in mouth, a buttoned cuff band, loose cloth hanging over it.
const SLEEVE := [[0.060, 0.029, 0.025, 0.0], [0.030, 0.0345, 0.0295, 0.0], [0.032, 0.0368, 0.0315, 0.0012], [0.060, 0.0395, 0.0345, 0.001], [0.065, 0.0370, 0.0325, 0.001],
	[0.080, 0.0490, 0.0440, 0.004], [0.104, 0.0445, 0.0400, 0.004], [0.140, 0.0560, 0.0500, 0.005], [0.270, 0.0620, 0.0570, 0.003]]
const SLEEVE_SIDES := 11
const REST := {"fingers": [[0, 0, 0], [0, 0, 0], [0, 0, 0], [0, 0, 0]], "splay": [4, 0, -4, -9], "cup": 0.0, "thumb": [0, 0, 0, 0, 0], "arm": [0, 0, -1], "slid": 0.0}

## All triangles of a hand in a pose: rows of three corners [place, sheet pixel, part, across, along]. Parts: 0-3 fingers, 4 thumb, 5 back,
## 6 palm, 7 sleeve. Across/along are the painter's: degrees round and metres along a finger, metres x and z on the palm, 0..1 on the sleeve.
static func faces(pose: Dictionary) -> Array:
	var out := []
	var arm := _v(pose["arm"]).normalized()
	var loops := [_forearm(arm, 0.066, 0.95), _wrist(arm), LOOP_HEEL.duplicate(), LOOP_HAND.duplicate()]
	var press := float(pose.get("press", 0.0))      # what lies in the palm flattens its cushions
	for l: int in [2, 3]:
		for k in range(6, 10):
			loops[l][k] = _pressed(loops[l][k], press)
	for i in 3:
		for k in 10:
			if i == 2 and (k == 0 or k == 9):
				continue                                                     # the thumb grows out of here
			_quad(out, loops[i][k], loops[i][(k + 1) % 10], loops[i + 1][(k + 1) % 10], loops[i + 1][k], [k, i], 5 if k < 5 else 6)
	for k in range(1, 9):   # the arm's end, inside the sleeve
		out.append(_corners([loops[0][0], loops[0][k], loops[0][k + 1]], 5, [Vector2(0, -0.15), Vector2(0.001, -0.15), Vector2(0, -0.149)]))
	# fingers
	var rings := []
	var knuckles := []                     # the back of the knuckle row, thumb side first
	var edge := []                         # where the fingers part, all the way round: 13 along the back, 13 along the palm
	for f in 4:
		var turn: Array = pose["fingers"][f]
		var k: Vector3 = KNUCKLE[f] + Vector3(0, float(pose["cup"]) * [0.0, 0.0, 0.45, 1.0][f], 0)
		var aside := Basis(Vector3.UP, deg_to_rad(float(pose["splay"][f])))
		rings.append(_tube(k, aside, BONES[f], turn, RINGS, THICK[f]))
		var half := aside * Basis(Vector3.RIGHT, -deg_to_rad(float(turn[0]) * 0.5))
		for s: float in [1.0, -1.0]:
			knuckles.append(k + half * Vector3(s * 0.0066, -0.0136, 0.0) * float(THICK[f]))
	var valley := []
	for f in 3:
		valley.append((((knuckles[f * 2 + 1] as Vector3) + knuckles[f * 2 + 2]) * 0.5).lerp((KNUCKLE[f] as Vector3).lerp(KNUCKLE[f + 1], 0.5), 0.36))
	for f in 3:   # the web between two fingers belongs to both
		var web: Vector3 = ((rings[f][0][3] as Vector3) + (rings[f + 1][0][0] as Vector3)) * 0.5
		rings[f][0][3] = web
		rings[f + 1][0][0] = web
	var little: Vector3 = KNUCKLE[3] + Vector3(0, float(pose["cup"]), 0)
	var side := [Vector3(0.0365, 0.003, -0.004), little + Vector3(-0.0110, 0.003, -0.004)]
	var row := [side[0]]
	var back := [rings[0][0][0]]
	var palm := []
	for f in 4:
		row.append_array([knuckles[f * 2], knuckles[f * 2 + 1], valley[f] if f < 3 else side[1]])
		back.append_array([rings[f][0][1], rings[f][0][2], rings[f][0][3]])
	for f in [3, 2, 1, 0]:
		palm.append_array([rings[f][0][3], rings[f][0][4], rings[f][0][5]])
	palm.append(rings[0][0][0])
	var under := [side[1]]
	for i in 5:
		under.append(_pressed(PALM_EDGE[i], press) + Vector3(0, float(pose["cup"]) * [0.9, 0.45, 0.0, 0.0, 0.0][i], 0))
	under.append(side[0])
	_zip(out, loops[3].slice(0, 6), row, 5)
	_zip(out, loops[3].slice(5, 10) + [loops[3][0]], under, 6)
	_zip(out, row, back, 5)
	_zip(out, under, palm, 6)
	for f in 4:
		_skin_tube(out, rings[f], f, BONES[f], RINGS, FINGER_AT[f])
	# the thumb, from the hole in the side of the palm
	var a: Array = pose["thumb"]
	var pad := THUMB_PAD.slide(THUMB_AHEAD.normalized()).normalized()
	var own := Basis(pad.cross(THUMB_AHEAD.normalized()), pad, THUMB_AHEAD.normalized())
	own = own * Basis(Vector3.UP, deg_to_rad(a[1])) * Basis(Vector3.RIGHT, -deg_to_rad(a[0])) * Basis(Vector3.BACK, deg_to_rad(a[2]))
	var thumb := _tube(THUMB_BASE, own, THUMB_BONES, [0.0, a[3], a[4]], THUMB_RINGS, 1.0)
	thumb.push_front([loops[2][9], loops[2][0], loops[2][1], loops[3][1], loops[3][0], loops[3][9]])
	_skin_tube(out, thumb, 4, THUMB_BONES, [[0.12]] + THUMB_RINGS, FINGER_AT[4])
	_sleeve(out, arm, float(pose["slid"]))
	return out

## `at` places it (a mirrored one makes the right hand); `parts`: only these.
static func mesh(pose: Dictionary, at := Transform3D.IDENTITY) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mirrored := at.basis.determinant() < 0.0
	var flat := faces(REST)
	var posed := faces(pose)
	for i in posed.size():
		for k: int in ([0, 1, 2] if mirrored else [2, 1, 0]):   # Godot: the front runs clockwise
			st.set_smooth_group(1 if int(posed[i][k][2]) < 7 else int(posed[i][k][5]))
			st.set_uv((flat[i][k][1] as Vector2) / SHEET)
			st.add_vertex(at * (posed[i][k][0] as Vector3))
	st.generate_normals()
	return st.commit()

## Where the thing lies in the hand's own frame.
static func held(pose: Dictionary) -> Transform3D:
	var r := _v(pose["turn"]) * PI / 180.0
	return Transform3D(Basis.from_euler(r).scaled_local(Vector3.ONE * float(pose["size"])), _v(pose["at"]))

static func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])

static func _pressed(p: Vector3, press: float) -> Vector3:
	return Vector3(p.x, lerpf(p.y, minf(p.y, 0.0165), press), p.z)

# One corner list -> a face; `flat` = across/along of each corner.
static func _corners(p: Array, part: int, flat: Array) -> Array:
	var out := []
	for i in 3:
		out.append([p[i], _on_sheet(part, flat[i]), part, flat[i].x, flat[i].y])
	return out

static func _on_sheet(part: int, f: Vector2) -> Vector2:
	var r: Rect2 = BACK_AT if part == 5 else PALM_AT
	var x := (0.054 - f.x) if part == 5 else (f.x + 0.054)
	return r.position + Vector2(x * PX, (0.028 - f.y) * PX)

# On the palm the sheet is simply the hand seen from above, its edges turned out a little.
static func _palm_flat(p: Vector3, part: int) -> Vector2:
	var depth := p.y - 0.003
	return Vector2(p.x + signf(p.x) * 0.006 * (1.0 - clampf(absf(depth) / 0.012, 0.0, 1.0)), p.z)

static func _quad(out: Array, a: Vector3, b: Vector3, c: Vector3, d: Vector3, _k: Array, part: int) -> void:
	for t: Array in [[a, b, c], [a, c, d]]:
		t.reverse()
		out.append(_corners(t, part, t.map(func(p: Vector3) -> Vector2: return _palm_flat(p, part))))

# Fills between two rows of points with different counts, always the same way whatever the pose.
static func _zip(out: Array, a: Array, b: Array, part: int) -> void:
	var i := 0
	var j := 0
	while i < a.size() - 1 or j < b.size() - 1:
		var t: Array
		if j == b.size() - 1 or (i < a.size() - 1 and (i + 0.5) / (a.size() - 1.0) <= (j + 0.5) / (b.size() - 1.0)):
			t = [b[j], a[i + 1], a[i]]
			i += 1
		else:
			t = [b[j], b[j + 1], a[i]]
			j += 1
		out.append(_corners(t, part, t.map(func(p: Vector3) -> Vector2: return _palm_flat(p, part))))

# Rings of a finger: [thumb side, back x2, other side, pad x2] each, in the hand's space.
static func _tube(from: Vector3, own: Basis, bones: Array, turn: Array, rings: Array, fat: float) -> Array:
	var bend := []
	var joint := [from]
	var b := own
	for i in 3:
		b = b * Basis(Vector3.RIGHT, -deg_to_rad(float(turn[i])))
		bend.append(b)
		joint.append((joint[i] as Vector3) + b.z * float(bones[i]))
	var out := []
	for r: Array in rings:
		var i := mini(int(r[0]), 2)
		var t := float(r[0]) - i
		var at: Basis = bend[i]
		var give := 1.0
		if t == 0.0:   # halfway in the bend; the skin inside a bent joint is squeezed, the bone outside stands out
			at = (bend[i - 1] as Basis) * Basis(Vector3.RIGHT, -deg_to_rad(float(turn[i]) * 0.5))
			give = 1.0 + 0.10 * clampf(float(turn[i]) / 90.0, 0.0, 1.0)
		var c: Vector3 = (joint[i] as Vector3) + (bend[i] as Basis).z * float(bones[i]) * t
		var w := float(r[1]) * fat
		var up := float(r[2]) * fat * give
		var pad := float(r[3]) * fat
		out.append([c + at * Vector3(w, 0, 0), c + at * Vector3(w * 0.56, -up, 0), c + at * Vector3(-w * 0.56, -up, 0), c + at * Vector3(-w, 0, 0),
			c + at * Vector3(-w * 0.52, pad, 0), c + at * Vector3(w * 0.52, pad, 0)])
	return out

const ROUND := [90.0, 35.0, -35.0, -90.0, -145.0, 145.0]   # degrees: 0 = the middle of the back
const ROUND_AT := [0.16, 0.31, 0.52, 0.67, 0.82, 0.0]      # where across the unrolled finger; the cut runs along the pad
static func _skin_tube(out: Array, rings: Array, part: int, bones: Array, spec: Array, area: Rect2) -> void:
	var along := []
	for r: Array in spec:
		var i := mini(int(r[0]), 2)
		var s := (float(r[0]) - i) * float(bones[i])
		for j in i:
			s += float(bones[j])
		along.append(s)
	var total: float = float(bones[0]) + float(bones[1]) + float(bones[2])
	var corner := func(i: int, k: int, p: Vector3, wrap: bool) -> Array:
		var u: float = 1.0 if wrap else ROUND_AT[k]
		var phi: float = -215.0 if wrap else ROUND[k]
		return [p, area.position + Vector2(u, (total - float(along[i])) / (total - float(along[0]))) * area.size, part, phi, along[i]]
	for i in rings.size() - 1:
		for k in 6:
			var n := (k + 1) % 6
			var cut := n == 5
			var a: Array = corner.call(i, k, rings[i][k], false)
			var b: Array = corner.call(i, n, rings[i][n], cut)
			var c: Array = corner.call(i + 1, n, rings[i + 1][n], cut)
			var d: Array = corner.call(i + 1, k, rings[i + 1][k], false)
			if part < 4 and i == 1 or (k == 0 or k == 3):   # cut the squares so that the edges run round, not one way
				out.append([d, b, a])
				out.append([d, c, b])
			else:
				out.append([c, b, a])
				out.append([d, c, a])
	var last := rings.size() - 1
	var middle := Vector3.ZERO
	var before := Vector3.ZERO
	for k in 6:
		middle += (rings[last][k] as Vector3) / 6.0
		before += (rings[last - 1][k] as Vector3) / 6.0
	var end := middle + (middle - before).normalized() * float(bones[2]) * 0.16
	for k in 6:
		var n := (k + 1) % 6
		var a: Array = corner.call(last, k, rings[last][k], false)
		var c: Array = corner.call(last, n, rings[last][n], n == 5)
		var tip: Array = corner.call(last, k, end, false)
		tip[1] = Vector2((a[1].x + c[1].x) * 0.5, area.position.y)
		tip[3] = (a[3] + c[3]) * 0.5
		tip[4] = total
		out.append([tip, c, a])

static func _across(dir: Vector3) -> Basis:
	var x := Vector3.RIGHT.slide(dir).normalized()
	return Basis(x, (-dir).cross(x), -dir)

static func _wrist(arm: Vector3) -> Array:
	var half := _across((arm + Vector3.FORWARD).normalized())
	return LOOP_WRIST.map(func(p: Vector3) -> Vector3: return WRIST + half * p)

static func _forearm(arm: Vector3, far: float, size: float) -> Array:
	var b := _across(arm)
	return LOOP_WRIST.map(func(p: Vector3) -> Vector3: return WRIST + arm * far + b * (p * size))

static func _sleeve(out: Array, arm: Vector3, slid: float) -> void:
	var b := _across(arm)
	var rng := RandomNumberGenerator.new()
	rng.seed = 8370
	var rows := []
	for r: Array in SLEEVE:
		var row := []
		for j in SLEEVE_SIDES:
			var a := TAU * j / SLEEVE_SIDES
			var off := rng.randf_range(-1.0, 1.0) * float(r[3])
			var up := rng.randf_range(-1.0, 1.0) * float(r[3]) * 1.3
			row.append(WRIST + arm * (float(r[0]) - slid + up) + b * Vector3(cos(a) * (float(r[1]) + off), sin(a) * (float(r[2]) + off), 0.0))
		rows.append(row)
	var share := [0.0, 0.07, 0.085, 0.235, 0.25, 0.33, 0.47, 0.64, 1.0]
	for i in rows.size() - 1:
		for j in SLEEVE_SIDES:
			var q := []
			for k: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var f := Vector2((j + k.x) / float(SLEEVE_SIDES), share[i + k.y])
				q.append([rows[i + k.y][(j + k.x) % SLEEVE_SIDES], CLOTH_AT.position + CLOTH_AT.size * Vector2(f.y, f.x), 7, f.x, f.y, 2 + mini(i, 3)])
			out.append([q[0], q[2], q[1]])
			out.append([q[3], q[5], q[4]])
