# Headless test of the depot 6 grey-box generator (#376, scripts/depot6/*).
#   godot --headless --path godot -s res://test/depot6_test.gd
# Checks: the scene builds in time, walls block, every door and gate gap is free (capsule of the player fits at 1 m height),
# lintels block above the gaps, the floor and the map edge are there, hall-cell interiors switch with the player,
# partitions of a hidden interior still block, default spawn and the `at=x,z` debug spawn.
# Prints "DEPOT6 OK" (exit 0) or "DEPOT6 FAIL: <reason>" (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const Pal := preload("res://scripts/palette.gd")
# Same limit as depot6_perf.gd and DEPOT6_BUILD.md section 2 (Godot limits, #641): the old 1.5 s was the browser-era number and CI builds the map in 1.4-1.5 s, so it failed at random.
const MAX_BUILD_MS := 30000.0

var _fails: Array[String] = []
var _builder: Node3D
var _player: CharacterBody3D
var _space: PhysicsDirectSpaceState3D

func _initialize() -> void:
	Depot6Doors.start_open = true  # this test walks through the doorways; the doors themselves: doors_test.gd
	DirAccess.remove_absolute("user://save.json")
	_run()

func _fail(why: String) -> void:
	_fails.append(why)

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fail(why)

func _run() -> void:
	var packed := load("res://scenes/places/depot6.tscn") as PackedScene
	if packed == null:
		_fail("cannot load depot6.tscn")
		_finish()
		return
	_builder = packed.instantiate()
	root.add_child(_builder)
	await physics_frame
	await physics_frame
	_player = _builder.get_node("Player") as CharacterBody3D
	_space = root.get_world_3d().direct_space_state

	print("build time %.0f ms (limit %.0f), %d rectangles, %d doors" % [_builder.build_ms, MAX_BUILD_MS, _builder.info["rects"].size(), _builder.info["doors"].size()])
	_check(_builder.build_ms <= MAX_BUILD_MS, "build took %.0f ms (> %.0f)" % [_builder.build_ms, MAX_BUILD_MS])
	_check(_builder.zones.size() >= 10, "too few zones")
	for zn in ["halls", "foundry", "tanks", "office", "strip", "garages", "yard", "shed"]:
		_check(_builder.zone_nodes.has(zn) and (_builder.zone_nodes[zn] as Node3D).get_child_count() > 0, "zone %s is empty" % zn)

	_test_spawn()
	_test_floor_and_edge()
	_test_walls_and_doors()
	_test_fences()
	_test_fence_relief()
	_test_reachable()
	_test_cells()
	_test_group_roof()
	_test_columns()
	_test_foundry()
	_test_warehouse()
	_test_graveyard()
	_test_station_area()
	_test_platform_furniture()
	_test_cobra_lamps()
	_test_rolling_stock()
	_finish()

func _hit(from: Vector3, to: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.exclude = [_player.get_rid()]
	return not _space.intersect_ray(q).is_empty()

# Does the player's capsule (radius 0.35, 1.7 m tall, feet 0.12 above the floor) overlap anything at (x, z)?
func _capsule_blocked(x: float, z: float) -> bool:
	var shape := CapsuleShape3D.new()
	shape.radius = 0.35
	shape.height = 1.7
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = Transform3D(Basis.IDENTITY, Vector3(x, 0.12 + 0.85, z))
	q.exclude = [_player.get_rid()]
	return not _space.intersect_shape(q, WorldLayers.BODY).is_empty()

func _test_spawn() -> void:
	var p := _player.global_position
	_check(absf(p.x - 31.5) < 0.01 and absf(p.z - 33.0) < 0.01, "default spawn is %s, expected the east gate (31.5, 33)" % p)
	var fwd := -_player.global_transform.basis.z
	_check(fwd.x < -0.99, "default spawn should face west (-x), faces %s" % fwd)
	_builder.spawn("at=-60,27")
	p = _player.global_position
	fwd = -_player.global_transform.basis.z
	_check(absf(p.x + 60.0) < 0.01 and absf(p.z - 27.0) < 0.01, "at=-60,27 put the player at %s" % p)
	_check(fwd.z > 0.99, "at= spawn should face +z, faces %s" % fwd)
	_builder.spawn("")
	# The way home: a bike with its "[E] Wsiądź" door and the raid timer stand next to the spawn (test pin on the map).
	var run := _builder.get_node_or_null("RaidRun")
	var door := _builder.get_node_or_null("BikeDoor") as Node3D
	_check(run != null and run.get("running"), "RaidRun missing or not running")
	_check(door != null and door.get("target_place") == "cellar", "BikeDoor to the cellar missing")
	if door != null:
		_check(door.global_position.distance_to(Vector3(31.5, 1, 33)) < 6.0, "the bike door is far from the spawn: %s" % door.global_position)
	_check(absf(_player.global_position.x - 31.5) < 0.01, "spawn() without args should be the gate")

func _test_floor_and_edge() -> void:
	for pt in [Vector2(0, 0), Vector2(31.5, 33), Vector2(-60, 27), Vector2(60, 110), Vector2(-99, -38), Vector2(99, 155)]:
		var q := PhysicsRayQueryParameters3D.create(Vector3(pt.x, 3.0, pt.y), Vector3(pt.x, -3.0, pt.y))
		q.exclude = [_player.get_rid()]
		var h := _space.intersect_ray(q)
		_check(not h.is_empty() and absf((h["position"] as Vector3).y) < 0.01, "no floor at %s" % pt)
	var m: Dictionary = _builder.info["map"]
	_check(_hit(Vector3(m["maxX"] - 2.0, 1, 40), Vector3(m["maxX"] + 2.0, 1, 40)), "no invisible wall at the east map edge")
	_check(_hit(Vector3(10, 1, m["minZ"] + 2.0), Vector3(10, 1, m["minZ"] - 2.0)), "no invisible wall at the south map edge")
	_check(_hit(Vector3(-10, 1, m["maxZ"] - 2.0), Vector3(-10, 1, m["maxZ"] + 2.0)), "no invisible wall at the north map edge")
	_check(_hit(Vector3(m["minX"] + 2.0, 1, 40), Vector3(m["minX"] - 2.0, 1, 40)), "no invisible wall at the west map edge")

func _test_walls_and_doors() -> void:
	# Wagon hall west wall (x -88..-87.6): doors at z 37.9-39.1 and 44.9-46.1, solid in between.
	_check(_hit(Vector3(-91, 1, 41.5), Vector3(-85, 1, 41.5)), "wagon hall west wall does not block at z 41.5")
	_check(_hit(Vector3(-91, 1, 42.5), Vector3(-85, 1, 42.5)), "wagon hall west wall does not block at z 42.5")
	_check(_capsule_blocked(-87.8, 41.5), "capsule query does not see the wagon hall west wall (the door checks below would prove nothing)")
	# A gate in the east wall (x -34, z 32.75..37.25, 5 m high): free at 1 m, the lintel blocks at 6 m.
	_check(not _hit(Vector3(-31, 1, 35), Vector3(-35.2, 1, 35)), "wagon hall east gate is blocked at 1 m")  # a covered wagon stands behind it from x -36 (rolling.json)
	_check(_hit(Vector3(-31, 6, 35), Vector3(-37, 6, 35)), "no lintel above the wagon hall east gate")
	# Every door of the generator (halls, back rooms, garages, huts, shed track gaps) must let the capsule through.
	var doors: Array = _builder.info["doors"]
	var checked := 0
	var leafed := []  # garage gaps that have swing leaves (stage 6c B1): a shut leaf blocks half of them or all, by design
	for gr in _builder.garages["garages"]:
		leafed.append(gr["gap"])
	for w in Depot6Works.data()["BUILDINGS"]:  # so do the gates of the new works buildings that are not wide open (#1163); depot6_works_test.gd walks into every room
		for side: Dictionary in w["walls"]:
			for g: Dictionary in side.get("openings", []):
				if g["kind"] == "gate" and g.get("state", "") in ["shut", "ajar"]:
					leafed.append(Vector2(side["c"], g["at"]) if side["side"] in ["W", "E"] else Vector2(g["at"], side["c"]))
	for d in doors:
		if leafed.any(func(g: Vector2) -> bool: return absf(g.x - float(d["x"])) < 0.05 and absf(g.y - float(d["z"])) < 0.05):
			continue
		if _capsule_blocked(d["x"], d["z"]):
			_fail("door/gate gap at (%.2f, %.2f) is blocked for the player capsule" % [d["x"], d["z"]])
		var n := Vector3(1, 0, 0) if d["axis"] == "z" else Vector3(0, 0, 1)
		var mid := Vector3(d["x"], 1.0, d["z"])
		if _hit(mid - n * 0.5, mid + n * 0.5):
			_fail("1 m ray through the gap at (%.2f, %.2f) hits something" % [d["x"], d["z"]])
		checked += 1
	print("%d door/gap checks" % checked)
	_check(checked >= 40, "only %d doors" % checked)
	# The back rooms: every BACK door (corridor row and outer walls) is free, and the wall beside one is not.
	var back: Dictionary = GameData.load_data("depot6/buildings")["BACK"]
	for d in back["doors"]:
		var x := (float(d[0]) + float(d[2])) / 2.0
		var z := (float(d[1]) + float(d[3])) / 2.0
		if _capsule_blocked(x, z):
			_fail("BACK door at (%.2f, %.2f) is blocked" % [x, z])
	_check(_hit(Vector3(-82.5, 1, 53.5), Vector3(-79.5, 1, 53.5)), "partition between back rooms 1 and 2 does not block (interior is hidden, its collider must stay)")

func _test_fences() -> void:
	_check(not _capsule_blocked(31.5, 33.0), "the spawn outside the east gate is inside something")
	_check(not _capsule_blocked(27.0, 33.0), "east gate of the works fence (27, 33) is closed")
	_check(not _capsule_blocked(-60.0, 155.0), "north gate of the works fence (-60, 155) is closed")
	_check(not _capsule_blocked(27.0, 104.0), "hole in the works fence (27, 104) is closed")
	_check(not _capsule_blocked(56.0, 48.5), "yard gate (56, 48.5) is closed")
	_check(_capsule_blocked(27.0, 60.0), "works fence does not block at (27, 60)")
	_check(_capsule_blocked(-98.0, 90.0), "works fence does not block at (-98, 90)")

# One 3 m fence run: every panel gets a frame, a plinth and 6 x 4 pyramids per face, with flat outward normals (PO-2 look).
func _test_fence_relief() -> void:
	var cfg: Dictionary = GameData.load_data("depot6/shells")
	var z := Depot6Zone.new("t", cfg, 64.0)
	Depot6Ground.fence(z, {"id": "t", "pts": [[0, 0], [3, 0]], "gates": []}, cfg)
	var pyr := 0
	var up_ok := false
	var up_back := false
	for b in z.merge._b.values():
		var n: PackedVector3Array = b["n"]
		for i in range(0, n.size(), 3):
			if absf(n[i].z) > 0.8 and absf(n[i].z) < 0.999 or absf(n[i].y) > 0.1 and absf(n[i].y) < 0.9:
				pyr += 1
			if n[i].y > 0.1 and n[i].y < 0.9 and n[i].z > 0.0:
				up_ok = true
			if n[i].y > 0.1 and n[i].y < 0.9 and n[i].z < 0.0:
				up_back = true
	_check(pyr >= 2 * 6 * 4 * 4, "fence panel has %d pyramid facets (< 192)" % pyr)
	_check(up_ok and up_back, "no upward-tilted pyramid facet on one face of the panel")

# Can you WALK from the spawn into every part of the map? Flood fill on a 0.5 m grid with the player's capsule; the checked
# places are the ones that need doors, gates or gaps: hall interiors, back rooms, shed, bund, garage alley, station.
func _test_reachable() -> void:
	var m: Dictionary = _builder.info["map"]
	var step := 0.5
	var x0 := float(m["minX"]) + 1.0
	var z0 := float(m["minZ"]) + 1.0
	var nx := int((float(m["maxX"]) - 1.0 - x0) / step) + 1
	var nz := int((float(m["maxZ"]) - 1.0 - z0) / step) + 1
	var seen := PackedByteArray()
	seen.resize(nx * nz)
	var start := Vector2i(int((31.5 - x0) / step), int((33.0 - z0) / step))
	var queue: Array[Vector2i] = [start]
	seen[start.y * nx + start.x] = 1
	var t0 := Time.get_ticks_msec()
	var qi := 0
	var reached := 1
	while qi < queue.size():
		var c := queue[qi]
		qi += 1
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			if n.x < 0 or n.y < 0 or n.x >= nx or n.y >= nz or seen[n.y * nx + n.x] != 0:
				continue
			seen[n.y * nx + n.x] = 2  # tried
			if _capsule_blocked(x0 + n.x * step, z0 + n.y * step):
				continue
			seen[n.y * nx + n.x] = 1
			reached += 1
			queue.append(n)
	print("walkable flood fill: %d cells reached in %d ms" % [reached, Time.get_ticks_msec() - t0])
	for place in [["wagon hall inside", -60.0, 38.5], ["paint shop inside", -60.0, 24.8], ["loco hall inside", -60.0, 65.0],
			["back-rooms corridor", -60.0, 56.3], ["workshops aisle", -65.0, 80.6], ["workshops behind the north lathes", -65.0, 85.5], ["workshops behind the south lathes", -70.4, 76.0],
			["workshops west of the big press", -59.8, 83.8], ["workshops east of the big press", -54.3, 83.8], ["forge", -30.0, 85.0], ["foundry yard", -40.0, 143.5],
			["garage alley", 50.0, 67.0], ["inside the garage row", -0.0, 0.0], ["station platform side", -30.0, -9.0],
			["loco shed inside", 75.0, -16.0], ["fuel bund inside", 20.0, 137.0], ["warehouse yard", 80.0, 50.0], ["graveyard", 66.0, 112.0],
			["far north-west corner", -95.0, 150.0], ["far south-east corner", 97.0, -37.0]]:
		var ix := int((float(place[1]) - x0) / step)
		var iz := int((float(place[2]) - z0) / step)
		if place[0] == "inside the garage row":
			continue  # garages are 3 x 5.4 m boxes with one 2.4 m gap each: checked through the door list above
		_check(seen[iz * nx + ix] == 1, "cannot walk from the spawn to: %s (%.1f, %.1f)" % [place[0], place[1], place[2]])

func _test_cells() -> void:
	var lak: Variant = _builder.cells.get_cell("lakiernia")
	var wag: Variant = _builder.cells.get_cell("hale")
	_check(lak != null and wag != null, "cells lakiernia / hale missing")
	if lak == null or wag == null:
		return
	_check(_builder.cells.cells.size() == 7, "expected 7 cells (lakiernia, hale, kuznia, odlewnia, sprez, wezel, suw), have %d" % _builder.cells.cells.size())
	_player.global_position = Vector3(31.5, 0.02, 33)  # outside the east gate, far from every hall
	_builder.update_cells()
	for c in _builder.cells.cells:
		_check(not (c["interior"] as Node3D).visible, "interior %s shows from the gate (65 m away)" % c["id"])
	_player.global_position = Vector3(-60, 0.02, 27)  # inside the paint shop
	_builder.update_cells()
	_check((lak["interior"] as Node3D).visible, "lakiernia interior hidden while the player stands in it")
	_check(not (wag["interior"] as Node3D).visible, "wagon hall interior shows while the player is in the paint shop (28 m from its gates)")
	_player.global_position = Vector3(-30, 0.02, 28)  # 4 m outside the paint shop gate (x -34, z 28)
	_builder.update_cells()
	_check((lak["interior"] as Node3D).visible, "lakiernia interior hidden 4 m from its open gate")
	_player.global_position = Vector3(-18, 0.02, 28)  # 16 m from the gate: out of range
	_builder.update_cells()
	_check(not (lak["interior"] as Node3D).visible, "lakiernia interior still shown 16 m from its gate")
	# The real update path (timer in _process) must run too: a few seconds' worth of frames.
	_player.global_position = Vector3(-60, 0.02, 40)
	_builder._process(1.0)
	_check((wag["interior"] as Node3D).visible, "update from _process did not show the wagon hall interior")
# Rolling stock (#562): the shunter (depot6_tgm.gd, one per loco placement: tracks t5 and shed1) stands on the rails inside its ONE
# collider; wagons keep one collider each; rolling meshes use the rolling_wear shader and the rails do not.
func _test_rolling_stock() -> void:
	var rt := float(GameData.load_data("depot6/shells")["tracks"]["railTop"])
	var rolling := GameData.load_data("depot6/rolling")
	var kinds: Dictionary = rolling["kinds"]
	var shapes: Array = _builder.find_children("*", "CollisionShape3D", true, false)
	var trk := GameData.load_data("depot6/tracks")["TRACKS"] as Array
	var found := 0
	for pl in rolling["placements"]:
		var k: Dictionary = kinds[pl["kind"]]
		var tr: Variant = Depot6Tracks.find(trk, String(pl["track"]))
		var at := Depot6Rolling.place(Depot6Tracks.vec_pts(tr["pts"]), float(pl["s"]), float(k["bogieAt"]))
		var want := Vector3(float(k["len"]), rt + float(k["h"]), float(k["w"]))
		var ctr := Vector3(at["c"].x, want.y * 0.5, at["c"].y)
		var n := 0
		for cs in shapes:
			var bs := (cs as CollisionShape3D).shape as BoxShape3D
			if bs != null and bs.size.is_equal_approx(want) and (cs as CollisionShape3D).global_position.distance_to(ctr) < 0.05:
				n += 1
		_check(n == 1, "wagon %s on %s s %s has %d colliders (want 1)" % [pl["kind"], pl["track"], pl["s"], n])
		found += n
	_check(found == 18 and rolling["placements"].size() == 18, "rolling stock colliders: %d for %d placements (want 18)" % [found, rolling["placements"].size()])
	# The shunter models: one per "loco" placement
	var locos := 0
	for pl in rolling["placements"]:
		if pl["kind"] == "loco":
			locos += 1
	var models: Array = _builder.find_children("*Shunter*", "MeshInstance3D", true, false)
	_check(models.size() == locos and locos == 2, "%d shunter models for %d loco placements (want 2)" % [models.size(), locos])
	var lk: Dictionary = kinds["loco"]
	var lwant := Vector3(float(lk["len"]), rt + float(lk["h"]), float(lk["w"]))
	for m in models:
		var mi := m as MeshInstance3D
		var bb := mi.mesh.get_aabb()
		var low := 1e9
		var best: CollisionShape3D = null
		for cs in shapes:
			var bs := (cs as CollisionShape3D).shape as BoxShape3D
			if bs != null and bs.size.is_equal_approx(lwant) and (best == null or (cs as CollisionShape3D).global_position.distance_to(mi.global_position) < best.global_position.distance_to(mi.global_position)):
				best = cs
		_check(best != null, "no collider for the shunter at %s" % mi.global_position)
		for i in 8:
			var w := mi.global_transform * bb.get_endpoint(i)
			low = minf(low, w.y)
			if best != null:
				var l := best.global_transform.affine_inverse() * w
				_check(absf(l.x) <= lwant.x * 0.5 + 0.02 and absf(l.z) <= lwant.z * 0.5 + 0.02 and absf(l.y) <= lwant.y * 0.5 + 0.02, "shunter at %s sticks out of its collider (%s)" % [mi.global_position, l])
		_check(low - rt > -0.0301 and low - rt < -0.02, "the shunter's flanges at %s reach %.3f m below the rail top (want 0.02 to 0.03)" % [mi.global_position, rt - low])
		var tris := 0
		var worn := 0
		var numbers := {}  # side of the cab -> how many 0417 there
		var tread := Vector2(9, -9)  # |x| of what touches the rail
		for s in mi.mesh.get_surface_count():
			var v: PackedVector3Array = mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
			tris += v.size() / 3
			if not _is_rolling_wear(mi.mesh.surface_get_material(s)):
				continue
			worn += 1
			var sm := mi.mesh.surface_get_material(s) as ShaderMaterial
			if sm.get_shader_parameter("marks_clean") == true:
				var pic := sm.get_shader_parameter("marks") as Texture2D
				_check(pic != null and pic.resource_path.ends_with("shunter_marks_2.png"), "the shunter's plate at %s does not show 0417" % mi.global_position)
				for i in range(0, v.size(), 3):
					numbers[signf(v[i].x)] = int(numbers.get(signf(v[i].x), 0)) + 1
			else:
				for q in v:
					if absf(q.y) < 0.0095 and absf(q.x) < 1.0:
						tread = Vector2(minf(tread.x, absf(q.x)), maxf(tread.y, absf(q.x)))
		_check(worn == 2 and mi.mesh.get_surface_count() <= 3, "shunter: %d of %d surfaces wear the photo paint (want body and plates, 3 surfaces at most)" % [worn, mi.mesh.get_surface_count()])
		_check(tris > 5000 and tris <= 10000, "the shunter has %d triangles (budget 10000)" % tris)
		_check(tread.x >= 0.755 and tread.x <= 0.775 and tread.y >= 0.84 and tread.y <= 0.90, "the shunter's wheels touch the rail at |x| %s (rail head 0.76..0.84)" % tread)
		_check(numbers == {1.0: 2, -1.0: 2}, "number plates 0417 on the cab's sides: %s (want one on each)" % numbers)
	# Covered wagons (#565): the JS box wagon in three variants, one model per "covered" placement, standing on the rails inside the collider
	var covered := 0
	for pl in rolling["placements"]:
		if pl["kind"] == "covered":
			covered += 1
	var wagons: Array = _builder.find_children("*BoxWagon*", "MeshInstance3D", true, false)
	_check(wagons.size() == covered and covered == 6, "%d box wagon models for %d covered placements (want 6)" % [wagons.size(), covered])
	# The one collider stays 13.2 m long; the buffers of the real shape reach past it, to overBuffers / 2 (depot6_box_wagon.gd).
	var creach := float(kinds["covered"]["overBuffers"]) * 0.5
	var cwant := Vector3(float(kinds["covered"]["len"]), rt + float(kinds["covered"]["h"]), float(kinds["covered"]["w"]))
	for m in wagons:
		var mi := m as MeshInstance3D
		var bb := mi.mesh.get_aabb()
		var best: CollisionShape3D = null
		for cs in shapes:
			var bs := (cs as CollisionShape3D).shape as BoxShape3D
			if bs != null and bs.size.is_equal_approx(cwant) and (best == null or (cs as CollisionShape3D).global_position.distance_to(mi.global_position) < best.global_position.distance_to(mi.global_position)):
				best = cs
		_check(best != null, "no collider for the box wagon at %s" % mi.global_position)
		var low := 1e9
		for i in 8:
			var w := mi.global_transform * bb.get_endpoint(i)
			low = minf(low, w.y)
			if best != null:
				var l := best.global_transform.affine_inverse() * w
				_check(absf(l.x) <= creach + 0.005 and absf(l.z) <= cwant.z * 0.5 + 0.02 and absf(l.y) <= cwant.y * 0.5 + 0.02, "box wagon at %s sticks out of its collider (%s)" % [mi.global_position, l])
		_check(low - rt > -0.03 and low - rt < 0.001, "the box wagon at %s stands %.3f m off the rail top" % [mi.global_position, low - rt])
		_check(mi.mesh.get_surface_count() <= 4, "the box wagon has %d surfaces (draw calls)" % mi.mesh.get_surface_count())
	var distinct := {}
	for m in wagons:
		distinct[(m as MeshInstance3D).mesh] = true
	_check(distinct.size() >= 2, "only %d different box wagon models in use (want 2 or more)" % distinct.size())
	# Wagons: merged meshes with the wear shader; the rails (zone "tracks") keep their own materials
	var roll_meshes := 0
	var painted := 0
	var plates := 0
	for mi in _builder.find_children("*", "MeshInstance3D", true, false):
		var surf := (mi as MeshInstance3D).mesh.get_surface_count() if (mi as MeshInstance3D).mesh != null else 0
		for s in surf:
			if _is_rolling_wear((mi as MeshInstance3D).mesh.surface_get_material(s)):
				roll_meshes += 1
				var rm := (mi as MeshInstance3D).mesh.surface_get_material(s) as ShaderMaterial
				painted += 1 if rm.get_shader_parameter("pics") != null and rm.get_shader_parameter("body_floor") != null else 0
				var plate := rm.get_shader_parameter("marks") as Texture2D
				plates += 1 if plate != null and plate.resource_path.ends_with("shunter_marks_2.png") and rm.get_shader_parameter("marks_clean") == true else 0
	_check(plates == 2, "%d shunters show their number plate 0417 (want 2)" % plates)
	_check(painted == roll_meshes, "%d of %d rolling_wear surfaces have no photo paint or do not know their wagon's shape (#723)" % [roll_meshes - painted, roll_meshes])
	_check(roll_meshes >= 12, "only %d rolling_wear surfaces in the depot" % roll_meshes)
	for mi in (_builder.zone_nodes["tracks"] as Node).find_children("*", "MeshInstance3D", true, false):
		for s in (mi as MeshInstance3D).mesh.get_surface_count():
			_check(not _is_rolling_wear((mi as MeshInstance3D).mesh.surface_get_material(s)), "a rail / sleeper / ballast mesh uses the rolling wear shader")

func _is_rolling_wear(m: Material) -> bool:
	var sm := m as ShaderMaterial
	return sm != null and sm.shader != null and sm.shader.resource_path.ends_with("rolling_wear.gdshader")

func _finish() -> void:
	if _fails.is_empty():
		print("DEPOT6 OK")
		quit(0)
	else:
		for f in _fails:
			printerr("DEPOT6 FAIL: " + f)
		quit(1)

# One continuous sawtooth roof over the hall block (shells.json roofGroups): the hall row lakiernia..halaLok is ONE roof
# strip (z 23..73.2, so the low zaplecze is under it too) and the workshops a second strip at the same height.
func _test_group_roof() -> void:
	var gr: Array = _builder.info.get("group_roofs", [])
	_check(gr.size() == 2, "expected 2 group roof strips over the hall block, have %d" % gr.size())
	var row := false
	for r in gr:
		if is_equal_approx(r["z0"], 23.0) and is_equal_approx(r["z1"], 73.2) and is_equal_approx(r["h"], 10.0):
			row = true
	_check(row, "the hall row (lakiernia, hala wagonowa, zaplecze, hala lokomotyw) is not one roof at 10 m")

# Walls between the halls are rows of columns now (shells.json openWalls): you walk from the loco hall into the workshops
# between two columns, a column itself blocks, and the zaplecze keeps a 4 m wall with the hall open above it.
func _test_columns() -> void:
	var sp := _space
	var ray := func(a: Vector3, b: Vector3) -> bool:
		var q := PhysicsRayQueryParameters3D.create(a, b)
		q.exclude = [_player.get_rid()]
		return not sp.intersect_ray(q).is_empty()
	_check(not ray.call(Vector3(-62, 1.0, 70), Vector3(-62, 1.0, 76)), "loco hall -> workshops is still walled at x -62 (should be open between columns)")
	_check(ray.call(Vector3(-65, 1.0, 70), Vector3(-65, 1.0, 76)), "no column at x -65 on the loco hall / workshops line")
	_check(ray.call(Vector3(-62, 1.0, 50), Vector3(-62, 1.0, 54)), "the zaplecze lost its low wall towards the wagon hall")
	_check(not ray.call(Vector3(-62, 6.0, 50), Vector3(-62, 6.0, 54)), "the wagon hall is still walled above the zaplecze (6 m)")

# Foundry (odlewnia): the north lorry gate is free at 1 m with a lintel above it, windows did not open the west wall,
# and the building has only its two data doors (no auto door).
func _test_foundry() -> void:
	var gate_ok := false
	var foundry_doors := 0
	for d in _builder.info["doors"]:
		if absf(d["z"] - 140.0) < 0.01 and d["axis"] == "x" and absf(d["x"] + 38.0) < 0.01:
			gate_ok = true
		if d["x"] < -21.9 and d["x"] > -46.1 and d["z"] > 108.9 and d["z"] < 140.1:
			foundry_doors += 1
	_check(gate_ok, "foundry north gate is not in the door list")
	_check(foundry_doors == 2, "foundry has %d doors (expected the gate and the annex door)" % foundry_doors)
	_check(not _capsule_blocked(-38.0, 139.8), "foundry gate is blocked for the capsule")
	_check(not _hit(Vector3(-38.0, 1, 143), Vector3(-38.0, 1, 137)), "1 m ray through the foundry gate hits something")
	_check(_hit(Vector3(-38.0, 7.5, 143), Vector3(-38.0, 7.5, 137)), "no lintel above the foundry gate")
	var q := PhysicsRayQueryParameters3D.create(Vector3(-50, 4, 124), Vector3(-40, 4, 124))
	q.exclude = [_player.get_rid()]
	var hit := _space.intersect_ray(q)
	_check(not hit.is_empty() and absf(hit["position"].x + 46.0) < 0.1, "west wall of the foundry is not at x -46 (windows opened it?)")
	print("foundry checks OK")

# Capsule like _capsule_blocked, but with the feet at height `feet` (the warehouse floor is 1.1 m up).
func _capsule_blocked_at(x: float, feet: float, z: float) -> bool:
	var shape := CapsuleShape3D.new()
	shape.radius = 0.35
	shape.height = 1.7
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = Transform3D(Basis.IDENTITY, Vector3(x, feet + 0.85, z))
	q.exclude = [_player.get_rid()]
	return not _space.intersect_shape(q, WorldLayers.BODY).is_empty()

# Height of the first solid thing under (x, z), looking down from 3 m (under the roof walk); -1 = nothing.
func _top_at(x: float, z: float) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, 3.0, z), Vector3(x, -1.0, z))
	q.exclude = [_player.get_rid()]
	var hit := _space.intersect_ray(q)
	return -1.0 if hit.is_empty() else float(hit["position"].y)

# The wagon graveyard (#558): one old model (wagons, loco, stacks with colliders), no grey boxes, no concrete: tall grass instead.
func _test_graveyard() -> void:
	var cfg := GameData.load_data("depot6/shells")
	var gm: Dictionary = _builder.old_models.get("graveyard", {})
	_check(not gm.is_empty() and int(gm["colliders"]) > 10, "the graveyard model is missing or has no colliders")
	_check(not (cfg["oldParts"] as Dictionary).has("graveyard"), "the grey graveyard boxes are still in shells.json")
	_check(cfg["ground"]["areaColor"]["cemetery"] != "gravel", "the cemetery ground is still gravel")
	var gy: Dictionary = GameData.load_data("depot2")["GRAVEYARD"]
	var g: Dictionary = cfg["graveyardGrowth"]
	var rc := Rect2(38.0, 92.0, 62.0, 38.0)  # areas.json kind cemetery
	var out := Depot6GraveyardGrowth.generate(rc, gy, g)
	var solids_b := Depot6GraveyardGrowth._solids(gy, g)
	var list: Array = out["tuft_list"]
	_check(list.size() >= 1000, "too few grass tufts: %d" % list.size())
	_check(int(out["bushes"]) >= 130, "too few bushes: %d" % out["bushes"])
	for bp in out["bush_list"]:
		_check(rc.has_point(Vector2(bp[0], bp[1])) and not Depot6GraveyardGrowth._blocked(solids_b, bp[0], bp[1], 0.0), "a bush stands outside the cemetery or inside a wagon or stack at %s" % [bp])
	var bh: Array = (out["bush_list"] as Array).map(func(b): return float(b[3]))
	_check(bh.min() < 0.9 and bh.max() > 1.9, "bushes should range from low to tall: %.2f..%.2f m" % [bh.min(), bh.max()])  # sizes in shells.json graveyardGrowth.bushes
	var mat := Depot6Trees.material()  # one photo material for all growth (#713)
	var code := mat.shader.code
	_check(code.contains("ALPHA_SCISSOR_THRESHOLD") and code.contains("cull_disabled") and (mat.get_shader_parameter("cards") as Texture2D).get_width() == 512, "growth cards: need alpha scissor, both sides and the 512 px sheet of 16 cards")
	var tr_all: Array = Depot6GraveyardGrowth._tracks()
	_check(int(out["weeds"]) >= 180, "too few weeds: %d" % out["weeds"])
	var dry_n := 0
	for wp in out["weed_list"]:
		var near := false
		var rails := false
		for tk in tr_all:
			if wp[0] >= float(tk[1]) and absf(wp[1] - float(tk[0])) <= 3.6:
				near = true
			if absf(wp[1] - float(tk[0])) <= 1.0:
				rails = true
		_check(near, "a weed is not near a graveyard track: %s" % [wp])
		_check(rails or not Depot6GraveyardGrowth._blocked(solids_b, wp[0], wp[1], 0.0), "a weed stands inside a wagon or stack outside the rails at %s" % [wp])
		dry_n += 1 if wp[2] else 0
	_check(dry_n > 0 and dry_n < int(out["weeds"]) * 0.6, "weeds should be mostly green with some dry: %d of %d dry" % [dry_n, out["weeds"]])
	_check((out["cards"] as Dictionary).size() >= 2, "bush cards were not grown")
	var solids := Depot6GraveyardGrowth._solids(gy, g)
	for t in list:
		_check(rc.has_point(Vector2(t[0], t[1])), "a tuft is outside the cemetery at %s" % [t])
		_check(not Depot6GraveyardGrowth._blocked(solids, t[0], t[1], 0.0), "a tuft stands inside a wagon or stack at %s" % [t])

# The old warehouse (#461): its own model, stretched to the plan rectangle (28 x 10, magazyn part 0), colliders stretched with it,
# the gate from the rampa and the back door with its steps still wide enough for the player's capsule (0.7 m).
func _test_warehouse() -> void:
	var wm: Dictionary = _builder.old_models
	_check(wm.has("magazyn") and not (wm["magazyn"] as Dictionary).is_empty(), "the old warehouse model was not placed")
	if not wm.has("magazyn") or (wm["magazyn"] as Dictionary).is_empty():
		return
	var m: Dictionary = wm["magazyn"]
	var r: Rect2 = m["rect"]
	_check(absf(r.position.x - 67.0) < 0.3 and absf(r.end.x - 95.0) < 0.3 and absf(r.position.y - 32.0) < 0.3 and absf(r.end.y - 42.0) < 0.3,
		"warehouse body %s is not the plan rectangle x 67..95, z 32..42" % r)
	_check(int(m["colliders"]) > 20, "the warehouse model has no colliders")
	_check(absf((m["scale"] as Vector2).y - 28.0 / 36.0) < 0.01 and absf((m["scale"] as Vector2).x - 1.0) < 0.01, "warehouse stretch is not 1.0 x 0.78: %s" % m["scale"])
	# No grey shell any more: the model is the only thing with a roof there (the item is not a wall rectangle).
	for rc in _builder.info["rects"]:
		_check(rc["id"] != "magazyn", "magazyn still has a grey shell")
	# The footprint as physics sees it: the raised floor (1.1 m) inside the rectangle, open ground just outside it.
	for p in [Vector2(67.6, 33.5), Vector2(94.5, 37), Vector2(81, 32.5), Vector2(81, 41.5)]:
		_check(absf(_top_at(p.x, p.y) - 1.1) < 0.05, "warehouse floor at %s is not 1.1 m (%.2f)" % [p, _top_at(p.x, p.y)])
	for p in [Vector2(66.4, 37), Vector2(95.6, 37)]:
		_check(_top_at(p.x, p.y) < 0.05, "something stands %s outside the warehouse rectangle" % p)
	# The south gate (old west wall, the rampa side): x 76.3, 3.4 m * 0.78 = 2.6 m wide. From the rampa top (1.2) onto the floor (1.1).
	var gx := 81.0 - 6.0 * 28.0 / 36.0
	for z in [30.5, 31.6, 32.15, 33.0, 36.0]:
		_check(not _capsule_blocked_at(gx, 1.22 if z > 32.0 else 1.32, z), "the warehouse gate is blocked at z %.1f" % z)
	_check(_capsule_blocked_at(gx + 2.0, 1.22, 32.15), "the warehouse south wall has a hole beside the gate")
	# The back door in the north wall: 1.3 m * 0.78 = 1.0 m wide, and the open door leaf (a collider, as in the JS shed) stands on its east
	# side, so the free band for the capsule's centre is only x 79.68..79.90 (0.22 m; 0.48 m before the stretch). Pinned here so nobody tightens it.
	var dx := 79.79
	for off in [-0.08, 0.0, 0.08]:
		for z in [40.5, 41.85, 43.0]:
			_check(not _capsule_blocked_at(dx + off, 1.22, z), "the warehouse back door is too tight at x %.2f, z %.2f" % [dx + off, z])
	_check(_capsule_blocked_at(dx - 0.5, 1.22, 41.85), "the back door is wider than expected (a capsule fits at -0.5)")
	# Down the back steps (0.275 m risers, below the player's 0.4 m step height, 0.31 m treads after the stretch) to the ground.
	var tops := [[6.2, 1.1], [6.6, 0.825], [7.0, 0.55], [7.4, 0.275]]
	var last := 1.1
	for t in tops:
		var sx := 81.0 - float(t[0]) * 28.0 / 36.0
		_check(absf(_top_at(sx, 43.25) - float(t[1])) < 0.05, "back step at x %.2f is not %.3f high (%.3f)" % [sx, t[1], _top_at(sx, 43.25)])
		_check(last - float(t[1]) <= 0.4, "back step too high")
		last = float(t[1])
	_check(last <= 0.4 and not _capsule_blocked_at(74.4, 0.12, 43.25), "the foot of the back steps is blocked")
	_check(not _capsule_blocked_at(81.0 - 6.2 * 28.0 / 36.0, 1.22, 43.25), "the top of the back steps (the dock) is blocked")
	print("warehouse checks OK")

# Sodium cobra lamps (#478): plates sit on a wall face, never over a door or gate gap; some dead, a few alive (own nodes); an alive lamp
# that drops out warms up slowly from brick pink to orange.
func _collect_spots(n: Node, out: Array, tag := "cobra") -> void:
	for c in n.get_children():
		if c is SpotLight3D and c.has_meta(tag):
			out.append(c)
		_collect_spots(c, out, tag)

# Height of the first solid thing under (x, z), looking down from `from_y`; -1 = nothing.
func _roof_at(x: float, z: float, from_y: float) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, from_y, z), Vector3(x, -1.0, z))
	q.exclude = [_player.get_rid()]
	var hit := _space.intersect_ray(q)
	return -1.0 if hit.is_empty() else float(hit["position"].y)

# The station building + wing, signal box, water tower and guards' hut (#554): the real JS models, not stretched, at the JS depot 2 spots,
# with their own colliders, and no grey box left (the plan items are skipped as wall rectangles).
func _test_station_area() -> void:
	var wm: Dictionary = _builder.old_models
	# id -> [model body rect x0, x1, z0, z1, min colliders]
	var want := {
		"dworzec": [-12.25, 12.25, -18.0, -5.0, 30],
		"nastawnia": [-90.0, -84.0, -14.0, -8.0, 15],
		"wieza": [-52.5, -47.5, -19.5, -14.5, 10],
		"budka": [33.5, 38.5, -13.0, -7.0, 6],
	}
	for id in want:
		var w: Array = want[id]
		_check(wm.has(id) and not (wm[id] as Dictionary).is_empty(), "%s: the model was not placed" % id)
		if not wm.has(id) or (wm[id] as Dictionary).is_empty():
			continue
		var m: Dictionary = wm[id]
		var r: Rect2 = m["rect"]
		_check(absf(r.position.x - w[0]) < 0.05 and absf(r.end.x - w[1]) < 0.05 and absf(r.position.y - w[2]) < 0.05 and absf(r.end.y - w[3]) < 0.05, "%s: footprint %s is not x %s..%s z %s..%s" % [id, r, w[0], w[1], w[2], w[3]])
		_check(absf((m["scale"] as Vector2).x - 1.0) < 0.001 and absf((m["scale"] as Vector2).y - 1.0) < 0.001, "%s: model was stretched: %s" % [id, m["scale"]])
		_check(int(m["colliders"]) >= int(w[4]), "%s: only %d colliders" % [id, m["colliders"]])
		for rc in _builder.info["rects"]:
			_check(rc["id"] != id, "%s still has a grey shell" % id)
	for rc in _builder.info["rects"]:
		_check(rc["id"] != "skrzydlo", "skrzydlo still has a grey shell")
	# Walls are solid and doors are open: station north wall (platform side) next to its door gap, signal box north wall next to its door.
	# (the platform slab touches the station wall, so rays, not capsules)
	var wq := PhysicsRayQueryParameters3D.create(Vector3(6.0, 1.5, -4.0), Vector3(6.0, 1.5, -9.0))
	wq.exclude = [_player.get_rid()]
	var wh := _space.intersect_ray(wq)
	_check(not wh.is_empty() and wh["position"].z < -4.9 and wh["position"].z > -5.4, "station north wall is not at z -5 (x 6): %s" % wh.get("position", "none"))
	var dq := PhysicsRayQueryParameters3D.create(Vector3(0.0, 1.5, -4.0), Vector3(0.0, 1.5, -5.6))
	dq.exclude = [_player.get_rid()]
	_check(_space.intersect_ray(dq).is_empty(), "station platform door (x -1.2..1.2) is blocked")
	_check(_capsule_blocked_at(-85.0, 0.12, -8.2), "signal box north wall has a hole at x -85")
	_check(not _capsule_blocked_at(-86.9, 0.12, -8.2), "signal box door (x -87.6..-86.2) is blocked")
	# the tower wall: a ray at 1 m from the east hits the wall ring at about x -47.7 (the JS tower is 2.5 m from the centre to a flat)
	var q := PhysicsRayQueryParameters3D.create(Vector3(-44, 1, -17), Vector3(-50, 1, -17))
	q.exclude = [_player.get_rid()]
	var hit := _space.intersect_ray(q)
	_check(not hit.is_empty() and hit["position"].x < -47.0 and hit["position"].x > -48.8, "water tower east wall is not at x -47.0..-48.8: %s" % hit.get("position", "none"))
	print("station area checks OK")

# Platform benches and lamp posts (#554): 5 benches and 5 lamps on the platform top, solid, the middle under the canopy dark,
# real lights = one shadowed spot per working lamp (dead ones have none, #648).
func _test_platform_furniture() -> void:
	var pf: Dictionary = _builder.info["platform"]
	_check((pf["benches"] as Array).size() == 5, "platform: %d benches (want 5)" % (pf["benches"] as Array).size())
	_check((pf["lamps"] as Array).size() == 5, "platform: %d lamps (want 5)" % (pf["lamps"] as Array).size())
	for b in pf["benches"]:
		_check(absf(float(b["y"]) - 0.76) < 0.001, "bench at x %.1f is not on the platform top" % b["x"])
		_check(_roof_at(b["x"], b["z"], 3.0) > 0.76 + 0.45 and _roof_at(b["x"], b["z"], 3.0) < 0.76 + 0.55, "bench at x %.1f has no 0.5 m solid box" % b["x"])
	var dead := 0
	var flick := 0
	for l in pf["lamps"]:
		_check(absf(float(l["x"])) > 13.0 and float(l["x"]) != 0.0 or float(l["x"]) < -14.0, "platform lamp at x %.1f is under the canopy" % l["x"])
		dead += 1 if l["dead"] else 0
		flick += 1 if l["flicker"] else 0
		_check(_roof_at(l["x"], l["z"], 6.0) > 0.76 + 3.5, "platform lamp pole at x %.1f has no collider" % l["x"])
	_check(dead == 4 and flick == 0, "platform lamps: %d dead, %d flickering (want 4 and 0, #648)" % [dead, flick])
	var spots: Array = []
	_collect_spots(_builder, spots, "platform_lamp")
	_check(spots.size() == 5 - dead, "platform: %d spot lights for %d working lamps" % [spots.size(), 5 - dead])
	for sl in spots:
		var s3: SpotLight3D = sl
		_check(s3.shadow_enabled and s3.distance_fade_enabled and s3.light_color.is_equal_approx(Pal.SODIUM_LAMP), "platform lamp light is not a sodium spot with shadows")
	print("platform furniture OK: %d benches, %d lamps (%d real lights)" % [(pf["benches"] as Array).size(), (pf["lamps"] as Array).size(), spots.size()])

func _test_cobra_lamps() -> void:
	var recs: Array = _builder.info["cobra"]
	# a lamp with its own "light" in lamps.json may hang high and burn weaker (the one over the lettering of the boiler works, #1175)
	var own := {}
	for q: Dictionary in GameData.load_data("depot6/lamps")["lamps"]:
		if q.has("light"):
			own["%s %s %.2f" % [q["id"], q["side"], float(q["y"])]] = q["light"]
	var own_at: Array = []   # [x, z, its light]
	_check(recs.size() >= 11 and recs.size() <= 16, "cobra lamps: %d (want 11..16)" % recs.size())
	var dead := 0
	var alive := 0
	for l in recs:
		dead += 1 if l["dead"] else 0
		alive += 1 if l["flicker"] else 0
		var x: float = l["x"]
		var z: float = l["z"]
		var on_wall := false
		for r in _builder.info["rects"]:
			if String(r["id"]) != String(l["id"]):
				continue
			var x0: float = r["x0"]
			var x1: float = r["x1"]
			var z0: float = r["z0"]
			var z1: float = r["z1"]
			var inside: bool = x > x0 - 0.05 and x < x1 + 0.05 and z > z0 - 0.05 and z < z1 + 0.05
			var edge: bool = absf(x - x0) < 0.05 or absf(x - x1) < 0.05 or absf(z - z0) < 0.05 or absf(z - z1) < 0.05
			on_wall = on_wall or (inside and edge)
		_check(on_wall, "cobra lamp %s at (%.1f, %.1f) is not on a wall face" % [l["id"], x, z])
		var its: Dictionary = own.get("%s %s %.2f" % [l["id"], l["side"], float(l["y"])], {})
		if not its.is_empty():
			own_at.append([x, z, its])
			_check(not l["dead"] and not l["flicker"], "the lamp with its own light at (%.1f, %.1f) must always work" % [x, z])
		_check(float(l["y"]) >= 2.0 and float(l["y"]) <= (10.5 if not its.is_empty() else 6.5), "cobra lamp %s at height %.1f" % [l["id"], l["y"]])
		for d in _builder.info["doors"]:
			var c: float = x if d["axis"] == "z" else z  # the wall line the door is in
			var along: float = z if d["axis"] == "z" else x
			if float(l["y"]) > 8.0 and float(d["top"]) < 5.0:
				continue  # high over a gate, out of the way of its leaves
			if absf(c - float(d["c"])) < 0.5 and along > float(d["a"]) - 0.15 and along < float(d["b"]) + 0.15:
				_fail("cobra lamp %s at (%.1f, %.1f) hangs over a door" % [l["id"], x, z])
	var share := float(dead) / float(recs.size())
	_check(share > 0.1 and share < 0.45, "cobra dead share %.2f (want about 0.25)" % share)
	_check(alive >= 2 and alive <= 3, "cobra: %d alive lamps (want 2..3)" % alive)
	var nodes := 0
	for zn in _builder.zone_nodes:
		for ch in (_builder.zone_nodes[zn] as Node).get_children():
			nodes += 1 if ch is Depot6LampFlicker else 0
	_check(nodes >= alive, "cobra: %d flicker nodes for %d alive lamps" % [nodes, alive])
	# real lights: one orange spot looking down per working lamp, none on dead ones; every working lamp casts hard shadows (#693)
	var spots: Array = []
	_collect_spots(_builder, spots)
	var working := recs.size() - dead
	_check(spots.size() == working, "cobra: %d spot lights for %d working lamps" % [spots.size(), working])
	_check(spots.size() <= 12, "cobra: %d real lights (want <= 12)" % spots.size())
	var common: Dictionary = GameData.load_data("depot6/lamps")["light"]
	for sl in spots:
		var s3: SpotLight3D = sl
		var num: Dictionary = common
		for q: Array in own_at:
			if Vector2(s3.global_position.x - q[0], s3.global_position.z - q[1]).length() < 2.0:
				num = (q[2] as Dictionary).merged(common)
				_check(float(num["energy"]) < float(common["energy"]), "the lamp with its own light at %s is not weaker than the others" % s3.global_position)
		_check(s3.light_color.is_equal_approx(Pal.SODIUM_LAMP), "cobra light is not sodium orange: %s" % s3.light_color)
		_check(s3.shadow_enabled and s3.shadow_blur == 0.0, "cobra light at %s has no hard shadow" % s3.global_position)
		# all lean towards their own wall by the same angle (lamps.json "tilt")
		_check(absf(rad_to_deg((-s3.global_transform.basis.z).angle_to(Vector3.DOWN)) - float(num["tilt"])) < 0.5, "cobra light at %s does not lean as lamps.json says" % s3.global_position)
		_check(is_equal_approx(s3.light_energy, float(num["energy"])) or s3.get_parent() is Depot6LampFlicker, "cobra light at %s has its own strength" % s3.global_position)
		_check(s3.spot_range >= float(common["minRange"]) and s3.spot_range <= float(num["range"]), "cobra light reaches %.1f m" % s3.spot_range)
		_check(s3.distance_fade_enabled, "cobra light has no distance fade")
	# the gatehouse (#693): its wall lamp stands over the doorway and the barrier post, a weak warm bulb with hard shadows burns inside
	var front := spots.filter(func(s): return Vector2(s.global_position.x - 22.87, s.global_position.z - 36.8).length() < 0.2)
	_check(front.size() == 1, "no working lamp on the gate side of the gatehouse")
	for s: SpotLight3D in front:
		for p in [Vector3(21.0, 0.1, 37.0), Vector3(25.6, 0.6, 37.3)]:
			var to: Vector3 = p - s.global_position
			_check(to.length() < s.spot_range and rad_to_deg((-s.global_basis.z).angle_to(to)) < s.spot_angle, "the gatehouse lamp does not reach %s" % p)
	var bulbs: Array = []
	_collect_spots(_builder, bulbs, "gatehouse")
	_check(bulbs.size() == 1 and bulbs[0].shadow_enabled and bulbs[0].shadow_blur == 0.0 and bulbs[0].light_color.is_equal_approx(Pal.TORCH_BULB), "the gatehouse has no warm bulb with hard shadows")
	_check(bulbs.size() == 1 and bulbs[0].light_energy < float(common["energy"]) * 0.5, "the gatehouse bulb is not weak")
	# warm-up: out, then pink, then slowly orange
	var pal: Script = load("res://scripts/palette.gd")
	var warm: Color = pal.BRICK
	var lit: Color = pal.SODIUM_LAMP
	var lamps_cfg: Dictionary = GameData.load_data("depot6/lamps")
	var lamp := Depot6LampFlicker.new()
	lamp.setup(Vector3(0.2, 0.03, 0.4), {"steady": [5.0, 6.0], "burstFor": [0.4, 0.5], "dropShare": 0.0, "off": [1.0, 1.0], "warmupFor": 7.0}, 0.5,
		{"lit": lit, "warm": warm, "warmupFor": 7.0, "light": lamps_cfg["light"]})
	lamp.force_out(1.0)
	_check(lamp.light().light_energy == 0.0 and not lamp.light().visible, "the light should be off while the lamp is out")
	lamp._process(1.01)
	var e0 := lamp.light().light_energy
	_check(e0 > 0.0 and e0 < 0.3 * float(lamps_cfg["light"]["energy"]), "warm-up light should start weak, got %.2f" % e0)
	_check(lamp.color().is_equal_approx(warm), "warm-up should start from brick pink, got %s" % lamp.color())
	lamp._process(3.5)
	var mid := lamp.color()
	_check(mid.r > warm.r and mid.g > warm.g and mid.g < lit.g, "warm-up halfway should lie between pink and orange, got %s" % mid)
	lamp._process(3.6)  # the 7 s are over: full orange
	_check(is_equal_approx(lamp.light().light_energy, float(lamps_cfg["light"]["energy"])), "after the warm-up the light should be at full energy")
	_check(lamp.color().is_equal_approx(lit), "after the warm-up the lamp should be full orange, got %s" % lamp.color())
	lamp.free()
	print("cobra lamps OK: %d lamps, %d dead, %d alive" % [recs.size(), dead, alive])
