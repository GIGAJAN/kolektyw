# The inside of the lorry garages of depot 6 (#1279, scripts/depot6/depot6_garage_inside.gd).
#   godot --headless --path godot -s res://test/depot6_garage_inside_test.gd
# Checks: the lorry stands where the data says and its boxes cover it, no new collider covers a loot spot or leaves the hall, a way
# 0.8 m wide leads from gate 2 to both doors of the partition and to every loot spot, the way behind the tail is free, the painted
# walls leave every gate and door open, one weak lamp burns inside the cab.
# Prints "DEPOT6 GARAGE INSIDE OK" (exit 0) or "DEPOT6 GARAGE INSIDE FAIL: <reason>" (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const HALL := Rect2(17.9, 92.96, 7.2, 19.64)
const BEHIND := Rect2(23.85, 98.0, 0.8, 4.95)  # the passage behind the tail
const DOORS := [[18.65, 19.75, "S"], [23.45, 24.55, "S"]]
const GATES := [95.3, 100.4, 105.5, 110.6]
const STEP := 0.05
const WAY := 0.8  # m: the player is 0.7 wide

var _fails: Array[String] = []

func _initialize() -> void:
	load("res://scripts/depot6/depot6_guards.gd").set("roll_places", false)
	_run()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _run() -> void:
	var b := (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(b)
	for i in 3:
		await physics_frame
	var d := GameData.load_data("depot6/garage_inside")
	var rects: Array[Rect2] = []
	for q: Array in b.works["garageInside"]["boxes"]:
		rects.append(_rect(q))
	_check(rects.size() == (d["solids"] as Array).size() + (d["props"] as Array).size() + (d["tyres"] as Array).size(), "%d colliders" % rects.size())
	var loot: Array = (GameData.load_data("depot6/loot_roll")["spots"] as Array).map(func(s: Dictionary) -> Vector2: return Vector2(s["pos"][0], s["pos"][2])).filter(HALL.has_point)
	for g: Array in [[24.2, 94.4], [24.2, 97.6]]:  # floor loot of bay 1
		loot.append(Vector2(g[0], g[1]))
	_check(loot.size() >= 7, "%d loot spots in the hall" % loot.size())
	for r in rects:
		_check(HALL.encloses(r), "a collider stands out of the hall: %s" % r)
		_check(not BEHIND.intersects(r), "the passage behind the tail is blocked: %s" % r)
		for s: Vector2 in loot:
			_check(not r.grow(0.2).has_point(s), "the loot spot %s is under %s" % [s, r])
	_lorry(b, d, rects)
	_lining(b)
	_ways(b, loot)
	var lights := b.find_children("*", "SpotLight3D", true, false).filter(func(l: Node3D) -> bool: return l.has_meta("garage_lamp"))
	_check(lights.size() == 1, "%d lamps in the garage" % lights.size())
	for l: SpotLight3D in lights:
		_check(l.spot_range <= 2.0 and l.light_energy <= 1.5, "the lamp in the cab lights the room")
		_check(rects[1].has_point(Vector2(l.global_position.x, l.global_position.z)) and l.global_position.y < 2.2, "the lamp hangs outside the cab: %s" % l.global_position)
	for f in _fails:
		print("DEPOT6 GARAGE INSIDE FAIL: %s" % f)
	if _fails.is_empty():
		print("DEPOT6 GARAGE INSIDE OK")
	quit(int(not _fails.is_empty()))

func _rect(q: Array) -> Rect2:
	var c: Vector3 = q[0]
	var s: Vector3 = q[1]
	return Rect2(c.x - s.x / 2.0, c.z - s.z / 2.0, s.x, s.z)

# Corners of the triangles of one baked piece, on the map.
func _points(b: Node, piece: String) -> PackedVector3Array:
	var out := PackedVector3Array()
	for z: Depot6Zone in b.zones.values():
		for p: Dictionary in z.shapes:
			if p["set"] == "garage_in" and p["piece"] == piece:
				var v: PackedVector3Array = Transform3D(Basis(Vector3.UP, p["yaw"]), p["pos"]) * (p["layer"]["pos"] as PackedVector3Array)
				for i: int in p["layer"]["idx"]:
					out.append(v[i])
	return out

func _lorry(b: Node, d: Dictionary, rects: Array[Rect2]) -> void:
	var at := Vector2(d["lorry"]["at"][0], d["lorry"]["at"][1])
	var body := Rect2(at.x - float(d["lorry"]["length"]), at.y - float(d["lorry"]["width"]) / 2.0, d["lorry"]["length"], d["lorry"]["width"])
	var pts := _points(b, "lorry")
	_check(pts.size() > 1000, "no lorry")
	var lo := Vector3.INF
	var hi := -Vector3.INF
	var bare := 0
	for p in pts:
		lo = lo.min(p)
		hi = hi.max(p)
		var q := Vector2(p.x, p.z)
		_check(body.grow(0.06).has_point(q) or p.y < 0.4, "the lorry stands out of its place at %s" % p)  # low: the wheel lying beside it
		bare += int(not rects.any(func(r: Rect2) -> bool: return r.grow(0.13).has_point(q)))
	_check(bare == 0, "%d corners of the lorry have no collider" % bare)
	_check(absf(lo.x - body.position.x) < 0.1 and absf(hi.x - at.x) < 0.1, "the lorry reaches from x %.2f to %.2f" % [lo.x, hi.x])
	_check(hi.y > 2.1 and hi.y < 2.4 and absf(lo.y - 0.1) < 0.03, "the lorry reaches from y %.2f to %.2f" % [lo.y, hi.y])

# No triangle of the painted walls may cross a gate or a door.
func _lining(b: Node) -> void:
	var v := _points(b, "garage_lining")
	_check(v.size() > 60, "no painted walls")
	for i in range(0, v.size(), 3):
		var t := AABB(v[i], Vector3.ZERO).expand(v[i + 1]).expand(v[i + 2])
		if t.end.x < 18.0:
			for g: float in GATES:
				_check(not (t.position.y < 3.55 and t.position.z < g + 1.85 and t.end.z > g - 1.85), "the west wall's paint hangs in the gate at z %.1f" % g)
		if t.end.z < 93.0:
			for o: Array in DOORS:
				_check(not (t.position.y < 2.15 and t.position.x < float(o[1]) - 0.05 and t.end.x > float(o[0]) + 0.05), "the partition's paint hangs in the door at x %.1f" % o[0])

# From the sill of gate 2 a disc WAY wide must roll to both doors and to each loot spot.
func _ways(b: Node, loot: Array) -> void:
	var walls: Array[Rect2] = []
	for z: Depot6Zone in b.zones.values():
		for q: Array in z.boxes:
			var r := _rect(q)
			if r.intersects(HALL.grow(0.6)) and q[0].y + q[1].y / 2.0 > 0.35 and q[0].y - q[1].y / 2.0 < 1.8:
				walls.append(r)
	for q: Array in b.works["garageInside"]["boxes"]:
		walls.append(_rect(q))
	var floor_area := HALL.grow(0.5)
	var free := func(p: Vector2) -> bool:
		return floor_area.has_point(p) and walls.all(func(r: Rect2) -> bool: return p.distance_to(p.clamp(r.position, r.end)) > WAY / 2.0 - 0.011)
	var start := Vector2i(roundi(17.7 / STEP), roundi(101.9 / STEP))
	_check(free.call(Vector2(start) * STEP), "gate 2 is blocked")
	var seen := {start: true}
	var todo: Array = [start]
	while not todo.is_empty():
		var at: Vector2i = todo.pop_back()
		for way: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if not seen.has(at + way) and free.call(Vector2(at + way) * STEP):
				seen[at + way] = true
				todo.append(at + way)
	print("a %.1f m wide way reaches %.1f m2 of the hall" % [WAY, seen.size() * STEP * STEP])
	for g: Vector2 in [Vector2(19.2, 93.5), Vector2(24.0, 93.5)] + loot:
		_check(seen.keys().any(func(k: Vector2i) -> bool: return (Vector2(k) * STEP).distance_to(g) < 0.6), "no way %.1f m wide from gate 2 to %s" % [WAY, g])
