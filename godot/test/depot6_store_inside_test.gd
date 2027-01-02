# The furnished rooms of the warehouse sklad2 (#1278), first the pattern shop on its top floor.
#   godot --headless --path godot -s res://test/depot6_store_inside_test.gd
# Checks by the baked meshes, not only by the data: every piece is placed and stands inside its room, from its floor up; every solid is inside
# the room and on its floor and covers its piece; the keepFree ways have no collider, in the data and in the built zone; round every loot spot of
# that floor (loot_roll.json, loot.json) 0.6 m stay free; no gap of 0.6-0.8 m between two things (the player is 0.7 wide); the painted walls
# leave the window openings open; the ceiling covers the room but the lift shaft; no moon patch lights anybody in there. Prints "DEPOT6 STORE INSIDE OK" (exit 0) or "DEPOT6 STORE INSIDE FAIL: <reason>" (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const REACH := 0.6     # m free round a loot spot
const SLACK := 0.12    # m a sleeve, a flange or a vise handle may reach out of its box
const Depot6MoonPatches := preload("res://scripts/depot6/depot6_moon_patches.gd")
const WALLS := "pattern_shop_walls"
const CEILING := "pattern_shop_ceiling"
var _fails: Array[String] = []

func _initialize() -> void:
	_run()

func _run() -> void:
	await process_frame  # nodes have no place in the world before the first frame
	var cfg := GameData.load_data("depot6/shells")
	var zones := {}
	var got := Depot6StoreInside.build(func(id: String) -> Depot6Zone:
		if not zones.has(id):
			zones[id] = Depot6Zone.new(id, cfg, 0.0)
		return zones[id])
	var wanted := 0
	for room: Dictionary in Depot6StoreInside.rooms():
		wanted += (room["items"] as Array).size()
		_room(room)
		_gaps(room)
	_check(wanted > 0 and (got["pieces"] as Array).size() == wanted, "%d pieces placed, %d wanted" % [(got["pieces"] as Array).size(), wanted])
	var built := 0
	for id: String in zones:
		_check((zones[id] as Depot6Zone).shapes.size() >= wanted, "pieces missing in the zone")
		var holder := Node3D.new()
		root.add_child(holder)
		var node := (zones[id] as Depot6Zone).finish(holder, 0.0, 0.0)
		for s in node.find_children("*", "CollisionShape3D", true, false):
			built += 1
			var size: Vector3 = ((s as CollisionShape3D).shape as BoxShape3D).size
			for room: Dictionary in Depot6StoreInside.rooms():
				_free(room, (s as CollisionShape3D).global_transform * AABB(-size * 0.5, size), "built collider")
	_check(built == (got["solids"] as Array).size(), "%d colliders built, %d wanted" % [built, (got["solids"] as Array).size()])
	for f in _fails:
		print("DEPOT6 STORE INSIDE FAIL: ", f)
	if _fails.is_empty():
		print("DEPOT6 STORE INSIDE OK")
	quit(0 if _fails.is_empty() else 1)

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _building(room: Dictionary) -> Dictionary:
	return (Depot6Works.data()["BUILDINGS"] as Array).filter(func(q: Dictionary) -> bool: return q["id"] == room["building"])[0]

func _bounds(room: Dictionary) -> AABB:
	var found: Array = (_building(room)["rooms"] as Array).filter(func(q: Dictionary) -> bool: return q["id"] == room["id"])
	_check(found.size() == 1, "no room %s in %s" % [room["id"], room["building"]])
	var r: Dictionary = found[0]
	_check(is_equal_approx(float(r["y"][0]), float(room["floor"])), "%s: wrong floor" % room["id"])
	var lo := Vector3(r["rect"][0], r["y"][0], r["rect"][2])
	return AABB(lo, Vector3(r["rect"][1], r["y"][1], r["rect"][3]) - lo)

func _free(room: Dictionary, b: AABB, what: String) -> void:
	for k: Array in room["keepFree"]:
		var way := AABB(Vector3(k[0], float(room["floor"]), k[2]), Vector3(float(k[1]) - float(k[0]), 2.0, float(k[3]) - float(k[2]))).grow(-0.001)
		_check(not way.intersects(b), "%s: %s %s stands in the free way %s" % [room["id"], what, b, k])

# Every loot spot that lies on this room's floor, from both lists.
func _spots(own: AABB) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var open: Array = [GameData.load_data("depot6/loot_roll"), GameData.load_data("depot6/loot")]
	while not open.is_empty():
		var q: Variant = open.pop_back()
		if q is Dictionary:
			var p: Variant = (q as Dictionary).get("pos")
			if p is Array and (p as Array).size() == 3:
				var at := Vector3(p[0], p[1], p[2])
				if own.grow(0.01).has_point(at):
					out.append(at)
			open.append_array((q as Dictionary).values())
		elif q is Array:
			open.append_array(q)
	return out

func _room(room: Dictionary) -> void:
	var own := _bounds(room)
	var spots := _spots(own)
	_check(spots.size() >= 2, "%s: only %d loot spots found on its floor" % [room["id"], spots.size()])
	for it: Dictionary in room["items"]:
		var name := String(it["piece"])
		var solids: Array = (it.get("solids", []) as Array).map(Depot6StoreInside.box_of)
		_check(bool(it.get("flat", false)) == solids.is_empty(), "%s: flat and solids disagree" % name)
		var set_ := Depot6Shapes._load(String(it["set"]))
		_check(set_.has(name), "%s is not in set %s" % [name, it["set"]])
		if not set_.has(name):
			continue
		var f := Depot6StoreInside.frame(room, it)
		var vv: Vector2 = f["vv"]
		var at := Transform3D(Basis(Vector3.UP, atan2(vv.x, vv.y)), Vector3(f["o"].x, f["fy"], f["o"].y))
		var over := AABB()
		var bulk := AABB()  # without what lies on the floor (shavings, a foot), one steps over that
		var first := true
		var higher := true
		for m: Dictionary in set_[name]:
			for p: Vector3 in at * (m["pos"] as PackedVector3Array):
				over = AABB(p, Vector3.ZERO) if first else over.expand(p)
				first = false
				if p.y > own.position.y + 0.1:
					bulk = AABB(p, Vector3.ZERO) if higher else bulk.expand(p)
					higher = false
			if name == WALLS:
				_windows(room, at * (m["pos"] as PackedVector3Array), m)
			elif name == CEILING:
				_ceiling(own, at * (m["pos"] as PackedVector3Array), m["idx"])
		print("%s: %s .. %s" % [name, over.position, over.end])
		var hung := bool(it.get("hung", false))  # the light in the windows lies within the walls (0.4)
		_check(own.grow(0.3 if hung else 0.03).encloses(over), "%s stands out of the room: %s .. %s" % [name, over.position, over.end])
		_check(hung or over.position.y < own.position.y + 0.03, "%s hangs %.2f m over the floor" % [name, over.position.y - own.position.y])
		if solids.is_empty():
			continue
		var all: AABB = solids[0]
		for s: AABB in solids:
			all = all.merge(s)
			_check(own.grow(0.001).encloses(s), "%s: a solid out of the room: %s" % [name, s])
			_check(absf(s.position.y - own.position.y) < 0.001, "%s: a solid off the floor: %s" % [name, s])
			_free(room, s, name)
			for p in spots:
				var near := p.clamp(s.position, s.end)
				_check(Vector2(near.x - p.x, near.z - p.z).length() >= REACH, "%s leaves only %.2f m at the loot spot %s" % [name, Vector2(near.x - p.x, near.z - p.z).length(), p])
		_check(all.grow(SLACK).encloses(bulk), "%s does not fit its box: %s .. %s, box %s .. %s" % [name, bulk.position, bulk.end, all.position, all.end])

# The ceiling covers the whole room but the lift shaft, over everybody's head; and nobody in the room is lit by the painted moonlight.
func _ceiling(own: AABB, pos: PackedVector3Array, idx: PackedInt32Array) -> void:
	var shaft := Rect2(-87.8, 123.2, 3.6, 3.6)
	var most := 0.0
	var bad := 0
	for i in 35:
		for j in 43:
			var p := Vector2(own.position.x + 0.1 + i * 0.5, own.position.z + 0.1 + j * 0.5)
			var hit := false
			for t in range(0, idx.size(), 3):
				hit = hit or Geometry2D.point_is_inside_triangle(p, _flat(pos[idx[t]]), _flat(pos[idx[t + 1]]), _flat(pos[idx[t + 2]]))
			bad += int(hit == shaft.has_point(p))
			for y: float in [0.1, 1.0, 1.7]:
				most = maxf(most, Depot6MoonPatches.at(Vector3(p.x, own.position.y + y, p.y)))
	_check(bad == 0, "the ceiling is open or shuts the lift shaft at %d points" % bad)
	_check(Array(pos).all(func(p: Vector3) -> bool: return p.y > own.position.y + 2.9 and p.y < own.end.y), "the ceiling hangs too low or is over the roof's own")
	print("moon patches in the room: %.3f" % most)
	_check(most == 0.0, "somebody in the room stands in moonlight: %.3f" % most)

func _flat(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)

func _gaps(room: Dictionary) -> void:
	var boxes: Array = []  # [piece, AABB]
	for it: Dictionary in room["items"]:
		for q: Array in it.get("solids", []):
			boxes.append([it["piece"], Depot6StoreInside.box_of(q)])
	for i in boxes.size():
		for j in range(i + 1, boxes.size()):
			var a: AABB = boxes[i][1]
			var b: AABB = boxes[j][1]
			var gap := Vector2(maxf(0.0, maxf(b.position.x - a.end.x, a.position.x - b.end.x)), maxf(0.0, maxf(b.position.z - a.end.z, a.position.z - b.end.z))).length()
			_check(boxes[i][0] == boxes[j][0] or gap < 0.599 or gap > 0.801, "%.2f m between %s and %s" % [gap, boxes[i][0], boxes[j][0]])

# No paint across a window: no visible pixel of the walls' picture within the straight part of an opening.
func _windows(room: Dictionary, pos: PackedVector3Array, m: Dictionary) -> void:
	var panes: Array[AABB] = []
	for w: Dictionary in _building(room)["walls"]:
		for win: Dictionary in w.get("windows", []):
			if float(win["sill"]) > float(room["floor"]):
				var c := Depot6Works.faces(w)
				var a := float(win["at"]) - 0.5
				var t := c.y - c.x + 0.1
				panes.append(AABB(Vector3(c.x - 0.05, float(win["sill"]) + 0.05, a), Vector3(t, 1.0, 1.0)) if Depot6Works.axis_of(w) == "z" else AABB(Vector3(a, float(win["sill"]) + 0.05, c.x - 0.05), Vector3(1.0, 1.0, t)))
	var img := (m["material"] as StandardMaterial3D).albedo_texture.get_image()
	if img.is_compressed():
		img.decompress()
	var idx: PackedInt32Array = m["idx"]
	var uv: PackedVector2Array = m["uv"]
	var seen := 0
	var holes := 0
	var bad := 0
	for t in range(0, idx.size(), 3):
		for i in 161:
			for j in 161 - i:
				var u := i / 160.0
				var v := j / 160.0
				var q := (uv[idx[t]] * (1.0 - u - v) + uv[idx[t + 1]] * u + uv[idx[t + 2]] * v) * Vector2(img.get_size())
				var p := pos[idx[t]] * (1.0 - u - v) + pos[idx[t + 1]] * u + pos[idx[t + 2]] * v
				var drawn := img.get_pixel(clampi(int(q.x), 0, img.get_width() - 1), clampi(int(q.y), 0, img.get_height() - 1)).a > 0.5
				seen += int(drawn)
				if panes.any(func(b: AABB) -> bool: return b.has_point(p)):
					holes += 1
					bad += int(drawn)
	_check(seen > 20000 and holes > 1000, "the walls have lost their paint or their windows (%d, %d)" % [seen, holes])
	_check(bad == 0, "paint across a window: %d of %d points" % [bad, holes])
