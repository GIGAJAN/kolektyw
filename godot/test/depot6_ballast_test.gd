# The uneven ballast of depot 6 (#898): real humps and hollows, never under the sleepers or near the rail head, a crooked edge, level where
# it meets a floor or the table pit, loose stones clear of every rail, and the same bed every time it is built.
#   godot --headless --path godot -s res://test/depot6_ballast_test.gd
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const RAIL_C := 0.76
var _fails: Array[String] = []

func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails.append(what)

func _initialize() -> void:
	var bed: Dictionary = GameData.load_data("track_photo")["bed"]
	var a := _build()
	var t0 := Time.get_ticks_msec()
	var b := _build()
	var ms := Time.get_ticks_msec() - t0
	var lo := INF
	var hi := -INF
	var near_foot := INF
	var far_foot := 0.0
	var pit_lo := INF
	var pit_hi := -INF
	var stones := 0
	var rails := []
	for id in ["main", "loop", "s1"]:
		var pts := _pts(id)
		for i in range(1, pts.size()):
			var side := (pts[i] - pts[i - 1]).normalized().orthogonal() * RAIL_C
			for sg in [1.0, -1.0]:
				rails.append([pts[i - 1] + side * sg, pts[i] + side * sg])
	_check(a._b.keys() == b._b.keys(), "two builds have different pieces")
	for key in a._b:
		_check(a._b[key]["v"] == b._b[key]["v"] and a._b[key]["uv"] == b._b[key]["uv"], "two builds differ at %s" % key)
		var v: PackedVector3Array = a._b[key]["v"]
		var n: PackedVector3Array = a._b[key]["n"]
		var uv: PackedVector2Array = a._b[key]["uv"]
		var uv2: PackedVector2Array = a._b[key]["uv2"]
		for t in range(0, v.size(), 3):
			if (v[t + 2] - v[t]).cross(v[t + 1] - v[t]).length() < 1e-5:
				continue  # the pointed ends of a cut-off bed
			_check((v[t + 2] - v[t]).cross(v[t + 1] - v[t]).dot(n[t]) > 0.0, "a triangle faces the wrong way at %s" % v[t])
			if uv2[t].x > 0.5:
				continue
			if uv2[t].y > 1.5:  # a loose stone
				stones += 1
				for k in 3:
					var p := Vector2(v[t + k].x, v[t + k].z)
					_check(v[t + k].y < 0.23, "a stone reaches %.3f, the rail head" % v[t + k].y)
					for r in rails:
						if absf(r[0].x - p.x) < 4.0:
							_check(Geometry2D.get_closest_point_to_segment(p, r[0], r[1]).distance_to(p) > 0.115, "a stone touches a rail at %s" % p)
				continue
			for k in 3:
				var y := v[t + k].y
				var c := absf(uv[t + k].y)
				if is_equal_approx(y, float(bed["foot_y"])):
					if n[t].y > 0.1 and not (v[t + k].x > 4.9 and v[t + k].z > 20.0):  # not the slope behind the buffer stop
						near_foot = minf(near_foot, c)
						far_foot = maxf(far_foot, c)
				elif c < 1.25:
					lo = minf(lo, y)
					hi = maxf(hi, y)
					if absf(v[t + k].x + 6.0) < 0.01 and v[t + k].z > 20.0:
						pit_lo = minf(pit_lo, y)
						pit_hi = maxf(pit_hi, y)
	_check(hi - lo > 0.04, "the bed is too even: %.3f to %.3f" % [lo, hi])
	_check(lo >= 0.05 and hi <= 0.155 + 1e-4, "the bed leaves 0.05-0.155: %.3f to %.3f" % [lo, hi])
	_check(hi < 0.26, "the bed reaches the rail head")
	_check(near_foot > 1.4 and far_foot < 1.9 and far_foot - near_foot > 0.25, "the edge runs from %.2f to %.2f m" % [near_foot, far_foot])
	_check(pit_lo > 0.095 and pit_hi < 0.115, "not level at the transfer table: %.3f to %.3f" % [pit_lo, pit_hi])
	var length := 0.0
	for id in ["main", "loop", "s1"]:
		length += Depot6Tracks.length_of(_pts(id))
	var per_m := stones / 10.0 / length
	_check(per_m > 0.8 and per_m < 2.5, "%.2f loose stones per metre" % per_m)
	if _fails.is_empty():
		print("DEPOT6 BALLAST OK (bed %.3f-%.3f m, edge %.2f-%.2f m from the middle, %.2f stones per metre, laid in %d ms)" % [lo, hi, near_foot, far_foot, per_m, ms])
	else:
		print("DEPOT6 BALLAST FAIL: ", "; ".join(_fails.slice(0, 8)))
	quit(0 if _fails.is_empty() else 1)

func _pts(id: String) -> PackedVector2Array:
	return Depot6Tracks.vec_pts(Depot6Tracks.find(GameData.load_data("depot6/tracks")["TRACKS"], id)["pts"])

# The main track and the loop (they share a set of points) and a short siding from the transfer table to a buffer stop.
func _build() -> Depot6TrackMesh:
	var tm := Depot6TrackMesh.new()
	for id in ["main", "loop", "s1"]:
		Depot6TrackMesh.begin_track(id)
		var pts := _pts(id)
		for i in range(1, pts.size()):
			tm.ballast(pts[i - 1], pts[i], 0.10)
			for sg in [1.0, -1.0]:
				tm.rail(pts[i - 1], pts[i], sg * RAIL_C, 0.08, 0.14, 0.26)
		var s := 0.325
		while s < Depot6Tracks.length_of(pts):
			var at := Depot6Tracks.at(pts, s)
			tm.sleeper(at[0], at[1], 0.13, 1.3, 0.04, 0.14)
			s += 0.65
	tm.lay()
	return tm
