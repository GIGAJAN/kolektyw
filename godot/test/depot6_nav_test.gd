# Headless test of the depot 6 walkable mesh (#535, scripts/depot6/depot6_nav.gd).
#   godot --headless --path godot -s res://test/depot6_nav_test.gd
# Checks: the bake finishes; the gate reaches a spot beside the VL10 in the loco hall and the transformer station door;
# no path ends on a wagon or loco roof and no polygon floats above 1.5 m inside a wagon; a path to the middle of a solid
# wall stops at least 0.25 m short of it; nothing is walkable in the inspection pits. Prints "DEPOT6 NAV OK" (exit 0) or
# "DEPOT6 NAV FAIL: <reason>" (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const HALL := Rect2(-88.0, 57.2, 54.0, 16.0)  # halaLok (interiors.json)
const TIMEOUT_MS := 40000

var _fails: Array[String] = []
var _b: Node3D
var _nav: Depot6Nav
var _polys: Array = []  # [{c: centre, ...}] of the final mesh

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	_run()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _run() -> void:
	_b = (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(_b)
	_nav = _b.nav
	var t0 := Time.get_ticks_msec()
	while not _nav.ready_ok and Time.get_ticks_msec() - t0 < TIMEOUT_MS:
		await physics_frame
	_check(_nav.ready_ok, "the navmesh was not ready after %d ms" % TIMEOUT_MS)
	if _nav.ready_ok:
		_load_polys()
		var gate := Vector3(_b.GATE_SPAWN.x, 0.0, _b.GATE_SPAWN.y)
		_test_loco_hall(gate)
		_test_trafo(gate)
		_test_roofs(gate)
		_test_walls(gate)
		_test_pits()
		_report_doors()
		print("DEPOT6 NAV stats: %s" % str(_nav.stats))
	if _fails.is_empty():
		print("DEPOT6 NAV OK (bake %.0f ms, parse %.0f ms, %d polygons)" % [_nav.bake_ms, _nav.parse_ms, _polys.size()])
		quit(0)
	else:
		for f in _fails:
			printerr("DEPOT6 NAV FAIL: " + f)
		quit(1)

func _load_polys() -> void:
	var nm := _nav.nav_mesh
	var verts := nm.get_vertices()
	for i in nm.get_polygon_count():
		var c := Vector3.ZERO
		var p := nm.get_polygon(i)
		for vi in p:
			c += verts[vi]
		_polys.append(c / float(p.size()))

func _end(path: PackedVector3Array) -> Vector3:
	return path[path.size() - 1] if path.size() > 0 else Vector3(INF, INF, INF)

func _xz(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

# 1. gate -> a floor spot beside the loco in the hall.
func _test_loco_hall(gate: Vector3) -> void:
	var v: Dictionary = _b.info["vl10"]
	var vb: Rect2 = (v["bounds"] as Rect2).grow(1.0)
	var vc: Vector2 = v["centre"]
	var target := Vector3.INF
	var best := INF
	for c in _polys:
		if HALL.grow(-0.5).has_point(Vector2(c.x, c.z)) and absf(c.y) < 0.3 and not vb.has_point(Vector2(c.x, c.z)):
			var d := Vector2(c.x, c.z).distance_to(vc)
			if d < best:
				best = d
				target = c
	_check(target != Vector3.INF, "no walkable floor beside the loco in the loco hall")
	if target == Vector3.INF:
		return
	var p := _nav.path(gate, target)
	_check(p.size() > 1, "no path from the gate into the loco hall")
	_check(_xz(_end(p), target) < 1.0 and absf(_end(p).y) < 0.5, "path into the loco hall ends at %s, not by %s" % [_end(p), target])
	print("DEPOT6 NAV loco hall: target %s, path %d points, ends %s" % [target, p.size(), _end(p)])

# 2. gate -> inside the transformer fence, behind its 1.2 m gap in the east side.
func _test_trafo(gate: Vector3) -> void:
	var rect: Dictionary = {}
	for it in GameData.load_data("depot6/buildings")["ITEMS"]:
		if it["id"] == "trafo":
			rect = it["rect"]
	var cfg: Dictionary = _b.cfg["trafo"]
	var door := Vector3(float(rect["x1"]), 0.0, (float(rect["z0"]) + float(rect["z1"])) / 2.0)
	var inside := door + Vector3(-float(cfg["inset"]) / 2.0, 0.0, 0.0)  # in the corridor between fence and box
	var p := _nav.path(gate, inside)
	_check(p.size() > 1, "no path from the gate to the transformer station")
	_check(_xz(_end(p), inside) < 1.5, "path to the transformer ends at %s, not by %s" % [_end(p), inside])
	print("DEPOT6 NAV trafo: door %s, inside %s, path ends %s (%.2f m off)" % [door, inside, _end(p), _xz(_end(p), inside)])

# 3. nobody is sent onto a roof: wagons (rolling.json) and the VL10.
func _test_roofs(gate: Vector3) -> void:
	var rolling := GameData.load_data("depot6/rolling")
	var trk := GameData.load_data("depot6/tracks")["TRACKS"] as Array
	var rt := float(_b.cfg["tracks"]["railTop"])
	var n := 0
	for pl in rolling["placements"]:
		var tr: Variant = Depot6Tracks.find(trk, String(pl["track"]))
		var k: Dictionary = rolling["kinds"][pl["kind"]]
		var at := Depot6Rolling.place(Depot6Tracks.vec_pts(tr["pts"]), float(pl["s"]), float(k["bogieAt"]))
		var c: Vector2 = at["c"]
		var d: Vector2 = at["d"]
		var roof := Vector3(c.x, rt + float(k["h"]), c.y)
		var p := _nav.path(gate, roof)
		# The mesh may hold a walkway near the wagon (reached by stairs): that is fine. A path end ON the wagon is not (the footbridge passes over one, #724).
		var e := _end(p)
		var rel_e := Vector2(e.x - c.x, e.z - c.y)
		var on_wagon := absf(rel_e.dot(d)) < float(k["len"]) / 2.0 and absf(rel_e.dot(Vector2(-d.y, d.x))) < float(k["w"]) / 2.0
		_check(p.size() == 0 or not on_wagon or e.y < 1.5 or e.y > roof.y + 1.5, "path to the roof of wagon %s/%s ends on it at y=%.2f" % [pl["track"], pl["kind"], e.y])
		n += 1
		for pc in _polys:  # the polygon centres inside the wagon's footprint (oriented rectangle)
			var rel := Vector2(pc.x - c.x, pc.z - c.y)
			if absf(rel.dot(d)) < float(k["len"]) / 2.0 and absf(rel.dot(Vector2(-d.y, d.x))) < float(k["w"]) / 2.0:
				# Any height above the tunnel: the wagon collider is solid from the ground up, so this also proves that wagons in the
				# (hidden) hall interiors were parsed.
				_check(pc.y < -1.0 or pc.y > roof.y + 1.5, "navmesh polygon at y=%.2f inside wagon %s/%s" % [pc.y, pl["track"], pl["kind"]])
	var vl: Dictionary = _b.info["vl10"]
	var vb: Rect2 = vl["bounds"]
	var vz: float = (vl["centre"] as Vector2).y
	vb = Rect2(vb.position.x, vz - 1.5, vb.size.x, 3.0)  # the body of both sections (3.16 m wide), not the stuff beside it
	var vroof := Vector3(vb.get_center().x, 5.0, vz)
	var vp := _nav.path(gate, vroof)
	_check(vp.size() == 0 or not vb.has_point(Vector2(_end(vp).x, _end(vp).z)) or _end(vp).y < 1.5, "path to the VL10 roof ends on it at %s" % _end(vp))
	print("DEPOT6 NAV roofs: %d wagons + VL10, VL10 roof path ends %s" % [n, _end(vp)])

# 4. the middle of a solid wall is not reachable (the mesh stays one agent radius off the wall).
func _test_walls(gate: Vector3) -> void:
	var space := root.get_world_3d().direct_space_state
	var sph := SphereShape3D.new()
	sph.radius = 0.05
	var wt := float(_b.cfg["wallT"])
	var tried := 0
	var empty := 0
	var worst := INF
	for r in _b.info["rects"]:
		if tried >= 6 or r["x1"] - r["x0"] < 12.0 or r["z1"] - r["z0"] < 6.0:
			continue
		var cands: Array[Vector3] = []
		for x in range(int(r["x0"]) + 4, int(r["x1"]) - 3, 2):
			cands.append(Vector3(x, 1.0, r["z0"] + wt / 2.0))
			cands.append(Vector3(x, 1.0, r["z1"] - wt / 2.0))
		for q in cands:
			var far := true
			for dr in _b.info["doors"]:
				far = far and Vector2(q.x - dr["x"], q.z - dr["z"]).length() > 4.0
			if not far:
				continue
			var qp := PhysicsShapeQueryParameters3D.new()
			qp.shape = sph
			qp.transform = Transform3D(Basis(), q)
			if space.intersect_shape(qp, 1).is_empty():
				continue  # not solid here (an open wall, a hole): not what this test is about
			var p := _nav.path(gate, q)
			var gap := _xz(_end(p), q) if p.size() > 0 else INF
			worst = minf(worst, gap)
			if p.size() == 0:
				empty += 1
			_check(gap >= 0.25, "a path reaches into the wall of %s at %s (ends %.2f m away)" % [r["id"], q, gap])
			tried += 1
			break
	_check(tried > 0, "found no solid wall to test")
	print("DEPOT6 NAV walls: %d walls tried, %d gave an empty path, closest approach %.2f m" % [tried, empty, worst])

# 5. nothing walkable in an inspection pit.
func _test_pits() -> void:
	var pits: Array = _b.levels["pits"]
	var below := float(_b.cfg["nav"]["pitBelowY"])
	var bad := 0
	for c in _polys:
		for r in pits:
			if (r as Rect2).has_point(Vector2(c.x, c.z)) and c.y < below:
				bad += 1
	_check(bad == 0, "%d navmesh polygons lie inside an inspection pit" % bad)

# Not a pass/fail: how many doors the mesh passes (the closest mesh point to a door is within 0.5 m).
func _report_doors() -> void:
	var map := _nav.region.get_navigation_map()
	var shut := []
	var narrow := []
	for d in _b.info["doors"]:
		var w := float(d["b"]) - float(d["a"])
		var cp := NavigationServer3D.map_get_closest_point(map, Vector3(d["x"], 0.1, d["z"]))
		var off := _xz(cp, Vector3(d["x"], 0.0, d["z"]))
		if off > 0.5:
			shut.append("(%.1f,%.1f w%.2f off%.2f)" % [d["x"], d["z"], w, off])
		if w < 1.2 - 0.01:
			narrow.append("(%.1f,%.1f w%.2f)" % [d["x"], d["z"], w])
	print("DEPOT6 NAV doors: %d total, %d without mesh at the threshold %s; narrower than 1.2 m: %s" % [_b.info["doors"].size(), shut.size(), str(shut), str(narrow)])
