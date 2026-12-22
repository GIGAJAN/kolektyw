# Headless test of the depot 6 loot (#404, data/depot6/loot.json, pickup_spawner.gd, cable_run.gd).
#   godot --headless --path godot -s res://test/depot6_loot_test.gd
# Checks: enough cables and loose pieces under place "depot"; every cable snapped to a wall; every spot is inside a building
# and clear of the hall props; every loose piece rests on the floor under it (#666); the cables together weigh more than twice a bag; tearing one puts it in the bag and a new
# visit no longer shows it. Prints "DEPOT6 LOOT OK" (exit 0) or "DEPOT6 LOOT FAIL: <reason>" (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const CableScript := preload("res://scripts/cable_run.gd")
const PickupScript := preload("res://scripts/pickup_item.gd")

var _fails: Array[String] = []

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	_run()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _load() -> Node3D:
	var b: Node3D = (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(b)
	await physics_frame
	return b

func _spots(b: Node3D) -> Array:
	return b.get_node("Loot").get_children()

func _floor_below(meshes: Array, from: Vector3) -> float:
	var best := -INF
	for e in meshes:
		var box: AABB = e[1]
		if from.x < box.position.x or from.x > box.end.x or from.z < box.position.z or from.z > box.end.z or box.position.y > from.y:
			continue
		var xf: Transform3D = e[0]
		var f: PackedVector3Array = (e[2] as Mesh).get_faces()
		for i in range(0, f.size(), 3):
			var hit: Variant = Geometry3D.ray_intersects_triangle(from, Vector3.DOWN, xf * f[i], xf * f[i + 1], xf * f[i + 2])
			if hit != null:
				best = maxf(best, (hit as Vector3).y)
	return best

func _run() -> void:
	var gs := root.get_node("GameState")
	var b := await _load()
	var items: Dictionary = GameData.load_data("items")["ITEMS"]
	var runs: Dictionary = GameData.load_data("cableSpots")["CABLE_SPOTS"]["runLength"]
	var cables := []
	var loose := []
	for n in _spots(b):
		if n is CableScript:
			cables.append(n)
		elif n is PickupScript:
			loose.append(n)
	_check(cables.size() >= 16 and cables.size() <= 20, "%d cables (want 16-20)" % cables.size())
	_check(loose.size() >= 8 and loose.size() <= 38, "%d loose pieces (want 8-38)" % loose.size())
	_check(GameData.load_data("depot6/loot")["depot"].size() == cables.size() + loose.size(), "a spot of loot.json was not spawned")
	var kg := 0.0
	var bag: float = gs.bag_capacity()
	for c in cables:
		kg += float(items[c.item_id]["weightKg"])
	_check(kg > 2.0 * bag and kg < 3.6 * bag, "cables weigh %.1f kg (bag %.1f): want 2-3.6 bags" % [kg, bag])
	print("DEPOT6 LOOT: %d cables (%.1f kg = %.1f bags), %d loose" % [cables.size(), kg, kg / bag, loose.size()])

	var rects := []  # the hall / building rectangles the loot must be in
	for it in GameData.load_data("depot6/buildings")["ITEMS"]:
		var r: Dictionary = it["rect"]
		rects.append([String(it["id"]), Rect2(r["x0"], r["z0"], r["x1"] - r["x0"], r["z1"] - r["z0"])])
	var prop_boxes := []
	for id in b.halls["boxes"]:
		prop_boxes.append_array(b.halls["boxes"][id])
	for c in cables:
		var tag := "cable %s at (%.1f, %.1f)" % [c.spot_id, c.position.x, c.position.z]
		_check(c.snapped, tag + " did not snap to a wall")
		_check(c.position.y == 0.0 and absf(c.normal.length() - 1.0) < 0.01, tag + " bad placement")
		var inside := false
		for r in rects:
			inside = inside or (r[1] as Rect2).grow(0.4).has_point(Vector2(c.position.x, c.position.z))
		_check(inside, tag + " is outside every building")
		# footprint of the run along the wall, 0.5 m into the room
		var along := Vector2(-c.normal.z, c.normal.x)
		var half := float(runs.get(c.item_id, 1.7)) * 0.5
		var ctr := Vector2(c.position.x, c.position.z) + Vector2(c.normal.x, c.normal.z) * 0.25
		var fp := Rect2(ctr - Vector2(absf(along.x) * half + absf(c.normal.x) * 0.25, absf(along.y) * half + absf(c.normal.z) * 0.25), Vector2(absf(along.x) * half * 2.0 + absf(c.normal.x) * 0.5, absf(along.y) * half * 2.0 + absf(c.normal.z) * 0.5))
		for bx in prop_boxes:
			var s: Vector3 = bx[1]
			var p: Vector3 = bx[0]
			if p.y - s.y * 0.5 < 2.0 and p.y + s.y * 0.5 > 0.3 and Rect2(p.x - s.x * 0.5, p.z - s.z * 0.5, s.x, s.z).intersects(fp):
				_fails.append(tag + " is covered by a prop at (%.1f, %.1f)" % [p.x, p.z])
				break
	for l in loose:
		var tag := "piece %s at (%.1f, %.1f)" % [l.spot_id, l.position.x, l.position.z]
		var inside := false
		for r in rects:
			inside = inside or (r[1] as Rect2).grow(-0.5).has_point(Vector2(l.position.x, l.position.z))
		_check(inside, tag + " is not inside a building")
		for bx in prop_boxes:
			var s: Vector3 = bx[1]
			var p: Vector3 = bx[0]
			if p.y - s.y * 0.5 < 0.5 and Rect2(p.x - s.x * 0.5 - 0.4, p.z - s.z * 0.5 - 0.4, s.x + 0.8, s.z + 0.8).has_point(Vector2(l.position.x, l.position.z)):
				_fails.append(tag + " is inside a prop at (%.1f, %.1f)" % [p.x, p.z])
				break

	# every loose piece lies on what is drawn under it (#666): not sunk more than 1 cm, not floating more than 3 cm
	var meshes := []
	for m in b.find_children("*", "MeshInstance3D", true, false):
		if m.mesh != null and not b.get_node("Loot").is_ancestor_of(m) and not String(m.name).begins_with("MoonPatch") and not String(b.get_path_to(m)).begins_with("Nav"):
			meshes.append([m.global_transform, m.global_transform * m.mesh.get_aabb(), m.mesh])
	for l in loose:
		var own: MeshInstance3D = l.find_children("*", "MeshInstance3D", false, false)[0]
		var bottom: float = (own.global_transform * own.mesh.get_aabb()).position.y
		var floor_y := _floor_below(meshes, Vector3(l.position.x, bottom + 0.3, l.position.z))
		var gap := bottom - floor_y
		print("DEPOT6 LOOT floor: %s bottom %.3f floor %.3f" % [l.spot_id, bottom, floor_y])
		_check(gap > -0.01 and gap < 0.03, "piece %s: bottom %.3f, floor %.3f" % [l.spot_id, bottom, floor_y])

	# tearing one cable: into the bag, gone after a new visit
	var pick = cables[0]
	var before: float = gs.bag_weight()
	var id: String = pick.spot_id
	pick._on_used()
	_check(is_equal_approx(gs.bag_weight() - before, float(items[pick.item_id]["weightKg"])), "tearing the cable did not fill the bag")
	_check(gs.is_picked("depot", id), "the cable was not marked picked")
	# online the host checks a take against the raid's travel id (#667)
	_check(load("res://scripts/net_loot.gd")._spot_item("depot", id) != "", "the host would refuse this spot in a joint raid")
	b.queue_free()
	await process_frame
	var b2 := await _load()
	var n2 := 0
	for n in _spots(b2):
		if n.get("spot_id") == id:
			n2 += 1
	_check(n2 == 0, "a torn cable came back")
	_check(_spots(b2).size() == cables.size() + loose.size() - 1, "wrong number of spots on the second visit")
	# picking a stone must not take a workshop's piece with it (#890: both lists used s1..s8)
	b2.get_node("Stones").get_child(2)._on_used()
	b2.queue_free()
	await process_frame
	var b3 := await _load()
	_check(_spots(b3).any(func(n: Node) -> bool: return n.get("spot_id") == "s3"), "picking stone 3 took the workshop piece s3 with it")
	b3.queue_free()
	DirAccess.remove_absolute("user://save.json")
	if _fails.is_empty():
		print("DEPOT6 LOOT OK")
		quit(0)
	else:
		for f in _fails:
			print("DEPOT6 LOOT FAIL: ", f)
		quit(1)
