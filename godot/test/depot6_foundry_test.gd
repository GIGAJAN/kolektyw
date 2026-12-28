# Headless test of the foundry (odlewnia) and compressor house (sprez) interiors (#506, scripts/depot6/depot6_foundry_parts.gd).
#   godot --headless --path godot -s res://test/depot6_foundry_test.gd
# Checks: both interiors got props and colliders, the data drops nothing, the doors and the gate, the foot of ladder drOdl and
# the way to the zasyp platform's stairs are free for the player capsule, walking lines from the north gate to the topialnia,
# to the annex door and to the ladder exist (probed every 0.25 m), the furnace and compressors block (cover), the cupola
# keeps clear of the zasyp platform, and the interiors are drawn only near.
# Stage B (#506): the scrap yard, tank farm, pump house and pipe bridges got props, nothing was dropped, the doors of the pump house,
# boiler house, garage, office, compressor house and the workshop annex, the bund gap and the ladder feet are free, the pipes keep
# their clearance (>= 4.5 m over a road, >= 2.6 m elsewhere), and walking lines through the zone exist.
# The north front (#1018): that wall alone is drawn by a baked shape, nothing of the shape stands in the gate, no part of it lies
# further back than its depth under the eave, the corner pilasters cover the side walls' ends, and the wall colliders are box for
# box those of the building without a shape.
# Prints "FOUNDRY6 OK" (exit 0) or "FOUNDRY6 FAIL: <reason>" (exit 1).
extends SceneTree

var _fails: Array[String] = []
var _space: PhysicsDirectSpaceState3D
var _player: CharacterBody3D

func _initialize() -> void:
	Depot6Doors.start_open = true  # this test walks through the doorways; the doors themselves: doors_test.gd
	DirAccess.remove_absolute("user://save.json")
	_run()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _blocked(x: float, z: float) -> bool:
	var shape := CapsuleShape3D.new()
	shape.radius = 0.35
	shape.height = 1.7
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = Transform3D(Basis.IDENTITY, Vector3(x, 0.12 + 0.85, z))
	q.exclude = [_player.get_rid()]
	return not _space.intersect_shape(q, 1).is_empty()

# First blocked point on the straight line a -> b (every 0.25 m), or "" when the capsule fits all the way.
func _line(a: Vector2, b: Vector2) -> String:
	var n := maxi(1, ceili(a.distance_to(b) / 0.25))
	for i in n + 1:
		var p := a.lerp(b, float(i) / float(n))
		if _blocked(p.x, p.y):
			return "(%.2f, %.2f)" % [p.x, p.y]
	return ""

func _path(name: String, pts: Array) -> void:
	for i in pts.size() - 1:
		var hit := _line(pts[i], pts[i + 1])
		_check(hit == "", "%s: blocked at %s on the way %s -> %s" % [name, hit, str(pts[i]), str(pts[i + 1])])

func _run() -> void:
	var b: Node3D = (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(b)
	await physics_frame
	await physics_frame
	_player = b.get_node("Player") as CharacterBody3D
	_space = root.get_world_3d().direct_space_state
	for id in ["odlewnia", "sprez"]:
		var n: int = b.halls["props"].get(id, 0)
		var bx: Array = b.halls["boxes"].get(id, [])
		print("%s: %d props, %d colliders, skipped %s" % [id, n, bx.size(), str(b.halls["skipped"].get(id, []))])
		_check(n >= 25 if id == "odlewnia" else n >= 8, "%s: only %d props" % [id, n])
		_check(bx.size() >= (15 if id == "odlewnia" else 3), "%s: too few colliders (%d)" % [id, bx.size()])
		_check((b.halls["skipped"][id] as Array).size() == 0, "%s: data drops props: %s" % [id, str(b.halls["skipped"][id])])
	# Doors, gate and the ladder foot of the foundry / compressor house.
	_check(not _blocked(-38.0, 139.8), "foundry north gate is blocked")
	_check(not _blocked(-38.0, 138.3), "just inside the foundry gate is blocked")
	_check(not _blocked(-22.4, 124.6), "foundry annex door is blocked from inside")
	_check(not _blocked(-54.0, 115.0), "compressor house door is blocked")
	_check(not _blocked(-53.0, 115.0), "just inside the compressor house door is blocked")
	_check(not _blocked(-44.4, 114.4), "foot of ladder drOdl is blocked")
	_check(not _blocked(-43.4, 113.6), "space beside the foot of ladder drOdl is blocked")
	# Walking lines (the capsule must fit along every segment).
	_path("gate -> annex door", [Vector2(-38, 139.8), Vector2(-38, 124.6), Vector2(-22.6, 124.6)])
	_path("gate -> ladder foot", [Vector2(-38, 138.0), Vector2(-38, 116.0), Vector2(-43.5, 115.5), Vector2(-43.5, 113.4)])
	_path("gate -> topialnia (west side)", [Vector2(-38, 139.0), Vector2(-38, 137.0), Vector2(-31.2, 137.0), Vector2(-31.2, 132.0)])
	_path("gate -> topialnia (round the furnace)", [Vector2(-31.2, 132.0), Vector2(-26.0, 131.8), Vector2(-24.9, 133.0)])
	_path("annex -> topialnia", [Vector2(-24.6, 124.6), Vector2(-29.5, 126.0), Vector2(-29.5, 131.5), Vector2(-27.0, 131.5)])
	_path("compressor house", [Vector2(-53.2, 115.0), Vector2(-51.8, 115.0), Vector2(-51.8, 116.6), Vector2(-51.8, 112.9)])
	# Cover: the furnace, a compressor and the receiver block a capsule; the platform's end (z 137) stays clear of the furnace.
	_check(_blocked(-28.0, 135.0), "cupola furnace does not block")
	_check(_blocked(-49.6, 113.7), "compressor does not block")
	_check(_blocked(-52.7, 113.1), "air receiver does not block")
	_check(not _blocked(-28.0, 136.9), "no free standing room between the cupola and the zasyp platform's edge (z 137)")
	_yard_checks(b)
	# Drawn only near.
	var cell: Variant = b.cells.get_cell("odlewnia")
	var cell2: Variant = b.cells.get_cell("sprez")
	_check(cell != null and cell2 != null, "missing cells odlewnia / sprez")
	if cell != null and cell2 != null:
		b.cells.update(-38.0, 124.0)
		_check((cell["interior"] as Node3D).visible and not (cell2["interior"] as Node3D).visible, "foundry should be drawn alone when the player is inside it")
		b.cells.update(30.0, 30.0)
		_check(not (cell["interior"] as Node3D).visible and not (cell2["interior"] as Node3D).visible, "foundry / compressor house are drawn from far away")
	_slit_checks(b)
	_front_checks(b)  # last: it builds the walls again and drops their records
	if _fails.is_empty():
		print("FOUNDRY6 OK")
		quit(0)
	else:
		for f in _fails:
			print("FOUNDRY6 FAIL: ", f)
		quit(1)

# A door of building `id` (from info.doors, the one on its outline), or {}.
func _door_of(b: Node3D, id: String) -> Array:
	var out := []
	for r in b.info["rects"]:
		if r["id"] != id:
			continue
		var rr := Rect2(r["x0"], r["z0"], r["x1"] - r["x0"], r["z1"] - r["z0"]).grow(0.3)
		for d in b.info["doors"]:
			if rr.has_point(Vector2(d["x"], d["z"])) and not out.has(d):
				out.append(d)
	return out

func _yard_checks(b: Node3D) -> void:
	var y: Dictionary = b.info["foundry_yard"]
	var c: Dictionary = y["counts"]
	print("yard props: ", c, ", solids ", y["solids"], ", dropped ", y["dropped"])
	for k in ["yard", "farm", "pumphouse", "pipes"]:
		_check(int(c[k]) > 0, "no %s props" % k)
	_check((y["dropped"] as Array).is_empty(), "yard data drops props: %s" % str(y["dropped"]))
	# Doors: the centre and one capsule width in front of and behind each.
	for id in ["pompownia", "sprez", "przybudowka", "odlewnia"]:
		var ds := _door_of(b, id)
		_check(not ds.is_empty(), "no door found for %s" % id)
		for d in ds:
			var n := Vector2(1, 0) if d["axis"] == "z" else Vector2(0, 1)
			var p := Vector2(d["x"], d["z"])
			for off in [-1.0, -0.5, 0.0, 0.5, 1.0]:
				var q: Vector2 = p + n * off
				_check(not _blocked(q.x, q.y), "door of %s blocked at %s" % [id, str(q)])
	_check(not _blocked(8.0, 134.15), "bund gap is blocked")
	_check(not _blocked(8.0, 133.0), "in front of the bund gap is blocked")
	_check(not _blocked(8.0, 135.0), "behind the bund gap is blocked")
	for l in [[-6.4, 144.0], [16.5, 126.6], [-50.0, 104.4]]:
		_check(not _blocked(l[0], l[1]), "ladder foot %s is blocked" % str(l))
	# The roads under the pipes and the clearance.
	for r in y["routes"]:
		var fp: Rect2 = r["rect"]
		var over := false
		for rd in y["roads"]:
			if (rd as Rect2).intersects(fp):
				over = true
		var need := 4.5 if over else 2.6
		print("pipe route %s: underside %.2f m, over a road %s" % [r["route"]["id"], r["underside"], str(over)])
		_check(float(r["underside"]) >= need, "pipe %s is only %.2f m above the ground (need %.1f)" % [r["route"]["id"], r["underside"], need])
	for i in 6:  # the road under the air pipe: a walk across it (the walkway's own posts stand at x -51.6..-50.4, not part of this stage; those of the pipe walkway of #1165 at the very edge of the road, z 101.9)
		var hit := _line(Vector2(-49.6, 102.4 + float(i)), Vector2(-44.0, 102.4 + float(i)))
		_check(hit == "", "road under the air pipe blocked at %s" % hit)
	# Walking lines through the zone.
	_path("gate -> foundry road -> bund gap", [Vector2(-38, 139.8), Vector2(-38, 143.5), Vector2(-12, 143.5), Vector2(-12, 130), Vector2(8, 130), Vector2(8, 134.5), Vector2(8, 135.0), Vector2(10, 135.0)])
	_path("round the tanks", [Vector2(10, 135.0), Vector2(16.75, 135.0), Vector2(16.75, 150.3), Vector2(-6.85, 150.3), Vector2(-6.85, 135.0), Vector2(8, 135.0)])
	_path("scrap yard -> dispenser -> pump house door", [Vector2(2.7, 122.4), Vector2(2.7, 124.5), Vector2(4.4, 124.5), Vector2(4.4, 128.0), Vector2(16.5, 128.0), Vector2(16.5, 130.25), Vector2(18.3, 130.25)])
	_path("machine park, behind the four lorries (#1163)", [Vector2(-2.9, 127.5), Vector2(9.0, 127.5), Vector2(9.0, 118.6), Vector2(-11.5, 118.6)])
	_path("scrap yard: the lane along the foundry wall", [Vector2(-21.35, 109.5), Vector2(-21.35, 127.0)])
	_check(_blocked(-17.5, 120.8), "scrap heap does not block")
	_check(_blocked(-13.7, 120.8), "crane post does not block")
	_check(_blocked(13.0, 137.0), "pump does not block")

# The baked outside (#1018): every outer wall has its shape, no shape reaches into an opening or too deep, roofs hang no further than told.
func _front_checks(b: Node3D) -> void:
	var cfg: Dictionary = b.cfg
	for s in b._segs:
		if s["kind"] != "shared" and s["r"]["id"] == "odlewnia":
			_check(Depot6Skins.cuts(s, cfg), "foundry wall %s %.1f (%.0f..%.0f) is still a plain box" % [s["axis"], s["c"], s["a0"], s["a1"]])
	var skin := Depot6Skins.of("odlewnia", cfg)
	var hall: Dictionary = cfg["foundry"]["hall"]
	var tris := 0
	var sets := {}
	for q: Dictionary in Depot6Skins.pieces(skin):
		sets[q["set"]] = true
		var out: Vector2 = Depot6Skins.OUT[q.get("out", "N")]
		var stand := Transform3D(Basis(Vector3.UP, atan2(out.x, out.y)), Vector3(q["at"][0], q["at"][1], q["at"][2]))
		var top := 9.0 if q["piece"] in ["annex_east", "south_annex", "annex_north"] else (11.0 if q["piece"] in ["melt_east", "melt_north", "step"] else float(hall["eave"]))
		var deep := 0.0
		var proud := 0.0
		var hit := ""
		var open_corner := ""
		for layer in Depot6Shapes._load(q["set"])[q["piece"]]:
			tris += (layer["idx"] as PackedInt32Array).size() / 3
			for v: Vector3 in layer["pos"]:
				var p: Vector3 = stand * v
				for d: Dictionary in b.info["doors"]:  # nothing stands in the gate or in the annex door
					var on: float = p.x if d["axis"] == "z" else p.z
					var along: float = p.z if d["axis"] == "z" else p.x
					if absf(on - float(d["c"])) < 0.6 and along > float(d["a"]) + 0.002 and along < float(d["b"]) - 0.002 and p.y < float(d["top"]) - 0.002:
						hit = str(p)
				if not String(q["piece"]).begins_with("lantern") and p.y < top - 0.01:
					deep = minf(deep, v.z)
					if p.y < 2.5:
						proud = maxf(proud, v.z)
					if q["piece"] == "front" and (p.x < float(hall["x0"]) + 0.4 or p.x > float(hall["x1"]) - 0.4) and p.z < float(hall["z1"]) - 0.001:  # the ends of the side walls lie in the front's plane
						open_corner = str(p)
		_check(hit == "", "%s stands in a doorway at %s" % [q["piece"], hit])
		_check(open_corner == "", "the corner pilaster is open at %s" % open_corner)
		_check(deep > -float(skin["depth"]) - 0.001, "%s reaches %.3f m into the wall" % [q["piece"], -deep])
		_check(proud < 0.29, "%s stands %.3f m out where people walk" % [q["piece"], proud])
	_check(tris > 8000 and tris <= 14000, "the foundry's shapes have %d triangles" % tris)
	print("foundry shapes: %d pieces, %d sets, %d triangles" % [Depot6Skins.pieces(skin).size(), sets.size(), tris])
	var bare := cfg.duplicate(true)
	(bare["skins"] as Dictionary).erase("odlewnia")
	var with := _wall_boxes(b, cfg)
	_check(with.size() > 5 and with == _wall_boxes(b, bare), "the foundry's wall colliders change with the shape")
	_roof_checks(cfg)

# Where strips of wall meet behind the shapes no sight line gets out (#1018): faces are one-sided, so only those turned to the eye count.
func _slit_checks(b: Node3D) -> void:
	var lines := []  # [eye, far end, stopped, joint]
	for j: Array in [[Vector3(-34, 1.65, 131), Vector3(-30.2, 12.5, 138), "hall / furnace house"], [Vector3(-37, 1.65, 134), Vector3(-30.03, 10, 131), "furnace house / annex"],
			[Vector3(-29, 1.65, 132), Vector3(-30, 5, 109.2), "south wall, hall / annex"], [Vector3(-34, 1.65, 131), Vector3(-30.1, 11.5, 131), "east wall over the roofs"]]:
		for i in 25:
			var p: Vector3 = j[1] + Vector3(0, 0, (i - 12) * 0.005) if j[2] == "hall / furnace house" else j[1] + Vector3((i - 12) * 0.005, 0, 0)
			lines.append([j[0], p + (p - j[0]).normalized() * 25.0, false, j[2]])
	for m: MeshInstance3D in b.find_children("*", "MeshInstance3D", true, false):
		if m.mesh == null:
			continue
		var box := (m.global_transform * m.get_aabb()).grow(0.01)
		var near := lines.filter(func(l: Array) -> bool: return not l[2] and box.intersects_segment(l[0], l[1]))
		if near.is_empty():
			continue
		var f := m.global_transform * m.mesh.get_faces()
		for i in range(0, f.size(), 3):
			var n := (f[i + 2] - f[i]).cross(f[i + 1] - f[i])
			for l: Array in near:
				if not l[2] and n.dot(l[1] - l[0]) < 0.0 and Geometry3D.segment_intersects_triangle(l[0], l[1], f[i], f[i + 1], f[i + 2]) != null:
					l[2] = true
	var open := {}
	for l: Array in lines:
		if not l[2]:
			open[l[3]] = int(open.get(l[3], 0)) + 1
	_check(open.is_empty(), "you can see out between two walls: %s" % open)

func _roof_checks(cfg: Dictionary) -> void:
	var f: Dictionary = cfg["foundry"]
	var h: Dictionary = f["hall"]
	var zone := Depot6Zone.new("test", cfg, 0.0)
	Depot6FoundryRoofs.build(zone, f, true)
	var half := float(h["x1"]) + float(h["overhang"]) - float(h["ridgeX"])
	var sag := 0.0
	var ends := 0.0
	var over := 0.0
	var under := 0
	var lowest := INF
	for key in zone.merge._b:
		for i: int in zone.merge._b[key]["v"].size():
			var p: Vector3 = zone.merge._b[key]["v"][i]
			var up: float = zone.merge._b[key]["n"][i].y
			if absf(p.x - float(h["ridgeX"])) > half + 0.001 or p.y > float(h["eave"]) + float(h["rise"]) + 0.001:
				continue  # the other roofs, the lantern's cap
			if up < -0.5 and p.y > 12.0:  # the underside, open to the hall (the annex's slab begins under its eave)
				under += 1
				lowest = minf(lowest, p.y)
			if p.y < float(h["eave"]) + 0.02 or up < 0.1:
				continue
			var flat := float(h["eave"]) + float(h["rise"]) * (1.0 - absf(p.x - float(h["ridgeX"])) / half)
			sag = maxf(sag, flat - p.y)
			over = maxf(over, p.y - flat)
			if p.z < float(h["z0"]) + float(h["gableT"]) + 0.01 or p.z > float(h["z1"]) - float(h["gableT"]) - 0.01:
				ends = maxf(ends, absf(flat - p.y))
	_check(sag > 0.1 and sag <= 0.25, "the hall roof sags %.2f m" % sag)
	_check(over < 0.001 and ends < 0.001, "the hall roof leaves its gables: %.3f m over the slope, %.3f m off at the ends" % [over, ends])
	_check(under >= 6 and is_equal_approx(lowest, float(h["eave"])), "the hall roof is open from below, or hangs under its eaves (%.2f)" % lowest)
	_check(zone.boxes.is_empty(), "the foundry roofs got colliders")
	print("foundry hall roof: sags %.2f m" % sag)

# The wall colliders the foundry gets with these settings.
func _wall_boxes(b: Node3D, cfg: Dictionary) -> Array:
	var zones := {}
	var zone_of := func(r: Dictionary) -> Depot6Zone:
		if not zones.has(r["id"]):
			zones[r["id"]] = Depot6Zone.new(r["id"], cfg, 0.0)
		return zones[r["id"]]
	Depot6Walls.emit_walls((b._segs as Array).map(func(s: Dictionary) -> Dictionary: return s.duplicate()), b.info["doors"], zone_of, cfg)
	return zones["odlewnia"].boxes
