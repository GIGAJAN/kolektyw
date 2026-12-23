# Headless test of the VL10 locomotive under repair in the depot 6 loco hall (#494).
#   godot --headless --path godot -s res://test/depot6_vl10_test.gd
# Checks: the loco and everything round it lies inside the loco hall; section B's body is 0.5 m higher than A's (looking up
# from the pit); a crouched player can crawl through the inspection pit under the WHOLE loco and a standing one fits between
# the bogies under the body; the bogies, rolled-out bogie, jacks, motor stand and trestles are solid; the old covered wagon
# on t6 is gone; the number plates exist; the three meshes have a real shape (pressed ribs, bowed front, arched roof), stay inside the
# body's collider box and inside their triangle budget. Prints "VL10 OK" (exit 0) or "VL10 FAIL: <reason>" (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const HALL := Rect2(-88.0, 57.2, 54.0, 16.0)  # halaLok (interiors.json)
const FEET := -1.39  # pit floor is at -1.4

var _fails: Array[String] = []
var _b: Node3D
var _space: PhysicsDirectSpaceState3D
var _player: CharacterBody3D

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	_run()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _run() -> void:
	_b = (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(_b)
	await physics_frame
	await physics_frame
	_player = _b.get_node("Player") as CharacterBody3D
	_space = root.get_world_3d().direct_space_state
	var v: Dictionary = _b.info["vl10"]
	_check(not v.is_empty(), "the builder did not report a VL10")
	if not v.is_empty():
		_test_place(v)
		_test_pit(v)
		_test_solid(v)
	_test_wagon_gone()
	_test_labels()
	_test_shape()
	if _fails.is_empty():
		print("VL10 OK")
		quit(0)
	else:
		for f in _fails:
			printerr("VL10 FAIL: " + f)
		quit(1)

func _capsule_hits(x: float, z: float, feet: float, height: float) -> bool:
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = height
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	q.transform = Transform3D(Basis.IDENTITY, Vector3(x, feet + height / 2.0, z))
	q.exclude = [_player.get_rid()]
	return not _space.intersect_shape(q, 1).is_empty()

# First hit of a ray, or an empty dictionary.
func _ray(a: Vector3, b: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b)
	q.exclude = [_player.get_rid()]
	return _space.intersect_ray(q)

func _hit_y(x: float, z: float, from_y: float, to_y: float) -> float:
	var h := _ray(Vector3(x, from_y, z), Vector3(x, to_y, z))
	return (h["position"] as Vector3).y if not h.is_empty() else NAN

func _test_place(v: Dictionary) -> void:
	var r: Rect2 = v["bounds"]
	_check(HALL.encloses(r), "the loco and its props stick out of the loco hall: %s" % str(r))
	print("loco footprint %s (hall %s)" % [str(r), str(HALL)])
	# section B hangs 0.5 m higher than A: the bottom of the body collider
	_check(absf((float(v["body_B"]) - float(v["body_A"])) - 0.5) < 0.001, "B is not 0.5 m above A")
	var z := float((v["centre"] as Vector2).y)
	var xa := float((v["centre"] as Vector2).x) - 8.2
	var xb := float((v["centre"] as Vector2).x) + 8.2
	# look up from inside the pit between the bogies: the body's underside
	var ya := _hit_y(xa, z, -1.2, 3.0)
	var yb := _hit_y(xb, z, -1.2, 3.0)
	print("under-side of A at %.2f, of B at %.2f" % [ya, yb])
	_check(not is_nan(ya) and not is_nan(yb) and absf((yb - ya) - 0.5) < 0.01, "B is not 0.5 m higher than A over the pit (%.2f / %.2f)" % [ya, yb])
	_check(absf(ya - (float(v["rt"]) + 1.05)) < 0.01, "A's underside is not at rail top + 1.05 (%.2f)" % ya)

func _test_pit(v: Dictionary) -> void:
	var z := float((v["centre"] as Vector2).y)
	var x := -77.0
	while x <= -43.0:
		_check(not _capsule_hits(x, z, FEET, 1.17), "a crouched player is blocked in the pit at x=%.1f" % x)
		x += 0.5
	# standing between the bogies under the body: A (pivots at -72.5 and -63.9), and under B east of its west bogie
	for sx in [-68.2, -50.0, -46.0]:
		_check(not _capsule_hits(sx, z, FEET, 1.82), "a standing player does not fit under the body at x=%.1f" % sx)
	# under a bogie the pit is still open for a crouched player, but a standing one hits the bogie (so the bogie is solid)
	_check(_capsule_hits(-72.5, z, FEET, 1.82), "a standing player fits through a bogie (it is not solid)")

func _test_solid(v: Dictionary) -> void:
	var rt := float(v["rt"])
	var z := float((v["centre"] as Vector2).y)
	for x in v["bogies"]:
		# a ray along z at wheel height from the north side: the bogie's side face is at 1.1 m from the track axis
		var h := _ray(Vector3(float(x), rt + 0.6, z + 3.0), Vector3(float(x), rt + 0.6, z))
		_check(not h.is_empty() and absf((h["position"] as Vector3).z - (z + 1.1)) < 0.02, "bogie at x=%.1f is not solid" % x)
	for j in v["jacks"]:
		var y := _hit_y((j as Vector2).x, (j as Vector2).y, 4.0, -0.5)
		_check(not is_nan(y) and y > rt + 1.4, "a jack at %s is not solid" % str(j))
	var m: Vector2 = v["motor"]
	_check(not is_nan(_hit_y(m.x, m.y, 4.0, -0.5)), "the motor stand is not solid")
	var t: Vector2 = v["trestle"]
	_check(not is_nan(_hit_y(t.x, t.y, 4.0, -0.5)), "the trestles are not solid")
	# the body is solid on the sides and the roof
	var xa := float((v["centre"] as Vector2).x) - 8.2
	_check(not _ray(Vector3(xa, 3.0, z + 4.0), Vector3(xa, 3.0, z + 1.0)).is_empty(), "the side of section A is not solid")
	_check(not is_nan(_hit_y(xa, z + 1.0, 8.0, 3.5)), "the roof of section A is not solid")
	# the loco leaves a way along both sides of the track (the hall's 1.7 m corridor aside, a player fits between jack and wall)
	_check(not _capsule_hits(xa, z + 2.2, 0.1, 1.82), "no room to stand beside section A")

func _test_wagon_gone() -> void:
	var rolling := GameData.load_data("depot6/rolling")
	for pl in rolling["placements"]:
		_check(String(pl["track"]) != "t6", "a wagon is still placed on t6 (the VL10 replaces it)")

func _test_labels() -> void:
	_check(Depot6VL10.labels.size() == 2, "expected 2 number plates, have %d" % Depot6VL10.labels.size())
	var found := 0
	for n in _b.get_children():
		for c in n.get_children():
			if c is Label3D and (c as Label3D).text == "ВЛ10-1482":
				found += 1
	_check(found == 2, "expected 2 plate labels in the scene, found %d" % found)

# Real shape, not boxes: each section and the gear is one mesh of few surfaces, inside its budget and the collider box of its body.
func _test_shape() -> void:
	var d := GameData.load_data("depot6/vl10")
	var sec: Dictionary = d["sec"]
	var wall := Depot6VL10Body.X
	for want: Array in [["VL10_A", 10500], ["VL10_B", 10500], ["VL10_gear", 16000]]:
		var mi := _b.find_child(String(want[0]), true, false) as MeshInstance3D
		_check(mi != null, "%s is missing" % want[0])
		if mi == null:
			continue
		var tris := 0
		var ribs := {}    # heights at which something stands as proud as a rib
		var brow := {}    # depths of the front between bumper and eaves
		for s in mi.mesh.get_surface_count():
			var pts: PackedVector3Array = mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
			tris += pts.size() / 3
			for q in pts:
				if absf(absf(q.x) - wall - float(sec["ribs"]["deep"])) < 0.0005 and q.z < 0.0:
					ribs[roundi(q.y * 1000.0)] = true
				if absf(q.y - Depot6VL10Body.EAVE) < 0.0005 and q.z > 7.0:
					brow[roundi(q.z * 100.0)] = true
		print("%s: %d triangles, %d surfaces" % [want[0], tris, mi.mesh.get_surface_count()])
		_check(tris <= int(want[1]), "%s has %d triangles (at most %d)" % [want[0], tris, want[1]])
		_check(mi.mesh.get_surface_count() <= 3, "%s has %d surfaces" % [want[0], mi.mesh.get_surface_count()])
		if want[0] == "VL10_gear":
			continue
		var box := mi.mesh.get_aabb()
		_check(box.position.x >= -float(sec["w"]) / 2.0 - 0.001 and box.end.x <= float(sec["w"]) / 2.0 + 0.001, "%s is wider than its collider: %s" % [want[0], box])
		_check(box.position.z >= -float(sec["half"]) - 0.001 and box.end.z <= float(sec["buffer"]["tip"]) + 0.001, "%s is longer than its colliders: %s" % [want[0], box])
		_check(ribs.size() >= int(sec["ribs"]["n"]) * 2, "%s: only %d edges of pressed ribs" % [want[0], ribs.size()])
		_check(brow.size() >= 4, "%s: the front is a flat board" % want[0])
