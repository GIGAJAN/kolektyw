# Headless leak test of the depot 6 office (biuro): are its walls, ceilings and floors closed in what the player SEES (the meshes,
# not the colliders, which were always whole)?
#   godot --headless --path godot -s res://test/depot6_office_leak_test.gd
# 1. From points in every space of office.json "spaces" rays go out in all directions. A ray that leaves the space anywhere but
#    through a door or window is a leak. Glass and thin paint do not count as a wall.
# 2. From outside, rays go straight at every facade on a 0.25 m grid. Each must hit masonry unless a door or window is there.
# Prints "OFFICE LEAK OK" (exit 0) or "OFFICE LEAK FAIL: <reason>" (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const REGION := AABB(Vector3(-97, -0.5, 139), Vector3(35, 12, 15))
const RAYS := 1500
const TOL := 0.06  # paint and floor finishes sit up to 1.5 cm off the wall

var _solid: TriangleMesh
var _openings: Array = []  # {axis, c, a0, a1, y0, y1}: doors and windows, c = middle of the wall
var _done := false

func _initialize() -> void:
	var b := (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(b)
	_run.call_deferred(b)

func _run(b: Node3D) -> void:
	await process_frame
	_collect(b)
	_find_openings(b)
	var fails: Array[String] = []
	var total := 0
	for s in GameData.load_data("depot6/office")["spaces"]:
		var n := _space_leaks(s, fails)
		total += n
	var outside := _facade_leaks(fails)
	print("office leaks: %d inside rays, %d outside rays" % [total, outside])
	for f in fails:
		print("OFFICE LEAK FAIL: ", f)
	if fails.is_empty():
		print("OFFICE LEAK OK")
	quit(0 if fails.is_empty() else 1)

# Every opaque triangle near the office. Paint and floor quads (flat, 1-1.5 cm off the wall) are left out by the depth check in 1
# and never count in 2: only closed boxes have a face looking outwards there.
func _collect(b: Node3D) -> void:
	var faces := PackedVector3Array()
	for n in b.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or String(mi.name).begins_with("WindowGlass") or String(mi.name).begins_with("MoonPatch"):
			continue
		if not (mi.global_transform * mi.get_aabb()).intersects(REGION):
			continue
		var f := mi.mesh.get_faces()
		for i in range(0, f.size(), 3):
			var p := mi.global_transform * f[i]
			var q := mi.global_transform * f[i + 1]
			var r := mi.global_transform * f[i + 2]
			if AABB(p, Vector3.ZERO).expand(q).expand(r).grow(0.01).intersects(REGION):
				faces.append_array([p, q, r])
	_solid = TriangleMesh.new()
	_solid.create_from_faces(faces)

func _find_openings(b: Node3D) -> void:
	var top := float(GameData.load_data("depot6/office")["doorTop"])
	for p in b.office["partitions"]:
		var bb: AABB = p["aabb"]
		for g in p["gaps"]:
			_openings.append({"axis": p["axis"], "c": bb.get_center().x if p["axis"] == "z" else bb.get_center().z, "a0": g[0], "a1": g[1], "y0": bb.position.y, "y1": bb.position.y + top})
	for r in Depot6Facade.records:
		if r["id"] != "biuro":
			continue
		var c := float(r["c"]) - float(r["out"]) * 0.2
		for o in r["openings"]:
			_openings.append({"axis": r["axis"], "c": c, "a0": o["a"], "a1": o["b"], "y0": 0.0, "y1": o["top"]})
		for w in r["windows"]:
			_openings.append({"axis": r["axis"], "c": c, "a0": w["a0"], "a1": w["a1"], "y0": w["y0"], "y1": w["y1"]})
	for w in GameData.load_data("depot6/shells")["windows"]["biuro"]:
		var z: bool = w[0] == w[2]
		_openings.append({"axis": "z" if z else "x", "c": w[0] if z else w[1], "a0": w[1] if z else w[0], "a1": w[3] if z else w[2], "y0": w[5], "y1": w[4]})

func _open_at(axis: String, c: float, a: float, y: float, m: float) -> bool:
	for o in _openings:
		if o["axis"] == axis and absf(c - float(o["c"])) < 0.45 and a > o["a0"] - m and a < o["a1"] + m and y > o["y0"] - m and y < o["y1"] + m:
			return true
	return false

func _space_leaks(s: Dictionary, fails: Array[String]) -> int:
	var r: Array = s["rect"]
	var y: Array = s["y"]
	var box := AABB(Vector3(r[0], y[0], r[2]), Vector3(r[1] - r[0], y[1] - y[0], r[3] - r[2]))
	var leaks := 0
	var first := ""
	for fx in [0.12, 0.5, 0.88]:
		for fz in [0.2, 0.8]:
			var from := box.position + box.size * Vector3(fx, 0.55, fz)
			for i in RAYS:
				var dy := 1.0 - 2.0 * (i + 0.5) / RAYS
				var ang := i * 2.39996323
				var d := Vector3(cos(ang) * sqrt(1.0 - dy * dy), dy, sin(ang) * sqrt(1.0 - dy * dy))
				var out := _exit(box, from, d)
				var hit := _solid.intersect_ray(from, d)
				if not hit.is_empty() and box.grow(TOL).has_point(hit["position"]):
					continue
				if s.get("shaft", false) and out["axis"] == "y":
					continue
				var p: Vector3 = out["p"]
				if out["axis"] != "y" and _open_at(out["axis"], p.x if out["axis"] == "z" else p.z, p.z if out["axis"] == "z" else p.x, p.y, 0.05):
					continue
				leaks += 1
				if first == "":
					first = "out of %s at %s" % [out["axis"], p.snapped(Vector3.ONE * 0.01)]
	if leaks > 0:
		fails.append("%s: %d rays leave it through no door or window, first %s" % [s["id"], leaks, first])
	return leaks

# Where a ray from inside the box leaves it; axis = the wall's direction ("x" runs along x), "y" = floor or ceiling.
func _exit(box: AABB, from: Vector3, d: Vector3) -> Dictionary:
	var best := INF
	var ax := 0
	for k in 3:
		if absf(d[k]) < 1e-6:
			continue
		var t := ((box.end[k] if d[k] > 0.0 else box.position[k]) - from[k]) / d[k]
		if t < best:
			best = t
			ax = k
	return {"p": from + d * best, "axis": ["z", "y", "x"][ax]}

func _facade_leaks(fails: Array[String]) -> int:
	var n := 0
	for r in Depot6Facade.records:
		if r["id"] != "biuro":
			continue
		var bad := 0
		var first := ""
		var od := float(r["out"])
		var a := float(r["a0"]) + 0.12
		while a < float(r["a1"]):
			var y := float(r.get("base", 0.0)) + 0.13
			while y < float(r["h"]):
				var c := float(r["c"])
				if not _open_at(r["axis"], c, a, y, 0.05):
					var p := Vector3(c + od, y, a) if r["axis"] == "z" else Vector3(a, y, c + od)
					var d := Vector3(-od, 0, 0) if r["axis"] == "z" else Vector3(0, 0, -od)
					var hit := _solid.intersect_ray(p, d)
					if hit.is_empty() or (hit["position"] as Vector3).distance_to(p) > 1.0 + TOL:
						bad += 1
						if first == "":
							first = str(p.snapped(Vector3.ONE * 0.01))
				y += 0.25
			a += 0.25
		if bad > 0:
			fails.append("facade %s (%.1f..%.1f): %d of the grid points have no wall, first %s" % [r["side"], r["a0"], r["a1"], bad, first])
		n += bad
	return n
