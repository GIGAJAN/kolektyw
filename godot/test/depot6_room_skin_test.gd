# The inside of the buildings listed in data/wall_photo.json "insides" (#811, first the material store) wears photo surfaces: on the faces
# that look into a room no old brick, plaster, lamperia or walkway steel is left, and the new look covers the walls the plan says are there.
# The brick rooms round the halls ("brickRooms": paint shop, forge, staff room, annex) and the foundry, loco shed, boiler house, canteen, foreman's office, pump house and compressor house the same, for their brick only;
# the two plastered garages (garaz, garMur) and the sand house (piaskownica) are in the same list, with photo plaster;
# the extra darkness of the two smoky ones ("deep_soot", "coal_m") must not reach any other wall.
#   godot --headless --path godot -s res://test/depot6_room_skin_test.gd      prints "DEPOT6_ROOM_SKIN OK"
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const OLD := ["js_silicate", "js_brick_red", "js_brick_dark", "js_plaster", "js_plaster_wall", "js_concrete_wall", "grating_deck", "grating_deck_light", "grating_deck_heavy"]
const OLD_COLOURS := ["LAMPERIA_GREEN", "LAMPERIA_LINE"]  # flat palette colours of the old paint
const BRICK_ROOMS := ["lakiernia", "kuznia", "socjal", "przybudowka", "odlewnia", "lokomotywownia", "kotlownia", "stolowka", "garaz", "garMur", "kantor", "pompownia", "sprez", "piaskownica", "wezel"]
const SMOKY := {"deep_soot": ["odlewnia", "kotlownia"], "coal_m": ["kotlownia", "garaz", "sprez", "piaskownica"]}  # uniform -> the only rooms that name it
const SHARE := 0.95  # of the wall and floor area the plan promises

var _fails := 0
var _old := {}  # material -> true

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	_run()

func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL: " + what)

func _run() -> void:
	var map := (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(map)
	await physics_frame
	await physics_frame
	for n: String in OLD_COLOURS:
		_old[Depot6Merge.material(n)] = true
	var insides: Dictionary = GameData.load_data("wall_photo").get("insides", {})
	_check(insides.has("magMat"), "the material store is not on the list")
	for id: String in insides if not insides.is_empty() else {"magMat": {}}:
		_building(map, id)
	for id: String in BRICK_ROOMS:
		_brick_room(map, id)
	for r: PackedVector4Array in WallPhoto._rows:  # a wall that counts its bricks from too far away smears into stripes (-1000 = counts from the depot's own corner)
		_check(absf(r[1].x) <= 1000.0, "the wall %v counts its bricks from %.0f m away" % [r[0], r[1].x])
	_smoke(map)
	map.queue_free()
	await process_frame
	print("DEPOT6_ROOM_SKIN OK" if _fails == 0 else "DEPOT6_ROOM_SKIN FAIL: %d" % _fails)
	quit(0 if _fails == 0 else 1)

func _building(map: Node, id: String) -> void:
	# The rooms and what their walls must measure come from the building plan and the partitions, not from the skin's own numbers.
	var shells := GameData.load_data("depot6/shells")
	var strip := GameData.load_data("depot6/strip")
	var t := float(shells["wallT"])
	var parts: Array = GameData.load_data("depot6/buildings")["ITEMS"].filter(func(b: Dictionary) -> bool: return b["id"] == id)[0]["parts"]
	var rooms: Array[AABB] = []
	for i in parts.size():
		var p: Dictionary = parts[i]
		var h := float((shells["partHeight"].get(id, {}) as Dictionary).get(str(i), shells["height"][id]))
		rooms.append(AABB(Vector3(float(p["x0"]) + t, 0.0, float(p["z0"]) + t), Vector3(float(p["x1"]) - float(p["x0"]) - 2.0 * t, h, float(p["z1"]) - float(p["z0"]) - 2.0 * t)))
	for w: Dictionary in strip["walls"]:  # a partition where two parts of the building meet: both rooms reach it
		if w["place"] == id:
			_check(rooms.size() == 2 and w["axis"] == "x", "%s: this test knows two rooms in a row with one partition between them" % id)
			rooms[0].size.z = float(w["c"][0]) - rooms[0].position.z
			var end := rooms[1].end.z
			rooms[1].position.z = float(w["c"][1])
			rooms[1].size.z = end - rooms[1].position.z
	var want_wall := 0.0
	var want_floor := 0.0
	for r in rooms:
		want_wall += 2.0 * (r.size.x + r.size.z) * r.size.y
		want_floor += r.size.x * r.size.z
	for d: Dictionary in map.get("info")["doors"]:  # outer doors
		var at := Vector3(float(d["c"]), 1.0, (float(d["a"]) + float(d["b"])) * 0.5) if d["axis"] == "z" else Vector3((float(d["a"]) + float(d["b"])) * 0.5, 1.0, float(d["c"]))
		if rooms.any(func(r: AABB) -> bool: return r.grow(t + 0.05).has_point(at)):
			want_wall -= (float(d["b"]) - float(d["a"])) * float(d["top"])
	var spare := want_wall * 0.05  # what may be too much, in m2: the hidden back faces of the gable over the partition (some 10 m2 in magMat) stay the same however big the windows are
	for r: Dictionary in Depot6Facade.records:  # real windows are holes in the wall (the big glass-block ones of magMat are over a third of it)
		if r["id"] == id:
			for w: Dictionary in Depot6Facade.holes_of(r["windows"]):
				want_wall -= (float(w["a1"]) - float(w["a0"])) * (float(w["y1"]) - float(w["y0"]))
	for w: Dictionary in strip["walls"]:
		if w["place"] == id:
			for g: Array in w.get("doors", []):  # seen from both rooms
				want_wall -= 2.0 * (float(g[1]) - float(g[0])) * float(strip["doorTop"])
			for g: Array in w.get("windows", []):
				want_wall -= 2.0 * (float(g[1]) - float(g[0])) * (float(g[2]) - float(g[3]))
	for w: Dictionary in WallPhoto.walls:  # the post in an inner corner (#938): its two back sides lie against the walls, but count here
		if w["id"] == id and (w.get("inner0", false) or w.get("inner1", false)):
			want_wall += t * float(w["h"])
	var got := {"wall": 0.0, "floor": 0.0, "steel": 0.0, "old": 0.0}
	var olds := {}
	for m: MeshInstance3D in map.find_children("*", "MeshInstance3D", true, false):
		if m.mesh == null or not rooms.any(func(r: AABB) -> bool: return r.grow(t).intersects(m.global_transform * m.get_aabb())):
			continue
		for s in m.mesh.get_surface_count():
			var mat := m.get_active_material(s)
			var a := m.mesh.surface_get_arrays(s)
			if mat == null or a[Mesh.ARRAY_INDEX] != null or a[Mesh.ARRAY_NORMAL] == null:  # an old model or a prop, not a box of the builder
				continue
			var name := mat.resource_path.get_file().get_basename()
			var is_old := name in OLD or _old.has(mat)
			var kind := "steel" if mat is ShaderMaterial and (mat as ShaderMaterial).shader == Depot6GalleryPhoto.SHADER else ""
			if mat == WallPhoto._materials.get(WallPhoto.PREFIX + "inside_" + id) or name == "in_%s_wall" % id:
				kind = "wall"
			elif name == "in_%s_floor" % id:
				kind = "floor"
			if kind == "" and not is_old:
				continue
			if kind != "" and mat is ShaderMaterial:
				for u in (mat as ShaderMaterial).shader.get_shader_uniform_list():
					var v: Variant = (mat as ShaderMaterial).get_shader_parameter(u["name"])
					_check(not (v is Array and (v as Array).has(null)), "%s lacks a picture in %s" % [name, u["name"]])
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var nn: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
			for i in range(0, v.size(), 3):
				var p := [m.global_position + v[i], m.global_position + v[i + 1], m.global_position + v[i + 2]]
				for r in rooms:
					var m2 := _seen(p, nn[i], r)
					if m2 < 0.0005:
						continue
					if is_old:
						got["old"] += m2
						olds[name if name != "" else "old paint"] = float(olds.get(name if name != "" else "old paint", 0.0)) + m2
					elif kind != "wall" or not _covered(p, nn[i], name):
						got[kind] += m2
	print("%s: walls %.1f of %.1f m2, floor %.1f of %.1f m2, steel %.1f m2, old %.2f m2 %s" % [id, got["wall"], want_wall, got["floor"], want_floor, got["steel"], got["old"], olds])
	_check(got["old"] < 0.01, "%s: %.1f m2 of old surfaces look into its rooms" % [id, got["old"]])
	_check(got["wall"] > want_wall * SHARE and got["wall"] < want_wall + spare, "%s: %.1f m2 of photo walls, want %.1f" % [id, got["wall"], want_wall])
	_check(got["floor"] > want_floor * SHARE, "%s: %.1f m2 of photo floor, want %.1f" % [id, got["floor"], want_floor])
	var lv := GameData.load_data("depot6/levels")
	for e: Dictionary in lv.values().filter(func(l: Variant) -> bool: return l is Array).reduce(func(all: Array, l: Array) -> Array: return all + l, []).filter(func(e: Variant) -> bool: return e is Dictionary and e.has("rect")):
		var c := Vector3((float(e["rect"]["x0"]) + float(e["rect"]["x1"])) * 0.5, 1.0, (float(e["rect"]["z0"]) + float(e["rect"]["z1"])) * 0.5)
		if rooms.any(func(r: AABB) -> bool: return r.has_point(c)):
			_check(e.get("look", "") == "photo" and got["steel"] > 0.0, "%s: walkway or stair %s has no photo steel" % [id, e["id"]])

# A room of bare photo brick: its walls as the plan gives them, less doors and glazed windows.
func _brick_room(map: Node, id: String) -> void:
	var shells := GameData.load_data("depot6/shells")
	var parts := Depot6Walls.rects_of(GameData.load_data("depot6/buildings")["ITEMS"].filter(func(b: Dictionary) -> bool: return b["id"] == id)[0], shells)
	var rooms: Array[AABB] = []
	for p: Dictionary in parts:
		rooms.append(AABB(Vector3(p["x0"], 0.0, p["z0"]), Vector3(p["x1"] - p["x0"], p["h"], p["z1"] - p["z0"])))
	var want := 0.0
	for r in rooms:
		want += 2.0 * (r.size.x + r.size.z) * r.size.y
		for o in rooms:  # parts of one building are open to each other up to the lower roof
			var open := minf(o.size.y, r.size.y)
			if o != r and (absf(o.end.x - r.position.x) < 0.01 or absf(r.end.x - o.position.x) < 0.01):
				want -= maxf(minf(o.end.z, r.end.z) - maxf(o.position.z, r.position.z), 0.0) * open
			elif o != r and (absf(o.end.z - r.position.z) < 0.01 or absf(r.end.z - o.position.z) < 0.01):
				want -= maxf(minf(o.end.x, r.end.x) - maxf(o.position.x, r.position.x), 0.0) * open
		for d: Dictionary in map.get("info")["doors"]:
			var at := Vector3(d["x"], 1.0, d["z"])
			if r.grow(0.05).has_point(at) and not r.grow(-0.05).has_point(at):
				want -= (float(d["b"]) - float(d["a"])) * float(d["top"])
	for w: Dictionary in WallPhoto.walls:
		if w["id"] == id and not w["between"]:
			for g: Vector4 in w["gaps"]:
				if g.z > 0.3:
					want -= (g.y - g.x) * (g.w - g.z)
	for w: Dictionary in GameData.load_data("depot6/strip")["walls"]:  # partitions: brick on both sides, they cut a part into two rooms
		if w["place"] != id:
			continue
		_check(w["axis"] == "x", "%s: this test knows only partitions along x" % id)
		var m2 := (float(w["a"][1]) - float(w["a"][0])) * float(w["h"])
		for g: Array in w.get("doors", []):
			m2 -= (float(g[1]) - float(g[0])) * float(GameData.load_data("depot6/strip")["doorTop"])
		for g: Array in w.get("windows", []):
			m2 -= (float(g[1]) - float(g[0])) * (float(g[2]) - float(g[3]))
		want += 2.0 * m2
		var cut: Array[AABB] = []
		for r in rooms:
			for span: Vector2 in [Vector2(r.position.z, minf(r.end.z, w["c"][0])), Vector2(maxf(r.position.z, w["c"][1]), r.end.z)]:
				if span.y - span.x > 0.2:
					cut.append(AABB(Vector3(r.position.x, 0.0, span.x), Vector3(r.size.x, r.size.y, span.y - span.x)))
		rooms = cut
	if id == "przybudowka":
		for p: Dictionary in map.get("annex")["partitions"]:
			var gap: Rect2 = p["doors"][0]
			want += 2.0 * (p["aabb"].size.z * p["aabb"].size.y - gap.size.y * float(p["doorTop"]))
			var cut: Array[AABB] = []
			for r in rooms:  # it makes two rooms of one
				for span: Vector2 in [Vector2(r.position.x, minf(r.end.x, gap.position.x)), Vector2(maxf(r.position.x, gap.end.x), r.end.x)]:
					if span.y - span.x > 0.2:
						cut.append(AABB(Vector3(span.x, 0.0, r.position.z), Vector3(span.y - span.x, r.size.y, r.size.z)))
			rooms = cut
	var posts := 0.0  # a post in an inner corner has four sides, two of them buried in the walls (Depot6Skins.plugs)
	for w: Dictionary in WallPhoto.walls:
		for e: String in ["inner0", "inner1"]:
			if w["id"] == id and w.get(e, false):
				posts += 4.0 * 0.4 * float(w["top"]) * 0.5  # both walls of the corner know it
	var inner: Dictionary = GameData.load_data("depot6/garages")["brick"]
	if inner["id"] == id:  # thin plastered walls make three garages of it, each with its own walls
		var half := float(inner["innerWallT"]) * 0.5
		for z: float in inner["innerWallsZ"]:
			var last: AABB = rooms.pop_back()
			rooms.append(AABB(last.position, Vector3(last.size.x, last.size.y, z - half - last.position.z)))
			rooms.append(AABB(Vector3(last.position.x, 0.0, z + half), Vector3(last.size.x, last.size.y, last.end.z - z - half)))
			want += 2.0 * (float(inner["innerWallX"][1]) - float(inner["innerWallX"][0])) * float(inner["height"]) - 4.0 * half * last.size.y
	var olds := ["js_brick_red", "js_brick_dark", "js_silicate", "js_plaster_wall"] + (["js_plaster"] if inner["id"] == id else [])  # what the thin walls wore
	var got := 0.0
	var old := 0.0
	var mine: Material = WallPhoto._materials.get(WallPhoto.PREFIX + "inside_" + id)
	_check(mine != null, "%s: no photo wall was laid" % id)
	for m: MeshInstance3D in map.find_children("*", "MeshInstance3D", true, false):
		if m.mesh == null or not rooms.any(func(r: AABB) -> bool: return r.intersects(m.global_transform * m.get_aabb())):
			continue
		for s in m.mesh.get_surface_count():
			var mat := m.get_active_material(s)
			var is_old := mat != null and mat.resource_path.get_file().get_basename() in olds
			if not is_old and (mine == null or mat != mine):
				continue
			var a := m.mesh.surface_get_arrays(s)
			if a[Mesh.ARRAY_INDEX] != null:
				continue
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
			for i in range(0, v.size(), 3):
				if absf(n[i].y) > 0.5:
					continue
				var p := [m.global_position + v[i], m.global_position + v[i + 1], m.global_position + v[i + 2]]
				for r in rooms:
					var c: Vector3 = (p[0] + p[1] + p[2]) / 3.0
					if n[i].dot(r.get_center() - c) < 0.5:  # backs and edges, inside the walls
						continue
					if is_old:
						old += _seen(p, n[i], r)
					else:
						got += _seen(p, n[i], r)
	print("%s: brick %.1f of %.1f m2, old %.2f m2" % [id, got, want, old])
	_check(old < 0.1, "%s: %.1f m2 of old brick look into it" % [id, old])
	_check(got > want * SHARE and got < want * 1.05 + posts, "%s: %.1f m2 of photo brick, want %.1f" % [id, got, want])

# The extra soot is off in the shader itself and on every wall in the depot whose room does not name it.
func _smoke(map: Node) -> void:
	var mine := {}
	for id in BRICK_ROOMS:
		mine[WallPhoto._materials.get(WallPhoto.PREFIX + "inside_" + id)] = id
	var seen := {}
	for m: MeshInstance3D in map.find_children("*", "MeshInstance3D", true, false):
		for s in (m.mesh.get_surface_count() if m.mesh != null else 0):
			var mat := m.get_active_material(s) as ShaderMaterial
			if mat == null or seen.has(mat) or not mat.shader.get_shader_uniform_list().any(func(u: Dictionary) -> bool: return u["name"] == "soot_share"):
				continue
			seen[mat] = true
			for k: String in SMOKY:
				var v: Variant = mat.get_shader_parameter(k)
				if v == null:
					v = RenderingServer.shader_get_parameter_default(mat.shader.get_rid(), k)
				var on: float = 0.0 if v == null else (v if v is float else (v.a if v is Color else v.w))
				_check((on > 0.0) == (mine.get(mat, "") in SMOKY[k]), "%s is %.2f on %s" % [k, on, mine.get(mat, "a wall that does not name it")])
	_check(seen.size() > 10, "only %d photo brick materials found" % seen.size())
	print("extra soot checked on %d brick materials" % seen.size())

# Brick right behind the plaster of the end room: nobody sees it, so it must not count twice.
func _covered(p: Array, n: Vector3, name: String) -> bool:
	var c: Vector3 = (p[0] + p[1] + p[2]) / 3.0
	return name == "" and GameData.load_data("depot6/strip")["faces"].any(func(f: Dictionary) -> bool:
		var x: bool = f["axis"] == "z"
		return absf((c.x if x else c.z) - float(f["c"])) < 0.005 and (n.x if x else n.z) * float(f["side"]) > 0.9 and (c.z if x else c.x) > float(f["a"][0]) and (c.z if x else c.x) < float(f["a"][1])) \
		or name == "" and GameData.load_data("depot6/strip")["walls"].any(func(w: Dictionary) -> bool:
			return w["axis"] == "x" and w["hi"] != "none" and n.z > 0.9 and absf(c.z - float(w["c"][1])) < 0.005)

# m2 of a triangle that a room sees: on its walls, floor or inside it, looking inwards.
func _seen(p: Array, n: Vector3, r: AABB) -> float:
	var axis := n.abs().max_axis_index()
	if n.abs()[axis] < 0.9:
		return 0.0
	var front: float = p[0][axis] + n[axis] * 0.03  # a step in front of the face must be room, or it is buried
	if front < r.position[axis] or front > r.end[axis]:
		return 0.0
	var u := (axis + 1) % 3
	var v := (axis + 2) % 3
	var tri := PackedVector2Array(p.map(func(q: Vector3) -> Vector2: return Vector2(q[u], q[v])))
	var lo := Vector2(r.position[u], r.position[v])
	var hi := Vector2(r.end[u], r.end[v])
	var sum := 0.0
	for part in Geometry2D.intersect_polygons(tri, PackedVector2Array([lo, Vector2(hi.x, lo.y), hi, Vector2(lo.x, hi.y)])):
		var one := 0.0
		for k in part.size():
			one += part[k].cross(part[(k + 1) % part.size()]) * 0.5
		sum += absf(one)
	return sum
