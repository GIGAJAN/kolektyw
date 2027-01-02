# The furnished rooms of the power buildings (#1276), any number of them.
#   godot --headless --path godot -s res://test/depot6_power_rooms_test.gd
# Checks by the baked meshes, not only by the data, each room with its own building: every piece stands inside its room, over its floor and
# under its ceiling, not in a partition nor in a smaller room inside it; nothing higher than 0.9 m comes nearer than 0.3 m to a window of the
# building (painted walls: no visible pixel at any height does); the keepFree places have no collider, in the data and in the built zone; what
# is not flat is solid and its box covers it; between two solids of a room the gap is never 0.6-0.8 m (the player is 0.7 wide). In the control
# room of nastElek also: two window bands, the control board's leaf, and the clock's two hands baked at twenty past three.
# Prints "POWER ROOMS OK" (exit 0) or "POWER ROOMS FAIL: <reason>" (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const CLEAR := 0.3
const PAINT: Array[String] = ["control_room_walls"]   # paint on the walls themselves: looked at pixel by pixel
const UNDER := 0.9                                    # m over the floor: what is lower may stand right under a window
const LEAF := 0.45                                    # an open door may stand this far out of its box
const CONTROL := "nas_sterownia"                      # open to its stairs, and the only room with the board and the clock
const HEAD := 2.0                                     # what starts higher than this over a floor does not block it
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
		_gaps(room)
	for mover: Dictionary in Depot6PowerRooms.movers():
		_mover(mover)
	if Depot6PowerRooms.rooms().any(func(q: Dictionary) -> bool: return q["id"] == CONTROL):
		_clock()
	_live()
	_loot()
	var built := 0
	for id: String in zones:
		var z: Depot6Zone = zones[id]
		var holder := Node3D.new()
		root.add_child(holder)
		var n := 0
		var node := z.finish(holder, 0.0, 0.0)
		for s in node.find_children("*", "CollisionShape3D", true, false):
			n += 1
			for room: Dictionary in Depot6PowerRooms.rooms():
				if room["building"] == id:
					_free(room, _world_box(s as CollisionShape3D), "built collider")
		built += n
	_check(built == (got["solids"] as Array).size(), "%d colliders built, %d wanted" % [built, (got["solids"] as Array).size()])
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
		_check(not (hit and b.end.y > float(room["floor"]) + 0.02 and b.position.y < float(room["floor"]) + HEAD), "%s: %s %s stands in the free place %s" % [room["id"], what, b, k])

func _building(room: Dictionary) -> Dictionary:
	return (Depot6Works.data()["BUILDINGS"] as Array).filter(func(q: Dictionary) -> bool: return q["id"] == room["building"])[0]

# The room's box on the map, from its floor to its ceiling. The control room is open to the stairs: it runs to the building's west side.
func _bounds(room: Dictionary) -> AABB:
	var b := _building(room)
	var found: Array = (b["rooms"] as Array).filter(func(q: Dictionary) -> bool: return q["id"] == room["id"])
	_check(found.size() == 1, "%s: no such room in %s" % [room["id"], room["building"]])
	var r: Dictionary = found[0]
	var fy := float(room["floor"])
	var y0 := float(r["y"][0])
	_check(absf(y0 - fy) < 0.001 or (absf(y0) < 0.001 and absf(fy - 0.1) < 0.001), "%s: wrong floor" % room["id"])
	var x0 := float(b["rect"][0]) if room["id"] == CONTROL else float(r["rect"][0])
	var lo := Vector3(x0, fy, float(r["rect"][2]))
	return AABB(lo, Vector3(float(r["rect"][1]), float(r["y"][1]), float(r["rect"][3])) - lo)

func _panes(room: Dictionary) -> Array[AABB]:
	var t := float(Depot6Works.data()["wallT"])
	var fy := float(room["floor"])
	var top := _bounds(room).end.y
	var panes: Array[AABB] = []
	for w: Dictionary in _building(room)["walls"]:
		for win: Dictionary in w.get("windows", []):
			if float(win["sill"]) + float(win["h"]) < fy or float(win["sill"]) > top:
				continue
			var a := float(win["at"]) - float(win["w"]) * 0.5
			var c := Depot6Works.faces(w)
			var size := Vector2(float(win["w"]), float(win["h"]))
			panes.append(AABB(Vector3(c.x, win["sill"], a), Vector3(t, size.y, size.x)) if Depot6Works.axis_of(w) == "z" else AABB(Vector3(a, win["sill"], c.x), Vector3(size.x, size.y, t)))
	return panes

# The building's partitions (without their doorways) and the smaller rooms inside this one: nothing of this room stands there.
func _taken(room: Dictionary) -> Array:
	var b := _building(room)
	var own := _bounds(room)
	var out: Array = []  # [AABB, what]
	for p: Dictionary in b.get("parts", []):
		var t := float(p.get("t", Depot6Works.data()["partT"]))
		var spans: Array = [[float(p["a"][0]), float(p["a"][1])]]
		for o: Dictionary in p.get("openings", []):
			var from := float(o["at"]) - float(o["w"]) * 0.5
			var to := from + float(o["w"])
			var cut: Array = []
			for q: Array in spans:
				if from > q[0]:
					cut.append([q[0], minf(q[1], from)])
				if to < q[1]:
					cut.append([maxf(q[0], to), q[1]])
			spans = cut
		for q: Array in spans:
			var c := float(p["c"]) - t * 0.5
			var y0 := float(p["y"][0])
			var h := float(p["y"][1]) - y0
			var box := AABB(Vector3(c, y0, q[0]), Vector3(t, h, q[1] - q[0])) if p["axis"] == "z" else AABB(Vector3(q[0], y0, c), Vector3(q[1] - q[0], h, t))
			out.append([box, "a partition"])
	for r: Dictionary in b["rooms"]:
		var box := AABB(Vector3(r["rect"][0], r["y"][0], r["rect"][2]), Vector3(float(r["rect"][1]) - float(r["rect"][0]), float(r["y"][1]) - float(r["y"][0]), float(r["rect"][3]) - float(r["rect"][2])))
		if r["id"] != room["id"] and r["kind"] != "core" and own.grow(0.01).encloses(AABB(Vector3(box.position.x, own.position.y, box.position.z), Vector3(box.size.x, 0.1, box.size.z))):
			out.append([box, String(r["id"])])
	return out

# The baked piece on the map: its extents and how near it comes to a window.
func _look(room: Dictionary, it: Dictionary, panes: Array[AABB]) -> Dictionary:
	var name := String(it["piece"])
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
			near = minf(near, _nearest(pos[idx[i]], pos[idx[i + 1]], pos[idx[i + 2]], panes, float(room["floor"]) + UNDER))
	print("%s: %s .. %s, %.2f m from a window" % [name, over.position, over.end, near])
	var own := _bounds(room)
	var lo := own.position
	var hi := own.end
	_check(over.position.x > lo.x - 0.005 and over.position.y > lo.y - 0.015 and over.position.z > lo.z - 0.005, "%s: %s stands out of the room: %s" % [room["id"], name, over])
	_check(over.end.x < hi.x + 0.005 and over.end.y < hi.y and over.end.z < hi.z + 0.005, "%s: %s stands out of the room: %s" % [room["id"], name, over])
	_check(near >= CLEAR - 0.001, "%s: %s is %.3f m from a window" % [room["id"], name, near])
	return {"over": over, "near": near}

func _room(room: Dictionary, zone: Depot6Zone) -> void:
	var panes := _panes(room)
	var taken := _taken(room)
	var fy := float(room["floor"])
	if room["id"] == CONTROL:
		_check(panes.size() == 2, "%s: two window bands expected, %d found" % [room["id"], panes.size()])
	for it: Dictionary in room["items"]:
		var name := String(it["piece"])
		var solids: Array = (it.get("solids", []) as Array).map(Depot6PowerRooms.box_of)
		_check(bool(it.get("flat", false)) == solids.is_empty(), "%s: flat and solids disagree" % name)
		for s: AABB in solids:
			_free(room, s, name)
		var over: AABB = _look(room, it, panes)["over"]
		if room["id"] == CONTROL and not name in PAINT and (over.end.x > 2.5 or over.end.z > 99.0) and name != "control_board":
			_check(over.end.y <= fy + UNDER, "%s is %.2f m high under a window" % [name, over.end.y - fy])
		if solids.is_empty():
			continue
		# a wall piece's back may sit a hair into the partition's face: 1 cm of overlap is not "standing in it"
		for q: Array in taken:
			for s: AABB in solids + [over]:
				_check(not (q[0] as AABB).grow(-0.01).intersects(s), "%s: %s stands in %s %s" % [room["id"], name, q[1], q[0]])
		var all: AABB = solids[0]
		for s: AABB in solids:
			all = all.merge(s)
		_check(over.position.x > all.position.x - 0.06 and over.end.x < all.end.x + 0.06 and over.position.z > all.position.z - 0.06 and over.end.z < all.end.z + LEAF, "%s does not fit its box: %s, box %s" % [name, over, all])
		_check(name != "control_board" or over.end.z <= 94.0, "the open leaf reaches z %.2f" % over.end.z)
	_check(zone.shapes.size() >= (room["items"] as Array).size(), "%s: pieces missing in the zone" % room["id"])

# The player is 0.7 wide: a gap of 0.6-0.8 m between two things is one you cannot tell whether you fit through. Things that touch
# count as one (a row of lockers), so the gap between two blocks is their nearest one.
func _gaps(room: Dictionary) -> void:
	var fy := float(room["floor"])
	var blocks: Array = []  # [names, [AABB]]
	for it: Dictionary in room["items"]:
		var block: Array = [[it["piece"]], []]
		for q: Array in it.get("solids", []):
			var b := Depot6PowerRooms.box_of(q)
			if b.end.y > fy + 0.02 and b.position.y < fy + HEAD:
				(block[1] as Array).append(b)
		if (block[1] as Array).is_empty():
			continue
		for other: Array in blocks.duplicate():
			if _apart(block[1], other[1]) < 0.05:
				block = [block[0] + other[0], block[1] + other[1]]
				blocks.erase(other)
		blocks.append(block)
	for i in blocks.size():
		for j in range(i + 1, blocks.size()):
			var gap := _apart(blocks[i][1], blocks[j][1])
			_check(gap < 0.6 or gap > 0.8, "%s: %.2f m between %s and %s" % [room["id"], gap, blocks[i][0], blocks[j][0]])

func _apart(one: Array, two: Array) -> float:
	var d := 1e9
	for a: AABB in one:
		for b: AABB in two:
			d = minf(d, Vector2(maxf(0.0, maxf(b.position.x - a.end.x, a.position.x - b.end.x)), maxf(0.0, maxf(b.position.z - a.end.z, a.position.z - b.end.z))).length())
	return d

# A moving piece (depot6_power_live.gd) is held to the same room and windows as it hangs at rest.
func _mover(m: Dictionary) -> void:
	var found: Array = Depot6PowerRooms.rooms().filter(func(q: Dictionary) -> bool: return q["id"] == m["room"])
	_check(found.size() == 1, "mover %s: no room %s" % [m["piece"], m["room"]])
	if found.is_empty():
		return
	var there := Depot6Shapes._load(String(m["set"])).has(String(m["piece"]))
	_check(there, "mover %s is not in set %s" % [m["piece"], m["set"]])
	_check(String(m["kind"]) in ["clock_hour", "clock_minute", "tremble"], "mover %s: unknown kind %s" % [m["piece"], m["kind"]])
	if there:
		_look(found[0], m, _panes(found[0]))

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

# Every loot spot of the three power buildings is out of the closed rooms; a floor spot is also 0.3 m clear of every furnished solid.
func _loot() -> void:
	var spots: Array = (GameData.load_data("depot6/loot")["depot"] as Array) + (GameData.load_data("depot6/loot_roll")["spots"] as Array)
	var seen := 0
	for e: Dictionary in spots:
		if not e.has("pos"):
			continue
		var p := Vector3(e["pos"][0], e["pos"][1], e["pos"][2])
		for b: Dictionary in Depot6Works.data()["BUILDINGS"]:
			if not String(b["id"]) in ["kotlarnia", "elektrownia", "nastElek"] or p.x < float(b["rect"][0]) or p.x > float(b["rect"][1]) or p.z < float(b["rect"][2]) or p.z > float(b["rect"][3]):
				continue
			seen += 1
			for r: Dictionary in b["rooms"]:
				var inside := p.x > float(r["rect"][0]) and p.x < float(r["rect"][1]) and p.z > float(r["rect"][2]) and p.z < float(r["rect"][3]) and p.y > float(r["y"][0]) - 0.2 and p.y < float(r["y"][1])
				_check(not (inside and r.get("closed", false)), "loot %s lies in the closed room %s" % [e["id"], r["id"]])
		if e.has("spot"):  # on a wall, out of reach of what stands on the floor
			continue
		for room: Dictionary in Depot6PowerRooms.rooms():
			for it: Dictionary in room["items"]:
				for q: Array in it.get("solids", []):
					var box := Depot6PowerRooms.box_of(q)
					if box.end.y < p.y + 0.02 or box.position.y > p.y + 1.0:
						continue
					var d := Vector2(p.x, p.z).distance_to(Vector2(p.x, p.z).clamp(Vector2(box.position.x, box.position.z), Vector2(box.end.x, box.end.z)))
					_check(d >= 0.299, "loot %s is %.2f m from %s in %s" % [e["id"], d, it["piece"], room["id"]])
	print("%d loot spots in the power buildings" % seen)
	_check(seen >= 30, "only %d loot spots found in the power buildings" % seen)

# The moving pieces follow the game clock, and the two sounds are there to be played (nothing plays in --headless).
func _live() -> void:
	var Live: GDScript = load("res://scripts/depot6/depot6_power_live.gd")
	var gs := root.get_node("GameState")
	gs.state["minutes"] = 615.4  # 10:15
	var live: Node3D = Live.new()
	root.add_child(live)
	_check(live._movers.size() == Depot6PowerRooms.movers().size(), "not every mover was hung")
	for q: Dictionary in live._movers:
		var m: Dictionary = q["data"]
		if not String(m["kind"]).begins_with("clock"):
			continue
		var shows := fposmod(float(m["deg"]) - rad_to_deg((q["pivot"] as Node3D).rotation.z), 360.0)
		var wanted := 307.5 if m["kind"] == "clock_hour" else 90.0
		print("%s shows %.1f degrees at 10:15" % [m["kind"], shows])
		_check(absf(shows - wanted) < 0.1, "%s shows %.1f degrees at 10:15" % [m["kind"], shows])
	_check(Depot6PowerRooms.sounds().size() >= 2, "the clock and the hum are not in SOUNDS")
	for s: Dictionary in Depot6PowerRooms.sounds():
		var wav: AudioStreamWAV = Live.stream(String(s["kind"]))
		print("sound %s: %d samples at %s" % [s["kind"], wav.data.size() / 2, s["at"]])
		_check(wav.data.size() > 20000 and wav.loop_mode == AudioStreamWAV.LOOP_FORWARD, "sound %s is not a loop" % s["kind"])
	live.queue_free()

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
