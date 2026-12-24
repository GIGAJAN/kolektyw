# Where one photo wall runs on as another in the same line, their inner sides must meet: they used to stop 2 cm short each and left a
# slit from floor to roof to look out through (forge, staff room). Looks at the drawn triangles, from both sides of every such place.
#   godot --headless --path godot -s res://test/depot6_wall_slits_test.gd      prints "DEPOT6_WALL_SLITS OK"
extends SceneTree

const REACH := 0.5  # how far in front of the wall line the look starts and ends

var _fronts := {}  # look -> TriangleMesh of what it can see

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	_run()

func _run() -> void:
	root.get_node("Places").set("autostart", false)
	var map := (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(map)
	await physics_frame
	var spots := {}  # place of a join -> [Vector3 on the wall line, across]
	for w: Dictionary in WallPhoto.walls:
		for e: String in ["a0", "a1"]:
			for j: Array in w["joins"][e]:
				var y := float(j[0]) + 0.37 * (float(j[1]) - float(j[0]))
				var at := Vector3(w["c"], y, w[e]) if w["along_z"] else Vector3(w[e], y, w["c"])
				spots["%.2v" % at] = [at, Vector3.RIGHT if w["along_z"] else Vector3.BACK]
	var corners := {}  # corner turning outwards -> [Vector3, both ways into the house]
	for w: Dictionary in WallPhoto.walls:
		for e: String in ["a0", "a1"]:
			if w.get("inner" + e[1], false):  # WallPhoto._inner_corner
				var top := float(w["top"])  # as high as the lower of the two walls: over the porch's roof there is no corner
				for q: Dictionary in WallPhoto.walls:
					if q["id"] == w["id"] and q["along_z"] != w["along_z"] and absf(float(q["c"]) - float(w[e])) < 0.01 and minf(absf(float(q["a0"]) - float(w["c"])), absf(float(q["a1"]) - float(w["c"]))) < 0.01:
						top = minf(top, q["top"])
				var y := 0.37 * top
				var at := Vector3(w["c"], y, w[e]) if w["along_z"] else Vector3(w[e], y, w["c"])
				var on := 1.0 if e == "a1" else -1.0  # past the wall's end lies the part of the house that sticks out
				var into := 1.0 if w["side"] in ["W", "S"] else -1.0
				corners["%.2v" % at] = [at, Vector3(into, 0, on) if w["along_z"] else Vector3(on, 0, into)]
	var near := spots.values() + corners.values()
	var faces := PackedVector3Array()
	for n in map.find_children("*", "MeshInstance3D", true, false):
		var m := n as MeshInstance3D
		if m.mesh == null or String(m.name).begins_with("WindowGlass") or String(m.name).begins_with("MoonPatch"):
			continue
		var box := m.global_transform * m.get_aabb()
		if not near.any(func(s: Array) -> bool: return box.grow(REACH).has_point(s[0])):
			continue
		var f := m.mesh.get_faces()
		for i in range(0, f.size(), 3):
			var t := AABB(m.global_transform * f[i], Vector3.ZERO).expand(m.global_transform * f[i + 1]).expand(m.global_transform * f[i + 2])
			if near.any(func(s: Array) -> bool: return t.grow(REACH).has_point(s[0])):
				for k in 3:
					faces.append(m.global_transform * f[i + k])
	var open := 0
	for s: Array in spots.values():
		var along: Vector3 = (s[1] as Vector3).cross(Vector3.UP)
		for off: float in [-0.012, -0.004, 0.004, 0.012]:
			var p: Vector3 = s[0] + along * off
			# a face counts only from its front, as on the screen: look through once each way
			for way: float in [1.0, -1.0]:
				var d: Vector3 = (s[1] as Vector3) * way
				var hit := _wall_seen(faces, p - d * REACH, d, REACH * 2.0)
				if not hit:
					open += 1
					print("FAIL: a slit at %.2v, looking %s" % [p, "towards +" if way > 0.0 else "towards -"])
	for s: Array in corners.values():  # a fan of looks from inside, past the corner
		for deg: float in [25.0, 35.0, 45.0, 55.0, 65.0]:
			var d := -Vector3(s[1].x * cos(deg_to_rad(deg)), 0.0, s[1].z * sin(deg_to_rad(deg)))
			var aside := d.cross(Vector3.UP)
			for k in range(-15, 16):
				var from: Vector3 = s[0] - d * REACH * 1.2 + aside * (k + 0.5) * 0.002
				var hit := _wall_seen(faces, from, d, REACH * 2.2)
				if not hit:
					open += 1
					print("FAIL: a slit in the corner %.2v, at %.0f degrees, %d mm aside" % [s[0], deg, k * 2])
	print("joins looked at: %d, corners: %d, open: %d" % [spots.size(), corners.size(), open])
	if spots.size() >= 4 and corners.size() >= 2 and open == 0:
		print("DEPOT6_WALL_SLITS OK")
	quit(0 if spots.size() >= 4 and corners.size() >= 2 and open == 0 else 1)

# Is a wall DRAWN within `far` along the look? Only triangles that turn their front to the look count, as on the screen: the outer face
# of a wall does not exist for somebody inside. (The normal of intersect_ray is no help, it always turns to the ray.)
func _wall_seen(faces: PackedVector3Array, from: Vector3, d: Vector3, far: float) -> bool:
	var key := "%.3v" % d
	if not _fronts.has(key):
		var front := PackedVector3Array()
		for i in range(0, faces.size(), 3):
			if Plane(faces[i], faces[i + 1], faces[i + 2]).normal.dot(d) < -0.001:
				front.append_array([faces[i], faces[i + 1], faces[i + 2]])
		var mesh := TriangleMesh.new()
		mesh.create_from_faces(front)
		_fronts[key] = mesh
	var h: Dictionary = (_fronts[key] as TriangleMesh).intersect_ray(from, d)
	return not h.is_empty() and from.distance_to(h["position"]) < far
