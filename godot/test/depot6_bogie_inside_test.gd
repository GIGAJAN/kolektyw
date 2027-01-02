# The wheel-repair post inside the bogie hall of depot 6 (#1277, scripts/depot6/depot6_bogie_inside.gd).
#   godot --headless --path godot -s res://test/depot6_bogie_inside_test.gd
# Checks: the lathe and both wheelsets stand on what is under them, every collider is inside the hall, none stands in another or on a loot
# spot, the crane walkway's ladders and the way to the annex door are free, guards still find a way to the post, one lamp burns and it is the only one.
# Prints "DEPOT6 BOGIE INSIDE OK" (exit 0) or "DEPOT6 BOGIE INSIDE FAIL: <reason>" (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const HALL := Rect2(-3.7, 26.3, 11.9, 28.4)  # between the inner faces of the walls
const ANNEX_WAY := Rect2(-0.75, 46.0, 1.5, 9.0)
const LADDER_FOOT := 0.8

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
	var loot: Array = (GameData.load_data("depot6/loot_roll")["spots"] as Array).map(func(s: Dictionary) -> Vector2: return Vector2(s["pos"][0], s["pos"][2])).filter(HALL.has_point)
	_check(loot.size() > 5, "%d loot spots in the hall" % loot.size())
	var placed: Array[Rect2] = []
	for q: Array in boxes:
		var c: Vector3 = q[0]
		var s: Vector3 = q[1]
		var r := Rect2(c.x - s.x / 2.0, c.z - s.z / 2.0, s.x, s.z)
		_check(HALL.encloses(r), "a collider stands out of the hall: %s" % r)
		_check(not ANNEX_WAY.intersects(r), "the way to the annex door is blocked: %s" % r)
		for l: Dictionary in ladders:
			_check(not Depot6Levels.rect(l["rect"]).grow(LADDER_FOOT).intersects(r), "a ladder is blocked: %s" % r)
		for s2: Vector2 in loot:
			_check(not r.grow(0.3).has_point(s2), "the loot spot %s is under a prop: %s" % [s2, r])
		for o in placed:
			_check(not o.grow(-0.01).intersects(r), "two props stand in each other: %s, %s" % [o, r])
		placed.append(r)
	var raised := float(d["rails"][0]["h"])
	for want: Array in [["wheel_lathe", fl], ["wheelset_a", fl + raised], ["wheelset_b", fl]]:
		var found := _shapes(b).filter(func(p: Dictionary) -> bool: return p["piece"] == want[0] and HALL.has_point(Vector2(p["pos"].x, p["pos"].z)))
		_check(not found.is_empty(), "no %s in the hall" % want[0])
		for p: Dictionary in found:
			var box: AABB = Transform3D(Basis(Vector3.UP, p["yaw"]), p["pos"]) * (p["layer"]["bounds"] as AABB)
			print("%s: %s" % [want[0], box])
			_check(absf(box.position.y - float(want[1])) < 0.03, "%s: its foot is at %.3f, not %.3f" % [want[0], box.position.y, want[1]])
	var lights := b.find_children("*", "Light3D", true, false).filter(func(l: Node3D) -> bool: return HALL.has_point(Vector2(l.global_position.x, l.global_position.z)) and not b.get_node("Player").is_ancestor_of(l) and l.global_position.y < 7.0)
	_check(lights.size() == 1 and lights[0].has_meta("bogie_lamp"), "one lamp wanted in the hall, found %s" % [lights])
	var nav: Depot6Nav = b.nav
	if not nav.ready_ok:
		await nav.nav_ready
	for i in 3:
		await physics_frame
	for to: Vector3 in [Vector3(4.25, 0.1, 51.95), Vector3(4.1, 0.1, 47.9), Vector3(0, 0.1, 54.0), Vector3(2.0, 0.1, 50.0), Vector3(7.3, 0.1, 50.5)]:
		var path := NavigationServer3D.map_get_path(nav.region.get_navigation_map(), Vector3(-6.0, 0.1, 35.7), to, true)
		_check(not path.is_empty() and path[-1].distance_to(to) < 0.5, "no way to %s, it ends at %s" % [to, path[-1] if not path.is_empty() else "nothing"])
	if _fails.is_empty():
		print("DEPOT6 BOGIE INSIDE OK")
		quit(0)
		return
	for f in _fails:
		print("DEPOT6 BOGIE INSIDE FAIL: %s" % f)
	quit(1)

func _shapes(b: Node) -> Array:
	return (b.zones["worksBogie"] as Depot6Zone).shapes
