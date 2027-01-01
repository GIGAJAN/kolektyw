# The furnished rooms of the power buildings (#1276), first the control room of nastElek.
#   godot --headless --path godot -s res://test/depot6_power_rooms_test.gd
# Checks by the baked meshes, not only by the data: every piece stands inside its building's inner walls, over the room's floor and under its
# ceiling; what stands under a window is at most 0.9 m high, and nothing higher than that comes nearer than 0.3 m to a window (painted walls:
# no visible pixel at any height does); the passage and the landing have no collider, in the data and in the built zone; what is not flat is solid and its box covers it; the
# clock hangs there with two hands of their own, showing twenty past three.
# Prints "POWER ROOMS OK" (exit 0) or "POWER ROOMS FAIL: <reason>" (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const CLEAR := 0.3
const PAINT: Array[String] = ["control_room_walls"]   # paint on the walls themselves: looked at pixel by pixel
const UNDER := 0.9                                    # m over the floor: what is lower may stand right under a window
const LEAF := 0.45                                    # an open door may stand this far out of its box
var _fails: Array[String] = []

func _initialize() -> void:
	_run()

func _run() -> void:
	await process_frame  # nodes have no place in the world before the first frame
	var cfg := GameData.load_data("depot6/shells")
	var zones := {}
	var got := Depot6PowerRooms.build(func(id: String) -> Depot6Zone:
		if not zones.has(id):
			zones[id] = Depot6Zone.new(id, cfg, 0.0)
		return zones[id])
	_check((got["pieces"] as Array).size() > 0, "nothing was placed")
	for room: Dictionary in Depot6PowerRooms.rooms():
		_room(room, zones[room["building"]])
	_clock()
	for z: Depot6Zone in zones.values():
		var holder := Node3D.new()
		root.add_child(holder)
		var n := 0
		var node := z.finish(holder, 0.0, 0.0)
		for s in node.find_children("*", "CollisionShape3D", true, false):
			n += 1
			_free(Depot6PowerRooms.rooms()[0], _world_box(s as CollisionShape3D), "built collider")
		_check(n == (got["solids"] as Array).size(), "%d colliders built, %d wanted" % [n, (got["solids"] as Array).size()])
	if _fails.is_empty():
		print("POWER ROOMS OK")
	else:
		for f in _fails:
			print("POWER ROOMS FAIL: ", f)
	quit(0 if _fails.is_empty() else 1)

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _world_box(s: CollisionShape3D) -> AABB:
	var size: Vector3 = (s.shape as BoxShape3D).size
	return s.global_transform * AABB(-size * 0.5, size)

func _free(room: Dictionary, b: AABB, what: String) -> void:
	for k: Array in room["keepFree"]:
		var hit := b.position.x < float(k[1]) - 0.001 and b.end.x > float(k[0]) + 0.001 and b.position.z < float(k[3]) - 0.001 and b.end.z > float(k[2]) + 0.001
		_check(not (hit and b.end.y > float(room["floor"]) + 0.02), "%s: %s %s stands in the free place %s" % [room["id"], what, b, k])

func _room(room: Dictionary, zone: Depot6Zone) -> void:
	var b: Dictionary = (Depot6Works.data()["BUILDINGS"] as Array).filter(func(q: Dictionary) -> bool: return q["id"] == room["building"])[0]
	var r: Dictionary = (b["rooms"] as Array).filter(func(q: Dictionary) -> bool: return q["id"] == room["id"])[0]
	var fy := float(room["floor"])
	_check(absf(float(r["y"][0]) - fy) < 0.001, "%s: wrong floor" % room["id"])
	# the room is open to its stairs: all pieces stay inside the building's inner faces and over this floor
	var t := float(Depot6Works.data()["wallT"])
	var lo := Vector3(b["rect"][0], fy, b["rect"][2])
	var hi := Vector3(float(r["rect"][1]), float(r["y"][1]), float(r["rect"][3]))
	var panes: Array[AABB] = []
	for w: Dictionary in b["walls"]:
		for win: Dictionary in w.get("windows", []):
			if float(win["sill"]) + float(win["h"]) < fy or float(win["sill"]) > hi.y:
				continue
			var a := float(win["at"]) - float(win["w"]) * 0.5
			var c := Depot6Works.faces(w)
			var size := Vector2(float(win["w"]), float(win["h"]))
			panes.append(AABB(Vector3(c.x, win["sill"], a), Vector3(t, size.y, size.x)) if Depot6Works.axis_of(w) == "z" else AABB(Vector3(a, win["sill"], c.x), Vector3(size.x, size.y, t)))
	_check(panes.size() == 2, "%s: two window bands expected, %d found" % [room["id"], panes.size()])
	for it: Dictionary in room["items"]:
		var name := String(it["piece"])
		var solids: Array = (it.get("solids", []) as Array).map(Depot6PowerRooms.box_of)
		_check(bool(it.get("flat", false)) == solids.is_empty(), "%s: flat and solids disagree" % name)
		for s: AABB in solids:
			_free(room, s, name)
		var f := Depot6PowerRooms.frame(room, it)
		var vv: Vector2 = f["vv"]
		var at := Transform3D(Basis(Vector3.UP, atan2(vv.x, vv.y)), Vector3(f["o"].x, f["fy"], f["o"].y))
		var near := 1e9
		var over := AABB()
		var first := true
		for m: Dictionary in Depot6Shapes._load(String(it["set"]))[name]:
			var pos: PackedVector3Array = at * (m["pos"] as PackedVector3Array)
			for p in pos:
				over = AABB(p, Vector3.ZERO) if first else over.expand(p)
				first = false
			var idx: PackedInt32Array = m["idx"]
			if name in PAINT:
				near = minf(near, _painted(pos, m, panes))
				continue
			for i in range(0, idx.size(), 3):
				near = minf(near, _nearest(pos[idx[i]], pos[idx[i + 1]], pos[idx[i + 2]], panes, fy + UNDER))
		print("%s: %s .. %s, %.2f m from a window" % [name, over.position, over.end, near])
		_check(over.position.x > lo.x - 0.005 and over.position.y > lo.y - 0.005 and over.position.z > lo.z - 0.005, "%s stands out of the room: %s" % [name, over])
		_check(over.end.x < hi.x + 0.005 and over.end.y < hi.y and over.end.z < hi.z + 0.005, "%s stands out of the room: %s" % [name, over])
		_check(near >= CLEAR - 0.001, "%s is %.3f m from a window" % [name, near])
		if not name in PAINT and (over.end.x > 2.5 or over.end.z > 99.0) and name != "control_board":
			_check(over.end.y <= fy + UNDER, "%s is %.2f m high under a window" % [name, over.end.y - fy])
		if not solids.is_empty():
			var s: AABB = solids[0]
			_check(over.position.x > s.position.x - 0.06 and over.end.x < s.end.x + 0.06 and over.position.z > s.position.z - 0.06 and over.end.z < s.end.z + LEAF, "%s does not fit its box: %s, box %s" % [name, over, s])
			_check(name != "control_board" or over.end.z <= 94.0, "the open leaf reaches z %.2f" % over.end.z)
	_check(zone.shapes.size() >= (room["items"] as Array).size(), "%s: pieces missing in the zone" % room["id"])

func _gap(p: Vector3, panes: Array[AABB]) -> float:
	var d := 1e9
	for b in panes:
		d = minf(d, p.distance_to(p.clamp(b.position, b.end)))
	return d

# The nearest a triangle comes to a window, by points no further apart than 4 cm.
func _nearest(a: Vector3, b: Vector3, c: Vector3, panes: Array[AABB], from_y: float) -> float:
	var n := clampi(ceili(maxf(a.distance_to(b), maxf(b.distance_to(c), c.distance_to(a))) / 0.04), 1, 64)
	if _gap((a + b + c) / 3.0, panes) > 1.0 + maxf(a.distance_to(b), maxf(b.distance_to(c), c.distance_to(a))):
		return 1.0
	var d := 1e9
	for i in n + 1:
		for j in n + 1 - i:
			var p := a + (b - a) * (float(i) / n) + (c - a) * (float(j) / n)
			if p.y > from_y:
				d = minf(d, _gap(p, panes))
	return d

# The same for paint on a wall: only where its picture is not see-through.
func _painted(pos: PackedVector3Array, m: Dictionary, panes: Array[AABB]) -> float:
	var img := (m["material"] as StandardMaterial3D).albedo_texture.get_image()
	if img.is_compressed():
		img.decompress()
	var d := 1e9
	var seen := 0
	var idx: PackedInt32Array = m["idx"]
	var uv: PackedVector2Array = m["uv"]
	for t in range(0, idx.size(), 3):
		for i in 161:
			for j in 161 - i:
				var u := i / 160.0
				var v := j / 160.0
				var q := (uv[idx[t]] * (1.0 - u - v) + uv[idx[t + 1]] * u + uv[idx[t + 2]] * v) * Vector2(img.get_size())
				if img.get_pixel(clampi(int(q.x), 0, img.get_width() - 1), clampi(int(q.y), 0, img.get_height() - 1)).a > 0.5:
					seen += 1
					d = minf(d, _gap(pos[idx[t]] * (1.0 - u - v) + pos[idx[t + 1]] * u + pos[idx[t + 2]] * v, panes))
	_check(seen > 1000, "the walls have lost their paint")
	return d

# Both hands turn about the clock's middle and show 3:20: the long one at 120 degrees, the short one at 100.
func _clock() -> void:
	var set_ := Depot6Shapes._load("power_room")
	for q: Array in [["clock_hour", 100.0], ["clock_minute", 120.0]]:
		_check(set_.has(q[0]), "no %s" % q[0])
		var far := Vector2.ZERO
		for p: Vector3 in set_[q[0]][0]["pos"]:
			var d := Vector2(p.x, p.y - 2.75)
			if d.length() > far.length():
				far = d
		_check(absf(rad_to_deg(atan2(far.x, far.y)) - float(q[1])) < 4.0, "%s points to %.0f degrees" % [q[0], rad_to_deg(atan2(far.x, far.y))])
	var b: AABB = set_["clock"][0]["bounds"]
	_check(b.size.x >= 0.35 and b.size.x <= 0.4, "the clock is %.2f m across" % b.size.x)
