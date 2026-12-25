# Headless test of depot 6 stage 4 (#456): track maths and collision of the works tracks, the transfer-table pit and the wagons.
#   godot --headless --path godot -s res://test/depot6_tracks_test.gd
# Checks: a wagon-sized box slides along every track without touching anything (halls' gates, fence gate, loco shed doors),
# placed wagons do not overlap and stay between the track ends, every wagon has its collider, the pit has a floor and a
# hole in the ground, both ramps are walkable (rays), the deck can be rolled onto and crept under (capsules), buffer stops.
# Prints "TRACKS6 OK" (exit 0) or "TRACKS6 FAIL: <reason>" (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const SKIP_FIT := ["s1", "s2", "s3"]  # 11 m stubs (bogies only)
const FIT_LEN := 14.0
const FIT_W := 3.1
const COACH_LEN := 24.5
const RAIL_TOP := 0.26

var _fails: Array[String] = []
var _b: Node3D
var _space: PhysicsDirectSpaceState3D
var _player: CharacterBody3D
var _skip: Array[RID] = []
var _trk: Dictionary
var _rolling: Dictionary
var _cfg: Dictionary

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
	_trk = GameData.load_data("depot6/tracks")
	_rolling = GameData.load_data("depot6/rolling")
	_cfg = GameData.load_data("depot6/shells")
	_skip.append(_player.get_rid())
	# What the sliding box ignores: wagons themselves, the buffer stops and lever stands (zone tracks), the map edge.
	for path in ["rolling", "tracks", "bounds", "cell_lakiernia", "cell_hale"]:
		var body := _b.get_node_or_null(path + "/Colliders") as CollisionObject3D
		_check(body != null, "zone %s has no colliders" % path)
		if body != null:
			_skip.append(body.get_rid())
	_test_joints()
	_test_fit()
	_test_wagons()
	_test_pit()
	_test_coping()
	_test_deck()
	_test_stops()
	_test_bushes()
	if _fails.is_empty():
		print("TRACKS6 OK")
		quit(0)
	else:
		for f in _fails:
			printerr("TRACKS6 FAIL: " + f)
		quit(1)

func _ray_down(x: float, z: float, from_y := 3.0) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, from_y, z), Vector3(x, -4.0, z))
	q.exclude = [_player.get_rid()]
	return _space.intersect_ray(q)

# Rays that must not ignore the wagons / stops: only the player is excluded.
func _ray(a: Vector3, b: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b)
	q.exclude = [_player.get_rid()]
	return _space.intersect_ray(q)

# A box of `len` x `w` (y from 0.4 to railTop + 4.3) laid on the chord of the track around distance s.
func _box_hits(pts: PackedVector2Array, s: float, len: float) -> Array:
	var half := len / 2.0 - 0.05  # a hair shorter: the end of a track meets the buffer stop collider exactly
	var p1: Vector2 = Depot6Tracks.at(pts, s - minf(half - 2.5, 8.5))[0]
	var p2: Vector2 = Depot6Tracks.at(pts, s + minf(half - 2.5, 8.5))[0]
	var d := (p2 - p1).normalized()
	var shape := BoxShape3D.new()
	var top := RAIL_TOP + 4.3
	shape.size = Vector3(half * 2.0, top - 0.4, FIT_W)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.exclude = _skip
	var c := (p1 + p2) * 0.5
	q.transform = Transform3D(Basis(Vector3.UP, atan2(-d.y, d.x)), Vector3(c.x, (0.4 + top) * 0.5, c.y))
	return _space.intersect_shape(q, 4)

func _slide(tr: Dictionary, len: float) -> void:
	var pts := Depot6Tracks.vec_pts(tr["pts"])
	var l := Depot6Tracks.length_of(pts)
	var s := maxf(7.0, len / 2.0)  # a long box must start inside the track too
	var bad := 0
	var first := ""
	while s <= l - maxf(7.0, len / 2.0) + 1e-6:
		var hits := _box_hits(pts, s, len)
		if not hits.is_empty():
			bad += 1
			if first == "":
				var at: Vector2 = Depot6Tracks.at(pts, s)[0]
				first = "s=%.0f at (%.1f, %.1f) hits %s" % [s, at.x, at.y, str((hits[0]["collider"] as Node).get_parent().name)]
		s += 2.0
	_check(bad == 0, "a %.1f m wagon box does not fit track %s: %d spots blocked, first %s" % [len, tr["id"], bad, first])

# A track end that comes near another track must touch it: goodsLink once stopped 0.57 m before goods, a hole in the rails.
func _test_joints() -> void:
	for tr in _trk["TRACKS"]:
		var pts := Depot6Tracks.vec_pts(tr["pts"])
		for e: Vector2 in [pts[0], pts[-1]]:
			var near := INF
			for other in _trk["TRACKS"]:
				if other["id"] == tr["id"]:
					continue
				var o := Depot6Tracks.vec_pts(other["pts"])
				for i in range(1, o.size()):
					near = minf(near, e.distance_to(Geometry2D.get_closest_point_to_segment(e, o[i - 1], o[i])))
			_check(near < 0.02 or near > 3.0, "track %s ends %.2f m short of the next track at (%.1f, %.1f)" % [tr["id"], near, e.x, e.y])

func _test_fit() -> void:
	var n := 0
	for tr in _trk["TRACKS"]:
		if SKIP_FIT.has(tr["id"]) or (tr["id"] as String).begins_with("old"):  # old1..3 run through the wagon graveyard on purpose
			continue
		_slide(tr, FIT_LEN)
		n += 1
		if (tr["id"] as String).begins_with("t"):
			_slide(tr, COACH_LEN)
	print("%d tracks checked for a sliding wagon box" % n)

# 2D separating-axis overlap of two wagon footprints.
func _overlap(a: Dictionary, b: Dictionary) -> bool:
	for fp in [a, b]:
		for axis in [fp["u"], Vector2(-(fp["u"] as Vector2).y, (fp["u"] as Vector2).x)]:
			var ra := _radius(a, axis)
			var rb := _radius(b, axis)
			if absf(((b["c"] as Vector2) - (a["c"] as Vector2)).dot(axis)) >= ra + rb:
				return false
	return true

func _radius(fp: Dictionary, axis: Vector2) -> float:
	var u: Vector2 = fp["u"]
	var v := Vector2(-u.y, u.x)
	return absf(axis.dot(u)) * float(fp["hl"]) + absf(axis.dot(v)) * float(fp["hw"])

func _test_wagons() -> void:
	var fps := []
	for pl in _rolling["placements"]:
		var tr: Dictionary = Depot6Tracks.find(_trk["TRACKS"], pl["track"])
		var kind: Dictionary = _rolling["kinds"][pl["kind"]]
		var pts := Depot6Tracks.vec_pts(tr["pts"])
		var l := Depot6Tracks.length_of(pts)
		var s := float(pl["s"])
		var half := float(kind["len"]) / 2.0
		_check(s - half >= 0.0 and s + half <= l, "wagon %s on %s (s=%.1f) sticks out of the track (length %.1f)" % [pl["kind"], pl["track"], s, l])
		var at := Depot6Rolling.place(pts, s, float(kind["bogieAt"]))
		fps.append({"c": at["c"], "u": at["d"], "hl": half, "hw": float(kind["w"]) / 2.0, "name": "%s s=%.1f %s" % [pl["track"], s, pl["kind"]], "h": kind["h"]})
	for i in fps.size():
		for j in range(i + 1, fps.size()):
			_check(not _overlap(fps[i], fps[j]), "wagons overlap: %s and %s" % [fps[i]["name"], fps[j]["name"]])
		# every wagon has its collider: a ray from above hits the roof height
		var c: Vector2 = fps[i]["c"]
		var q := PhysicsRayQueryParameters3D.create(Vector3(c.x, 9.0, c.y), Vector3(c.x, -1.0, c.y))
		var h := _space.intersect_ray(q)
		var want := RAIL_TOP + float(fps[i]["h"])
		_check(not h.is_empty() and absf((h["position"] as Vector3).y - want) < 0.02, "wagon %s has no collider up to %.2f (hit %s)" % [fps[i]["name"], want, str(h.get("position"))])
	print("%d wagons placed" % fps.size())
	# two coaches fit side by side on t3 (a design decision)
	var t3 := 0
	for pl in _rolling["placements"]:
		if pl["track"] == "t3" and pl["kind"] == "coach":
			t3 += 1
	_check(t3 == 2, "t3 should hold 2 coaches, has %d" % t3)

func _test_pit() -> void:
	var h := _ray_down(-19.0, 40.0)
	_check(not h.is_empty() and absf((h["position"] as Vector3).y + 1.5) < 0.01, "no pit floor at y -1.5 under (-19, 40): %s" % str(h.get("position")))
	h = _ray_down(-19.0, 75.0)
	_check(not h.is_empty() and absf((h["position"] as Vector3).y) < 0.01, "ground is missing just north of the pit")
	h = _ray_down(-31.8, 40.0)  # the west wall top
	_check(not h.is_empty() and absf((h["position"] as Vector3).y) < 0.01, "pit wall top is not at ground level")
	for xc in _cfg["table"]["ramps"]["xs"]:
		var last := -99.0
		var z := 68.4
		while z <= 71.41:
			h = _ray_down(float(xc), z)
			if h.is_empty():
				_fails.append("ramp x=%.1f: nothing under z=%.1f" % [xc, z])
				break
			var y: float = (h["position"] as Vector3).y
			var ny: float = (h["normal"] as Vector3).y
			_check(y >= last - 0.01, "ramp x=%.1f z=%.1f goes down (%.2f after %.2f)" % [xc, z, y, last])
			_check(ny >= cos(deg_to_rad(40.0)), "ramp x=%.1f z=%.1f is too steep (normal.y %.2f)" % [xc, z, ny])
			if absf(z - 68.4) < 0.01:
				_check(absf(y + 1.5) < 0.02, "ramp x=%.1f starts at y %.2f, not on the pit floor" % [xc, y])
			last = y
			z += 0.2
		_check(absf(last) < 0.02, "ramp x=%.1f ends at y %.2f, not at the ground" % [xc, last])

# The coping may not end flush with the hole: there its face shares a plane with the cut edges of the ground and the two flicker.
func _test_coping() -> void:
	var r := Rect2()
	for it in GameData.load_data("depot6/buildings")["ITEMS"]:
		if it.get("id", "") == "table":
			r = Depot6Table.hole(it)
	var faces := 0
	var flush := 0
	for m: MeshInstance3D in _b.find_children("*", "MeshInstance3D", true, false):
		for s in (m.mesh.get_surface_count() if m.mesh != null else 0):
			var mat := m.get_active_material(s)
			if mat == null or mat.resource_name != Depot6CastSkin.TABLE:
				continue
			var v: PackedVector3Array = m.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
			for i in range(0, v.size() - 2, 3):  # merged meshes have no index
				var lo := m.global_transform * v[i].min(v[i + 1]).min(v[i + 2])
				var hi := m.global_transform * v[i].max(v[i + 1]).max(v[i + 2])
				if lo.y < -0.001 or hi.y < 0.05:
					continue
				faces += 1
				for x in [r.position.x, r.end.x]:
					flush += int(absf(lo.x - x) < 0.005 and absf(hi.x - x) < 0.005)
				for z in [r.position.y, r.end.y]:
					flush += int(absf(lo.z - z) < 0.005 and absf(hi.z - z) < 0.005)
	_check(faces > 0, "no coping found round the pit")
	_check(flush == 0, "%d triangles of the coping lie flush with the hole in the ground: they flicker" % flush)

func _capsule_hits(x: float, z: float, feet: float, height: float) -> bool:
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = height
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	q.transform = Transform3D(Basis.IDENTITY, Vector3(x, feet + height / 2.0, z))
	q.exclude = [_player.get_rid()]
	return not _space.intersect_shape(q, 1).is_empty()

func _test_deck() -> void:
	var h := _ray_down(-19.0, 17.0)
	_check(not h.is_empty() and absf((h["position"] as Vector3).y - 0.08) < 0.01, "deck plate top is not at 0.08: %s" % str(h.get("position")))
	# no step bigger than 0.09 when walking onto the deck from the south and from the siding side
	var last := 0.0
	for p in [Vector2(-19, 13.5), Vector2(-19, 14.4), Vector2(-19, 14.7)]:
		var y: float = (_ray_down(p.x, p.y)["position"] as Vector3).y
		_check(absf(y - last) <= 0.09, "step of %.2f m walking onto the deck from the south at z=%.1f" % [y - last, p.y])
		last = y
	last = 0.0
	for p in [Vector2(-5.5, 17), Vector2(-6.05, 17), Vector2(-6.2, 17)]:
		var y: float = (_ray_down(p.x, p.y)["position"] as Vector3).y
		_check(absf(y - last) <= 0.09, "step of %.2f m walking onto the deck from the east at x=%.2f" % [y - last, p.x])
		last = y
	# crouched (1.17 m) fits under the plate, standing (1.82 m) does not; and you can get there from the north side of the pit
	_check(not _capsule_hits(-19.0, 17.0, -1.48, 1.17), "a crouched player does not fit under the deck")
	_check(_capsule_hits(-19.0, 17.0, -1.48, 1.82), "a standing player fits under the deck (it should not)")
	var z := 22.0
	while z >= 17.0:
		_check(not _capsule_hits(-19.0, z, -1.48, 1.17), "crouched player is blocked on the way under the deck at z=%.1f" % z)
		z -= 0.5

func _test_stops() -> void:
	_check(not _ray(Vector3(-83, 1.0, 42), Vector3(-86, 1.0, 42)).is_empty(), "no buffer stop at the end of t3 (-85, 42)")
	_check(_ray(Vector3(-82, 1.0, 42), Vector3(-84.5, 1.0, 42)).is_empty(), "something blocks t3 before its buffer stop")
	_check(not _ray(Vector3(63, 1.0, 26), Vector3(60, 1.0, 26)).is_empty(), "no buffer stop at the end of whSiding (61, 26)")
	var stops: Array = _b.info["stops"]
	_check(stops.size() == 15, "expected 15 buffer stops (t1..t6, s1..s3, whSiding, shed1, shed2, old1..old3), have %d" % stops.size())
	_test_stop_look(stops)

# Every stop is one baked shape of the set "stops" (#899): all its triangles, inside the agreed outline, each facing the way
# its normal says; neighbours are worn differently; and nothing else (the old steel and rust boxes) stands in that outline.
const STOP_TRIS := 560
const STOP_LO := Vector3(-1.20, 0.08, -0.60)  # x across the track, y up, z towards the track from its end
const STOP_HI := Vector3(1.20, 1.53, 0.45)

func _test_stop_look(stops: Array) -> void:
	var shape := PackedInt32Array()
	var out := PackedInt32Array()
	var wrong := PackedInt32Array()
	var other := PackedInt32Array()
	for list: PackedInt32Array in [shape, out, wrong, other]:
		list.resize(stops.size())
	for node in _b.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.mesh == null:
			continue
		var mine := String(mi.name).begins_with("shapes_stops")
		var box := mi.global_transform * mi.get_aabb()
		for s in stops.size():
			var e: Vector2 = stops[s]["pos"]
			if not box.intersects(AABB(Vector3(e.x - 1.3, 0.0, e.y - 1.3), Vector3(2.6, 1.6, 2.6))):
				continue
			var to_stop := Transform3D(Basis(Vector3.UP, atan2(-stops[s]["dir"].x, -stops[s]["dir"].y)), Vector3(e.x, 0.0, e.y)).affine_inverse() * mi.global_transform
			for i in mi.mesh.get_surface_count():
				var m := mi.get_active_material(i)
				if m is ShaderMaterial and (m as ShaderMaterial).shader == Depot6RollingLook.SHADER:  # buffers of a wagon standing right at the stop
					continue
				if mine:
					_check(m is BaseMaterial3D and (m as BaseMaterial3D).albedo_texture != null and (m as BaseMaterial3D).texture_filter == BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS,
						"%s: no picture with a nearest + mipmap filter" % mi.name)
				var arr := mi.mesh.surface_get_arrays(i)
				var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
				var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
				for k in range(0, idx.size(), 3):
					var t := [to_stop * v[idx[k]], to_stop * v[idx[k + 1]], to_stop * v[idx[k + 2]]]
					if mine:
						if (t[0] as Vector3).length() > 3.0:  # the neighbour's, merged into the same mesh
							continue
						shape[s] += 1
						if not t.all(func(p: Vector3) -> bool: return _in_stop(p, 0.002)):
							out[s] += 1
						if (v[idx[k + 1]] - v[idx[k]]).cross(v[idx[k + 2]] - v[idx[k]]).dot(n[idx[k]] + n[idx[k + 1]] + n[idx[k + 2]]) > 1e-7:
							wrong[s] += 1
					elif t.all(func(p: Vector3) -> bool: return p.y > 0.28 and _in_stop(p, 0.05)):
						other[s] += 1
	for s in stops.size():
		_check(shape[s] > 300 and shape[s] <= STOP_TRIS, "buffer stop of %s: %d triangles of the baked shape (want 300..%d)" % [stops[s]["track"], shape[s], STOP_TRIS])
		_check(out[s] == 0, "buffer stop of %s: %d triangles outside its outline" % [stops[s]["track"], out[s]])
		_check(wrong[s] == 0, "buffer stop of %s: %d triangles wound against their normal" % [stops[s]["track"], wrong[s]])
		_check(other[s] == 0, "buffer stop of %s: %d triangles of something else in it" % [stops[s]["track"], other[s]])
	var worn := {}
	for s in stops.size():
		var e: Vector2 = stops[s]["pos"]
		var kind := Depot6Tracks.stop_piece(e)
		worn[kind] = true
		for q in s:
			var far := e.distance_to(stops[q]["pos"])
			_check(far > 8.0 or Depot6Tracks.stop_piece(stops[q]["pos"]) != kind, "the stops of %s and %s, %.1f m apart, are worn the same" % [stops[q]["track"], stops[s]["track"], far])
	_check(worn.size() == Depot6Tracks.STOPS.size(), "not every worn state of the stop is used: %s" % str(worn.keys()))

func _in_stop(p: Vector3, slack: float) -> bool:
	return AABB(STOP_LO, STOP_HI - STOP_LO).grow(slack).has_point(p)

# Thicket bushes (random, visual only) must never stand on a track: centre at least RAIL.clear + half the bush away.
func _test_bushes() -> void:
	var bushes: Array = _b.info["bushes"]
	_check(bushes.size() > 0, "no thicket bushes were made")
	var tracks: Array = GameData.load_data("depot6/tracks")["TRACKS"]
	for bush in bushes:
		var r: Rect2 = bush
		var c := r.get_center()
		var need := 3.1 + maxf(r.size.x, r.size.y) / 2.0 - 0.01
		for t in tracks:
			for p in t["pts"]:
				if c.distance_to(Vector2(p["x"], p["z"])) < need:
					_fails.append("a bush at %.1f, %.1f stands on track %s" % [c.x, c.y, t["id"]])
					return
