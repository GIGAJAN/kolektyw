# The inside of the works canteen and baths (#1280): every piece of data/depot6/canteen_rooms.json stands in its room, on the floor; the
# colliders are the wanted ones and no others; doors, loot spots and the ways through the rooms stay free; the big windows stay mostly
# open behind their curtains.
#   godot --headless --path godot -s res://test/depot6_canteen_rooms_test.gd
# Prints "CANTEEN ROOMS OK" (exit 0) or "CANTEEN ROOMS FAIL: <reason>" (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const TABLES_X := [19.4, 21.5, 23.6]                  # four chairs at each: 60 seats
const TABLES_Z := [52.5, 54.8, 57.1, 59.4, 63.4]
const TABLE := Vector3(1.2, 0.8, 1.8)
const PALMS := [Vector2(18.4, 51.95), Vector2(24.65, 51.7), Vector2(18.3, 67.5), Vector2(24.65, 64.9)]
const SOLIDS := [                                     # every other solid thing: [x0, x1, z0, z1, top]
	[17.95, 19.05, 68.95, 70.05, 1.3], [17.95, 19.05, 70.25, 71.35, 1.3], [18.2, 20.6, 71.9, 72.6, 0.9], [21.7, 22.9, 72.0, 72.6, 0.9], [23.2, 24.2, 72.25, 72.6, 1.9], [20.6, 22.0, 70.0, 70.8, 0.9],
	[24.63, 25.1, 68.06, 70.04, 2.0], [21.1, 21.2, 73.0, 73.8, 1.8], [22.2, 22.3, 73.0, 73.8, 1.8], [23.3, 23.4, 73.0, 73.8, 1.8],
	[22.45, 22.94, 76.8, 77.6, 1.93], [22.45, 22.94, 77.6, 78.4, 1.93], [22.45, 22.94, 78.4, 79.2, 1.93], [22.45, 22.94, 79.2, 80.0, 1.93], [19.95, 20.4, 76.7, 78.0, 0.5],
]
const PIECES := {"sto_sala": {"radiator": 5, "curtain": 5, "table_a": 1, "table_b": 1, "chair": 60, "palm": 4, "meal": 1, "hatch": 1, "menu_board": 1, "panel": 13},
	"sto_kuchnia": {"kettle": 2, "range": 1, "sink": 1, "pot_shelf": 1, "prep_table": 1}, "sto_spizarnia": {"shelf": 1, "pantry_sacks": 1},
	"laz_natryski": {"shower_a": 2, "shower_b": 1, "shower_c": 1, "shower_east": 1, "divider": 3, "duckboard": 2}, "laz_szatnia": {"locker": 4, "bench": 1}}
const CHAIRS := ["table_a", "table_b", "chair_a", "chair_b", "chair_c", "chair_d", "chair_down"]
const BODY := 0.3                                     # m, half a walking man
const WAYS := [  # from where, to where
	[Vector2(18.2, 61.15), [Vector2(21.9, 67.5), Vector2(21.9, 68.6), Vector2(24.6, 52.6), Vector2(20.45, 59.4), Vector2(19.7, 67.3), Vector2(19.6, 69.6), Vector2(21.3, 71.4), Vector2(23.7, 71.4), Vector2(23.9, 69.0)]],
	[Vector2(20.3, 79.5), [Vector2(21.4, 76.4), Vector2(20.6, 73.5), Vector2(21.7, 73.5), Vector2(22.8, 73.5), Vector2(23.9, 73.5), Vector2(24.6, 74.8), Vector2(21.9, 78.4)]],
]
const COVER := 0.45      # the most of a window's width that curtains may hang before
const INTO := 0.021      # m a back or the foot of a bracket may lie in the wall
var _fails: Array[String] = []

func _initialize() -> void:
	_run()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _run() -> void:
	await process_frame
	var cfg: Dictionary = GameData.load_data("depot6/shells")
	var zone := Depot6Zone.new("canteen", cfg, 0.0)
	var got := Depot6CanteenRooms.build(func(_id: String) -> Depot6Zone: return zone)
	_check(int(got["lamperia_quads"]) > 0, "no wall was painted")
	for room: Dictionary in Depot6CanteenRooms.data()["ROOMS"]:
		var count := {}
		for p: Dictionary in Depot6CanteenRooms.placed(room):
			var kinds := [p["piece"], String(p["piece"]).get_slice("_", 0)]
			for k: String in (kinds if kinds[0] != kinds[1] else [kinds[0]]):
				count[k] = int(count.get(k, 0)) + 1
			_inside(p, room)
		var want: Dictionary = PIECES.get(room["id"], {})
		for k: String in want:
			_check(int(count.get(k, 0)) >= int(want[k]), "%s: %d of %s stand there, %d wanted" % [room["id"], int(count.get(k, 0)), k, want[k]])
	_curtains(got["pieces"])
	var wanted: Array[AABB] = _wanted()
	var holder := Node3D.new()
	root.add_child(holder)
	var built: Array[AABB] = []
	for s: CollisionShape3D in zone.finish(holder, 0.0, 0.0).find_children("*", "CollisionShape3D", true, false):
		var size: Vector3 = (s.shape as BoxShape3D).size
		built.append(s.global_transform * AABB(-size * 0.5, size))
	_check(built.size() == wanted.size(), "%d colliders built, %d wanted" % [built.size(), wanted.size()])
	for w in wanted:
		_check(built.any(func(b: AABB) -> bool: return (b.position - w.position).length() < 0.002 and (b.end - w.end).length() < 0.002), "no collider %s" % w)
	_free(built)
	_loot(built)
	_ways(built)
	await _green_door()
	if _fails.is_empty():
		print("CANTEEN ROOMS OK")
	for f in _fails:
		print("CANTEEN ROOMS FAIL: ", f)
	quit(0 if _fails.is_empty() else 1)

func _wanted() -> Array[AABB]:
	var out: Array[AABB] = []
	for z: float in TABLES_Z:
		for x: float in TABLES_X:
			out.append(AABB(Vector3(x - TABLE.x / 2.0, 0, z - TABLE.z / 2.0), TABLE))
	for p: Vector2 in PALMS:
		out.append(AABB(Vector3(p.x - 0.25, 0, p.y - 0.25), Vector3(0.5, 0.8, 0.5)))
	for q: Array in SOLIDS:
		out.append(AABB(Vector3(q[0], 0, q[2]), Vector3(float(q[1]) - float(q[0]), q[4], float(q[3]) - float(q[2]))))
	return out

func _buildings() -> Array:
	return (Depot6Works.data()["BUILDINGS"] as Array).filter(func(b: Dictionary) -> bool: return b["id"] in ["stolowka", "laznia"])

# Nothing solid 0.6 m before or behind any door that opens, nor in a keepFree box of the data.
func _free(built: Array[AABB]) -> void:
	var clear := []
	for room: Dictionary in Depot6CanteenRooms.data()["ROOMS"]:
		for k: Array in room["keepFree"]:
			clear.append([Rect2(k[0], k[2], float(k[1]) - float(k[0]), float(k[3]) - float(k[2])), room["id"]])
	for d: Rect2 in _doors():
		clear.append([d, "a door"])
	for b in built:
		var foot := Rect2(b.position.x, b.position.z, b.size.x, b.size.z).grow(-0.001)
		for c: Array in clear:
			_check(not foot.intersects(c[0]), "%s stands in the free place %s of %s" % [b, c[0], c[1]])

# The doorways people use, each with 0.6 m before and behind it.
func _doors() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for b: Dictionary in _buildings():
		for w: Dictionary in (b["walls"] as Array) + (b["parts"] as Array):
			var outer: bool = w.has("side")
			var c: Vector2 = Depot6Works.faces(w) if outer else Vector2(float(w["c"]) - 0.06, float(w["c"]) + 0.06)
			var along_z: bool = (Depot6Works.axis_of(w) if outer else String(w["axis"])) == "z"
			for o: Dictionary in w.get("openings", []):
				if o["kind"] != "door" or o.has("lock"):
					continue
				var h := Depot6Works.hole_of(o)
				var r := Rect2(c.x - 0.6, h[0], c.y - c.x + 1.2, float(h[1]) - float(h[0]))
				out.append(r if along_z else Rect2(r.position.y, r.position.x, r.size.y, r.size.x))
	return out

func _loot(built: Array[AABB]) -> void:
	var seen := 0
	for e: Dictionary in (GameData.load_data("depot6/loot")["depot"] as Array) + (GameData.load_data("depot6/loot_roll")["spots"] as Array):
		if not e.has("pos"):
			continue
		var p := Vector2(e["pos"][0], e["pos"][2])
		if not Rect2(17.5, 51, 8, 30).has_point(p):
			continue
		seen += 1
		for b in built:
			_check(not Rect2(b.position.x, b.position.z, b.size.x, b.size.z).has_point(p), "loot %s lies in %s" % [e["id"], b])
	print("%d loot spots in the canteen and baths" % seen)
	_check(seen >= 15, "only %d loot spots found" % seen)

# A man 0.6 m wide walks from the doors to the kitchen, the telephone, the pantry and under every shower (a grid of 5 cm steps).
func _ways(built: Array[AABB]) -> void:
	var rooms: Array[Rect2] = []
	for b: Dictionary in _buildings():
		for r: Dictionary in b["rooms"]:
			if not r.get("closed", false):
				rooms.append(Rect2(r["rect"][0], r["rect"][2], float(r["rect"][1]) - float(r["rect"][0]), float(r["rect"][3]) - float(r["rect"][2])).grow(-BODY))
	rooms = rooms.filter(func(r: Rect2) -> bool: return r.size.x > 0.0)
	var pantry := Rect2(22.54, 68.06, 2.56, 2.1).grow(BODY)    # its walls stand inside the kitchen's rectangle
	var doors: Array[Rect2] = []
	for d in _doors():
		doors.append(d.grow_individual(0, -BODY, 0, -BODY) if d.size.x > d.size.y else d.grow_individual(-BODY, 0, -BODY, 0))
	var can := func(p: Vector2) -> bool:
		if not doors.any(func(d: Rect2) -> bool: return d.has_point(p)):
			if not rooms.any(func(r: Rect2) -> bool: return r.has_point(p)) or (pantry.has_point(p) and not rooms[2].has_point(p)):
				return false
		return not built.any(func(b: AABB) -> bool: return Rect2(b.position.x, b.position.z, b.size.x, b.size.z).grow(BODY - 0.001).has_point(p))
	for way: Array in WAYS:
		var start: Vector2 = way[0]
		var seen := {Vector2i.ZERO: true}
		var todo: Array[Vector2i] = [Vector2i.ZERO]
		while not todo.is_empty():
			var at: Vector2i = todo.pop_back()
			for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				if not seen.has(at + step):
					seen[at + step] = bool(can.call(start + Vector2(at + step) * 0.05))
					if seen[at + step]:
						todo.append(at + step)
		for to: Vector2 in way[1]:
			_check(seen.get(Vector2i(((to - start) / 0.05).round()), false), "no way on foot from %s to %s" % [start, to])

func _box(p: Dictionary) -> AABB:
	var vv: Vector2 = p["vv"]
	var at := Transform3D(Basis(Vector3.UP, atan2(vv.x, vv.y)), Vector3(p["o"].x, p["y"], p["o"].y))
	var box := AABB()
	var first := true
	for m: Dictionary in Depot6Shapes._load(p["set"]).get(p["piece"], []):
		for v in at * (m["pos"] as PackedVector3Array):
			box = AABB(v, Vector3.ZERO) if first else box.expand(v)
			first = false
	_check(not first, "%s has no mesh" % p["piece"])
	return box

func _inside(p: Dictionary, room: Dictionary) -> void:
	var b := _box(p)
	var r: Array = ((Depot6Works.data()["BUILDINGS"] as Array).filter(func(q: Dictionary) -> bool: return q["id"] == room["building"])[0]["rooms"] as Array).filter(func(q: Dictionary) -> bool: return q["id"] == room["id"])[0]["rect"]
	_check(b.position.x > r[0] - INTO and b.end.x < r[1] + INTO and b.position.z > r[2] - INTO and b.end.z < r[3] + (0.2 if p["piece"] == "hatch" else INTO), "%s sticks out of %s: %s" % [p["piece"], room["id"], b])
	_check(b.position.y > room["floor"] - 0.02 and b.end.y < room["ceilings"]["y"], "%s is not between floor and ceiling: %s" % [p["piece"], b])
	if p["piece"] in CHAIRS:
		_check(absf(b.position.y - float(room["floor"])) < 0.03, "%s does not stand on the floor: %.3f" % [p["piece"], b.position.y])
		var foot := Rect2(b.position.x, b.position.z, b.size.x, b.size.z)
		_check(_wanted().any(func(w: AABB) -> bool: return Rect2(w.position.x, w.position.z, w.size.x, w.size.z).grow(0.03).encloses(foot)), "%s stands out of its box: %s" % [p["piece"], b])
	if String(p["piece"]).begins_with("palm"):
		print("palm: %.2f m high, pot and leaves x %.2f..%.2f, z %.2f..%.2f" % [b.size.y, b.position.x, b.end.x, b.position.z, b.end.z])

# Nets hang only at the sides: one slice of a curtain's mesh after another is laid over the window's width.
func _curtains(pieces: Array) -> void:
	for p: Dictionary in pieces:
		if not String(p["piece"]).begins_with("curtain"):
			continue
		var shut := PackedByteArray()
		shut.resize(245)                                       # cm of the window, 2.45 m wide, its middle at x 0 of the piece
		for m: Dictionary in Depot6Shapes._load(p["set"])[p["piece"]]:
			if m["layer"] != "cut":
				continue
			var pos: PackedVector3Array = m["pos"]
			var idx: PackedInt32Array = m["idx"]
			for i in range(0, idx.size(), 3):
				var xs := [pos[idx[i]].x, pos[idx[i + 1]].x, pos[idx[i + 2]].x]
				for c in range(maxi(0, floori((xs.min() + 1.225) * 100.0)), mini(245, ceili((xs.max() + 1.225) * 100.0))):
					shut[c] = 1
		var part := shut.count(1) / 245.0
		print("%s hangs before %.0f%% of its window's width" % [p["piece"], part * 100.0])
		_check(part > 0.05 and part <= COVER, "%s covers %.0f%% of its window" % [p["piece"], part * 100.0])

# The baths' door to the yard, and no other door of the whole place, wears the green paint.
func _green_door() -> void:
	root.get_node("Places").set("autostart", false)
	var place := (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(place)
	await process_frame
	var green: Array[String] = []
	var doors: Array = (place.get("swing_doors") as Depot6Doors).doors
	for d: SwingDoor in doors:
		var coats := 0
		for mi: MeshInstance3D in d.find_children("*", "MeshInstance3D", true, false):
			var m := mi.get_active_material(0)
			coats += 1 if m != null and m.resource_path == Depot6CanteenRooms.GREEN else 0
		if coats > 0:
			green.append("%s: %d" % [d.middle(), coats])
			_check(coats == 2, "only a part of the green door is green")
			_check(Vector2(d.middle().x, d.middle().z).distance_to(Vector2(19.7, 79.5)) < 0.3, "the green door is at %s" % d.middle())
	print("green doors: %s of %d" % [green, doors.size()])
	_check(green.size() == 1, "%d doors are green" % green.size())
