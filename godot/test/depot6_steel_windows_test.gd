# Depot 6 steel windows and glass blocks (#579): real holes in the wall MESH, the wall COLLIDER stays whole.
#   godot --headless --path godot -s res://test/depot6_steel_windows_test.gd
# Prints "DEPOT6STEELWINDOWS OK" (exit 0) or "DEPOT6STEELWINDOWS FAIL: <reason>" (exit 1).
extends SceneTree

func _initialize() -> void:
	_run()

# The point of a window at (a along the wall, y) on the outer face plane, plus the outward direction.
func _face(r: Dictionary, a: float, y: float, o: float) -> Vector3:
	var u: float = float(r["c"]) + float(r["out"]) * o
	return Vector3(u, y, a) if r["axis"] == "z" else Vector3(a, y, u)

func _dir(r: Dictionary) -> Vector3:
	return Vector3(float(r["out"]), 0, 0) if r["axis"] == "z" else Vector3(0, 0, float(r["out"]))

# Depth (metres into the wall, negative = outside) of the first triangle of any mesh that the ray from 1 m outside meets; NAN = none.
func _first_visual_depth(root_node: Node, r: Dictionary, a: float, y: float) -> float:
	var from := _face(r, a, y, 1.0)
	var to := _face(r, a, y, -1.0)
	var best := INF
	for mi in root_node.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		var wb: AABB = m.global_transform * m.get_aabb()
		if not wb.grow(0.05).intersects_segment(from, to):
			continue
		var tm := m.mesh.generate_triangle_mesh()
		if tm == null:
			continue
		var inv := m.global_transform.affine_inverse()
		var hit: Dictionary = tm.intersect_ray(inv * from, (inv.basis * (to - from)).normalized())
		if hit.is_empty():
			continue
		var wp: Vector3 = m.global_transform * (hit["position"] as Vector3)
		best = minf(best, from.distance_to(wp))
	return NAN if best == INF else best - 1.0  # outer face is 1.0 m from `from`: depth 0 there, positive = into the wall

# Every triangle of the map that is NOT see-through and lies near the segment, as world corners (three per triangle).
var _solid_cache := {}

func _opaque_tris(m: MeshInstance3D) -> PackedVector3Array:
	if not _solid_cache.has(m):
		var out := PackedVector3Array()
		for k in m.mesh.get_surface_count():
			var mat := m.get_active_material(k) as BaseMaterial3D
			if mat != null and mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
				continue
			var arr := m.mesh.surface_get_arrays(k)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			if arr[Mesh.ARRAY_INDEX] == null:
				out.append_array(v)
			else:
				for i: int in arr[Mesh.ARRAY_INDEX]:
					out.append(v[i])
		_solid_cache[m] = m.global_transform * out
	return _solid_cache[m]

# Windows with a piece of furniture standing right against the wall inside: you see its back through the glass. [building, side, centre].
# The wall itself must be open there too; its paint cannot be told from the furniture, so these are probed 1 cm less deep.
const FURNITURE := [["magMat", "S", 19.8], ["magMat", "S", 23.2], ["magMat", "W", 96.0], ["magMat", "E", 96.0], ["garaz", "E", 114.0], ["garaz", "E", 117.0], ["garaz", "S", -11.375], ["garaz", "W", 123.75]]

const MAX_HIDDEN := 0.6  # the opacity of a whole block of the material store, all layers together

func _backed(r: Dictionary, ca: float) -> bool:
	return FURNITURE.any(func(f: Array) -> bool: return f[0] == r["id"] and f[1] == r["side"] and absf(float(f[2]) - ca) < 0.05)

# Is there anything opaque at (a, y) between the outer face and the inner one with its paint (the wall is 0.4 m thick)?
func _opaque_in_wall(meshes: Array, r: Dictionary, a: float, y: float, deep := 0.43) -> bool:
	var from := _face(r, a, y, 0.15)
	var to := _face(r, a, y, -deep)
	for m: MeshInstance3D in meshes:
		if m.mesh == null or not (m.global_transform * m.get_aabb()).grow(0.05).intersects_segment(from, to):
			continue
		var v := _opaque_tris(m)
		for i in range(0, v.size(), 3):
			if Geometry3D.segment_intersects_triangle(from, to, v[i], v[i + 1], v[i + 2]) != null:
				return true
	return false

# (f) low walls have the small version of the steel window: no stickers left (a baked skin, "skin", draws its own), every pane is see-through
# from the yard to the room, and the collider is whole.
func _low_windows(b: Node3D, recs: Array, fails: Array[String]) -> int:
	var meshes := b.find_children("*", "MeshInstance3D", true, false)
	var space := b.get_world_3d().direct_space_state
	var seen := {"garaz": 0, "lokomotywownia": 0}
	for r: Dictionary in recs:
		for w: Dictionary in r["windows"]:
			if w["kind"] == "flat" and not r.has("skin"):
				fails.append("%s: opaque sticker window on side %s" % [r["id"], r["side"]])
			if not seen.has(r["id"]) or float(w["y1"]) - float(w["y0"]) > 1.5:
				continue
			seen[r["id"]] += 1
			var a0 := float(w["a0"])
			var y0 := float(w["y0"])
			var ca := (a0 + float(w["a1"])) * 0.5
			var backed := _backed(r, ca)
			for q: Vector2 in [Vector2(0.25, 0.25), Vector2(0.75, 0.25), Vector2(0.25, 0.75), Vector2(0.75, 0.75)]:  # the middles of the 2 x 2 panes
				var a := lerpf(a0, float(w["a1"]), q.x)
				var y := lerpf(y0, float(w["y1"]), q.y)
				if _opaque_in_wall(meshes, r, a, y, 0.39 if backed else 0.43):
					fails.append("%s %s: something opaque in the window at %.2f, %.2f" % [r["id"], r["side"], a, y])
				if space.intersect_ray(PhysicsRayQueryParameters3D.create(_face(r, a, y, 0.3), _face(r, a, y, -0.3))).is_empty():
					fails.append("%s %s: the wall collider has a hole at %.2f, %.2f" % [r["id"], r["side"], a, y])
			if not _opaque_in_wall(meshes, r, a0 - 0.3, y0 + 0.5):
				fails.append("%s %s: no wall beside the window, the test is blind" % [r["id"], r["side"]])
	for id: String in seen:
		if seen[id] == 0:
			fails.append("%s has no low windows" % id)
	return seen.values().reduce(func(x, y): return x + y)

# The see-through or the solid triangles of the meshes near a building, ready for quick rays.
func _soup(b: Node3D, near: AABB, glass: bool) -> Array:
	var out := []
	for m: MeshInstance3D in b.find_children("GlassBlocks*" if glass else "*", "MeshInstance3D", true, false):
		if m.mesh == null or not (m.global_transform * m.get_aabb()).intersects(near):
			continue
		var v := m.global_transform * m.mesh.get_faces() if glass else _opaque_tris(m)
		if v.is_empty():
			continue
		var tm := TriangleMesh.new()
		tm.create_from_faces(v)
		out.append(tm)
	return out

func _meets(soup: Array, from: Vector3, to: Vector3) -> bool:
	return soup.any(func(tm: TriangleMesh) -> bool: return not tm.intersect_segment(from, to).is_empty())

# (g) the material store has big glass-block windows: a knocked-out block is a hole through the whole wall and its inner lining, the others
# still have their glass, some are cracked, no two windows are broken the same way, and the collider is whole. The back rooms' blocks are all in place.
func _block_windows(b: Node3D, recs: Array, fails: Array[String]) -> void:
	var space := b.get_world_3d().direct_space_state
	var near := AABB(Vector3(17, 0, 78), Vector3(9, 6, 21))
	var glass := _soup(b, AABB(Vector3(-200, -10, -200), Vector3(400, 60, 400)), true)
	var solid := _soup(b, near, false)
	var wins := 0
	var blocks := 0
	var holes := 0
	var open := 0
	var cracked := 0
	var shapes := {}
	for r: Dictionary in recs:
		if not r["id"] in ["magMat", "zaplecze", "przybudowka", "socjal"]:
			continue
		for w: Dictionary in r["windows"]:
			var big: bool = r["id"] == "magMat"
			var name := "%s %s %.2f" % [r["id"], r["side"], w["a0"]]
			if w["kind"] != "luksfer":
				if big:
					fails.append(name + ": not a glass-block window")
				continue
			var nc := roundi((float(w["a1"]) - float(w["a0"])) / 0.2)
			var nr := roundi((float(w["y1"]) - float(w["y0"])) / 0.2)
			if big:
				wins += 1
				if nc < 6 or nr < 7:
					fails.append(name + ": smaller than 1.2 x 1.4 m")
				for o: Dictionary in r["openings"]:
					if float(w["a1"]) > float(o["a"]) - 0.59 and float(w["a0"]) < float(o["b"]) + 0.59:
						fails.append(name + ": within 0.6 m of a door")
				cracked += (w["cracked"] as Array).size()
				print("  %s: %d of %d knocked out, %d cracked" % [name, (w["gone"] as Array).size(), nc * nr, (w["cracked"] as Array).size()])
				var seen := 0
				for k in nc * nr:  # three whole blocks of each window: you must see the room through them
					var cell := Vector2i(k * 7 % nc, k * 5 % nr)
					if seen == 3 or (w["gone"] as Array).has(cell) or (w["cracked"] as Array).has(cell):
						continue
					seen += 1
					var at := Vector2(float(w["a0"]) + (cell.x + 0.53) * 0.2, float(w["y0"]) + (cell.y + 0.51) * 0.2)  # off the diagonal two triangles share
					var hidden := _hidden(b, _face(r, at.x, at.y, 0.05), _face(r, at.x, at.y, -0.39))
					if hidden > MAX_HIDDEN or hidden < 0.1:
						fails.append(name + ": a whole block hides %.2f of the room" % hidden)
				if (w["gone"] as Array).size() > 5:  # a person asked for few holes
					fails.append(name + ": more than 5 blocks knocked out")
				if not (w["gone"] as Array).is_empty():
					if shapes.has(str(w["gone"])):
						fails.append(name + ": broken just like another window")
					shapes[str(w["gone"])] = true
			elif not (w["gone"] as Array).is_empty() or not (w["cracked"] as Array).is_empty():
				fails.append(name + ": broken blocks in the back rooms")
			var deep := 0.39 if _backed(r, (float(w["a0"]) + float(w["a1"])) * 0.5) else 0.43
			for i in nc:
				for j in nr:
					var a := float(w["a0"]) + (i + 0.5) * 0.2
					var y := float(w["y0"]) + (j + 0.5) * 0.2
					var from := _face(r, a, y, 0.05)
					var to := _face(r, a, y, -deep)
					var gone: bool = (w["gone"] as Array).has(Vector2i(i, j))
					var in_glass := _meets(glass, from, to)
					if not gone and not in_glass:
						fails.append(name + ": no glass in block %d, %d" % [i, j])
					if not big:
						continue
					blocks += 1
					if gone:
						holes += 1
						if _meets(solid, from, to):
							fails.append(name + ": something solid in the hole %d, %d" % [i, j])
						elif not in_glass:  # a leftover shard may reach the middle
							open += 1
					if space.intersect_ray(PhysicsRayQueryParameters3D.create(_face(r, a, y, 0.3), _face(r, a, y, -0.3))).is_empty():
						fails.append(name + ": the wall collider has a hole")
			if big and not _meets(solid, _face(r, float(w["a0"]) - 0.2, 1.5, 0.05), _face(r, float(w["a0"]) - 0.2, 1.5, -0.43)):
				fails.append(name + ": no wall beside the window, the test is blind")
	if wins == 0 or open == 0 or cracked == 0:
		fails.append("magMat: %d windows, %d open holes, %d cracked blocks" % [wins, open, cracked])
	print("material store: %d windows, %d blocks, %d knocked out (%d quite empty), %d cracked" % [wins, blocks, holes, open, cracked])

# (h) the material store's windows are tall but leave a strip of brick (0.3 m or more) between the lintel and the cornice, and its wall lamp hangs over the door, not on glass.
func _tall_windows(recs: Array, fails: Array[String]) -> void:
	var cfg: Dictionary = preload("res://scripts/game_data.gd").load_data("depot6/shells")
	var lamps: Dictionary = preload("res://scripts/game_data.gd").load_data("depot6/lamps")
	var lintel := float(cfg["steelWindow"]["block"]["lintelH"])
	var plate := Vector2(float(lamps["model"]["plateW"]), float(lamps["model"]["plateH"])) * 0.5
	var hung := 0
	for r: Dictionary in recs.filter(func(q: Dictionary) -> bool: return q["id"] == "magMat"):
		var h := float(r["h"])
		for w: Dictionary in r["windows"]:
			var name := "magMat %s %.2f" % [r["side"], w["a0"]]
			if h - float(w["y1"]) > 1.101:
				fails.append(name + ": the glass ends %.2f m under the top of the wall" % (h - float(w["y1"])))
			if float(w["y1"]) + lintel > h - float(cfg["facade"]["corniceH"]) - 0.299:
				fails.append(name + ": too little brick between the lintel and the cornice")
		for l: Dictionary in lamps["lamps"]:
			var at := float(l["at"])
			if l["id"] != "magMat" or l["side"] != r["side"] or at < float(r["a0"]) or at > float(r["a1"]):
				continue
			hung += 1
			if not (r["openings"] as Array).any(func(o: Dictionary) -> bool: return at > float(o["a"]) and at < float(o["b"]) and float(l["y"]) - plate.y > float(o["top"])):
				fails.append("the wall lamp at %.1f does not hang over a door" % at)
			for w: Dictionary in r["windows"]:
				if at + plate.x > float(w["a0"]) and at - plate.x < float(w["a1"]) and float(l["y"]) + plate.y > float(w["y0"]) and float(l["y"]) - plate.y < float(w["y1"]) + lintel:
					fails.append("the wall lamp at %.1f hangs on the window %.2f..%.2f" % [at, w["a0"], w["a1"]])
	if hung == 0:
		fails.append("no wall lamp of the material store checked")

# How much of what is behind it a glass block hides at its middle: all the glass layers there together, 0 = clear, 1 = opaque.
func _hidden(b: Node3D, from: Vector3, to: Vector3) -> float:
	var through := 1.0
	for m: MeshInstance3D in b.find_children("GlassBlocks*", "MeshInstance3D", true, false):
		if not (m.global_transform * m.get_aabb()).intersects_segment(from, to):
			continue
		var arr := m.mesh.surface_get_arrays(0)
		var v: PackedVector3Array = m.global_transform * (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array)
		var c: PackedColorArray = arr[Mesh.ARRAY_COLOR]
		for i in range(0, v.size(), 3):
			if Geometry3D.segment_intersects_triangle(from, to, v[i], v[i + 1], v[i + 2]) != null:
				through *= 1.0 - c[i].a
	return 1.0 - through

func _run() -> void:
	var fails: Array[String] = []
	DirAccess.remove_absolute("user://save.json")
	var b: Node3D = (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(b)
	await physics_frame
	await physics_frame
	var recs := Depot6Facade.records
	# (a) halaWag has steel windows in its records
	var steel := 0
	var tested := 0
	for r in recs.filter(func(r): return r["id"] == "halaWag"):
		for w in r["windows"]:
			if w["kind"] == "steel":
				steel += 1
	if steel == 0:
		fails.append("halaWag has no steel windows")
	# (d) zaplecze slots are glass blocks, never steel
	var luks := 0
	for r in recs.filter(func(r): return r["id"] == "zaplecze"):
		for w in r["windows"]:
			luks += 1 if w["kind"] == "luksfer" else 0
			if w["kind"] != "luksfer":
				fails.append("zaplecze window is not luksfer")
	if luks == 0:
		fails.append("zaplecze has no glass blocks")
	var space := (b as Node3D).get_world_3d().direct_space_state
	for r in recs:
		for w in r["windows"]:
			if w["kind"] == "flat":
				continue
			if r["id"] != "halaWag" and r["id"] != "zaplecze" and tested > 6:
				continue
			tested += 1
			var cy: float = (float(w["y0"]) + float(w["y1"])) * 0.5
			var ca: float = (float(w["a0"]) + float(w["a1"])) * 0.5
			# (b) a ray through the window centre meets the wall collider (glass is hard)
			var q := PhysicsRayQueryParameters3D.create(_face(r, ca, cy, 1.0), _face(r, ca, cy, -1.0))
			if space.intersect_ray(q).is_empty():
				fails.append("%s: ray through the window centre passes (collider has a hole)" % r["id"])
			# (c) the wall MESH has a hole: the first visual thing is the frame / glass / blocks, inside the wall (depth > 5 cm)
			var pa: float = float(w["a0"]) + 0.5 if w["kind"] == "luksfer" else float(w["a0"]) + 0.6
			var py: float = float(w["y0"]) + (0.5 if w["kind"] == "luksfer" else 0.75)
			var d := _first_visual_depth(b, r, pa, py)
			if not is_nan(d) and d < 0.05:
				fails.append("%s: wall mesh covers the window (depth %.2f)" % [r["id"], d])
			# control: the same test beside the window must hit the brick face
			var d2 := _first_visual_depth(b, r, float(w["a0"]) - 0.35, py)
			if is_nan(d2) or d2 > 0.05:
				fails.append("%s: no wall face beside the window (depth %s), the test is blind" % [r["id"], str(d2)])
	# (e) no painted moonlight under the windows (#894): only the real moon lights the floor
	if not b.find_children("MoonPatch*", "MeshInstance3D", true, false).is_empty():
		fails.append("a painted moon patch is back in the scene")
	var low := _low_windows(b, recs, fails)
	_block_windows(b, recs, fails)
	_tall_windows(recs, fails)
	if tested == 0:
		fails.append("no windows tested")
	if fails.is_empty():
		print("DEPOT6STEELWINDOWS OK (%d windows probed, %d low ones see-through)" % [tested, low])
		quit(0)
	else:
		print("DEPOT6STEELWINDOWS FAIL: ", "; ".join(fails.slice(0, 5)))
		quit(1)
