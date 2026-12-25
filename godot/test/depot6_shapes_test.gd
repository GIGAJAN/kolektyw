# Headless test of depot 6's real-shaped props (#801, scripts/depot6/depot6_shapes.gd), first set: the garage cars,
# and the machines and sheet stacks of the workshops hall (#609).
#   godot --headless --path godot -s res://test/depot6_shapes_test.gd
# Checks: the set loads; exactly 4 cars stand, all 3 variants among them; each lies inside its collider box (grown by 6 cm);
# at most 1700 triangles each; every surface has a picture with a nearest + mipmap filter; every triangle's winding agrees
# with its normal. All on the DRAWN geometry: each placement's slice of the merged mesh (#809), which must also equal the
# piece turned and moved on its own to within 1 mm. The merged triangles are the sum of the placements, no placement hides
# closer than it would alone, and 70 copies in one zone make far fewer than 70 meshes. Prints "DEPOT6SHAPES OK" (exit 0) or "DEPOT6SHAPES FAIL: <reason>" (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const PIECES := ["car_a", "car_b", "car_c"]
const MAX_TRIS := 1700
const SLACK := 0.06
const EXACT := 0.001  # metres between the merged vertex and the placement transformed alone
const MANY := 70

# The workshops hall (#609): piece, centre x, centre z, size in its own frame (width, height, depth), where its front looks, most triangles.
const LATHE := Vector3(3.0, 1.6, 1.2)
const PRESS := Vector3(1.6, 3.0, 1.8)
const STACK := Vector3(2.0, 0.6, 1.0)
const WORKSHOP := [
	["lathe", -66.0, 77.6, LATHE, Vector3.BACK, MAX_TRIS],
	["lathe_b", -70.4, 77.6, LATHE, Vector3.BACK, MAX_TRIS],
	["lathe_c", -74.8, 77.6, LATHE, Vector3.BACK, MAX_TRIS],
	["lathe_b", -64.2, 83.5, LATHE, Vector3.FORWARD, MAX_TRIS],
	["lathe_c", -68.6, 83.5, LATHE, Vector3.FORWARD, MAX_TRIS],
	["lathe", -73.0, 83.5, LATHE, Vector3.FORWARD, MAX_TRIS],
	["press", -57.6, 77.2, PRESS, Vector3.BACK, MAX_TRIS],
	["press_b", -53.2, 77.2, PRESS, Vector3.BACK, MAX_TRIS],
	["press_b", -61.6, 77.2, PRESS, Vector3.BACK, MAX_TRIS],
	["press_c", -52.4, 83.5, PRESS, Vector3.FORWARD, MAX_TRIS],
	["press_big", -57.1, 83.85, Vector3(3.6, 4.8, 2.5), Vector3.FORWARD, 2600],  # the hero piece of the hall
	["sheetstack", -55.4, 76.9, STACK, Vector3.RIGHT, 300],
	["sheetstack_b", -61.2, 83.5, STACK, Vector3.RIGHT, 300],
	["sheetstack", -48.6, 82.9, STACK, Vector3.BACK, 300],
	["drill_bench", -77.5, 83.5, Vector3(2.2, 1.9, 0.8), Vector3.FORWARD, MAX_TRIS],
	["wheel_lathe", -80.55, 76.8, Vector3(4.6, 2.6, 1.3), Vector3.BACK, 2600],  # stands in its pit
	["wheel_press", -84.7, 84.5, Vector3(4.6, 2.1, 1.3), Vector3.FORWARD, 2200],
	["wheelset_a", -81.1, 83.2, Vector3(2.2, 0.96, 0.96), Vector3.RIGHT, 700],
	["wheelset_b", -79.84, 83.35, Vector3(2.2, 0.96, 0.96), Vector3.RIGHT, 700],
]

var _fails: Array[String] = []

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	_run()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _run() -> void:
	var zone := Depot6Zone.new("probe", {}, 0.0)
	for p in PIECES:
		Depot6Shapes.place(zone, "cars", p, {"o": Vector2.ZERO, "uv": Vector2(1, 0), "vv": Vector2(0, 1), "fy": 0.0})
	_check(zone.shapes.size() >= 3, "the car set did not load")
	var builder: Node3D = (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(builder)
	await physics_frame
	await physics_frame
	_many()  # after a frame: global_transform needs the tree
	var boxes: Array = []  # the colliders of the car bays: 1.6 x 1.4 x 3.4, either way round
	for c in builder.garages["colliders"]:
		var s: Vector3 = (c as AABB).size
		if absf(s.y - 1.4) < 0.01 and absf(minf(s.x, s.z) - 1.6) < 0.01 and absf(maxf(s.x, s.z) - 3.4) < 0.01:
			boxes.append(c)
	var cars := {}  # car id -> [[zone, placement]], one entry per layer
	var seen := {}
	for z in builder.zones.values():
		_zone_mesh(z, builder.zone_nodes[(z as Depot6Zone).zone_name])
		for p in (z as Depot6Zone).shapes:
			if String(p["piece"]).begins_with("car_"):
				if not cars.has(p["id"]):
					cars[p["id"]] = []
				(cars[p["id"]] as Array).append([z, p])
				seen[p["piece"]] = true
	_check(cars.size() == 4 and boxes.size() == 4, "expected 4 cars and 4 car boxes, got %d and %d" % [cars.size(), boxes.size()])
	_check(seen.size() == PIECES.size(), "not every car variant is used: %s" % str(seen.keys()))
	var taken := {}
	for id in cars:
		var bb := AABB()
		var tris := 0
		for i in (cars[id] as Array).size():
			var zp: Array = cars[id][i]
			var got := _slice(builder.zone_nodes[(zp[0] as Depot6Zone).zone_name], zp[1], id)
			if got.is_empty():
				continue
			bb = got["box"] if i == 0 else bb.merge(got["box"])
			tris += int(got["tris"])
		var inside := -1
		for i in boxes.size():
			if (boxes[i] as AABB).grow(SLACK).encloses(bb):
				inside = i
		_check(inside >= 0 and not taken.has(inside), "%s is not inside its own collider box: %s" % [id, str(bb)])
		taken[inside] = true
		print("DEPOT6SHAPES %s: %d triangles" % [id, tris])
		_check(tris > 0 and tris <= MAX_TRIS, "%s: %d triangles" % [id, tris])
	_machines(builder)
	if _fails.is_empty():
		print("DEPOT6SHAPES OK")
		quit(0)
	else:
		print("DEPOT6SHAPES FAIL: " + "; ".join(_fails))
		quit(1)

# The machines and sheet stacks of the workshops hall (#609): each piece on its spot, inside its floor box; only flat litter lies outside, never in the
# aisle (z 79.6..81.6). A lathe's splash guard may stand higher than its box.
func _machines(builder: Node3D) -> void:
	var zone: Depot6Zone = builder.cells.zone_of("warsztaty")
	var node: Node3D = builder.cells.get_cell("hale")["interior"]
	var left := WORKSHOP.duplicate()
	for p in zone.shapes:
		if String(p["set"]) != "machines":
			continue
		var piece := String(p["piece"])
		var m: Dictionary = p["layer"]
		var place := Transform3D(Basis(Vector3.UP, p["yaw"]), p["pos"])
		var spot: Array = []
		for w: Array in left:
			var size: Vector3 = w[3]
			# The front middle of the box, and the way the operator looks away from it: a flipped piece fails here.
			var mid := place * Vector3(size.x / 2.0, 0.0, size.z / 2.0)
			if w[0] == piece and Vector2(mid.x - float(w[1]), mid.z - float(w[2])).length() < 0.01 and (place.basis * Vector3.BACK).dot(w[4]) > 0.999:
				spot = w
				break
		_check(not spot.is_empty(), "%s at %s: not on the list" % [piece, str(p["pos"])])
		if spot.is_empty():
			continue
		left.erase(spot)
		var tris := int(_slice(node, p, piece).get("tris", 0))
		print("DEPOT6SHAPES %s: %d triangles" % [piece, tris])
		_check(tris > 0 and tris <= int(spot[5]), "%s: %d triangles" % [piece, tris])
		var size: Vector3 = spot[3]
		var box := AABB(Vector3.ZERO, size).grow(0.005)
		var out := 0
		for v in m["pos"] as PackedVector3Array:
			var at := place * v
			var flat := v.y < 0.05 and box.grow(0.5 if piece in ["press_big", "drill_bench"] else 0.7).has_point(v) and (at.z < 79.6 or at.z > 81.6)
			out += 0 if box.has_point(v) or flat else 1
		_check(out == 0, "%s at %.1f: %d corners stick out of its floor box" % [piece, spot[1], out])
	_check(left.is_empty(), "missing in the workshops hall: %s" % str(left))

# The placement's triangles as they are drawn: its slice of the merged mesh, checked against the piece placed alone.
func _slice(node: Node3D, p: Dictionary, id: String) -> Dictionary:
	var mi := node.get_node_or_null(NodePath(String(p.get("node", "-")))) as MeshInstance3D
	if mi == null:
		_fails.append("%s: its merged mesh is missing" % id)
		return {}
	var mat := mi.mesh.surface_get_material(0) as BaseMaterial3D
	_check(mat != null and mat == p["layer"]["material"] and mat.albedo_texture != null and mat.texture_filter == BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS,
		"%s: no picture with a nearest + mipmap filter" % id)
	var a := mi.mesh.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var from_v := int(p["from_v"])
	var from_i := int(p["from_i"])
	var src: Dictionary = p["layer"]
	var pos: PackedVector3Array = src["pos"]
	var idx: PackedInt32Array = src["idx"]
	_check(int(p["verts"]) == pos.size() and int(p["corners"]) == idx.size(), "%s: its slice has the wrong size" % id)
	var alone := Transform3D(Basis(Vector3.UP, p["yaw"]), p["pos"])  # what the MeshInstance3D position + rotation.y gave
	var box := AABB(mi.global_transform * v[from_v], Vector3.ZERO)
	var off := 0.0
	var bent := 0
	for i in pos.size():
		var at := mi.global_transform * v[from_v + i]
		box = box.expand(at)
		off = maxf(off, at.distance_to(alone * pos[i]))
		if n[from_v + i].dot(alone.basis * (src["nrm"] as PackedVector3Array)[i]) < 0.999 or not uv[from_v + i].is_equal_approx((src["uv"] as PackedVector2Array)[i]):
			bent += 1
	_check(off <= EXACT, "%s: merged vertices are %.4f m from their place" % [id, off])
	_check(bent == 0, "%s: %d vertices with another normal or picture spot" % [id, bent])
	var wrong := 0
	var strayed := 0
	for i in range(from_i, from_i + idx.size(), 3):
		for k in 3:
			if ix[i + k] != idx[i - from_i + k] + from_v:
				strayed += 1
		var g := (v[ix[i + 1]] - v[ix[i]]).cross(v[ix[i + 2]] - v[ix[i]])
		if g.dot(n[ix[i]] + n[ix[i + 1]] + n[ix[i + 2]]) > 1e-7:  # Godot: clockwise is the front, so g points away from the normal
			wrong += 1
	_check(strayed == 0, "%s: %d corners point at the wrong vertex" % [id, strayed])
	_check(wrong == 0, "%s: %d triangles wound against their normal" % [id, wrong])
	return {"box": box, "tris": idx.size() / 3}

# The drawn triangles of a zone's merged props are exactly its placements', and none hides closer than it did alone.
func _zone_mesh(z: Depot6Zone, node: Node3D) -> void:
	var placed := 0
	for p in z.shapes:
		placed += (p["layer"]["idx"] as PackedInt32Array).size() / 3
	var drawn := 0
	for c in node.find_children("shapes_*", "MeshInstance3D", false, false):
		var mi := c as MeshInstance3D
		drawn += (mi.mesh as ArrayMesh).surface_get_array_index_len(0) / 3
		for p in z.shapes:
			if p.get("node", "") != String(mi.name) or mi.visibility_range_end <= 0.0:
				continue
			# seen from anywhere within its own old distance (range + radius) the merged mesh must still be on
			var own := float(z.cfg["streaming"]["zoneRange"].get(z.zone_name, z.cfg["streaming"]["range"])) + float(p["layer"]["radius"])
			_check(mi.visibility_range_end + 0.001 >= own + mi.position.distance_to(p["pos"]), "%s hides sooner than it did alone" % p["id"])
	_check(drawn == placed, "%s: %d triangles drawn, %d placed" % [z.zone_name, drawn, placed])

# Many copies in one zone, mixed yaws, over about 60 x 40 m: few meshes, every one of them exact.
func _many() -> void:
	var shells := GameData.load_data("depot6/shells")
	var zone := Depot6Zone.new("probe_many", shells, 40.0)
	for i in MANY:
		var yaw := i * 0.7
		Depot6Shapes.place(zone, "cars", PIECES[i % 3], {"o": Vector2((i % 10) * 6.0, (i / 10) * 6.0), "uv": Vector2(cos(yaw), -sin(yaw)), "vv": Vector2(sin(yaw), cos(yaw)), "fy": 0.1})
	var holder := Node3D.new()
	root.add_child(holder)
	var node := zone.finish(holder, float(shells["streaming"]["range"]), 5.0)
	_check(zone.meshes > 0 and zone.meshes <= MANY / 3, "%d copies made %d meshes" % [MANY, zone.meshes])
	for p in zone.shapes:
		_slice(node, p, "copy " + String(p["id"]))
	_zone_mesh(zone, node)
	print("DEPOT6SHAPES %d copies: %d meshes, %d triangles" % [MANY, zone.meshes, zone.tris])
	holder.free()
