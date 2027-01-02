# The warehouse's courtyard wall (works building sklad2, #1272) is a baked shape with two lower wings standing against it ("cover" and "cover2" in
# shells.json "skins"): behind the wings the whole wall is still drawn and no point of the shape pokes into them, everywhere else only the inner
# strip; the walls round the corner make room for the shape over the wings' roofs only. All ten outer walls have a shape each, every corner is filled
# behind them, and the belt goes round every outer corner. The ramp, gate, hoist, canopy and leaves of the yard keep inside their colliders and
# clear of the glass. The roofs: paper over every spot of them but the shaft, the colliders still the plain blocks. No scene, just the data. Prints DEPOT6 MAGAZYN OK.
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const WorksTest := preload("res://test/depot6_works_test.gd")
var _fails: Array[String] = []

func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails.append(what)

func _initialize() -> void:
	var cfg: Dictionary = GameData.load_data("depot6/shells")
	var b: Dictionary = (Depot6Works.data()["BUILDINGS"] as Array).filter(func(q: Dictionary) -> bool: return q["id"] == "sklad2")[0]
	var wall := func(side: String, c: float, a0: float) -> Dictionary:
		return (b["walls"] as Array).filter(func(w: Dictionary) -> bool: return w["side"] == side and is_equal_approx(w["c"], c) and is_equal_approx(w["a"][0], a0))[0]
	var east: Dictionary = wall.call("E", -78.0, 109.0)
	var covers := Depot6Magazyn.covers(b, east, cfg)
	_check(covers.size() == 2, "%d wings against the wall, want 2" % covers.size())
	var depth := float(Depot6Skins.of("sklad2", cfg)["depth"])
	var boxes := Depot6Works._seen(b, east, cfg)
	var n := 0
	for i in 88:
		for j in 48:
			var a := 109.125 + 0.25 * i
			var y := 0.125 + 0.25 * j
			var at := boxes.filter(func(q: Array) -> bool: return q[0].x < a and q[0].y > a and q[2].x < y and q[2].y > y)
			var wing := (a < 115.0 or a > 125.0) and y < 8.0
			if a < 109.4 or a > 130.6:
				continue   # the walls along x fill the corners, see _all_walls
			n += 1
			_check(at.size() == 1, "%d boxes at %.2f, %.2f" % [at.size(), a, y])
			if at.size() == 1:
				_check(is_equal_approx(at[0][1].y, -78.0 if wing else -78.0 - depth), "the wall at %.2f, %.2f ends at %.2f" % [a, y, at[0][1].y])
	for q: Array in [["S", 109.0, -96.0], ["N", 131.0, -96.0]]:
		var w: Dictionary = wall.call(q[0], q[1], q[2])
		for m: Array in Depot6Works._seen(b, w, cfg):
			_check(is_equal_approx(m[0].y, -78.0 if m[2].y <= 8.0 else -78.0 - depth), "%s: ends at %.2f at %s m" % [q[0], m[0].y, m[2]])
	for q: Array in [["S", 109.0], ["N", 115.0], ["S", 125.0], ["N", 131.0]]:
		for m: Array in Depot6Works._seen(b, wall.call(q[0], q[1], -78.0), cfg):
			_check(is_equal_approx(m[0].x, -78.0), "the wing's %s wall on %.0f leaves a gap at the warehouse" % q)
	var inside := 0
	var pts := _points()
	for v: Vector3 in pts:   # u = metres from the wall's left end, seen from outside = 131 - z
		var z := 120.0 - v.x
		inside += int((z < 114.99 or z > 125.01) and v.y + 6.0 < 7.99)
	_check(pts.size() > 1000 and inside == 0, "%d of %d points of the shape are inside a wing" % [inside, pts.size()])
	_all_walls(b, cfg, depth)
	_yard(b, cfg, east)
	_roofs(b, cfg)
	print("sklad2: %d spots of the wall, %d points of the shape" % [n, pts.size()])
	for f in _fails.slice(0, 12):
		print("DEPOT6 MAGAZYN FAIL: %s" % f)
	if _fails.is_empty():
		print("DEPOT6 MAGAZYN OK")
	quit(0 if _fails.is_empty() else 1)

func _all_walls(b: Dictionary, cfg: Dictionary, depth: float) -> void:
	var tris := 0
	for w: Dictionary in b["walls"]:
		var what := "%s %s %s" % [w["side"], w["c"], w["a"]]
		var own := Depot6Skins.pieces(Depot6Skins.of("sklad2", cfg)).filter(func(p: Dictionary) -> bool:
			return (p["only"] as Array).any(func(q: Array) -> bool: return Depot6Skins._is(q, w["side"], w["c"], Depot6Works._mid(w))))
		_check(own.size() == 1, "%s: %d shapes, want 1" % [what, own.size()])
		if own.size() != 1:
			continue
		for l: Dictionary in Depot6Shapes._load(String(own[0]["set"]))["wall"]:
			tris += (l["idx"] as PackedInt32Array).size() / 3
		if w["side"] == "E" and is_equal_approx(w["c"], -78.0):
			continue   # the courtyard wall has no belt
		var half := (float(w["a"][1]) - float(w["a"][0])) / 2.0
		var over := 0.1 if w["side"] in ["E", "W"] else 0.0   # round a corner the walls along z go on over the end of those along x
		var ends := Vector2(INF, -INF)
		for v: Vector3 in _points(String(own[0]["set"])):
			if absf(v.y + float(own[0]["at"][1]) - 4.92) < 0.02 and v.z > 0.08:
				ends = Vector2(minf(ends.x, v.x), maxf(ends.y, v.x))
		_check(absf(ends.x + half + over) < 0.01 and absf(ends.y - half - over) < 0.01, "%s: the belt runs from %.2f to %.2f, want +-%.2f" % [what, ends.x, ends.y, half + over])
	# behind the shapes: the inner half of the wall right round every outer corner, no slit to look through, and nothing in the shapes' own half
	for q: Array in [[-96, 109, 1, 1, 12], [-96, 131, 1, -1, 12], [-78, 109, -1, 1, 12], [-78, 131, -1, -1, 12], [-65, 109, -1, 1, 8], [-65, 115, -1, -1, 8], [-65, 125, -1, 1, 8], [-65, 131, -1, -1, 8]]:
		for y: float in ([1.0, 6.0, 7.5] if int(q[4]) < 12 or is_equal_approx(q[0], -96.0) else []) + ([8.5, 11.5] if int(q[4]) == 12 else []):
			for i in 10:
				for j in 10:
					var dx := 0.02 + 0.04 * i
					var dz := 0.02 + 0.04 * j
					var at := Vector2(float(q[0]) + dx * float(q[2]), float(q[1]) + dz * float(q[3]))
					var n := _boxes_at(b, cfg, at, y)
					var want := 0 if minf(dx, dz) < depth else 1
					_check(n == want, "corner %s: %d boxes at %s, %.1f m up, want %d" % [q.slice(0, 2), n, at, y, want])
	print("sklad2: %d triangles in the ten walls" % tris)

# How many drawn boxes of the outer walls hold this spot (x, z)?
func _boxes_at(b: Dictionary, cfg: Dictionary, at: Vector2, y: float) -> int:
	var n := 0
	for w: Dictionary in b["walls"]:
		var p := at if Depot6Works.axis_of(w) == "x" else Vector2(at.y, at.x)
		for m: Array in Depot6Works._seen(b, w, cfg):
			n += int(p.x > m[0].x and p.x < m[0].y and p.y > m[1].x and p.y < m[1].y and y > m[2].x and y < m[2].y)
	return n

func _yard(b: Dictionary, cfg: Dictionary, wall: Dictionary) -> void:
	var zones := {}
	var info := Depot6Works.build(func(id: String) -> Depot6Zone:
		if not zones.has(id):
			zones[id] = Depot6Zone.new(id, cfg, 60.0)
		return zones[id], cfg)
	var z: Depot6Zone = zones["sklad2"]
	var solid: Array = z.boxes.filter(func(q: Array) -> bool: return q[2] == 0.0 and q[3] == 0.0).map(func(q: Array) -> AABB: return AABB(q[0] - q[1] / 2.0, q[1]))
	var treads: Array = (info["stairs"] as Array).filter(func(s: Dictionary) -> bool: return s["id"] == "sklad2_ramp")[0]["treads"]
	for t: Array in treads:   # the steps lie on a slope: their own old outline
		solid.append(AABB(Vector3(-72.4 - t[1], 0.0, 115.0), Vector3(t[1] - t[0], t[3], 1.4)))
	var o: Dictionary = b["hoist"]
	var tip := Vector3(float(o["x"]) + float(o["out"]) - 0.25, float(o["y"]), o["z"])
	solid.append(AABB(tip - Vector3(0.11, 1.16, 0.08), Vector3(0.22, 1.16, 0.16)))   # the hook never had a collider: where its blocks hung
	var near: Array = solid.map(func(q: AABB) -> AABB: return q.grow(0.003)).filter(func(q: AABB) -> bool: return q.end.x > -78.3 and q.position.z < 125.1 and q.end.z > 114.9)
	var pieces := {}
	var tris := 0
	for p: Dictionary in z.shapes:
		if p["set"] != Depot6MagazynYard.SET:
			continue
		var pts: PackedVector3Array = Transform3D(Basis(Vector3.UP, p["yaw"]), p["pos"]) * (p["layer"]["pos"] as PackedVector3Array)
		var idx: PackedInt32Array = p["layer"]["idx"]
		tris += idx.size() / 3
		_check(not pieces.has(p["piece"]), "%s stands twice" % p["piece"])
		pieces[p["piece"]] = pts.size()
		if not String(p["piece"]) in Depot6MagazynYard.PIECES:   # a leaf: the collider it stands in, and how it fills it
			var own := solid.filter(func(q: AABB) -> bool: return Vector3(q.get_center().x, q.position.y, q.get_center().z).distance_to(p["pos"]) < 0.01)
			_check(own.size() == 1, "%s: %d colliders in its place" % [p["piece"], own.size()])
			if own.size() == 1:
				for why: String in WorksTest.leaf_faults(own[0], pts, idx):
					_check(false, "%s: %s" % [p["piece"], why])
			continue
		for v in pts:
			if p["piece"] == "canopy" and v.y > 4.14:   # its rods go up to the wall, clear of every window
				for w: Dictionary in wall["windows"]:
					var glass := Rect2(float(w["at"]) - float(w["w"]) / 2.0, w["sill"], w["w"], w["h"]).grow(0.3)
					_check(not glass.has_point(Vector2(v.z, v.y)), "a rod of the canopy is at the window by %s" % v)
				continue
			if not near.any(func(q: AABB) -> bool: return q.has_point(v)):
				_check(false, "%s sticks out of its collider at %s" % [p["piece"], v])
				break
	_check(pieces.size() == 12, "%d shapes in the yard, want 12: %s" % [pieces.size(), pieces.keys()])
	print("sklad2: %d triangles in the yard" % tris)

func _roofs(b: Dictionary, cfg: Dictionary) -> void:
	var d := Depot6Works.data()
	var t := float(d["roofT"])
	var z := Depot6Zone.new("roofs", cfg, 60.0)
	var info := {"gaps": [], "locked": [], "windows": 0, "gates": [], "stairs": []}
	for r: Dictionary in b["roofs"]:
		Depot6MagazynRoofs.build(z, b, r, d, cfg, info)
	_check(info["windows"] == 1, "%d windows in the shaft, want 1" % info["windows"])
	var solid: Array = z.boxes.map(func(q: Array) -> AABB: return AABB(q[0] - q[1] / 2.0, q[1]))
	var at := func(p: Vector3) -> int: return solid.filter(func(q: AABB) -> bool: return q.has_point(p)).size()
	_check(at.call(Vector3(-86, 12.1, 125)) == 0, "the shaft's hole in the roof is shut")
	for p: Vector3 in [Vector3(-96.25, 12.2, 109), Vector3(-64.75, 8.2, 108.75), Vector3(-64.75, 8.2, 131.25), Vector3(-83.85, 15.4, 127.15), Vector3(-87.95, 13, 125), Vector3(-84.05, 13, 123.5), Vector3(-84.2, 14, 125)]:
		_check(at.call(p) > 0, "nothing solid at %s" % p)
	var tris := 0
	var corners := {}
	var tops := {}   # roof piece -> its triangles that look up, on the map
	for l: Dictionary in z.shapes:
		_check(l["set"] == "roofs_sklad2", "a strange shape on the roofs: %s" % l["set"])
		var pts: PackedVector3Array = Transform3D(Basis(Vector3.UP, l["yaw"]), l["pos"]) * (l["layer"]["pos"] as PackedVector3Array)
		var idx: PackedInt32Array = l["layer"]["idx"]
		tris += idx.size() / 3
		var up := []
		for i in range(0, idx.size(), 3):
			var a := pts[idx[i]]
			var q := pts[idx[i + 1]]
			var c := pts[idx[i + 2]]
			if (c - a).cross(q - a).normalized().y > 0.9:
				up.append(PackedVector2Array([Vector2(a.x, a.z), Vector2(q.x, q.z), Vector2(c.x, c.z)]))
		tops[l["piece"]] = up
		corners[l["piece"]] = pts
	_check(tops.size() == 4, "%d roofs, want 4" % tops.size())
	var inner := float(Depot6WorksRoofs.look("sklad2")["inner"])
	# piece, the walls under it, the under side of its slab, how far its hem may stand out (the plain slabs: 0.3, the lid 0.2)
	for q: Array in [["main", -96, -78, 109, 131, 12.0, 0.36], ["south", -78, -65, 109, 115, 8.0, 0.36], ["north", -78, -65, 125, 131, 8.0, 0.36], ["lid", -88, -84, 123, 127, 15.25, 0.26]]:
		var open := 0
		var low := 0
		for v: Vector3 in corners.get(q[0], PackedVector3Array()):
			var out := maxf(maxf(q[1] - v.x, v.x - q[2]), maxf(q[3] - v.z, v.z - q[4]))
			low += int(out < -0.03 and v.y < float(q[5]) + inner)
			_check(out < q[6] and v.y > float(q[5]) - 0.01 and v.y < float(q[5]) + 1.0, "%s: reaches to %s" % [q[0], v])
		_check(low == 0, "%s: %d points come through the ceiling" % [q[0], low])
		for i in 30:
			for j in 30:
				var p := Vector2(lerpf(q[1], q[2], (i + 0.47) / 30.0), lerpf(q[3], q[4], (j + 0.53) / 30.0))
				if q[0] == "main" and Rect2(-88, 123, 4, 4).has_point(p):
					continue
				open += int(not (tops.get(q[0], []) as Array).any(func(k: PackedVector2Array) -> bool: return Geometry2D.is_point_in_polygon(p, k)))
		_check(open == 0, "%s: %d spots of the roof without paper" % [q[0], open])
	for s: String in ["E", "W", "S", "N"]:   # the shaft's four walls stand as skins
		for l: Dictionary in Depot6Shapes._load("roofs_sklad2").get("shaft_" + s.to_lower(), [{"idx": PackedInt32Array()}]):
			_check((l["idx"] as PackedInt32Array).size() > 100, "the shaft's %s wall is empty" % s)
			tris += (l["idx"] as PackedInt32Array).size() / 3
	print("sklad2: %d triangles in the roofs and the shaft" % tris)

func _points(set_name := "works_sklad2_e") -> PackedVector3Array:
	var out := PackedVector3Array()
	for l: Dictionary in Depot6Shapes._load(set_name)["wall"]:
		out.append_array(l["pos"])
	return out
