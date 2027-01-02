# The furnished rooms of the warehouse sklad2 (#1278), first the pattern shop on its top floor.
#   godot --headless --path godot -s res://test/depot6_store_inside_test.gd
# Checks by the baked meshes, not only by the data: every piece is placed and stands inside its room, from its floor up; every solid is inside
# the room and on its floor and covers its piece; the keepFree ways have no collider, in the data and in the built zone; round every loot spot of
# that floor (loot_roll.json, loot.json) 0.6 m stay free; in the rooms furnished with "props" a flood fill with the player's radius
# reaches every doorway and loot spot, nothing stands over a stair hole, the hall's aisles are 1.2 m or shut, the route 1.5 m and no
# straight view crosses the ground floor; the creak of the pattern shop sounds and stays quiet; no gap of 0.6-0.8 m between two things (the player is 0.7 wide); the painted walls
# leave the window openings open; the ceiling covers the room but the lift shaft; no moon patch lights anybody in there. Prints "DEPOT6 STORE INSIDE OK" (exit 0) or "DEPOT6 STORE INSIDE FAIL: <reason>" (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const REACH := 0.6     # m free round a loot spot
const SLACK := 0.12    # m a sleeve, a flange or a vise handle may reach out of its box
const Depot6MoonPatches := preload("res://scripts/depot6/depot6_moon_patches.gd")
const WALLS := "pattern_shop_walls"
const CEILING := "pattern_shop_ceiling"
const BODY := 0.35     # the player's radius
const CELL := 0.1
const AISLE := 1.2
const ROUTE := 1.5
# just inside every doorway of a furnished room
const DOORS := {
	"mag_hala": [Vector2(-78.8, 122.8), Vector2(-92.4, 125.4), Vector2(-88.5, 125.0)],
	"mag_hala1": [Vector2(-78.8, 118.5), Vector2(-78.8, 112.0), Vector2(-78.8, 128.0), Vector2(-92.4, 125.4), Vector2(-88.5, 125.0)],
	"mag_zejscie": [Vector2(-69.6, 114.2), Vector2(-77.2, 112.0)],
	"mag_waga": [Vector2(-67.8, 125.8), Vector2(-69.4, 129.4)],
	"mag_szatnia": [Vector2(-70.4, 129.4), Vector2(-74.4, 129.4)],
	"mag_biuro": [Vector2(-77.5, 112.0), Vector2(-72.2, 112.0)],
	"mag_lakiernia": [Vector2(-77.5, 128.0), Vector2(-72.2, 128.0)],
}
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
		if room.has("props"):
			_furnished(room, Depot6StoreProps.build(Depot6Zone.new("probe", cfg, 0.0), room))
		else:
			_room(room)
			_gaps(room)
	_check(wanted > 0 and (got["pieces"] as Array).size() == wanted, "%d pieces placed, %d wanted" % [(got["pieces"] as Array).size(), wanted])
	_check(Depot6StoreInside.rooms().filter(func(q: Dictionary) -> bool: return q.has("props")).size() == DOORS.size(), "not every furnished room has its doorways listed")
	await _creak()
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

# Partitions of the building that cross this floor, as plan rectangles with their openings cut out.
func _walls(room: Dictionary) -> Array[Rect2]:
	var out: Array[Rect2] = []
	var fl := float(room["floor"])
	for q: Dictionary in _building(room)["parts"]:
		if float(q["y"][0]) > fl + 0.1 or float(q["y"][1]) < fl + 1.0:
			continue
		var spans: Array = [[float(q["a"][0]), float(q["a"][1])]]
		for o: Dictionary in q.get("openings", []):
			if absf(float(o["y"]) - fl) > 0.1:
				continue
			var lo := float(o["at"]) - float(o["w"]) / 2.0
			var hi := float(o["at"]) + float(o["w"]) / 2.0
			var cut: Array = []
			for sp: Array in spans:
				if lo > sp[0]:
					cut.append([sp[0], minf(sp[1], lo)])
				if hi < sp[1]:
					cut.append([maxf(sp[0], hi), sp[1]])
			spans = cut
		var t := float(q.get("t", 0.12))
		for sp: Array in spans:
			out.append(Rect2(float(q["c"]) - t / 2.0, sp[0], t, sp[1] - sp[0]) if q["axis"] == "z" else Rect2(sp[0], float(q["c"]) - t / 2.0, sp[1] - sp[0], t))
	return out

func _holes(room: Dictionary) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for f: Dictionary in _building(room)["floors"]:
		if is_equal_approx(float(f["y"]), float(room["floor"])):
			for h: Array in f.get("holes", []):
				out.append(Rect2(h[0], h[2], h[1] - h[0], h[3] - h[2]))
	if room["id"] == "mag_zejscie":  # the way down to the tunnel
		for h: Dictionary in GameData.load_data("depot6/works_tunnel")["stairs"]:
			if h["id"] == "zejMag":
				var r: Array = h["rect"]
				out.append(Rect2(r[0], r[2], r[1] - r[0], r[3] - r[2]))
	return out

func _dist(p: Vector2, r: Rect2) -> float:
	return p.distance_to(p.clamp(r.position, r.end))

func _furnished(room: Dictionary, solids: Array[AABB]) -> void:
	var own := _bounds(room)
	var id := String(room["id"])
	var floor_rect := Rect2(own.position.x, own.position.z, own.size.x, own.size.z)
	var holes := _holes(room)
	var walls := _walls(room)
	var boxes: Array[Rect2] = []
	var high: Array[Rect2] = []  # what hides a standing man
	_check(solids.size() >= 3, "%s: only %d solids" % [id, solids.size()])
	for s: AABB in solids:
		var r := Rect2(s.position.x, s.position.z, s.size.x, s.size.z)
		boxes.append(r)
		if s.end.y - own.position.y >= 1.7:
			high.append(r)
		_check(own.grow(0.02).encloses(s), "%s: a solid out of the room: %s" % [id, s])
		_check(absf(s.position.y - own.position.y) < 0.001, "%s: a solid off the floor: %s" % [id, s])
		_free(room, s, "a solid")
		for h in holes:
			_check(not r.intersects(h.grow(-0.001)), "%s: %s stands over the hole %s" % [id, r, h])
	var spots := _spots(own)
	for p in spots:
		var flat := Vector2(p.x, p.z)
		for r in boxes:
			_check(_dist(flat, r) >= REACH, "%s: %.2f m free at the loot spot %s" % [id, _dist(flat, r), p])
	# flood fill from the first doorway
	var blocked: Array[Rect2] = boxes + walls + holes
	var nx := int(floor_rect.size.x / CELL)
	var nz := int(floor_rect.size.y / CELL)
	var free := PackedByteArray()
	free.resize(nx * nz)
	var inner := floor_rect.grow(-BODY)
	for i in nx:
		for j in nz:
			var p := floor_rect.position + Vector2(i + 0.5, j + 0.5) * CELL
			var ok := inner.has_point(p)
			for r in blocked:
				ok = ok and (not r.grow(BODY).has_point(p) or _dist(p, r) >= BODY)
			free[i * nz + j] = 1 if ok else 0
	var start: Vector2 = DOORS[id][0]
	var seen: Array[Vector2i] = [Vector2i((start - floor_rect.position) / CELL)]
	_check(free[seen[0].x * nz + seen[0].y] == 1, "%s: no room to stand at the first doorway" % id)
	var been := {seen[0]: true}
	var k := 0
	while k < seen.size():
		for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var c := seen[k] + step
			if c.x >= 0 and c.x < nx and c.y >= 0 and c.y < nz and not been.has(c) and free[c.x * nz + c.y] == 1:
				been[c] = true
				seen.append(c)
		k += 1
	var targets: Array = (DOORS[id] as Array).duplicate()
	for p in spots:
		targets.append(Vector2(p.x, p.z))
	for t: Vector2 in targets:
		var near := INF
		for c in seen:
			near = minf(near, t.distance_to(floor_rect.position + (Vector2(c) + Vector2(0.5, 0.5)) * CELL))
		_check(near < 0.5, "%s: %s cannot be reached (%.2f m short)" % [id, t, near])
	print("%s: %d solids, %d loot spots, %.0f m2 walkable" % [id, boxes.size(), spots.size(), seen.size() * CELL * CELL])
	if id.begins_with("mag_hala"):
		_aisles(id, floor_rect, boxes, walls)
	if room.has("route"):
		var way: Array = room["route"]
		var tight := INF
		for i in way.size() - 1:
			var a := Vector2(way[i][0], way[i][1])
			var b := Vector2(way[i + 1][0], way[i + 1][1])
			for n in 41:
				var p := a.lerp(b, n / 40.0)
				for r: Rect2 in boxes + walls:
					tight = minf(tight, _dist(p, r))
		# the two ends are in doorways, narrower than the aisle: measured without their jambs
		print("route: %.2f m wide" % (tight * 2.0))
		_check(tight * 2.0 >= ROUTE - 0.001, "%s: the route is only %.2f m wide" % [id, tight * 2.0])
		_views(id, floor_rect, high + walls)

# Between any two things (and a wall) either nobody gets through or it is a real aisle.
func _aisles(id: String, floor_rect: Rect2, boxes: Array[Rect2], walls: Array[Rect2]) -> void:
	var sides: Array[Rect2] = [Rect2(floor_rect.position - Vector2(1, 1), Vector2(1, floor_rect.size.y + 2)), Rect2(floor_rect.position - Vector2(1, 1), Vector2(floor_rect.size.x + 2, 1)),
		Rect2(Vector2(floor_rect.end.x, floor_rect.position.y), Vector2(1, floor_rect.size.y)), Rect2(Vector2(floor_rect.position.x, floor_rect.end.y), Vector2(floor_rect.size.x, 1))]
	var all: Array[Rect2] = boxes + walls + sides
	for i in boxes.size():
		for j in range(i + 1, all.size()):
			var a := boxes[i]
			var b := all[j]
			var gap := Vector2(maxf(0.0, maxf(b.position.x - a.end.x, a.position.x - b.end.x)), maxf(0.0, maxf(b.position.y - a.end.y, a.position.y - b.end.y))).length()
			_check(gap < 0.601 or gap >= AISLE - 0.001, "%s: a %.2f m squeeze between %s and %s" % [id, gap, a, b])

# No straight view across the hall, either way, nor from the ajar gate to the stair door.
func _views(id: String, floor_rect: Rect2, high: Array[Rect2]) -> void:
	var lines: Array = [[Vector2(-78.4, 122.8), Vector2(-92.9, 125.4)]]
	var x := floor_rect.position.x + 0.25
	while x < floor_rect.end.x - 0.2:
		lines.append([Vector2(x, floor_rect.position.y), Vector2(x, floor_rect.end.y)])
		x += 0.25
	var z := floor_rect.position.y + 0.25
	while z < floor_rect.end.y - 0.2:
		lines.append([Vector2(floor_rect.position.x, z), Vector2(floor_rect.end.x, z)])
		z += 0.25
	var open: Array = []
	for l: Array in lines:
		var hit := false
		for n in 301:
			var p: Vector2 = (l[0] as Vector2).lerp(l[1], n / 300.0)
			hit = hit or high.any(func(r: Rect2) -> bool: return r.has_point(p))
		if not hit:
			open.append(l)
	_check(open.is_empty(), "%s: %d straight views across, e.g. %s" % [id, open.size(), open.slice(0, 4)])

func _creak() -> void:
	var c := Depot6StoreCreak.cfg()
	var node := Depot6StoreCreak.new()
	root.add_child(node)
	var wav := node.stream as AudioStreamWAV
	var peak := 0
	for i in wav.data.size() / 2:
		peak = maxi(peak, absi(wav.data.decode_s16(i * 2)))
	print("creak: %.2f s, peak %.2f, %.0f dB, reach %.0f m" % [wav.get_length(), peak / 32767.0, node.volume_db, node.max_distance])
	_check(wav.get_length() > 0.3 and wav.get_length() < 1.5 and peak > 1000, "the creak is empty or long")
	_check(peak / 32767.0 <= 0.5 and node.volume_db <= -10.0 and node.max_db <= -10.0 and node.max_distance <= 18.0, "the creak is loud")
	_check(float(c["wait"][0]) >= 20.0, "the creak comes too often")
	node._process(float(c["wait"][1]) + 1.0)
	await process_frame
	_check(node.playing, "the creak does not start")
	node.queue_free()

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
