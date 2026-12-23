# Where one photo wall runs on as another in the same line, their inner sides must meet: they used to stop 2 cm short each and left a
# slit from floor to roof to look out through (forge, staff room). Looks at the drawn triangles, from both sides of every such place.
#   godot --headless --path godot -s res://test/depot6_wall_slits_test.gd      prints "DEPOT6_WALL_SLITS OK"
extends SceneTree

const REACH := 0.5  # how far in front of the wall line the look starts and ends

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
		for e: String in w["joins"]:
			for j: Array in w["joins"][e]:
				var y := float(j[0]) + 0.37 * (float(j[1]) - float(j[0]))
				var at := Vector3(w["c"], y, w[e]) if w["along_z"] else Vector3(w[e], y, w["c"])
				spots["%.2v" % at] = [at, Vector3.RIGHT if w["along_z"] else Vector3.BACK]
	var faces := PackedVector3Array()
	for n in map.find_children("*", "MeshInstance3D", true, false):
		var m := n as MeshInstance3D
		if m.mesh == null or String(m.name).begins_with("WindowGlass") or String(m.name).begins_with("MoonPatch"):
			continue
		var box := m.global_transform * m.get_aabb()
		if not spots.values().any(func(s: Array) -> bool: return box.grow(REACH).has_point(s[0])):
			continue
		var f := m.mesh.get_faces()
		for i in range(0, f.size(), 3):
			var t := AABB(m.global_transform * f[i], Vector3.ZERO).expand(m.global_transform * f[i + 1]).expand(m.global_transform * f[i + 2])
			if spots.values().any(func(s: Array) -> bool: return t.grow(REACH).has_point(s[0])):
				for k in 3:
					faces.append(m.global_transform * f[i + k])
	var solid := TriangleMesh.new()
	solid.create_from_faces(faces)
	var open := 0
	for s: Array in spots.values():
		var along: Vector3 = (s[1] as Vector3).cross(Vector3.UP)
		for off: float in [-0.012, -0.004, 0.004, 0.012]:
			var p: Vector3 = s[0] + along * off
			# a face counts only from its front, as on the screen: look through once each way
			for way: float in [1.0, -1.0]:
				var from: Vector3 = p - (s[1] as Vector3) * REACH * way
				var hit := false
				for i in 12:
					var h := solid.intersect_ray(from, (s[1] as Vector3) * way)
					if h.is_empty() or ((h["position"] as Vector3) - p).dot(s[1]) * way > REACH:
						break
					if (h["normal"] as Vector3).dot(s[1]) * way < 0.0:
						hit = true
						break
					from = (h["position"] as Vector3) + (s[1] as Vector3) * way * 0.001
				if not hit:
					open += 1
					print("FAIL: a slit at %.2v, looking %s" % [p, "towards +" if way > 0.0 else "towards -"])
	print("joins looked at: %d, open: %d" % [spots.size(), open])
	if spots.size() >= 4 and open == 0:
		print("DEPOT6_WALL_SLITS OK")
	quit(0 if spots.size() >= 4 and open == 0 else 1)
