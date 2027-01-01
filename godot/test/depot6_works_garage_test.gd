# The truck garages of depot 6 as baked shapes (#1273): the road wall and the folding gates. Look only, so here: every collider of the gates is
# the plain board it was, the wall keeps out of the lane, nothing hangs over the window, folded leaves end before the lorries' line.
#   godot --headless --path godot -s res://test/depot6_works_garage_test.gd
# Prints "DEPOT6 GARAGE OK" (exit 0) or "DEPOT6 GARAGE FAIL: <reason>" (exit 1).
extends SceneTree

const WALL := "works_garCiez_w"
const GATES := "works_garCiez_gates"
const X := 17.5            # the wall's face; the road lies towards smaller x
const PANE := Rect2(91.1, 2.8, 1.2, 1.2)   # the window: z, y
# The boards as they stood before the shapes (a change of them must be meant): piece -> [middle, size].
const BOARDS := {
	"g1_s": [Vector3(17.7, 1.8, 94.35), Vector3(0.06, 3.56, 1.9)], "g1_n": [Vector3(17.7, 1.8, 96.25), Vector3(0.06, 3.56, 1.9)],
	"g2_s0": [Vector3(17.05, 1.8, 98.47), Vector3(0.9, 3.56, 0.06)], "g2_s1": [Vector3(17.05, 1.8, 98.37), Vector3(0.9, 3.56, 0.06)],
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
	_wall()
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

func _wall() -> void:
	var got := _points(WALL)
	var pts: PackedVector3Array = got[0]
	_check(got[1] == 1 and not pts.is_empty(), "the road wall stands there %d times" % got[1])
	var box := AABB(pts[0], Vector3.ZERO) if not pts.is_empty() else AABB()
	for p in pts:
		box = box.expand(p)
	print("wall: %d triangles, stands out %.3f m, z %.2f..%.2f, up to %.3f m" % [pts.size() / 3, X - box.position.x, box.position.z, box.end.z, box.end.y])
	_check(pts.size() / 3 < 2600, "the wall has %d triangles" % (pts.size() / 3))
	_check(X - box.position.x < 0.252, "the wall stands out %.3f m into the lane" % (X - box.position.x))
	_check(box.end.y < 5.5, "the wall reaches into the roof: %.3f m" % box.end.y)
	_check(box.position.z < 90.01 and box.end.z > 112.99, "the wall does not go from end to end")
	# straight at the wall every 20 cm: never a hole beside the openings, nothing in front of the window or in a gate
	var open: Array[Rect2] = [PANE]
	for at: float in [95.3, 100.4, 105.5, 110.6]:
		open.append(Rect2(at - 1.9, -1.0, 3.8, 4.6))
	var n := [0, 0]
	var bad := [0, 0]
	for i in 115:
		for j in 27:
			var q := Vector2(90.1 + i * 0.2 + 0.0017, 0.12 + j * 0.2 + 0.0013)
			var inside := open.any(func(r: Rect2) -> bool: return r.grow(-0.06).has_point(q))
			if not inside and open.any(func(r: Rect2) -> bool: return r.grow(0.06).has_point(q)):
				continue   # on the edge: chips, frames
			var hit := false
			for k in range(0, pts.size(), 3):   # as deep as the brick behind the plaster; the glass lies behind that
				if Geometry3D.segment_intersects_triangle(Vector3(X - 0.3, q.y, q.x), Vector3(X + 0.06, q.y, q.x), pts[k], pts[k + 1], pts[k + 2]) != null:
					hit = true
					break
			n[int(inside)] += 1
			bad[int(inside)] += int(hit == inside)
	print("wall: %d spots of plaster and brick (%d open), %d in the openings (%d covered)" % [n[0], bad[0], n[1], bad[1]])
	_check(n[0] > 1200 and n[1] > 1000 and bad[0] == 0 and bad[1] == 0, "holes in the wall: %d, something in an opening: %d" % [bad[0], bad[1]])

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
			_check(box.end.z < 98.53 or box.position.z > 102.27, "%s hangs into the gate" % piece)
