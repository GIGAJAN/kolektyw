# The INSIDE of small depot 6 buildings from photos (#811, first the material store magMat): the same grey brick as outside, but sooty and
# damp like the big halls; a plastered room at the end; a cast concrete floor. The rooms are the list "insides" of data/wall_photo.json.
# Like the hall skins it only gives triangles another material, so shapes and colliders stay; the one thing added is the flat floor.
# Bricks: WallPhoto's shared shader and table of walls, with wear numbers per building. Plaster and floor: the halls' shaders (#698).
# Bricks and floor are CALM (shaders/calm.gdshaderinc, the calm_ numbers): one muted tone, quiet dirt, one clear trace of wear per surface.
class_name Depot6RoomSkin
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const BRICK := WallPhoto.PREFIX + "inside_"  # + building id
const BARE := ["wall_grey_clean", "wall_grey_soot1", "wall_grey_soot3", "wall_grey_damp1"]  # what shows where plaster fell

static func list() -> Dictionary:
	return GameData.load_data("wall_photo")["insides"]

# Runs last, when the building's walls, partitions and paint are all in its zone (Depot6Strip.build).
static func dress(zone_of: Callable, partitions: Array) -> void:
	for id: String in list():
		var zone: Depot6Zone = zone_of.call(id)
		var d: Dictionary = list()[id]
		_brick(zone, id, d, partitions)
		_plaster(zone, id, d)
		_floor(zone, id, d)

# Rect2 in plan from [x0, x1, z0, z1], as in strip.json.
static func rect(r: Array) -> Rect2:
	return Rect2(float(r[0]), float(r[2]), float(r[1]) - float(r[0]), float(r[3]) - float(r[2]))

static func _within(rects: Array, c: Vector3) -> bool:
	return rects.any(func(r: Array) -> bool: return rect(r).grow(0.001).has_point(Vector2(c.x, c.z)))

# --- bricks ---------------------------------------------------------------------------------------------------------------

static func _brick(zone: Depot6Zone, id: String, d: Dictionary, partitions: Array) -> void:
	var walls := _walls(id, d, partitions)
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv2 := PackedVector2Array()
	for w: Dictionary in walls:  # the edges of an outer door: the room's half, up to the door leaf, is seen from the room
		if w.has("mid"):
			Depot6HallSkin._cut(zone, [WallPhoto.SHARED], w["mid"], func(c: Vector3, nn: Vector3) -> bool: return _edge(w, c, nn), 0 if w["along_z"] else 2)
	for colour: String in d["brickFrom"] + [WallPhoto.SHARED]:
		var got := Depot6OldSkin._pull(zone, colour, func(c: Vector3, nn: Vector3) -> bool:
			if colour == WallPhoto.SHARED:
				return walls.any(func(w: Dictionary) -> bool: return w.has("mid") and _edge(w, c, nn) and ((c.x if w["along_z"] else c.z) - w["mid"]) * w["inward"] > 0.0)
			return _within(d["parts"], c) and _row(walls, c, nn) >= 0)
		var gv: PackedVector3Array = got[0]
		var gn: PackedVector3Array = got[1]
		for i in range(0, gv.size(), 3):
			var row := float(_row(walls, (gv[i] + gv[i + 1] + gv[i + 2]) / 3.0, gn[i]))
			for k in 3:
				v.append(gv[i + k])
				n.append(gn[i + k])
				uv2.append(Vector2(row, 0.0))
	if v.is_empty():
		return
	var lo := v[0]
	var hi := v[0]
	for p in v:
		lo = lo.min(p)
		hi = hi.max(p)
	zone.merge._b[BRICK + id] = {"colour": BRICK + id, "v": v, "n": n, "uv2": uv2, "lo": lo, "hi": hi}
	var m := WallPhoto.shared(preload("res://shaders/wall_shared_photo.gdshader"), "grey")
	for k: String in d["brick"]:
		m.set_shader_parameter(k, float(d["brick"][k]))
	m.set_shader_parameter("sheet", WallPhoto.sheet())
	WallPhoto._materials[BRICK + id] = m

# The building's walls seen from inside, one row each in the table of the shared brick shader: {box (plan), y0, y1, along_z, row}.
static func _walls(id: String, d: Dictionary, partitions: Array) -> Array:
	var shells := GameData.load_data("depot6/shells")
	var f: Dictionary = shells["facade"]
	var lintel := Vector2(float(f["lintelH"]), float(f["lintelExtra"]))
	var turn := float(d["turn"])
	var out := []
	for w: Dictionary in WallPhoto.walls:
		if w["id"] != id or w["side"] == "":
			continue
		var along_z: bool = w["side"] in ["W", "E"]
		var a0 := float(w["a0"])
		var a1 := float(w["a1"])
		var face := float(w["face"])
		var back := face + (0.42 if w["side"] in ["W", "S"] else -0.42)
		var box := Rect2(minf(face, back), a0, 0.42, a1 - a0) if along_z else Rect2(a0, minf(face, back), a1 - a0, 0.42)
		# only real openings: the outer windows are stickers, there is plain wall behind them. S and E walls count backwards, so the bond runs round the corners
		var inward := 1.0 if w["side"] in ["W", "S"] else -1.0
		out.append({"box": box.grow(0.01), "y0": w["from"], "y1": w["h"], "along_z": along_z, "inward": inward, "mid": face + inward * float(shells["wallT"]) * 0.5, "doors": (w["holes"] as Array).slice(0, w["cut"]),
			"row": WallPhoto.add_row(WallPhoto.GREY, along_z, a0, a1, 0.0, w["h"], turn if w["side"] in ["S", "E"] else -1000.0, (w["holes"] as Array).slice(0, w["cut"]), lintel)})
	for p: Dictionary in partitions:
		var bb: AABB = p["aabb"]
		var box := Rect2(bb.position.x, bb.position.z, bb.size.x, bb.size.z)
		if not _within(d["parts"], bb.get_center()):
			continue
		var along_z := bb.size.z > bb.size.x
		var holes := (p["doors"] as Array).map(func(r: Rect2) -> Vector4:
			return Vector4(r.position.y if along_z else r.position.x, r.end.y if along_z else r.end.x, 0.0, float(p["doorTop"])))
		holes.append_array((p["windows"] as Array).map(func(g: Array) -> Vector4: return Vector4(float(g[0]), float(g[1]), float(g[3]), float(g[2]))))
		var a := Vector2(box.position.y, box.end.y) if along_z else Vector2(box.position.x, box.end.x)
		out.append({"box": box.grow(0.01), "y0": 0.0, "y1": bb.end.y, "along_z": along_z,
			"row": WallPhoto.add_row(WallPhoto.GREY, along_z, a.x, a.y, 0.0, float(d["partitionTop"]), -1000.0, holes, lintel)})
	return out

# Is this face the edge of an opening in that wall (its sides or its top)?
static func _edge(w: Dictionary, c: Vector3, n: Vector3) -> bool:
	if absf(n.x if w["along_z"] else n.z) > 0.5 or not (w["box"] as Rect2).has_point(Vector2(c.x, c.z)):
		return false
	var a := c.z if w["along_z"] else c.x
	return (w["doors"] as Array).any(func(h: Vector4) -> bool: return a > h.x - 0.01 and a < h.y + 0.01 and c.y > h.z - 0.01 and c.y < h.w + 0.01)

# Which wall a face belongs to; where two walls meet, the one that runs along the face. -1 = none.
static func _row(walls: Array, c: Vector3, n: Vector3) -> int:
	var found := -1
	for w: Dictionary in walls:
		if c.y > float(w["y0"]) - 0.01 and c.y < float(w["y1"]) + 0.01 and (w["box"] as Rect2).has_point(Vector2(c.x, c.z)):
			found = w["row"]
			if absf(n.x if w["along_z"] else n.z) > 0.5:
				return found
	return found

# --- the plastered room and the floor -------------------------------------------------------------------------------------------

# The numbers of a hall surface (hall_photo.json), overruled by the room's own, in the shape Depot6HallSkin._dress wants.
static func _look(id: String, d: Dictionary, what: String) -> Dictionary:
	return {"id": "in_" + id, what: (GameData.load_data("hall_photo")[what] as Dictionary).merged(d[what], true)}

static func _plaster(zone: Depot6Zone, id: String, d: Dictionary) -> void:
	var look := _look(id, d, "wall")
	look["from"] = {"wall": d["plasterFrom"]}
	var r := rect(d["plasterRoom"])
	# rooms = 1: opposite walls read other pieces of the wear, or they would show the same stains
	Depot6HallSkin._dress("wall", look, {"brick": true, "under": BARE.map(func(n: String) -> Texture2D: return load(WallPhoto.TEX + n + ".png")),
		"rooms": 1, "room_x": _eight(PackedVector2Array([Vector2(r.position.x, r.end.x)])), "room_wear": _eight(PackedVector4Array([Vector4.ZERO]))})
	Depot6HallSkin._move(zone, look, "wall", func(c: Vector3, n: Vector3) -> bool: return absf(n.y) < 0.5 and r.has_point(Vector2(c.x, c.z)))

static func _eight(a: Variant) -> Variant:
	a.resize(8)  # the shader's arrays are that long
	return a

static func _floor(zone: Depot6Zone, id: String, d: Dictionary) -> void:
	var look := _look(id, d, "floor")
	var whole := rect(d["parts"][0])
	for p: Array in d["parts"]:
		whole = whole.merge(rect(p))
	Depot6HallSkin._dress("floor", look, {"hall": Vector4(whole.position.x, whole.position.y, whole.end.x, whole.end.y), "tracks": 0})
	for colour: String in d["floorFrom"]:  # the old lino goes: it lies under the yard's ground (0.05), nobody ever saw it
		Depot6OldSkin._pull(zone, colour, func(c: Vector3, n: Vector3) -> bool: return n.y > 0.9 and c.y < 0.05 and _within(d["parts"], c))
	var y := float(d["slabTop"])  # a skin on the ground, no collider, like every floor of the depot
	for p: Array in d["slabs"]:
		var r := rect(p)
		var a := Vector3(r.position.x, y, r.position.y)
		var b := Vector3(r.end.x, y, r.end.y)
		zone.tri(a, Vector3(b.x, y, a.z), b, Vector3.UP, "layer:in_%s_floor" % id)
		zone.tri(a, b, Vector3(a.x, y, b.z), Vector3.UP, "layer:in_%s_floor" % id)
