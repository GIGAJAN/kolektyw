# Headless test of the foreman's gallery (#608): galLok at +4 in the loco hall, the glass booth on it (scripts/depot6/depot6_foreman_booth.gd),
# the stairs stGalW / stGalE, the crane ladder drLok that now starts on the gallery, and the props under it.
#   godot --headless --path godot -s res://test/depot6_gallery_test.gd
# Checks: the flood fill on the gallery (+4) reaches both ends THROUGH the booth and cannot go round it; the booth doors are open,
# the glass shut; a real player walks floor -> stGalW -> gallery -> booth -> stGalE -> workshop floor and back, no jump; the ladder
# climbs from the gallery to the crane walkway (+9); no gallery collider inside the loco envelope; no prop in a stair or on a post.
# Prints "DEPOT6 GALLERY OK" (exit 0) or "DEPOT6 GALLERY FAIL: <reason>" (exit 1).
extends SceneTree

const STEP := 0.3
const DECK := 4.0

var _fails: Array[String] = []
var _space: PhysicsDirectSpaceState3D

func _initialize() -> void:
	load("res://scripts/depot6/depot6_guards.gd").set("roll_places", false)  # walks laid out with the guards on their own beats (#1117)
	DirAccess.remove_absolute("user://save.json")
	_run()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _floor_y(x: float, z: float, from: float) -> float:
	var hit := _space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, from, z), Vector3(x, from - 6.0, z)))
	return float((hit["position"] as Vector3).y) if not hit.is_empty() else -INF

func _capsule_free(p: Vector3) -> bool:
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.8
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	q.transform = Transform3D(Basis(), p + Vector3(0, 0.95, 0))
	return _space.intersect_shape(q, 1).is_empty()

func _ray_hits(a: Vector3, b: Vector3) -> bool:
	return not _space.intersect_ray(PhysicsRayQueryParameters3D.create(a, b)).is_empty()

func _stand(x: float, z: float, fy: float) -> bool:
	return absf(_floor_y(x, z, fy + 0.5) - fy) < 0.06 and _capsule_free(Vector3(x, fy + 0.05, z))

func _key(p: Vector2, bounds: Rect2) -> int:
	return roundi((p.x - bounds.position.x) / STEP) * 100000 + roundi((p.y - bounds.position.y) / STEP)

func _reach(seeds: Array, fy: float, bounds: Rect2) -> Dictionary:
	var seen := {}
	var queue: Array = []
	for s in seeds:
		var sp: Vector2 = s
		if _stand(sp.x, sp.y, fy):
			seen[_key(sp, bounds)] = sp
			queue.append(sp)
			break
	var i := 0
	while i < queue.size():
		var p: Vector2 = queue[i]
		i += 1
		for dv in [Vector2(STEP, 0), Vector2(-STEP, 0), Vector2(0, STEP), Vector2(0, -STEP)]:
			var q: Vector2 = p + dv
			if not bounds.has_point(q):
				continue
			var k := _key(q, bounds)
			if not seen.has(k) and _stand(q.x, q.y, fy):
				seen[k] = q
				queue.append(q)
	return seen

func _any_near(r: Dictionary, p: Vector2, d := 0.5) -> bool:
	for v in r.values():
		if (v as Vector2).distance_to(p) < d:
			return true
	return false

func _flight_has_headroom(st: Dictionary) -> bool:
	var lo: Vector3 = st["lo"]
	var hi: Vector3 = st["hi"]
	for i in 11:
		var p := lo.lerp(hi, float(i) / 10.0)
		if _ray_hits(Vector3(p.x, p.y + 0.15, p.z), Vector3(p.x, p.y + 1.9, p.z)):
			return false
	return true

func _walk(player: CharacterBody3D, from: Vector3, to: Vector3, seconds: float) -> Vector3:
	player.global_position = from
	player.velocity = Vector3.ZERO
	player.rotation.y = atan2(-(to.x - from.x), -(to.z - from.z))
	for i in 3:
		await physics_frame
	Input.action_press("move_forward")
	var d := Vector2(to.x - from.x, to.z - from.z)
	for i in int(seconds * 60.0):
		await physics_frame
		var p := player.global_position
		if Vector2(p.x - from.x, p.z - from.z).dot(d) >= d.length_squared():
			break
	Input.action_release("move_forward")
	for i in 10:
		await physics_frame
	return player.global_position

func _leg(player: CharacterBody3D, name: String, from: Vector3, to: Vector3) -> void:
	var end := await _walk(player, from, to, 12.0)
	_check(absf(end.y - to.y) < 0.15 and Vector2(end.x - to.x, end.z - to.z).length() < 0.5, "walk, %s: from %s ended at %s, wanted %s" % [name, from, end, to])

# AABB of a collider entry [centre, size, yaw, pitch] (only the ones that are not turned).
func _aabb(bx: Array) -> AABB:
	var s: Vector3 = bx[1]
	return AABB((bx[0] as Vector3) - s * 0.5, s)

func _run() -> void:
	var b: Node3D = (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(b)
	for i in 3:
		await physics_frame
	_space = root.get_world_3d().direct_space_state
	var lv: Dictionary = b.levels
	var slabs := {}
	for s in lv["slabs"]:
		slabs[s["id"]] = s
	_check(slabs.has("galLok") and is_equal_approx(float(slabs["galLok"]["h"]), DECK), "no slab galLok at 4.0")
	var stairs := {}
	for st in lv["stairs"]:
		if String(st["id"]).begins_with("stGal"):
			stairs[st["id"]] = st
			_check(_flight_has_headroom(st), "stairs %s: no headroom (1.9 m) on the flight" % st["id"])
			var rise := (st["hi"] as Vector3).y - (st["lo"] as Vector3).y
			var run := Vector2((st["hi"] as Vector3).x - (st["lo"] as Vector3).x, (st["hi"] as Vector3).z - (st["lo"] as Vector3).z).length()
			_check(rad_to_deg(atan2(rise, run)) < 40.0, "stairs %s are steeper than 40 degrees" % st["id"])
	_check(stairs.size() == 2, "expected stGalW and stGalE, have %s" % str(stairs.keys()))
	# the whole gallery is one slab: the workshop half is not cut away (spans)
	_check(absf(_floor_y(-60.0, 70.6, 5.0) - DECK) < 0.06 and absf(_floor_y(-80.0, 74.2, 5.0) - DECK) < 0.06 and absf(_floor_y(-52.0, 74.4, 5.0) - DECK) < 0.06, "no deck in the workshop half of the gallery")
	# reachability on the gallery (+4)
	var bounds := Rect2(-89.0, 69.5, 42.0, 6.0)
	var r := _reach([Vector2(-87.0, 70.8), Vector2(-87.0, 71.0)], DECK, bounds)
	_check(r.size() > 300, "gallery flood fill found only %d spots" % r.size())
	_check(_any_near(r, Vector2(-87.0, 70.8)) and _any_near(r, Vector2(-50.0, 74.0), 0.6), "the gallery flood fill does not reach both ends")
	_check(_any_near(r, Vector2(-63.0, 72.3)), "the flood fill does not go through the booth")
	for p in (r as Dictionary).values():  # nobody gets round the booth outside its walls
		var v: Vector2 = p
		_check(not (v.x > -67.9 and v.x < -58.1 and (v.y < 70.3 or v.y > 74.7)), "a way round the booth at %s" % v)
	# the booth: doors open, glass and walls shut
	var bo: Dictionary = b.booth
	_check((bo["doors"] as Array).size() == 2, "the booth needs a door in each short side")
	for x in [-67.9, -58.1]:
		_check(not _ray_hits(Vector3(x - 0.5, DECK + 1.0, 72.3), Vector3(x + 0.5, DECK + 1.0, 72.3)), "the booth door at x %.1f is shut" % x)
		_check(_ray_hits(Vector3(x - 0.5, DECK + 1.0, 71.3), Vector3(x + 0.5, DECK + 1.0, 71.3)), "the booth wall beside the door at x %.1f is open" % x)
		_check(_ray_hits(Vector3(x - 0.5, DECK + 1.0, 73.3), Vector3(x + 0.5, DECK + 1.0, 73.3)), "the booth wall beside the door at x %.1f is open (north)" % x)
	for x in [-66.0, -63.0, -60.0]:
		_check(_ray_hits(Vector3(x, DECK + 1.5, 69.9), Vector3(x, DECK + 1.5, 70.6)), "the south glass is open at x %.1f" % x)
		_check(_ray_hits(Vector3(x, DECK + 1.5, 75.0), Vector3(x, DECK + 1.5, 74.4)), "the north glass is open at x %.1f" % x)
		_check(_ray_hits(Vector3(x, DECK + 0.5, 69.9), Vector3(x, DECK + 0.5, 70.6)), "the south sill is open at x %.1f" % x)
	_check(_ray_hits(Vector3(-63.0, DECK + 5.0, 72.0), Vector3(-63.0, DECK + 2.0, 72.0)), "the booth has no roof")
	_check((_clear_lane(-67.5, -58.5)), "the walk door to door in the booth is narrower than 0.9 m")
	# the ladder from the gallery to the crane walkway
	var lad := {}
	for l in lv["ladders"]:
		if l["id"] == "drLok":
			lad = l
	_check(not lad.is_empty(), "drLok was not built")
	if not lad.is_empty():
		_check(absf((lad["base"] as Vector3).y - DECK) < 0.01 and absf(float(lad["top"]) - 9.0) < 0.01, "drLok does not run from 4.0 to 9.0: %s" % str(lad))
	# loco envelope (WL10 on t6, z 65.9..69.1) free of gallery, booth and stairs (the west stair stands left of the track, x < -85)
	# (the loco itself stands there up to 4.7 m; everything of the gallery and the booth starts at 3.8 or higher, posts at z 70.1)
	var env := AABB(Vector3(-85.0, 0.3, 65.9), Vector3(51.0, 4.3, 3.2))
	var zone: Depot6Zone = b.cells.zone_of("halaLok")
	for bx in zone.boxes:
		if absf(float(bx[2])) > 1e-6 or absf(float(bx[3])) > 1e-6:
			continue
		var bb := _aabb(bx)
		_check(bb.position.y < 3.5 or not bb.intersects(env), "a collider of the hall hangs into the loco envelope: %s" % str(bb))
	# props: none in a stair or on a post of the gallery
	var keep := [Depot6Levels.rect({"x0": -87.8, "x1": -86.2, "z0": 65.0, "z1": 70.0}).grow(0.3), Depot6Levels.rect({"x0": -49.0, "x1": -44.0, "z0": 73.5, "z1": 75.0}).grow(0.3)]
	var ps := 0.2
	var n := ceili(39.0 / 6.0)
	for i in n + 1:
		var a := -88.0 + ps * 0.5 + (39.0 - ps) * float(i) / float(n)
		keep.append(Rect2(a - 0.2, 70.0, 0.4, 0.2))
	var tot := 0
	for id in b.halls["boxes"]:
		for bx in b.halls["boxes"][id]:
			var bb := AABB((bx[0] as Vector3) - (bx[1] as Vector3) * 0.5, bx[1])
			if bb.position.y > 2.5 or bb.size.y < 0.05:
				continue
			tot += 1
			for k in keep:
				_check(not (k as Rect2).intersects(Rect2(bb.position.x, bb.position.z, bb.size.x, bb.size.z)), "a prop stands in a stair or on a gallery post: %s" % str(bb))
	print("DEPOT6 GALLERY: %d gallery spots, %d prop boxes checked, halaLok props skipped: %s" % [r.size(), tot, str(b.halls["skipped"]["halaLok"])])
	# a real player walks it (stairs only, no jump), there and back
	var player := b.get_node("Player") as CharacterBody3D
	var legs := [
		["up stGalW", Vector3(-87.0, 0.05, 64.6), Vector3(-87.0, DECK, 70.6)],
		["to the booth door", Vector3(-87.0, DECK, 70.6), Vector3(-84.0, DECK, 72.3)],
		["along the gallery", Vector3(-84.0, DECK, 72.3), Vector3(-69.5, DECK, 72.3)],
		["through the booth", Vector3(-69.5, DECK, 72.3), Vector3(-56.5, DECK, 72.3)],
		["past the columns", Vector3(-56.5, DECK, 72.3), Vector3(-51.0, DECK, 72.3)],
		["to the east stairs", Vector3(-51.0, DECK, 72.3), Vector3(-51.0, DECK, 74.2)],
		["down stGalE", Vector3(-51.0, DECK, 74.2), Vector3(-43.5, 0.05, 74.2)],
	]
	print("GALLERY legs start")
	for l in legs:
		await _leg(player, String(l[0]), l[1], l[2])
	for i in range(legs.size() - 1, -1, -1):
		await _leg(player, "back, " + String(legs[i][0]), legs[i][2], legs[i][1])
	# climb the crane ladder from the gallery to the walkway at +9
	var ladder: Node3D = null
	for nd in b.find_children("*", "Node3D", true, false):
		if nd is Ladder and absf(float(nd.get("top_y")) - 9.0) < 0.01 and absf((nd.get("base") as Vector3).y - DECK) < 0.01:
			ladder = nd
	_check(ladder != null, "no ladder from the gallery (4.0) to 9.0")
	if ladder != null:
		var base: Vector3 = ladder.get("base")
		player.global_position = Vector3(base.x, DECK + 0.05, base.z + 0.3)
		player.velocity = Vector3.ZERO
		await physics_frame
		player.call("start_climb", ladder)
		Input.action_press("move_forward")
		for i in 900:
			await physics_frame
			if not player.get("ladder_active"):
				break
		Input.action_release("move_forward")
		for i in 20:
			await physics_frame
		_check(absf(player.global_position.y - 9.0) < 0.2, "the climb from the gallery ended at %s, wanted y 9" % player.global_position)
	if _fails.is_empty():
		print("DEPOT6 GALLERY OK")
		quit(0)
	else:
		for f in _fails:
			print("DEPOT6 GALLERY FAIL: ", f)
		quit(1)

# Is there a strip 0.9 m wide on the deck between x a and b (the booth, door to door) that a capsule fits on, straight?
func _clear_lane(a: float, c: float) -> bool:
	for z in [72.15, 72.3, 72.45]:  # a capsule 0.6 wide on each: free from z 71.85 to 72.75 = 0.9 m
		var x := a
		while x <= c:
			if not _stand(x, z, DECK):
				return false
			x += 0.25
	return true
