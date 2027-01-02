# The dining hall of the works canteen (#1280): every piece of data/depot6/canteen_rooms.json stands there, on the floor and inside the room;
# the colliders are the wanted ones and no others; both doors stay free; the big windows stay mostly open behind their curtains.
#   godot --headless --path godot -s res://test/depot6_canteen_rooms_test.gd
# Prints "CANTEEN ROOMS OK" (exit 0) or "CANTEEN ROOMS FAIL: <reason>" (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const WANT := [AABB(Vector3(18.8, 0, 53.9), Vector3(1.2, 0.8, 1.8)), AABB(Vector3(18.05, 0, 51.6), Vector3(0.5, 0.8, 0.5))]  # the sample's table and palm
const PIECES := {"panel_west": 1, "panel_south": 1, "radiator": 2, "table_a": 1, "table_things": 1, "chair_a": 3, "chair_b": 1, "palm": 1}
const COVER := 0.45      # the most of a window's width that curtains may hang before
const INTO := 0.012      # m a back or the foot of a bracket may lie in the wall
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
	var room: Dictionary = Depot6CanteenRooms.data()["ROOMS"][0]
	var count := {}
	for p: Dictionary in got["pieces"]:
		count[p["piece"]] = int(count.get(p["piece"], 0)) + 1
		_inside(p, room)
	for k: String in PIECES:
		_check(int(count.get(k, 0)) >= PIECES[k], "%s: %d stand there, %d wanted" % [k, int(count.get(k, 0)), PIECES[k]])
	_curtains(got["pieces"])
	var holder := Node3D.new()
	root.add_child(holder)
	var built: Array[AABB] = []
	for s: CollisionShape3D in zone.finish(holder, 0.0, 0.0).find_children("*", "CollisionShape3D", true, false):
		var size: Vector3 = (s.shape as BoxShape3D).size
		built.append(s.global_transform * AABB(-size * 0.5, size))
	_check(built.size() == (got["solids"] as Array).size(), "%d colliders built, %d wanted" % [built.size(), (got["solids"] as Array).size()])
	for w: AABB in WANT:
		_check(built.any(func(b: AABB) -> bool: return (b.position - w.position).length() < 0.002 and (b.end - w.end).length() < 0.002), "no collider %s" % w)
	for b in built:
		for k: Array in room["keepFree"]:
			_check(not (b.position.x < k[1] and b.end.x > k[0] and b.position.z < k[3] and b.end.z > k[2]), "%s stands before a door %s" % [b, k])
	if _fails.is_empty():
		print("CANTEEN ROOMS OK")
	for f in _fails:
		print("CANTEEN ROOMS FAIL: ", f)
	quit(0 if _fails.is_empty() else 1)

func _box(p: Dictionary) -> AABB:
	var vv: Vector2 = p["vv"]
	var at := Transform3D(Basis(Vector3.UP, atan2(vv.x, vv.y)), Vector3(p["o"].x, p["y"], p["o"].y))
	var box := AABB()
	var first := true
	for m: Dictionary in Depot6Shapes._load(Depot6CanteenRooms.SET).get(p["piece"], []):
		for v in at * (m["pos"] as PackedVector3Array):
			box = AABB(v, Vector3.ZERO) if first else box.expand(v)
			first = false
	_check(not first, "%s has no mesh" % p["piece"])
	return box

func _inside(p: Dictionary, room: Dictionary) -> void:
	var b := _box(p)
	var r: Array = ((Depot6Works.data()["BUILDINGS"] as Array).filter(func(q: Dictionary) -> bool: return q["id"] == room["building"])[0]["rooms"] as Array).filter(func(q: Dictionary) -> bool: return q["id"] == room["id"])[0]["rect"]
	_check(b.position.x > r[0] - INTO and b.end.x < r[1] + INTO and b.position.z > r[2] - INTO and b.end.z < r[3] + INTO, "%s sticks out of the hall: %s" % [p["piece"], b])
	_check(b.position.y > room["floor"] - 0.02 and b.end.y < room["ceilings"]["y"], "%s is not between floor and ceiling: %s" % [p["piece"], b])
	if p["piece"] in ["table_a", "chair_a", "chair_b"]:
		_check(absf(b.position.y - room["floor"]) < 0.005, "%s does not stand on the floor: %.3f" % [p["piece"], b.position.y])
		_check(WANT[0].grow(0.03).encloses(AABB(Vector3(b.position.x, 0.1, b.position.z), Vector3(b.size.x, 0.1, b.size.z))), "%s stands out of its box: %s" % [p["piece"], b])
	if p["piece"] == "palm":
		print("palm: %.2f m high, pot and leaves x %.2f..%.2f, z %.2f..%.2f" % [b.size.y, b.position.x, b.end.x, b.position.z, b.end.z])

# Nets hang only at the sides: one slice of a curtain's mesh after another is laid over the window's width.
func _curtains(pieces: Array) -> void:
	for p: Dictionary in pieces:
		if not String(p["piece"]).begins_with("curtain"):
			continue
		var shut := PackedByteArray()
		shut.resize(245)                                       # cm of the window, 2.45 m wide, its middle at x 0 of the piece
		for m: Dictionary in Depot6Shapes._load(Depot6CanteenRooms.SET)[p["piece"]]:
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
