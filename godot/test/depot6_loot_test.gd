# Headless test of the depot 6 loot (#404, data/depot6/loot.json + loot_roll.json, loot_roll.gd, pickup_spawner.gd, cable_run.gd).
#   godot --headless --path godot -s res://test/depot6_loot_test.gd
# Checks: the day 1 rolls of 300 seeds keep enough cables and loose pieces, each area gets at least the summed minimum of its wall, table and floor groups (#1187); today's roll (#1101) of one fixed seed is
# what lies under place "depot"; EVERY candidate spot of the
# roll, not only today's, is put into the built place: a cable snaps to a wall, the spot is inside a building, clear of the
# hall props, the piece rests on the floor under it (#666) and a player can get there (the walkable mesh from the gate; on
# the upper floors a walk from today's fixed spots); the new ones are not under wagons, machines or furniture. Tearing a
# cable puts it in the bag and a new visit no longer shows it. Prints "DEPOT6 LOOT OK" (exit 0) or "DEPOT6 LOOT FAIL: <reason>" (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const CableScript := preload("res://scripts/cable_run.gd")
const PickupScript := preload("res://scripts/pickup_item.gd")
const SpawnerScript := preload("res://scripts/pickup_spawner.gd")
const LootRoll := preload("res://scripts/loot_roll.gd")
const GATE := Vector3(31.5, 0, 33)
const CELL := 0.25   # m, the walk over the upper floors
# A new save draws its worldSeed with randi(): the scene part takes this one, the limits are swept over SWEEP (#1187).
const SEED := 4242
const SWEEP := 300
const CABLES := [20, 25]   # the fewest and the most the wall groups of loot_roll.json add up to
const LOOSE := [115, 140]  # the sweep's 120-135 with 5 to spare on each side
const BAGS := [2.0, 5.0]   # weight of all the cables, in full bags

var _fails: Array[String] = []

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	_run()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _limits(cables: int, loose: int, kg: float, bag: float, tag: String) -> void:
	_check(cables >= CABLES[0] and cables <= CABLES[1], "%s%d cables (want %d-%d)" % [tag, cables, CABLES[0], CABLES[1]])
	_check(loose >= LOOSE[0] and loose <= LOOSE[1], "%s%d loose pieces (want %d-%d)" % [tag, loose, LOOSE[0], LOOSE[1]])
	_check(kg > BAGS[0] * bag and kg < BAGS[1] * bag, "%scables weigh %.1f kg (bag %.1f): want %d-%d bags" % [tag, kg, bag, BAGS[0], BAGS[1]])

# The roll alone, no scene: a sample of SWEEP seeds, each on day 1 (not a proof for every seed or day).
func _sweep(items: Dictionary, bag: float) -> void:
	var d := LootRoll.data()
	var spot_of := {}
	for c: Dictionary in LootRoll.candidates(d):
		spot_of[c["id"]] = c
	var wanted := {}  # "area kind" -> {min: fewest pieces of its groups, items}; heavy and floor spots are one kind.
	# Groups that share an area and a kind are counted together, so one of them rolling high can hide another one short.
	for g: Dictionary in d["rules"]["groups"]:
		var key: String = "%s %s" % [g["area"], "floor" if g["on"] == "heavy" else g["on"]]
		var w: Dictionary = wanted.get_or_add(key, {"min": 0, "items": {}})
		w["min"] += int(g["n"][0])
		(w["items"] as Dictionary).merge(g["items"])
	var low := [INF, INF, INF]
	var high := [-INF, -INF, -INF]
	for world_seed in range(1, SWEEP + 1):
		var cables := 0
		var loose := 0
		var kg := 0.0
		var placed := {}
		for e: Dictionary in LootRoll.roll(d, world_seed, 1):
			if not e.has("box"):
				var c: Dictionary = spot_of[String(e["id"]).get_slice("@", 0)]
				var key: String = "%s %s" % [c["area"], "wall" if c["wall"] else ("table" if c["table"] else "floor")]
				if wanted.has(key) and (wanted[key]["items"] as Dictionary).has(e["item"]):
					placed[key] = int(placed.get(key, 0)) + 1
			if e.has("spot"):
				cables += 1
				kg += float(items[e["item"]]["weightKg"])
			elif not e.has("box"):
				loose += 1
		_limits(cables, loose, kg, bag, "seed %d: " % world_seed)
		for key: String in wanted:
			_check(int(placed.get(key, 0)) >= int(wanted[key]["min"]), "seed %d: %d pieces for the %s groups (want %d)" % [world_seed, placed.get(key, 0), key, wanted[key]["min"]])
		var got := [float(cables), float(loose), kg]
		for i in 3:
			low[i] = minf(low[i], got[i])
			high[i] = maxf(high[i], got[i])
	print("DEPOT6 LOOT sweep of %d seeds: %d-%d cables, %d-%d loose, cables %.1f-%.1f kg = %.2f-%.2f bags" % [SWEEP, low[0], high[0], low[1], high[1], low[2], high[2], low[2] / bag, high[2] / bag])

func _load() -> Node3D:
	var b: Node3D = (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(b)
	await physics_frame
	return b

func _spots(b: Node3D) -> Array:
	return b.get_node("Loot").get_children()

# Puts a piece on every candidate spot (the longest cable on walls, the biggest thing the spot may hold elsewhere) and
# checks each, so no night can roll a bad place.
func _every_candidate(b: Node3D, runs: Dictionary) -> void:
	var data := LootRoll.data()
	var spots := LootRoll.candidates(data)
	var fixed := {}
	for e in data["spots"]:
		fixed[e["id"]] = true
	var entries := []
	var seen := {}
	for c: Dictionary in spots:
		_check(not seen.has(c["id"]), "two candidate spots with the id " + str(c["id"]))
		seen[c["id"]] = true
		var item := "telephone_cable"
		if not c["wall"]:
			item = "traction_motor" if c["cart"] else ("scrap_beam" if c["heavy"] else ("bandage" if c["table"] else "telephone_cable"))
		var e: Dictionary = (c["src"] as Dictionary).duplicate()
		e["item"] = item
		e["id"] = "cand_" + str(c["id"])
		entries.append(e)
	var walls := []
	for z in b.zones.values():
		for bx in z.boxes:
			if absf(float(bx[2])) < 0.001 and absf(float(bx[3])) < 0.001:
				walls.append([bx[0], bx[1]])
	for n in b.get_node("Loot").get_children() + b.get_node("Stones").get_children():
		n.free()
	var sp := SpawnerScript.new()
	sp.place_id = "depot"
	sp.spots = entries
	sp.wall_boxes = walls
	sp.rest_on_floor = true
	sp.name = "Candidates"
	b.add_child(sp)
	if not b.nav.ready_ok:
		await b.nav.nav_ready
	await physics_frame

	var rects := []  # the hall / building rectangles the loot must be in
	for it in data["buildings"]:
		var r: Dictionary = it["rect"]
		rects.append(Rect2(r["x0"], r["z0"], r["x1"] - r["x0"], r["z1"] - r["z0"]))
	var prop_boxes := []
	for id in b.halls["boxes"]:
		prop_boxes.append_array(b.halls["boxes"][id])
	var meshes := []
	for m in b.find_children("*", "MeshInstance3D", true, false):
		var path := String(b.get_path_to(m))
		if m.name == "BasinWater":  # it is gone before these pieces can be taken (#1125, depot6_water_valve_test.gd)
			continue
		if m.mesh != null and not sp.is_ancestor_of(m) and not path.begins_with("Nav"):
			meshes.append([m.global_transform, m.global_transform * m.mesh.get_aabb(), m.mesh])
	var pits := Depot6Levels.machine_pits(GameData.load_data("depot6/levels"))
	var upper := _upper_walk(b, spots, fixed)
	var kinds := {}
	for i in spots.size():
		var c: Dictionary = spots[i]
		var n: Node3D = sp.get_child(i)
		var at := n.position
		var tag := "spot %s at (%.1f, %.1f, %.1f)" % [c["id"], at.x, at.y, at.z]
		var fresh: bool = not fixed.has(c["id"])
		kinds["wall" if c["wall"] else "floor"] = int(kinds.get("wall" if c["wall"] else "floor", 0)) + 1
		var stand := at
		if c["wall"]:
			_check(n.snapped, tag + " did not snap to a wall")
			_check(n.position.y == 0.0 and absf(n.normal.length() - 1.0) < 0.01, tag + " bad placement")
			var inside := false
			for r: Rect2 in rects:
				inside = inside or r.grow(0.4).has_point(Vector2(at.x, at.z))
			_check(inside, tag + " is outside every building")
			# footprint of the run along the wall, 0.5 m into the room
			var along := Vector2(-n.normal.z, n.normal.x)
			var half := float(runs.get(n.item_id, 1.7)) * 0.5
			var ctr := Vector2(at.x, at.z) + Vector2(n.normal.x, n.normal.z) * 0.25
			var reach_x := absf(along.x) * half + absf(n.normal.x) * 0.25
			var reach_z := absf(along.y) * half + absf(n.normal.z) * 0.25
			var fp := Rect2(ctr - Vector2(reach_x, reach_z), Vector2(reach_x, reach_z) * 2.0)
			for bx in prop_boxes:
				var s: Vector3 = bx[1]
				var p: Vector3 = bx[0]
				if p.y - s.y * 0.5 < 2.0 and p.y + s.y * 0.5 > 0.3 and Rect2(p.x - s.x * 0.5, p.z - s.z * 0.5, s.x, s.z).intersects(fp):
					_fails.append(tag + " is covered by a prop at (%.1f, %.1f)" % [p.x, p.z])
					break
			if fresh:  # seen from the room: the wall itself, no machine or rack before it
				var h: float = float(c["src"]["h"])
				for a: float in [-0.9, 0.0, 0.9]:
					var from: Vector3 = Vector3(at.x, h, at.z) + Vector3(-n.normal.z, 0, n.normal.x) * a + n.normal * 0.8
					var far := _hit(meshes, from, -n.normal, 1.2)
					_check(far > 0.65 and far < 0.9, tag + " has %.2f m of clear wall before it, want 0.8" % far)
			stand = at + n.normal * 0.7
		else:
			var inside := false
			for r: Rect2 in rects:
				inside = inside or r.grow(-0.5).has_point(Vector2(at.x, at.z))
			_check(inside, tag + " is not inside a building")
			for bx in prop_boxes:
				var s: Vector3 = bx[1]
				var p: Vector3 = bx[0]
				if absf(p.y - at.y) < s.y * 0.5 + 0.5 and p.y - s.y * 0.5 < at.y + 0.5 and Rect2(p.x - s.x * 0.5 - 0.4, p.z - s.z * 0.5 - 0.4, s.x + 0.8, s.z + 0.8).has_point(Vector2(at.x, at.z)):
					_fails.append(tag + " is inside a prop at (%.1f, %.1f)" % [p.x, p.z])
					break
			# it lies on what is drawn under it (#666): not sunk more than 1 cm, not floating more than 3 cm
			var own: MeshInstance3D = n.find_children("*", "MeshInstance3D", false, false)[0]
			var bottom: float = (own.global_transform * own.mesh.get_aabb()).position.y
			var floor_y := bottom + 0.3 - _hit(meshes, Vector3(at.x, bottom + 0.3, at.z), Vector3.DOWN, 2.5)
			var gap := bottom - floor_y
			_check(gap > -0.01 and gap < 0.03, "%s: bottom %.3f, floor %.3f" % [tag, bottom, floor_y])
			if fresh:  # nothing over it: not under a wagon, a machine or a table
				for off: Vector2 in [Vector2.ZERO, Vector2(0.2, 0.2), Vector2(-0.2, 0.2), Vector2(0.2, -0.2), Vector2(-0.2, -0.2)]:
					var down := _hit(meshes, Vector3(at.x + off.x, at.y + 2.2, at.z + off.y), Vector3.DOWN, 3.0)
					_check(down >= INF or at.y + 2.2 - down < floor_y + 0.04, "%s has something %.2f m over the floor above it" % [tag, at.y + 2.2 - down - floor_y])
		var works := Depot6Works.rects().any(func(q: Dictionary) -> bool: return stand.x > q["x0"] and stand.x < q["x1"] and stand.z > q["z0"] and stand.z < q["z1"])
		if String(c["src"].get("area", "")).begins_with("high"):  # guards do not climb ladders: it lies on a walkway, depot6_levels_test.gd checks the way up
			_check((GameData.load_data("depot6/levels")["ELEVATED"] as Array).any(func(e: Dictionary) -> bool: return is_equal_approx(float(e["h"]), float(c["pos"][1])) and minf(Depot6Levels.rect(e["rect"]).size.x, Depot6Levels.rect(e["rect"]).size.y) > 0.6 and Depot6Levels.rect(e["rect"]).grow(-0.25).has_point(Vector2(stand.x, stand.z))), tag + " lies on no walkway")
		elif stand.y > 2.0 and not works:  # the guards' mesh climbs the stairs of the new works buildings (#1163)
			var ok := false
			for p: Vector2 in upper.get(snappedf(float(c["pos"][1]), 0.1), []):
				ok = ok or p.distance_to(Vector2(stand.x, stand.z)) < 0.8
			_check(ok, tag + " cannot be walked to on its floor")
		else:
			for r: Rect2 in pits:  # the guards' mesh leaves pits out: ask for the way to the top of the ramp, depot6_levels_test walks the rest
				if stand.y < -1.0 and r.has_point(Vector2(stand.x, stand.z)):
					stand = Vector3(r.position.x - 0.6, 0.0, stand.z)
			var way: PackedVector3Array = b.nav.path(GATE, stand)
			var end: Vector3 = way[way.size() - 1] if not way.is_empty() else Vector3(999, 0, 999)
			_check(Vector2(end.x - stand.x, end.z - stand.z).length() < 1.2 and absf(end.y - stand.y) < 1.3, "%s: the way from the gate ends at %s" % [tag, end])
	print("DEPOT6 LOOT candidates: %d checked %s" % [spots.size(), kinds])
	sp.free()

# Distance to the nearest drawn surface along `dir`, INF if none within `far`.
var _tris := {}
func _hit(meshes: Array, from: Vector3, dir: Vector3, far: float) -> float:
	var best := INF
	var end := from + dir * far
	for e in meshes:
		if (e[1] as AABB).intersects_segment(from, end) == null and not (e[1] as AABB).has_point(from):
			continue
		var mesh: Mesh = e[2]
		if not _tris.has(mesh):
			_tris[mesh] = mesh.generate_triangle_mesh()
		if _tris[mesh] == null:
			continue
		var xf: Transform3D = e[0]
		var inv := xf.affine_inverse()
		var hit: Dictionary = _tris[mesh].intersect_ray(inv * from, inv.basis * dir)
		if not hit.is_empty():
			var d := from.distance_to(xf * (hit["position"] as Vector3))
			if d <= far:
				best = minf(best, d)
	return best

# The walkable mesh has no upper floors: flood each of them with a player-sized capsule from the fixed loot spots that
# were there before (depot6_office_test and depot6_workshop_strip_test walk to those rooms). floor y -> cells.
func _upper_walk(b: Node3D, spots: Array, fixed: Dictionary) -> Dictionary:
	var space := b.get_world_3d().direct_space_state
	var cap := CapsuleShape3D.new()
	cap.radius = 0.25
	cap.height = 1.5
	var starts := {}
	for c: Dictionary in spots:
		var y := snappedf(float(c["pos"][1]), 0.1)
		if y > 2.0 and fixed.has(c["id"]) and not c["wall"]:
			if not starts.has(y):
				starts[y] = []
			starts[y].append(Vector2i(roundi(float(c["pos"][0]) / CELL), roundi(float(c["pos"][2]) / CELL)))
	var out := {}
	for y: float in starts:
		var queue: Array = (starts[y] as Array).duplicate()
		var seen := {}
		for k: Vector2i in queue:
			seen[k] = true
		var cells := []
		while not queue.is_empty():
			var k: Vector2i = queue.pop_back()
			cells.append(Vector2(k) * CELL)
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var n := k + d
				if seen.has(n):
					continue
				seen[n] = true
				var q := PhysicsShapeQueryParameters3D.new()
				q.shape = cap
				q.transform = Transform3D(Basis(), Vector3(n.x * CELL, y + 1.0, n.y * CELL))
				q.collision_mask = 1
				if not space.intersect_shape(q, 1).is_empty():
					continue
				var r := PhysicsRayQueryParameters3D.create(Vector3(n.x * CELL, y + 0.5, n.y * CELL), Vector3(n.x * CELL, y - 0.3, n.y * CELL), 1)
				if not space.intersect_ray(r).is_empty():
					queue.append(n)
		out[y] = cells
	return out

func _run() -> void:
	var gs := root.get_node("GameState")
	gs.state["worldSeed"] = SEED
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
	_check(LootRoll.floor_list().size() == cables.size() + loose.size(), "a piece of the roll was not spawned")
	var kg := 0.0
	var bag: float = gs.bag_capacity()
	for c in cables:
		kg += float(items[c.item_id]["weightKg"])
	_limits(cables.size(), loose.size(), kg, bag, "")
	print("DEPOT6 LOOT: %d cables (%.1f kg = %.1f bags), %d loose" % [cables.size(), kg, kg / bag, loose.size()])
	_sweep(items, bag)

	# tearing one cable: into the bag, gone after a new visit
	(gs.state["tools"] as Array).append("angle_grinder")  # cables[0] may be a thick one (#1211)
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
	# picking a stone must not take a rolled piece with it (#890: both lists used s1..s8)
	b2.get_node("Stones").get_child(2)._on_used()
	b2.queue_free()
	await process_frame
	var b3 := await _load()
	_check(_spots(b3).size() == cables.size() + loose.size() - 1, "picking a stone took a rolled piece with it")
	b3.queue_free()
	await process_frame
	gs.reset_state()
	gs.state["worldSeed"] = SEED   # the boxes are rolled too
	Depot6Doors.start_open = true   # the player opens them with E; the walks go through
	await _every_candidate(await _load(), runs)
	DirAccess.remove_absolute("user://save.json")
	if _fails.is_empty():
		print("DEPOT6 LOOT OK")
		quit(0)
	else:
		for f in _fails:
			print("DEPOT6 LOOT FAIL: ", f)
		quit(1)
