# Depot 6: the warehouse yard is paved with old concrete slabs (Depot6YardSlabs): how many, how high, how even, where they may not lie,
# how much of the yard they cover, no colliders, and the floor still sounds like concrete.
#   godot --headless --path godot -s res://test/depot6_yard_slabs_test.gd
# Prints "DEPOT6_YARD_SLABS OK" (exit 0) or "DEPOT6_YARD_SLABS FAIL: <reason>" (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const STEP := 0.1  # metres between the sample points of the cover check

var _fails: Array[String] = []

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	_run()

func _run() -> void:
	var d := (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(d)
	await process_frame
	var areas := GameData.load_data("depot6/areas")
	var cfg := GameData.load_data("depot6/yard_slabs")
	var items: Array = GameData.load_data("depot6/buildings")["ITEMS"]
	var yard := Depot6YardSlabs.yard_rect(areas)
	var slabs: Array = d.yard_slabs["slabs"]
	_check(slabs.size() >= 45 and slabs.size() <= 80, "%d slabs" % slabs.size())
	var again := Depot6YardSlabs.layout(cfg, areas, items)
	_check(str(again) == str(slabs), "the same seed must lay the same yard")

	# the mesh itself: heights, fence, track strip, one surface
	var node := d.find_child("YardSlabs", true, false) as MeshInstance3D
	_check(node != null and node.mesh.get_surface_count() == 1, "one mesh with one surface")
	var lo := INF
	var hi := -INF
	if node != null:
		var arr := node.mesh.surface_get_arrays(0)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		for i in v.size():
			var p := node.global_transform * v[i]
			_check(yard.grow(0.001).has_point(Vector2(p.x, p.z)), "a vertex outside the fence: %s" % p)
			_check(p.z <= 24.2 or p.z >= 27.8, "a vertex on the track strip: %s" % p)
			_check(p.y <= 0.09, "a vertex above 0.09: %s" % p)
			if n[i].y > 0.99:
				lo = minf(lo, p.y)
				hi = maxf(hi, p.y)
		_check(lo >= 0.05 and hi <= 0.09, "slab tops %.4f..%.4f" % [lo, hi])
		_check(v.size() / 3 <= 2500, "%d triangles" % (v.size() / 3))
		_check(node.find_children("*", "CollisionObject3D", true, false).is_empty(), "slabs must not collide")
	_check((d.zones["ground"] as Depot6Zone).boxes.is_empty(), "the ground zone got colliders")

	# tilt of each slab and the step to its neighbours, over the whole shared edge
	var tilt := 0.0
	var step := 0.0
	var gate_off := 0.0
	for i in slabs.size():
		var s: Dictionary = slabs[i]
		var r: Rect2 = s["rect"]
		tilt = maxf(tilt, absf(float(s["tx"])) * r.size.x + absf(float(s["tz"])) * r.size.y)
		if r.position.x < yard.position.x + 0.01:
			for z in [r.position.y, r.end.y]:
				gate_off = maxf(gate_off, absf(Depot6YardSlabs.top_at(s, Vector2(r.position.x, z)) - 0.07))
		for j in range(i + 1, slabs.size()):
			var q: Rect2 = slabs[j]["rect"]
			var c := r.grow(0.001).intersection(q.grow(0.001))
			if c.has_area():
				for p: Vector2 in [c.position, c.end]:
					step = maxf(step, absf(Depot6YardSlabs.top_at(s, p) - Depot6YardSlabs.top_at(slabs[j], p)))
	_check(tilt <= 0.02, "tilt %.4f" % tilt)
	_check(step <= 0.025, "step between neighbours %.4f" % step)
	_check(gate_off <= 0.01, "the gate edge is %.4f off the road top" % gate_off)

	# cover: the free yard (no track strip, no building) lies under slabs; the lorry lane has no missing slab
	var hide := Depot6YardSlabs.covers(items, yard)
	var free := 0
	var paved := 0
	var lane_gaps := 0
	var x := yard.position.x + STEP * 0.5
	while x < yard.end.x:
		var z := yard.position.y + STEP * 0.5
		while z < yard.end.y:
			var p := Vector2(x, z)
			z += STEP
			if (p.y > 24.2 and p.y < 27.8) or hide.any(func(h): return (h as Rect2).has_point(p)):
				continue
			free += 1
			if slabs.any(func(s): return (s["rect"] as Rect2).has_point(p) and Geometry2D.is_point_in_polygon(p, s["poly"])):
				paved += 1
			elif p.y > 46.0 and p.y < 51.0 and p.x < 96.0 and not slabs.any(func(s): return (s["rect"] as Rect2).has_point(p)):
				lane_gaps += 1
		x += STEP
	var cover := float(paved) / float(free)
	_check(cover >= 0.9, "only %.1f %% of the free yard is paved" % (cover * 100.0))
	_check(lane_gaps == 0, "%d sample points of the lorry lane have no slab" % lane_gaps)

	# the weigher's hut has its own board floor over the slabs: whole inner rect and the doorway, above every slab, no collider
	var hut: Dictionary = d.yard["hut_floor"]
	var inner: Array = GameData.load_data("depot6/yard")["areas"]["budkaWag"]["rect"]
	_check((hut["rect"] as Rect2).grow(0.001).encloses(Rect2(inner[0], inner[2], float(inner[1]) - float(inner[0]), float(inner[3]) - float(inner[2]))), "the hut floor misses a part of the room")
	_check((hut["sill"] as Rect2).position.x <= 61.5 and (hut["sill"] as Rect2).end.x >= (hut["rect"] as Rect2).position.x, "a gap in the hut's doorway")
	_check(float(hut["top"]) <= 0.09 + 1e-6, "the hut floor is at %.3f" % hut["top"])
	for s in slabs:
		for k in ["rect", "sill"]:
			var c: Rect2 = (s["rect"] as Rect2).intersection(hut[k])
			if c.has_area():
				for p in [c.position, c.end, Vector2(c.position.x, c.end.y), Vector2(c.end.x, c.position.y)]:
					_check(Depot6YardSlabs.top_at(s, p) < float(hut["top"]) - 0.005, "a slab pokes through the hut floor at %s" % p)
	for bx in (d.zones["yard"] as Depot6Zone).boxes:
		_check(not (bx[0].y + bx[1].y * 0.5 < 0.12 and (hut["rect"] as Rect2).has_point(Vector2(bx[0].x, bx[0].z))), "the hut floor got a collider")

	# what you hear: concrete everywhere except the track
	var sf := get_first_node_in_group("surface_map")
	for p in [[57.0, 48.5], [70.0, 48.5], [89.0, 48.5], [60.0, 40.0], [97.0, 53.0], [66.0, 37.0], [80.0, 45.2], [58.0, 23.0], [57.0, 30.0], [96.0, 30.0]]:
		var got: String = sf.surface_at(Vector3(p[0], 0.0, p[1]))
		_check(got == "concrete", "the yard at %s sounds like %s" % [p, got])
	_check(sf.surface_at(Vector3(90.0, 0.0, 26.0)) == "gravel", "between the rails = gravel")
	# the picture under the slabs is earth, not asphalt
	_check(Depot6GroundMap.sample("asphalt", 70.0, 48.5) == 0.0, "asphalt is still painted under the slabs")
	_check(Depot6GroundMap.sample("asphalt", 52.0, 48.5) > 0.9, "the ring road outside the gate lost its asphalt")

	print("DEPOT6_YARD_SLABS %d slabs, %d broken corners, %d with rebar, %d triangles, tops %.4f..%.4f, tilt %.4f, step %.4f, cover %.1f %%" % [slabs.size(),
		slabs.filter(func(s): return s["corner"] >= 0).size(), slabs.filter(func(s): return not (s["rebar"] as Array).is_empty()).size(), d.yard_slabs["tris"], lo, hi, tilt, step, cover * 100.0])
	d.queue_free()
	await process_frame
	if _fails.is_empty():
		print("DEPOT6_YARD_SLABS OK")
		quit(0)
	else:
		print("DEPOT6_YARD_SLABS FAIL: ", "; ".join(_fails.slice(0, 12)))
		quit(1)
