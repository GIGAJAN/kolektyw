# Brick rooms round the big halls of the repair works (paint shop, forge, staff room, annex), the foundry, the loco shed, the boiler house, the canteen, the foreman's office, the pump house and the compressor house: the same bare
# photo brick inside as on the outer walls. Which rooms and how worn: data/wall_photo.json "brickRooms". Their walls, heights and openings come from the
# plan. Like Depot6RoomSkin this only gives triangles another material and a row in the table of walls: shapes and colliders stay. A wall
# shared with a hall changes on this room's side only.
# Despite the name also the two plastered garages (company garage garaz, brick garages garMur) and the sand house (piaskownica): a building whose walls are "plaster" in the plan
# gets the photo plaster of its outside, coming off down to the brick.
class_name Depot6BrickRooms
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const OLD: Array[String] = ["js:js_brick_red", "js:js_silicate"]
const POST := 0.41  # m, one wall thickness: such a post is as deep as the wall
const OLD_PLASTER: Array[String] = ["js:js_plaster_wall", "js:js_plaster"]  # outer walls; inner walls of the brick garages

# Runs when the halls and their back rooms have taken their own sides of the walls (Depot6Strip.build).
static func dress(zone_of: Callable, partitions: Array) -> void:
	var rooms: Dictionary = GameData.load_data("wall_photo").get("brickRooms", {})
	var cfg := GameData.load_data("depot6/shells")
	for id: String in rooms:
		var zones: Array[Depot6Zone] = [zone_of.call(id)]
		for p: Dictionary in partitions:  # the annex's partitions are drawn with the hall's inside, not with its walls
			if p.get("host", "") == id and not zones.has(p["zone"]):
				zones.append(p["zone"])
		_room(zones, id, rooms[id], walls_of(id, cfg) + _partitions(id, cfg, partitions))
	var sheet := WallPhoto.sheet()  # one table for all of them, now that every wall has its row
	for id: String in rooms:
		if WallPhoto._materials.has(Depot6RoomSkin.BRICK + id):
			(WallPhoto._materials[Depot6RoomSkin.BRICK + id] as ShaderMaterial).set_shader_parameter("sheet", sheet)

# The built walls round a building, seen from inside: {wall, along_z, face (c of the inner side), way (+1 = that side looks towards +x or +z),
# lo, hi (c range of what belongs to this room), a0, a1, top, part (which row of parts it stands in)}.
static func walls_of(id: String, cfg: Dictionary) -> Array:
	var t := float(cfg["wallT"])
	var item: Dictionary = GameData.load_data("depot6/buildings")["ITEMS"].filter(func(b: Dictionary) -> bool: return b["id"] == id)[0]
	var out := []
	var rects := Depot6Walls.rects_of(item, cfg)
	var row_of := []  # part -> the first part of its row, side by side (x)
	for r: Dictionary in rects:
		var part := row_of.size()
		for i in row_of.size():
			var o: Dictionary = rects[i]
			if (absf(o["x1"] - r["x0"]) < 0.02 or absf(o["x0"] - r["x1"]) < 0.02) and minf(o["z1"], r["z1"]) > maxf(o["z0"], r["z0"]):
				part = row_of[i]
				break
		row_of.append(part)
		for s: Array in Depot6Walls.SIDES:
			var along_z: bool = s[1] == "z"
			var way := -1.0 if s[2] else 1.0
			var c := float(r[("x" if along_z else "z") + ("1" if s[2] else "0")])
			var span := Vector2(r["z0"], r["z1"]) if along_z else Vector2(r["x0"], r["x1"])
			for w: Dictionary in WallPhoto.walls:
				var a0 := maxf(w["a0"], span.x)
				var a1 := minf(w["a1"], span.y)
				if w["along_z"] != along_z or absf(float(w["c"]) - c) > 0.02 or a1 - a0 < 0.05 or (not w["between"] and w["id"] != id):
					continue
				var face := c + way * (t * 0.5 if w["between"] else t)
				var back := face - way * t
				out.append({"wall": w, "along_z": along_z, "face": face, "way": way, "lo": minf(face, back), "hi": maxf(face, back), "a0": a0, "a1": a1, "top": minf(r["h"], w["top"]), "part": part})
	if id == Depot6FoundryGlass.ID:  # its hall is open up to the roof (PR #1089): the brick runs on into both gables, soot as at the top of the wall
		var hall: Dictionary = cfg["foundry"]["hall"]
		for w: Dictionary in out:
			if not w["along_z"] and absf(float(w["top"]) - float(hall["eave"])) < 0.05:
				w["reach"] = float(hall["eave"]) + float(hall["rise"])
	return out + _garage_walls(id)

# The thin walls between the brick garages (Depot6Garages), one entry per side: each garage runs its stains on round its own corners.
static func _garage_walls(id: String) -> Array:
	var b: Dictionary = GameData.load_data("depot6/garages")["brick"]
	var out := []
	if b["id"] != id:
		return out
	var half := float(b["innerWallT"]) * 0.5
	for z: float in b["innerWallsZ"]:
		for way: float in [-1.0, 1.0]:
			out.append({"wall": {"id": id, "between": true, "color": "plaster", "gaps": []}, "along_z": false, "face": z + way * half, "way": way,
				"lo": z - half, "hi": z + half, "a0": float(b["innerWallX"][0]), "a1": float(b["innerWallX"][1]), "top": float(b["height"]), "part": 0})
	return out

# Partitions inside the building (canteen, annex): seen from both sides, so one entry takes both faces and the edges of its door and hatch.
static func _partitions(id: String, cfg: Dictionary, partitions: Array) -> Array:
	var item: Dictionary = GameData.load_data("depot6/buildings")["ITEMS"].filter(func(b: Dictionary) -> bool: return b["id"] == id)[0]
	var rects := Depot6Walls.rects_of(item, cfg)
	var out := []
	for p: Dictionary in partitions:
		var bb: AABB = p["aabb"]
		var c := bb.get_center()
		if not rects.any(func(r: Dictionary) -> bool: return c.x > r["x0"] and c.x < r["x1"] and c.z > r["z0"] - 0.01 and c.z < r["z1"] + 0.01):
			continue
		var along_z := bb.size.z > bb.size.x
		var gaps := (p["doors"] as Array).map(func(r: Rect2) -> Vector4:
			return Vector4(r.position.y if along_z else r.position.x, r.end.y if along_z else r.end.x, 0.0, float(p["doorTop"])))
		gaps.append_array((p["windows"] as Array).map(func(g: Array) -> Vector4: return Vector4(float(g[0]), float(g[1]), float(g[3]), float(g[2]))))
		out.append({"wall": {"id": id, "between": false, "color": p.get("color", rects[0]["color"]), "gaps": gaps}, "along_z": along_z, "face": bb.end.x if along_z else bb.end.z, "way": -1.0,
			"lo": bb.position.x if along_z else bb.position.z, "hi": bb.end.x if along_z else bb.end.z, "a0": bb.position.z if along_z else bb.position.x, "a1": bb.end.z if along_z else bb.end.x, "top": bb.end.y, "part": 0})
	return out

static func _room(zones: Array[Depot6Zone], id: String, wear: Dictionary, walls: Array) -> void:
	var f: Dictionary = GameData.load_data("depot6/shells")["facade"]
	var lintel := Vector2(float(f["lintelH"]), float(f["lintelExtra"]))
	var tidy := float((GameData.load_data("wall_photo")["tidy"] as Dictionary).get(id, 0.0))  # as clean as its outside
	# bricks are counted from the inner SW corner both ways, so they run on round the corners like outside; parts side by
	# side share the corner, an annex behind has its own
	var corners := {}
	for w: Dictionary in walls:
		if w["way"] > 0.0:
			var corner: Vector2 = corners.get(w["part"], Vector2(1e9, 1e9))
			corner[0 if w["along_z"] else 1] = minf(corner[0 if w["along_z"] else 1], w["face"])
			corners[w["part"]] = corner
	# a part open to its neighbour (the back of the foreman's office) has no S or W wall of its own: its corner is where the other walls begin,
	# or the bricks would count from a billion metres away and smear into stripes
	for w: Dictionary in walls:
		var corner: Vector2 = corners.get(w["part"], Vector2(1e9, 1e9))
		var k := 1 if w["along_z"] else 0
		if not walls.any(func(o: Dictionary) -> bool: return o["part"] == w["part"] and o["way"] > 0.0 and o["along_z"] != w["along_z"]):
			corner[k] = minf(corner[k], w["a0"])
			corners[w["part"]] = corner
	for w: Dictionary in walls:
		var corner: Vector2 = corners.get(w["part"], Vector2(1e9, 1e9))
		var counts_back: bool = w["along_z"] != (float(w["way"]) > 0.0)  # S and E walls
		var colour: String = w["wall"]["color"]
		w["row"] = WallPhoto.add_row(WallPhoto.KINDS.get(colour, WallPhoto.RED), w["along_z"], w["a0"], w["a1"], 0.0, w["top"],
			corner.x + corner.y if counts_back else -1000.0, w["wall"]["gaps"],
			Vector2.ZERO if colour == "plaster" else lintel, 0.0, tidy if colour == "plaster" else 0.0)
	var plaster: bool = walls[0]["wall"]["color"] == "plaster"
	var found := false
	for zone in zones:
		var v := PackedVector3Array()
		var n := PackedVector3Array()
		var uv2 := PackedVector2Array()
		for colour in OLD_PLASTER if plaster else OLD:
			var got := Depot6OldSkin._pull(zone, colour, func(c: Vector3, nn: Vector3) -> bool: return _row(walls, c, nn) >= 0)
			var gv: PackedVector3Array = got[0]
			for i in range(0, gv.size(), 3):
				var row := float(_row(walls, (gv[i] + gv[i + 1] + gv[i + 2]) / 3.0, got[1][i]))
				for k in 3:
					v.append(gv[i + k])
					n.append(got[1][i + k])
					uv2.append(Vector2(row, 0.0))
		if not v.is_empty():
			found = true
			Depot6RoomSkin.put(zone, id, wear, v, n, uv2)
	if not found:
		push_warning("depot6 brick rooms: no old wall found in %s" % id)

# Which wall of this room a face belongs to, -1 = none. The far side of a shared wall belongs to the neighbour; edges of openings and
# ends of wall pieces are taken with the wall. Where two walls meet, the one that runs along the face wins.
static func _row(walls: Array, c: Vector3, n: Vector3) -> int:
	var found := _row_at(walls, c, n, 0.01)
	return found if found >= 0 else _row_at(walls, c, n, POST)  # a post that fills a corner turning outwards stands past the end of its wall

static func _row_at(walls: Array, c: Vector3, n: Vector3, past: float) -> int:
	var found := -1
	for w: Dictionary in walls:
		var across := c.x if w["along_z"] else c.z
		var along := c.z if w["along_z"] else c.x
		if c.y > float(w.get("reach", w["top"])) + 0.01 or across < float(w["lo"]) - 0.01 or across > float(w["hi"]) + 0.01 or along < float(w["a0"]) - past or along > float(w["a1"]) + past:
			continue
		var looks := (n.x if w["along_z"] else n.z) * float(w["way"])
		if looks < -0.5 and w["wall"]["between"]:
			continue
		if absf(looks) > 0.5:
			return w["row"]
		found = w["row"]
	return found
