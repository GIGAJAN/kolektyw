# Depot 6 whole-object frames (#616): every merged vertex carries the AABB + seed of the OBJECT it belongs to (CUSTOM2/3),
# builders bracket real objects (a building side, a hall floor, a wagon), walls carry window data (CUSTOM1).
#   godot --headless --path godot -s res://test/depot6_frames_test.gd
# Prints "DEPOT6_FRAMES OK" (exit 0) or "DEPOT6_FRAMES FAIL: <reason>" (exit 1).
extends SceneTree

var _fails: Array[String] = []

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	_run()

func _meshes(n: Node, out: Array) -> void:
	if n is MeshInstance3D:
		out.append(n)
	for c in n.get_children():
		_meshes(c, out)

static func _key(lo: Vector3, hi: Vector3, seed: float) -> String:
	return "%.2f,%.2f,%.2f|%.2f,%.2f,%.2f|%.3f" % [lo.x, lo.y, lo.z, hi.x, hi.y, hi.z, seed]

func _run() -> void:
	var d := (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(d)
	await process_frame
	var all := []
	_meshes(d, all)
	var wall_mats := []
	for w in Depot6Merge.WALL_MATERIALS:
		wall_mats.append(Depot6Merge.material(w))
	var bad := 0
	var merged := 0
	var checked := 0
	var window_verts := 0
	var wall_face := {}  # frame key -> vertices on the outer face of halaWag's south wall
	var floor_frames := {}
	var roll := []  # [world pos, frame lo, frame hi, key]
	for mi: MeshInstance3D in all:
		if mi.mesh == null or mi.mesh.get_surface_count() == 0 or not mi.has_meta("tris"):
			continue
		var arr := mi.mesh.surface_get_arrays(0)
		var f0: Variant = arr[Mesh.ARRAY_CUSTOM2]
		var f1: Variant = arr[Mesh.ARRAY_CUSTOM3]
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		if f0 == null or f1 == null:
			continue  # glass and other non-merge meshes
		merged += 1
		var mat := mi.mesh.surface_get_material(0)
		var is_wall := wall_mats.has(mat)
		var is_roll := mat is ShaderMaterial and (mat as ShaderMaterial).shader.resource_path.ends_with("rolling_wear.gdshader")
		var c1: Variant = arr[Mesh.ARRAY_CUSTOM1] if is_wall else null
		_check(not is_wall or c1 != null, "wall mesh without CUSTOM1")
		var xf := mi.global_transform
		for i in vs.size():
			checked += 1
			var lo := Vector3(f0[i * 4], f0[i * 4 + 1], f0[i * 4 + 2])
			var hi := Vector3(f1[i * 4], f1[i * 4 + 1], f1[i * 4 + 2])
			var seed: float = f0[i * 4 + 3]
			if lo.x > hi.x or lo.y > hi.y or lo.z > hi.z or seed < 0.0 or seed > 1.0:
				if bad < 3:
					print("BAD ", mi.name, " ", lo, hi, seed, " ", (xf * vs[i]))
				bad += 1
				continue
			var p := xf * vs[i]
			var k := _key(lo, hi, seed)
			if is_wall:
				if c1 != null and (c1 as PackedFloat32Array)[i * 4 + 2] > 0.0:
					window_verts += 1
				if p.x > -87.0 and p.x < -35.0 and absf(p.z - 23.0) < 0.01 and p.y > 0.5 and p.y < 5.0:
					wall_face[k] = int(wall_face.get(k, 0)) + 1
			if p.x > -80.0 and p.x < -40.0 and p.z > 25.0 and p.z < 45.0 and absf(p.y - 0.15) < 0.35 and not is_wall:
				floor_frames[k] = int(floor_frames.get(k, 0)) + 1  # candidates, filtered below
			if is_roll:
				roll.append([p, lo, hi, k])
	_check(bad == 0, "%d vertices with a broken frame (missing or lo > hi or seed outside 0..1)" % bad)
	_check(merged > 400, "only %d merged meshes" % merged)
	_check(checked > 1000, "too few vertices checked: %d" % checked)
	_check(window_verts > 0, "no wall vertex has window data in CUSTOM1")
	# (b) one long brick wall side = one frame, >= 40 m long
	_check(wall_face.size() == 1, "hall wall z=23.0 face has %d frames: %s" % [wall_face.size(), wall_face.keys()])
	for k in wall_face:
		var sp := String(k).split("|")
		var lo := (sp[0] as String).split(",")
		var hi := (sp[1] as String).split(",")
		_check(float(hi[0]) - float(lo[0]) >= 40.0, "wall frame only %.1f m long" % (float(hi[0]) - float(lo[0])))
	# (c) the hall floor: top-face vertices inside the hall share one frame that covers the hall (x -88..-34)
	var best := ""
	for k in floor_frames:
		if best == "" or floor_frames[k] > floor_frames[best]:
			best = k
	_check(best != "", "no hall floor vertices found")
	if best != "":
		var sp := best.split("|")
		var lo := (sp[0] as String).split(",")
		var hi := (sp[1] as String).split(",")
		_check(float(lo[0]) <= -87.5 and float(hi[0]) >= -34.5, "hall floor frame does not cover the hall: %s" % best)
	# (d) the biggest rolling frame: everything inside it (body) belongs to that one frame
	_check(not roll.is_empty(), "no rolling stock vertices")
	var big := -1
	var best_len := 0.0
	for i in roll.size():
		var ext: Vector3 = roll[i][2] - roll[i][1]
		if maxf(ext.x, ext.z) > best_len and maxf(ext.x, ext.z) < 40.0:
			best_len = maxf(ext.x, ext.z)
			big = i
	if big >= 0:
		var flo: Vector3 = roll[big][1]
		var fhi: Vector3 = roll[big][2]
		var seen := {}
		for r in roll:
			var p: Vector3 = r[0]
			if p.x > flo.x + 0.4 and p.x < fhi.x - 0.4 and p.z > flo.z + 0.4 and p.z < fhi.z - 0.4 and p.y > 1.0:
				seen[r[3]] = true
		_check(seen.size() == 1, "wagon body has %d frames" % seen.size())
	print("frames: %d vertices, %d wall vertices with windows, %d wagon vertices, longest wagon frame %.1f m" % [checked, window_verts, roll.size(), best_len])
	if _fails.is_empty():
		print("DEPOT6_FRAMES OK")
		quit(0)
	else:
		print("DEPOT6_FRAMES FAIL: ", "; ".join(_fails))
		quit(1)
