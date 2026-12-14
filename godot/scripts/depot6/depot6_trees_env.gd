# Where trees may stand in depot 6 (#490): the "want(x, z)" test of the JS depot2 groves (src/raid/depot2/trees.js).
# Everything is stored as segments / rectangles with its clearance baked in; localise() keeps only what is near one grove,
# so the 30 tries per tree stay cheap.
class_name Depot6TreesEnv
extends RefCounted

var _segs: Array = []   # [ax, az, bx, bz, clear_strict, clear_lenient]
var _rects: Array = []  # [x0, x1, z0, z1, margin_strict, margin_lenient]
var _areas: Array = []  # rects blocked in strict mode only (paved yards, allotments, the ditch): [x0, x1, z0, z1, margin]
var _spawn := Vector2.ZERO
var _spawn_r := 6.0
var _ls: Array = []
var _lr: Array = []
var _la: Array = []
var _strict := true
var _near_spawn := false

# Clearances (m): strict = the ring along the map edge, lenient = the spots the team placed by hand.
const TRACK := [6.0, 4.0]
const BUILDING := [3.0, 1.5]
const ROAD_EXTRA := [3.0, 1.0]  # beyond half the road width
const FENCE := [1.5, 1.5]
const HOLE := [1.0, 1.0]
const PAVED := ["works", "yardGround", "allotment", "cemetery"]

static func make(areas: Dictionary, trk: Dictionary, items: Array, holes: Array, spawn: Vector2) -> Depot6TreesEnv:
	var e := Depot6TreesEnv.new()
	e._spawn = spawn
	for t in trk["TRACKS"]:
		var pts: Array = t["pts"]
		for i in range(1, pts.size()):
			e._segs.append([float(pts[i - 1]["x"]), float(pts[i - 1]["z"]), float(pts[i]["x"]), float(pts[i]["z"]), TRACK[0], TRACK[1]])
	for it in items:
		for p in it.get("parts", [it["rect"]]):
			e._rects.append([float(p["x0"]), float(p["x1"]), float(p["z0"]), float(p["z1"]), BUILDING[0], BUILDING[1]])
	for h in holes:
		var r: Rect2 = h
		e._rects.append([r.position.x, r.end.x, r.position.y, r.end.y, HOLE[0], HOLE[1]])
	for rd in areas["ROADS"]:
		if rd.has("pts"):
			var hw := float(rd["w"]) * 0.5
			e._poly(rd["pts"], hw + ROAD_EXTRA[0], hw + ROAD_EXTRA[1])
		else:
			var q: Dictionary = rd["rect"]
			e._rects.append([float(q["x0"]), float(q["x1"]), float(q["z0"]), float(q["z1"]), ROAD_EXTRA[0], ROAD_EXTRA[1]])
	for pa in areas["PATHS"]:
		var hw2 := float(pa["w"]) * 0.5
		e._poly(pa["pts"], hw2 + ROAD_EXTRA[0], hw2 + ROAD_EXTRA[1])
	for f in areas["FENCES"]:
		e._poly(f["pts"], FENCE[0], FENCE[1])
	for a in areas["AREAS"]:
		var k := String(a["kind"])
		if PAVED.has(k) or k == "ditch":
			var q2: Dictionary = a["rect"]
			e._areas.append([float(q2["x0"]), float(q2["x1"]), float(q2["z0"]), float(q2["z1"]), 2.0 if k == "ditch" else 0.0])
	return e

func _poly(pts: Array, c_strict: float, c_lenient: float) -> void:
	for i in range(1, pts.size()):
		_segs.append([float(pts[i - 1][0]), float(pts[i - 1][1]), float(pts[i][0]), float(pts[i][1]), c_strict, c_lenient])

# Keep only what can matter within `rad` of (cx, cz).
func localise(cx: float, cz: float, rad: float, strict: bool) -> void:
	_strict = strict
	var m := 0 if strict else 1
	_ls = []
	_lr = []
	_la = []
	for s in _segs:
		var c: float = s[4 + m] + rad
		if cx > minf(s[0], s[2]) - c and cx < maxf(s[0], s[2]) + c and cz > minf(s[1], s[3]) - c and cz < maxf(s[1], s[3]) + c:
			_ls.append([s[0], s[1], s[2], s[3], s[4 + m]])
	for r in _rects:
		var c2: float = r[4 + m] + rad
		if cx > r[0] - c2 and cx < r[1] + c2 and cz > r[2] - c2 and cz < r[3] + c2:
			_lr.append([r[0] - r[4 + m], r[1] + r[4 + m], r[2] - r[4 + m], r[3] + r[4 + m]])
	if strict:
		for a in _areas:
			var c3: float = a[4] + rad
			if cx > a[0] - c3 and cx < a[1] + c3 and cz > a[2] - c3 and cz < a[3] + c3:
				_la.append([a[0] - a[4], a[1] + a[4], a[2] - a[4], a[3] + a[4]])
	_near_spawn = Vector2(cx, cz).distance_to(_spawn) < _spawn_r + rad

# True where a tree may stand (call localise() first).
func open(x: float, z: float) -> bool:
	if _near_spawn and Vector2(x, z).distance_to(_spawn) < _spawn_r:
		return false
	for r in _lr:
		if x > r[0] and x < r[1] and z > r[2] and z < r[3]:
			return false
	for a in _la:
		if x > a[0] and x < a[1] and z > a[2] and z < a[3]:
			return false
	for s in _ls:
		if dist_seg(x, z, s[0], s[1], s[2], s[3]) < float(s[4]):
			return false
	return true

static func dist_seg(x: float, z: float, ax: float, az: float, bx: float, bz: float) -> float:
	var dx := bx - ax
	var dz := bz - az
	var u := clampf(((x - ax) * dx + (z - az) * dz) / maxf(dx * dx + dz * dz, 1e-9), 0.0, 1.0)
	return Vector2(x - ax - dx * u, z - az - dz * u).length()
