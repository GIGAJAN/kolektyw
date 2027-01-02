# The truck garages of depot 6 and the dispatcher's house beside them as baked shapes (#1273): walls, folding gates, the mast and horns. Look only, so here: every collider of the gates is
# the plain board it was, the wall keeps out of the lane, nothing hangs over the window, folded leaves end before the lorries' line.
#   godot --headless --path godot -s res://test/depot6_works_garage_test.gd
# Prints "DEPOT6 GARAGE OK" (exit 0) or "DEPOT6 GARAGE FAIL: <reason>" (exit 1).
extends SceneTree

const GATES := "works_garCiez_gates"
const X := 17.5            # the wall's face; the road lies towards smaller x
# The boards as they stood before the shapes (a change of them must be meant): piece -> [middle, size].
const BOARDS := {
	"g1_s": [Vector3(17.7, 1.8, 94.35), Vector3(0.06, 3.56, 1.9)], "g1_n": [Vector3(17.7, 1.8, 96.25), Vector3(0.06, 3.56, 1.9)],
	"g2_s0": [Vector3(17.05, 1.8, 98.47), Vector3(0.9, 3.56, 0.06)], "g2_s1": [Vector3(17.05, 1.8, 98.37), Vector3(0.9, 3.56, 0.06)],
	"g3_s": [Vector3(17.7, 1.8, 104.55), Vector3(0.06, 3.56, 1.9)], "g3_n": [Vector3(17.7, 1.8, 106.45), Vector3(0.06, 3.56, 1.9)],
	"g4_s0": [Vector3(17.05, 1.8, 108.67), Vector3(0.9, 3.56, 0.06)], "g4_s1": [Vector3(17.05, 1.8, 108.57), Vector3(0.9, 3.56, 0.06)],
	"g4_n0": [Vector3(17.05, 1.8, 112.53), Vector3(0.9, 3.56, 0.06)], "g4_n1": [Vector3(17.05, 1.8, 112.63), Vector3(0.9, 3.56, 0.06)],
	"g2_n0": [Vector3(17.05, 1.8, 102.33), Vector3(0.9, 3.56, 0.06)], "g2_n1": [Vector3(17.05, 1.8, 102.43), Vector3(0.9, 3.56, 0.06)],
}

var _fails: Array[String] = []
var _b: Node3D

func _initialize() -> void:
	_run()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _run() -> void:
	_b = (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(_b)
	await physics_frame
	for key: String in WALLS:
		_wall(key, "garCiez", WALLS[key], 0.0, 5.5)
	for key: String in HOUSE:
		_wall(key, "dyspoz", HOUSE[key], 5.5 if key == "S" else 0.0, 7.0)
	_mast()
	_leaves()
	for f in _fails:
		print("DEPOT6 GARAGE FAIL: %s" % f)
	if _fails.is_empty():
		print("DEPOT6 GARAGE OK")
	quit(int(not _fails.is_empty()))

# Every triangle corner of a piece ("" = of the whole set), on the map; and how many times it stands there.
func _points(set_name: String, piece := "") -> Array:
	var out := PackedVector3Array()
	var n := 0
	for z: Depot6Zone in _b.zones.values():
		for p: Dictionary in z.shapes:
			if p["set"] == set_name and (piece == "" or p["piece"] == piece):
				n += 1
				var v: PackedVector3Array = Transform3D(Basis(Vector3.UP, p["yaw"]), p["pos"]) * (p["layer"]["pos"] as PackedVector3Array)
				for i: int in p["layer"]["idx"]:
					out.append(v[i])
	return [out, n]

# key -> the face; along from, to; what it may stand out; most triangles; the openings [along0, along1, y0, y1], the first ones windows.
# E faces a passage of 1.5 m, N ends at the dispatcher's house.
const WALLS := {
	"W": [17.5, 90.0, 113.0, 0.252, 2600, [[91.1, 92.3, 2.8, 4.0], [93.4, 97.2, -1.0, 3.6], [98.5, 102.3, -1.0, 3.6], [103.6, 107.4, -1.0, 3.6], [108.7, 112.5, -1.0, 3.6]]],
	"S": [90.0, 17.5, 25.5, 0.252, 900, [[21.1, 22.3, 2.8, 4.0], [23.4, 24.6, 2.8, 4.0], [18.35, 19.45, -1.0, 2.2]]],
	"E": [25.5, 90.0, 113.0, 0.101, 1400, []],
	"N": [113.0, 17.5, 19.5, 0.06, 300, []],
}

# The dispatcher's house: band windows upstairs on W and N; E faces the passage too, S shows only above the garages' roof.
const HOUSE := {
	"W": [19.5, 113.0, 119.0, 0.252, 800, [[116.8, 118.2, 1.1, 2.5], [113.6, 118.4, 4.1, 5.6], [114.75, 115.85, -1.0, 2.2]]],
	"N": [119.0, 19.5, 25.5, 0.252, 800, [[20.5, 21.9, 1.1, 2.5], [23.1, 24.5, 1.1, 2.5], [20.1, 24.9, 4.1, 5.6]]],
	"E": [25.5, 113.0, 119.0, 0.101, 600, []],
	"S": [113.0, 19.5, 25.5, 0.101, 300, []],
}

func _wall(key: String, id: String, of: Array, low: float, high: float) -> void:
	var got := _points("works_%s_%s" % [id, key.to_lower()])
	key = "%s %s" % [id, key]
	_check(got[1] == 1 and not (got[0] as PackedVector3Array).is_empty(), "%s: the wall stands there %d times" % [key, got[1]])
	# into the wall's own frame: x = along, y, z = out of its face
	var side := 1.0 if key[-1] in ["E", "N"] else -1.0
	var pts := PackedVector3Array()
	for p: Vector3 in got[0]:
		pts.append(Vector3(p.z, p.y, (p.x - float(of[0])) * side) if key[-1] in ["W", "E"] else Vector3(p.x, p.y, (p.z - float(of[0])) * side))
	if pts.is_empty():
		return
	var box := AABB(pts[0], Vector3.ZERO)
	for p in pts:
		box = box.expand(p)
	print("%s: %d triangles, stands out %.3f m, along %.2f..%.2f, up to %.3f m" % [key, pts.size() / 3, box.end.z, box.position.x, box.end.x, box.end.y])
	_check(pts.size() / 3 < of[4], "%s: the wall has %d triangles" % [key, pts.size() / 3])
	_check(box.end.z < of[3], "%s: the wall stands out %.3f m" % [key, box.end.z])
	_check(box.end.y < high and box.position.y > low - 0.11, "%s: the wall reaches into the roof: %.3f m" % [key, box.end.y])
	_check(box.position.x < float(of[1]) + 0.01 and box.end.x > float(of[2]) - 0.01, "%s: the wall does not go from end to end" % key)
	# straight at the wall every 20 cm: never a hole beside the openings, nothing in front of a window or in a gate
	var open: Array[Rect2] = []
	for h: Array in of[5]:
		open.append(Rect2(h[0], h[2], h[1] - h[0], h[3] - h[2]))
	var n := [0, 0]
	var bad := [0, 0]
	for i in int((float(of[2]) - float(of[1])) / 0.2):
		for j in int((high - low) / 0.2 + 0.001):
			var q := Vector2(float(of[1]) + 0.1 + i * 0.2 + 0.0017, low + 0.12 + j * 0.2 + 0.0013)
			var inside := open.any(func(r: Rect2) -> bool: return r.grow(-0.06).has_point(q))
			if not inside and open.any(func(r: Rect2) -> bool: return r.grow(0.06).has_point(q)):
				continue   # on the edge: chips, frames
			var hit := false
			for k in range(0, pts.size(), 3):   # as deep as the brick behind the plaster; the glass lies behind that
				if Geometry3D.segment_intersects_triangle(Vector3(q.x, q.y, 0.3), Vector3(q.x, q.y, -0.06), pts[k], pts[k + 1], pts[k + 2]) != null:
					hit = true
					break
			n[int(inside)] += 1
			bad[int(inside)] += int(hit == inside)
	print("%s: %d spots of plaster and brick (%d open), %d in the openings (%d covered)" % [key, n[0], bad[0], n[1], bad[1]])
	_check(n[0] > 180 and (n[1] > 60 or open.is_empty()) and bad[0] == 0 and bad[1] == 0, "%s: holes in the wall: %d, something in an opening: %d" % [key, bad[0], bad[1]])

# The mast and the horns: once, standing on the roof and inside its edge, as high as works.json says, and never in anyone's way.
func _mast() -> void:
	var b: Dictionary = Depot6Works.data()["BUILDINGS"].filter(func(q: Dictionary) -> bool: return q["id"] == "dyspoz")[0]
	var m: Dictionary = b["mast"]
	var got := _points("works_dyspoz_mast")
	_check(got[1] == 1 and not (got[0] as PackedVector3Array).is_empty(), "the mast stands there %d times" % got[1])
	if got[1] == 0:
		return
	var box := AABB(got[0][0], Vector3.ZERO)
	var horns := AABB()
	for p: Vector3 in got[0]:
		box = box.expand(p)
		if Vector2(p.x - float(m["horns"][0]), p.z - float(m["horns"][1])).length() < 0.05 and p.y < 9.0:
			horns = AABB(p, Vector3.ZERO) if horns == AABB() else horns.expand(p)
	print("mast: %d triangles, x %.2f..%.2f, y %.2f..%.2f, z %.2f..%.2f, the horns' post up to %.2f" % [(got[0] as PackedVector3Array).size() / 3, box.position.x, box.end.x, box.position.y, box.end.y, box.position.z, box.end.z, horns.end.y])
	_check((got[0] as PackedVector3Array).size() / 3 < 1300, "the mast has too many triangles")
	_check(absf(box.end.y - float(m["h"])) < 0.05 and box.position.y > float(b["h"]) + 0.15, "the mast reaches from %.2f to %.2f m" % [box.position.y, box.end.y])
	var r: Array = b["rect"]
	_check(box.position.x > r[0] and box.end.x < r[1] and box.position.z > r[2] and box.end.z < r[3], "the mast or a wire hangs over the edge of the roof: %s" % box)
	_check(horns.end.y > 8.2, "the horns' post is not where works.json says")
	for z: Depot6Zone in _b.zones.values():
		for q: Array in z.boxes:
			var mid: Vector3 = q[0]
			_check(not (mid.y > 7.6 and Rect2(19.5, 113, 6, 6).has_point(Vector2(mid.x, mid.z))), "a collider stands on the dispatcher's roof: %s" % mid)

func _leaves() -> void:
	for piece: String in BOARDS:
		var mid: Vector3 = BOARDS[piece][0]
		var size: Vector3 = BOARDS[piece][1]
		var solid := 0
		for z: Depot6Zone in _b.zones.values():
			solid += z.boxes.filter(func(q: Array) -> bool: return (q[0] as Vector3).distance_to(mid) < 0.001 and (q[1] as Vector3).distance_to(size) < 0.001).size()
		_check(solid == 1, "%s: %d colliders where its board stood" % [piece, solid])
		var got := _points(GATES, piece)
		_check(got[1] == 1, "%s stands there %d times" % [piece, got[1]])
		var box := AABB(mid, Vector3.ZERO)
		for p: Vector3 in got[0]:
			box = box.expand(p)
		var board := AABB(mid - size / 2.0, size)
		var thin := 0 if size.x < size.z else 2
		_check(absf(box.position.y - board.position.y) < 0.002 and absf(box.end.y - board.end.y) < 0.002, "%s does not fill its height" % piece)
		_check(board.grow(0.1).encloses(box), "%s leaves its board: %s, %s" % [piece, box, board])
		if thin == 0:
			_check(absf(box.position.z - board.position.z) < 0.002 and absf(box.end.z - board.end.z) < 0.002, "%s does not fill its half of the gate" % piece)
		else:
			_check(X - box.position.x < 0.95 and box.end.x < X + 0.002, "%s reaches out %.3f m" % [piece, X - box.position.x])
			var gate := 100.4 if mid.z < 104.0 else 110.6
			_check(box.end.z < gate - 1.87 or box.position.z > gate + 1.87, "%s hangs into the gate" % piece)
