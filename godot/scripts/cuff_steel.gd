# The steel of the two handcuff games (#955): a bracelet with its lock, the chain, the bent wire, and the torn stump of sheet steel the
# chain is rubbed on (the same stump as cuff_props.gd builds in the yard, seen from close). Metres. Only shapes: where they are and how
# they move is cuff_pick_view.gd / cuff_rub_view.gd, the pictures are cuff_hands_art.gd (one sheet for the cuffs, one for the stump).
# A bracelet is made in the space of its hand (cuff_hand_mesh.gd): the ring lies round the wrist, +y to the fingers, +z out of its back.
extends RefCounted

const Art := preload("res://scripts/cuff_hands_art.gd")

const RING_Y := -0.026                      # the middle of the ring along the arm, from the wrist
const RING_Z := -0.004
const RING := Vector2(0.0425, 0.0365)       # half axes of the middle of the plates
const DEEP := 0.0085                        # of a plate, outwards
const LOCK := Vector3(0.040, 0.030, 0.013)  # the lock's box: along the ring, along the arm, thick
const LOCK_AT := Vector3(0.0, RING_Y, RING_Z + 0.0365 + 0.003)
const HINGE := 250.0                        # degrees round the ring: 0 = the thumb side, 90 = the lock
const KEYHOLE := Vector3(-0.0033, RING_Y + 0.001, RING_Z + 0.0365 + 0.003 + 0.0065)
const PITCH := 0.0146                       # from link to link: they hang in one another
const LINKS := 11
const WIRE := 0.0014                        # radius
const PLATE := 0.0045                       # half the stump's thickness
# The torn top of the stump from the far end to the near one: [along, height, leaning sideways]. The groove is at 0, 0.
const TORN := [[-0.150, -0.030, 0.004], [-0.128, 0.004, 0.007], [-0.112, -0.012, 0.004], [-0.090, 0.009, 0.0], [-0.066, 0.002, -0.003], [-0.050, 0.012, -0.004],
	[-0.022, 0.007, -0.001], [-0.0075, 0.008, 0.0], [-0.004, 0.0, 0.0], [0.004, 0.0, 0.0], [0.0075, 0.008, 0.0], [0.024, 0.005, 0.002], [0.041, 0.010, 0.004],
	[0.055, -0.010, 0.003], [0.078, -0.004, 0.0], [0.096, -0.026, -0.004]]
const STUMP_LOW := -0.21

static func _st() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	return st

# a b c d round the face; its uv corners in the same order: left top, right top, right bottom, left bottom of `r` (pixels). `out` = its front.
static func quad(st: SurfaceTool, p: Array, r: Rect2, out: Vector3) -> void:
	var uv := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	var order := [0, 1, 2, 0, 2, 3]
	if ((p[1] - p[0]) as Vector3).cross(p[2] - p[0]).dot(out) > 0.0:   # Godot: the front face runs clockwise
		order = [0, 2, 1, 0, 3, 2]
	for k: int in order:
		st.set_uv(uv[k] / Art.SIZE)
		st.add_vertex(p[k])

static func _done(st: SurfaceTool) -> ArrayMesh:
	st.generate_normals()
	return st.commit()

# A point of the ring: `t` degrees, `off` outwards, `y` along the arm. `m` = 1 left hand, -1 right (its thumb is on the other side).
static func _on(t: float, off: float, y: float, m: float) -> Vector3:
	var a := deg_to_rad(t)
	return Vector3(cos(a) * (RING.x + off) * m, RING_Y + y, RING_Z + sin(a) * (RING.y + off))

# A flat bar bent round the wrist from t0 to t1, y0..y1 wide along the arm.
static func _bar(st: SurfaceTool, t0: float, t1: float, y0: float, y1: float, deep: float, steps: int, side: Rect2, edge: Rect2, m: float) -> void:
	var h := deep * 0.5
	for i in steps:
		var a := lerpf(t0, t1, float(i) / steps)
		var b := lerpf(t0, t1, float(i + 1) / steps)
		var u0 := side.position.x + side.size.x * i / steps
		var w := side.size.x / steps
		var mid := (_on((a + b) * 0.5, 0.0, 0.0, m) - Vector3(0, RING_Y, RING_Z))
		for s: Array in [[y1, Vector3.UP], [y0, Vector3.DOWN]]:
			quad(st, [_on(a, h, s[0], m), _on(b, h, s[0], m), _on(b, -h, s[0], m), _on(a, -h, s[0], m)], Rect2(u0, side.position.y, w, side.size.y), s[1])
		quad(st, [_on(a, h, y1, m), _on(b, h, y1, m), _on(b, h, y0, m), _on(a, h, y0, m)], Rect2(u0, edge.position.y, w, edge.size.y), mid)
		quad(st, [_on(a, -h, y1, m), _on(b, -h, y1, m), _on(b, -h, y0, m), _on(a, -h, y0, m)], Rect2(u0, edge.position.y, w, edge.size.y), -mid)
	for e: Array in [[t0, t0 - 5.0], [t1, t1 + 5.0]]:
		quad(st, [_on(e[0], h, y1, m), _on(e[0], h, y0, m), _on(e[0], -h, y0, m), _on(e[0], -h, y1, m)], Rect2(side.position, Vector2(12, 24)), _on(e[1], 0, 0, m) - _on(e[0], 0, 0, m))

# The fixed half: two plates on the thumb's side, the lock, the hinge rivet and the eye of the chain.
static func body(m: float) -> ArrayMesh:
	var st := _st()
	for y in [-0.0033, 0.0033]:
		_bar(st, 110.0, HINGE - 360.0 - 8.0, y - 0.0012, y + 0.0012, DEEP, 13, Art.CHEEK, Art.EDGE, m)
	_lock(st)
	for t in [HINGE, 28.0, -40.0]:   # rivets
		_stud(st, _on(t, 0.0, 0.0, m), Vector3.UP, 0.0034, 0.0056)
	# the eye: a stub with the swivel, out to the thumb's side
	_tube(st, [_on(0.0, 0.003, 0.0, m), _on(0.0, 0.013, 0.0, m)], 0.0036, 6, Art.LINK)
	return _done(st)

static func eye(m: float) -> Vector3:
	return _on(0.0, 0.014, 0.0, m)

# The box of the lock with cut corners towards the ring; its face is one picture with the keyhole.
static func _lock(st: SurfaceTool) -> void:
	var h := LOCK * 0.5
	var top := []
	var low := []
	for c: Vector2 in [Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		top.append(LOCK_AT + Vector3(c.x * (h.x - 0.0022), c.y * (h.y - 0.0018), h.z))
		low.append(LOCK_AT + Vector3(c.x * h.x, c.y * h.y, h.z - 0.0022))
	quad(st, top, Art.LOCK.grow(-8), Vector3.BACK)
	for i in 4:
		var j := (i + 1) % 4
		var out: Vector3 = (low[i] + low[j]) * 0.5 - LOCK_AT
		out.z = 0.0
		quad(st, [top[i], top[j], low[j], low[i]], Rect2(Art.EDGE.position + Vector2(40 * i, 0), Vector2(120, 8)), out + Vector3.BACK * 0.01)
		quad(st, [low[i], low[j], low[j] + Vector3.FORWARD * (LOCK.z - 0.002), low[i] + Vector3.FORWARD * (LOCK.z - 0.002)], Rect2(Art.LOCK_SIDE.position + Vector2(64 * i, 0), Vector2(64, Art.LOCK_SIDE.size.y)), out)

# A rivet through both plates: a six-sided head on each side.
static func _stud(st: SurfaceTool, at: Vector3, axis: Vector3, r: float, half: float) -> void:
	for s in [1.0, -1.0]:
		var e: Vector3 = at + axis * half * s
		for k in 6:
			var a := TAU * k / 6.0
			var b := TAU * (k + 1) / 6.0
			var pa := Vector3(cos(a), 0, sin(a)) * r
			var pb := Vector3(cos(b), 0, sin(b)) * r
			quad(st, [e, e + pa * 0.7, e + pb * 0.7, e], Rect2(Art.RIVET.position + Vector2(8, 8), Art.RIVET.size * 0.5), axis * s)
			quad(st, [e + pa * 0.7, e + pb * 0.7, e + pb - axis * s * 0.0014, e + pa - axis * s * 0.0014], Rect2(Art.RIVET.position, Vector2(40, 12)), axis * s + pa * 200.0)

# The toothed arm, in the space of the bracelet; it turns about hinge(). Its tip runs into the lock.
static func jaw(m: float) -> ArrayMesh:
	var st := _st()
	_bar(st, HINGE, 78.0, -0.0017, 0.0017, DEEP * 0.72, 14, Art.JAW, Art.TEETH, m)
	for i in 9:   # teeth on the outside, only near the lock
		var t := 80.0 + i * 5.0
		var o := DEEP * 0.36
		var a := _on(t, o, 0.0, m)
		var b := _on(t + 1.2, o + 0.0022, 0.0, m)
		var c := _on(t + 5.0, o, 0.0, m)
		var w := Vector3(0, 0.0017, 0)
		var out := a - Vector3(0, RING_Y, RING_Z)
		var r := Rect2(Art.TEETH.position + Vector2(300 + i * 20, 0), Vector2(20, Art.TEETH.size.y))
		quad(st, [a + w, b + w, b - w, a - w], r, a - c + out * 0.1)
		quad(st, [b + w, c + w, c - w, b - w], r, out)
		quad(st, [a + w, b + w, c + w, c + w], r, Vector3.UP)
		quad(st, [a - w, b - w, c - w, c - w], r, Vector3.DOWN)
	return _done(st)

static func hinge(m: float) -> Vector3:
	return _on(HINGE, 0.0, 0.0, m)

# Round (well, `sides`-cornered) bar along a path.
static func _tube(st: SurfaceTool, path: Array, r: float, sides: int, pic: Rect2, closed := false, cap := Art.LINK) -> void:
	var rows := []
	var n := path.size()
	var up := Vector3.BACK
	for i in n:
		var a: Vector3 = path[(i - 1 + n) % n] if closed or i > 0 else path[i]
		var b: Vector3 = path[(i + 1) % n] if closed or i < n - 1 else path[i]
		var d := (b - a).normalized()
		if absf(d.dot(up)) > 0.95:
			up = Vector3.RIGHT
		var e1 := up.slide(d).normalized()
		var e2 := d.cross(e1)
		var row := []
		for k in sides:
			var t := TAU * (k + 0.5) / sides
			row.append(path[i] + (e1 * cos(t) + e2 * sin(t)) * r)
		rows.append(row)
	var segs := n if closed else n - 1
	for i in segs:
		var j := (i + 1) % n
		var mid: Vector3 = (path[i] + path[j]) * 0.5
		for k in sides:
			var l := (k + 1) % sides
			var q := [rows[i][k], rows[j][k], rows[j][l], rows[i][l]]
			quad(st, q, Rect2(pic.position.x + pic.size.x * i / segs, pic.position.y + pic.size.y * k / sides, pic.size.x / segs, pic.size.y / sides), (q[0] + q[2]) * 0.5 - mid)
	if not closed:
		for e: Array in [[0, 1], [n - 1, n - 2]]:
			for k in sides - 2:
				quad(st, [rows[e[0]][0], rows[e[0]][k + 1], rows[e[0]][k + 2], rows[e[0]][0]], Rect2(cap.position + Vector2(8, 8), Vector2(24, 24)), path[e[0]] - path[e[1]])

# One link lies along x, open in the xz plane. `part`: 0 whole, 1 / -1 the half left at that end when it is through.
static func link(part := 0) -> ArrayMesh:
	var st := _st()
	var hx := 0.0092
	var hz := 0.0058
	var end := [Vector3(hx * 0.45, 0, hz), Vector3(hx * 0.92, 0, hz * 0.62), Vector3(hx * 0.92, 0, -hz * 0.62), Vector3(hx * 0.45, 0, -hz)]
	if part == 0:
		var path := end.duplicate()
		for p: Vector3 in end:
			path.append(-p)
		_tube(st, path, 0.0021, 5, Art.LINK, true)
	else:
		var path := [Vector3(0.0006, 0, hz)] + end + [Vector3(0.0006, 0, -hz)]
		_tube(st, path.map(func(p: Vector3) -> Vector3: return Vector3(p.x * part, 0, p.z)), 0.0021, 5, Art.LINK, false, Art.BARE)
	return _done(st)

# The wire's two pieces in the lock's space: +z out of the keyhole, the crank hangs down. Bent by hand: no part of it is straight.
static func wire_tip() -> ArrayMesh:
	var st := _st()
	_tube(st, [Vector3(0.0, 0.0, -0.020), Vector3(0.0004, 0.0003, 0.006), Vector3(-0.0005, 0.0, 0.024), Vector3(0.0, -0.0025, 0.0285)], WIRE, 6, Art.WIRE)
	return _done(st)

static func wire_arm() -> ArrayMesh:
	var st := _st()
	_tube(st, [Vector3(0.0, -0.0025, 0.0285), Vector3(0.0012, -0.012, 0.030), Vector3(-0.0010, -0.030, 0.0290), Vector3(0.0004, -0.046, 0.0315), Vector3(0.003, -0.060, 0.0300), Vector3(0.010, -0.074, 0.031), Vector3(0.012, -0.083, 0.036)], WIRE, 6, Art.WIRE)
	return _done(st)

# ---- the stump ----

static func stump() -> ArrayMesh:
	var st := _st()
	var long: float = TORN[-1][0] - TORN[0][0]
	var tall := 0.012 - STUMP_LOW
	var px := func(z: float, y: float) -> Vector2:
		return Art.FACE.position + Vector2((z - TORN[0][0]) / long, (0.012 - y) / tall) * Art.FACE.size
	for i in TORN.size() - 1:
		var a: Array = TORN[i]
		var b: Array = TORN[i + 1]
		for s in [-1.0, 1.0]:
			var ta := Vector3(a[2] + PLATE * s, a[1], a[0])
			var tb := Vector3(b[2] + PLATE * s, b[1], b[0])
			var ma := Vector3(PLATE * s, -0.045, a[0])     # from here down the sheet is flat again
			var mb := Vector3(PLATE * s, -0.045, b[0])
			var la := Vector3(PLATE * s, STUMP_LOW, a[0])
			var lb := Vector3(PLATE * s, STUMP_LOW, b[0])
			for f: Array in [[ta, tb, mb, ma], [ma, mb, lb, la]]:
				for t: Array in [[0, 1, 2], [0, 2, 3]]:
					if ((f[t[1]] - f[t[0]]) as Vector3).cross(f[t[2]] - f[t[0]]).x * s > 0.0:
						t = [t[0], t[2], t[1]]
					for k: int in t:
						st.set_uv(px.call(f[k].z, f[k].y) / Art.SIZE)
						st.add_vertex(f[k])
		quad(st, [Vector3(a[2] - PLATE, a[1], a[0]), Vector3(b[2] - PLATE, b[1], b[0]), Vector3(b[2] + PLATE, b[1], b[0]), Vector3(a[2] + PLATE, a[1], a[0])],
			Rect2(Art.TORN_EDGE.position.x + Art.TORN_EDGE.size.x * (a[0] - TORN[0][0]) / long, Art.TORN_EDGE.position.y, Art.TORN_EDGE.size.x * (b[0] - a[0]) / long, Art.TORN_EDGE.size.y), Vector3.UP)
	for e: Array in [[TORN[-1], Vector3.BACK], [TORN[0], Vector3.FORWARD]]:
		var c: Array = e[0]
		quad(st, [Vector3(c[2] - PLATE, c[1], c[0]), Vector3(c[2] + PLATE, c[1], c[0]), Vector3(PLATE, STUMP_LOW, c[0]), Vector3(-PLATE, STUMP_LOW, c[0])], Rect2(Art.FACE.position, Vector2(24, Art.FACE.size.y)), e[1])
	return _done(st)

# The worn inside of the groove, a hair above the stump: it alone flashes when the link sits in it.
static func groove() -> ArrayMesh:
	var st := _st()
	var up := 0.0004
	var line := [Vector2(-0.0090, 0.0082), Vector2(-0.0075, 0.0084), Vector2(-0.0038, up), Vector2(0.0038, up), Vector2(0.0075, 0.0084), Vector2(0.0090, 0.0082)]
	for i in line.size() - 1:
		var a: Vector2 = line[i]
		var b: Vector2 = line[i + 1]
		quad(st, [Vector3(-PLATE - up, a.y, a.x), Vector3(-PLATE - up, b.y, b.x), Vector3(PLATE + up, b.y, b.x), Vector3(PLATE + up, a.y, a.x)],
			Rect2(Art.BARE.position + Vector2(12 * i, 0), Vector2(12, 60)), Vector3.UP)
		for s in [-1.0, 1.0]:   # the lip on both sides
			quad(st, [Vector3((PLATE + up) * s, a.y, a.x), Vector3((PLATE + up) * s, b.y, b.x), Vector3((PLATE + up) * s, b.y - 0.0065, b.x * 1.25), Vector3((PLATE + up) * s, a.y - 0.0065, a.x * 1.25)],
				Rect2(Art.BARE.position + Vector2(12 * i, 30), Vector2(12, 14)), Vector3.RIGHT * s)
	return _done(st)

# A scratch or a filing: one small face in the xy plane, front to +z.
static func fleck(size: Vector2, at := Vector2(4, 4)) -> ArrayMesh:
	var st := _st()
	var h := size * 0.5
	quad(st, [Vector3(-h.x * 0.6, h.y, 0), Vector3(h.x * 0.6, h.y, 0), Vector3(h.x, -h.y, 0), Vector3(-h.x * 0.2, -h.y, 0)], Rect2(Art.BARE.position + at, Vector2(10, 40)), Vector3.BACK)
	return _done(st)

# The bright cut round one side of the link.
static func nick() -> ArrayMesh:
	var st := _st()
	_tube(st, [Vector3(-0.0024, 0, 0), Vector3(0.0024, 0, 0)], 0.0023, 5, Art.BARE)
	return _done(st)
