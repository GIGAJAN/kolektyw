# The inside of the bogie hall of depot 6 (#1277, scripts/depot6/depot6_bogie_inside.gd).
#   godot --headless --path godot -s res://test/depot6_bogie_inside_test.gd
# Checks: the lathe and every wheelset stand on what is under them, every collider is inside the hall or its annex, none stands in another or on
# a loot spot, the ajar gate, the ladders and the annex doors are free, ways 1.2 m wide lead to everything, guards find them too, one lamp burns.
# Prints "DEPOT6 BOGIE INSIDE OK" (exit 0) or "DEPOT6 BOGIE INSIDE FAIL: <reason>" (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const HALL := Rect2(-3.7, 26.3, 11.9, 28.4)  # between the inner faces of the walls
const ANNEX_WAY := Rect2(-0.75, 46.0, 1.5, 9.0)
const ROOMS := [Rect2(-1.8, 56.66, 1.7, 2.95), Rect2(0.0, 56.66, 1.7, 2.95)]  # changing room, tool store
const GATE_WAY := Rect2(-4.0, 33.4, 3.0, 3.2)  # the gate that stands ajar
const ROOM_DEEP := 0.47  # m: furniture on one wall only
const LADDER_FOOT := 0.8
const WAY := 1.2  # m
const STEP := 0.1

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
	var d := GameData.load_data("depot6/bogie_inside")
	var fl := float(b.cfg["floorH"])
	var boxes: Array = b.works["bogieInside"]["boxes"]
	_check(boxes.size() >= (d["props"] as Array).size(), "%d colliders for %d props" % [boxes.size(), (d["props"] as Array).size()])
	var ladders: Array = (GameData.load_data("depot6/levels")["LADDERS"] as Array).filter(func(l: Dictionary) -> bool: return HALL.encloses(Depot6Levels.rect(l["rect"])))
	_check(ladders.size() == 2, "%d ladders in the hall" % ladders.size())
	var loot: Array = (GameData.load_data("depot6/loot_roll")["spots"] as Array).map(func(s: Dictionary) -> Vector2: return Vector2(s["pos"][0], s["pos"][2])).filter(_inside)
	_check(loot.size() > 5, "%d loot spots in the hall" % loot.size())
	var placed: Array[AABB] = []
	for q: Array in boxes:
		var c: Vector3 = q[0]
		var s: Vector3 = q[1]
		var r := Rect2(c.x - s.x / 2.0, c.z - s.z / 2.0, s.x, s.z)
		_check(HALL.encloses(r) or ROOMS.any(func(o: Rect2) -> bool: return o.encloses(r) and r.size.x <= ROOM_DEEP), "a collider stands out of the hall: %s" % r)
		_check(not ANNEX_WAY.intersects(r), "the way to the annex door is blocked: %s" % r)
		_check(not GATE_WAY.intersects(r), "the gate that stands ajar is blocked: %s" % r)
		for l: Dictionary in ladders:
			_check(not Depot6Levels.rect(l["rect"]).grow(LADDER_FOOT).intersects(r), "a ladder is blocked: %s" % r)
		for s2: Vector2 in loot:
			_check(not r.grow(0.3).has_point(s2), "the loot spot %s is under a prop: %s" % [s2, r])
		var solid := AABB(c - s / 2.0, s)
		for o in placed:
			_check(not o.grow(-0.01).intersects(solid), "two props stand in each other: %s, %s" % [o, solid])
		placed.append(solid)
	var trusses: Array = b.works["bogieInside"]["trusses"]
	_check(trusses.size() == (d["trusses"]["z"] as Array).size() and trusses.all(func(t: AABB) -> bool: return t.position.y >= 7.1 and t.end.y < 8.9), "the roof trusses leave their place under the roof (7.1 to 8.9 m): %s" % [trusses])
	var lamp := b.get_node_or_null("BogieLamp") as Depot6BogieLamp
	for i in 30:
		await process_frame
	_check(lamp != null and lamp.light != null and lamp.light.has_meta("bogie_lamp") and lamp.ticks > 0, "the lamp over the lathe does not flicker or tick: %s" % [lamp])
	var deck := AABB(Vector3(-2.3, 5.6, 44.4), Vector3(9.1, 1.9, 1.2))  # the crane walkway and a standing player on it
	_check(trusses.all(func(t: AABB) -> bool: return not t.intersects(deck)), "a roof truss hangs over the crane walkway: %s" % [trusses])
	_ways(b, loot.filter(HALL.has_point), ladders)
	var stood := _shapes(b).filter(func(p: Dictionary) -> bool: return String(p["piece"]).begins_with("wheel") and HALL.has_point(Vector2(p["pos"].x, p["pos"].z)))
	var wanted: Array = (d["props"] as Array).filter(func(p: Dictionary) -> bool: return String(p["k"]).contains("wheel"))
	_check(stood.size() == wanted.size(), "%d machines and wheelsets for %d in the data" % [stood.size(), wanted.size()])
	for w: Dictionary in wanted:
		var at := Vector2(w["x"], w["z"])
		var feet: Array = stood.map(func(p: Dictionary) -> AABB: return Transform3D(Basis(Vector3.UP, p["yaw"]), p["pos"]) * (p["layer"]["bounds"] as AABB)).filter(func(q: AABB) -> bool:
			return Vector2(q.get_center().x, q.get_center().z).distance_to(at) < 0.3)
		_check(feet.size() == 1, "%s at %s is not where the data puts it" % [w["k"], at])
		for q: AABB in feet:
			_check(absf(q.position.y - fl - float(w.get("y", 0.0))) < 0.03, "%s at %s: its foot is at %.3f" % [w["k"], at, q.position.y])
	var lights := b.find_children("*", "Light3D", true, false).filter(func(l: Node3D) -> bool: return HALL.has_point(Vector2(l.global_position.x, l.global_position.z)) and not b.get_node("Player").is_ancestor_of(l) and l.global_position.y < 7.0)
	_check(lights.size() == 1 and lights[0].has_meta("bogie_lamp"), "one lamp wanted in the hall, found %s" % [lights])
	var nav: Depot6Nav = b.nav
	if not nav.ready_ok:
		await nav.nav_ready
	for i in 3:
		await physics_frame
	for to: Vector3 in [Vector3(4.25, 0.1, 51.95), Vector3(4.1, 0.1, 47.9), Vector3(0, 0.1, 54.0), Vector3(2.0, 0.1, 50.0), Vector3(7.3, 0.1, 50.5), Vector3(7.2, 0.1, 31.5), Vector3(7.2, 0.1, 38.5), Vector3(7.2, 0.1, 46.0), Vector3(1.0, 0.1, 31.5), Vector3(-2.7, 0.1, 47.5),
			Vector3(-0.8, 0.1, 58.6), Vector3(0.7, 0.1, 58.6)]:
		var path := NavigationServer3D.map_get_path(nav.region.get_navigation_map(), Vector3(-6.0, 0.1, 35.7), to, true)
		_check(not path.is_empty() and path[-1].distance_to(to) < 0.5, "no way to %s, it ends at %s" % [to, path[-1] if not path.is_empty() else "nothing"])
	if _fails.is_empty():
		print("DEPOT6 BOGIE INSIDE OK")
		quit(0)
		return
	for f in _fails:
		print("DEPOT6 BOGIE INSIDE FAIL: %s" % f)
	quit(1)

func _inside(p: Vector2) -> bool:
	return HALL.has_point(p) or ROOMS.any(func(o: Rect2) -> bool: return o.has_point(p))

# From the ajar gate a disc WAY wide must roll to every ladder, loot spot, the annex door and the row along the east windows.
func _ways(b: Node, loot: Array, ladders: Array) -> void:
	var walls: Array[Rect2] = []
	for zn: String in b.zones:
		for q: Array in (b.zones[zn] as Depot6Zone).boxes:
			var c: Vector3 = q[0]
			var s: Vector3 = q[1]
			var r := Rect2(c.x - s.x / 2.0, c.z - s.z / 2.0, s.x, s.z)
			if r.intersects(HALL.grow(0.5)) and c.y + s.y / 2.0 > 0.35 and c.y - s.y / 2.0 < 1.8:
				walls.append(r)
	var free := func(p: Vector2) -> bool:
		return HALL.has_point(p) and walls.all(func(r: Rect2) -> bool: return p.distance_to(p.clamp(r.position, r.end)) > WAY / 2.0 - 0.011)
	var seen := {Vector2i(roundi(-2.5 / STEP), roundi(35.0 / STEP)): true}
	var todo: Array = seen.keys()
	while not todo.is_empty():
		var at: Vector2i = todo.pop_back()
		for way: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if not seen.has(at + way) and free.call(Vector2(at + way) * STEP):
				seen[at + way] = true
				todo.append(at + way)
	print("a %.1f m wide way reaches %.1f m2 of the hall" % [WAY, seen.size() * STEP * STEP])
	var goals: Array = loot + ladders.map(func(l: Dictionary) -> Vector2: return Depot6Levels.rect(l["rect"]).get_center()) + [Vector2(0.0, 53.9), Vector2(6.2, 28.0), Vector2(6.2, 35.0)]
	for g: Vector2 in goals:
		_check(seen.keys().any(func(k: Vector2i) -> bool: return (Vector2(k) * STEP).distance_to(g) < 1.0), "no way %.1f m wide to %s" % [WAY, g])

func _shapes(b: Node) -> Array:
	return (b.zones["worksBogie"] as Depot6Zone).shapes
