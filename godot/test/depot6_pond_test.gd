# The angler's pond of depot 6 (#1155), numbers in data/depot6/relief.json (patch "pond") and pond.json.
#   godot --headless --fixed-fps 60 --path godot -s res://test/depot6_pond_test.gd   -> DEPOT6 POND OK
# Shallow everywhere, closed floor (nobody falls out of the map); you walk the jetty dry, step off its end, wade and get out on every side;
# water sounds like water, the jetty like wood; a guard finds a way to you in the water and on the jetty; it keeps off tracks and trees.
# What stands there stands on the deck, the ground or the bottom; nothing grows on the jetty or a path; the paths round it can be walked.
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const DEEPEST := 0.75
const MAX_TRIS := 4500          # boards, things and growth together, without the trees
const OLD_BIRCHES := [Vector2(39.1, -26.4), Vector2(39.4, -30.1)]

var _fails: Array[String] = []
var _builder: Node3D
var _player: CharacterBody3D
var _space: PhysicsDirectSpaceState3D

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	_run.call_deferred()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _run() -> void:
	load("res://scripts/depot6/depot6_guards.gd").set("roll_places", false)
	_builder = (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(_builder)
	for i in 3:
		await physics_frame
	_player = _builder.get_node("Player") as CharacterBody3D
	_space = root.get_world_3d().direct_space_state
	var r: Rect2 = Depot6Relief.holes()[0]
	var deck: AABB = _builder.pond["jetty"]
	var end := Vector2(deck.get_center().x, deck.end.z - 0.4)  # it runs north from the south bank
	_test_floor(r)
	_test_sound(r, end)
	_test_ground_file(r)
	_test_things(deck)
	_test_growth(deck)
	var from := Vector2(end.x, r.position.y - 1.0)
	await _walk(from, [end], "along the jetty")
	_check(absf(_player.global_position.y - deck.end.y) < 0.05, "on the jetty the feet are at %.2f" % _player.global_position.y)
	await _walk_on([end + Vector2(0.0, 2.5)], "off the end of the jetty")
	_check(_player.global_position.y < -0.5, "the player does not stand on the bottom: %.2f" % _player.global_position.y)
	var mid := r.get_center()
	for out: Vector2 in [Vector2(mid.x, r.end.y + 1.0), Vector2(mid.x - 2.5, r.position.y - 0.4), Vector2(r.end.x + 1.0, mid.y), Vector2(r.position.x - 1.0, mid.y)]:
		await _walk(mid + Vector2(1.0, 1.0), [out], "out of the water to %s" % out)
	var d := GameData.load_data("depot6/infra")
	var curves := Depot6Infra.curves()
	for i in curves.size():
		var id := String(d["paths"][i]["id"])
		if id.begins_with("pond"):
			var way: Array[Vector2] = []
			for k in range(0, curves[i].size(), 4):
				way.append(curves[i][k][0])
			way.append(curves[i][-1][0])
			await _walk(way[0], way, "path " + id)
	await _test_nav(mid, Vector3(end.x, deck.end.y, end.y))
	for f in _fails:
		print("DEPOT6 POND FAIL: %s" % f)
	if _fails.is_empty():
		print("DEPOT6 POND OK")
	quit(0 if _fails.is_empty() else 1)

func _test_floor(r: Rect2) -> void:
	var deepest := 0.0
	var wet := 0
	var n := 0
	for x in range(int(r.position.x) * 4 - 8, int(r.end.x) * 4 + 9):  # over the rims too: no gap between the hollow and the flat floor
		for z in range(int(r.position.y) * 4 - 8, int(r.end.y) * 4 + 9):
			var q := Vector2(x * 0.25 + 0.01, z * 0.25 + 0.01)
			var p := PhysicsRayQueryParameters3D.create(Vector3(q.x, 0.16, q.y), Vector3(q.x, -3.0, q.y))
			p.exclude = [_player.get_rid()]
			var h := _space.intersect_ray(p)
			_check(not h.is_empty() and (h["position"] as Vector3).y > -1.2, "no floor at %s" % q)
			n += 1
			var w := Depot6Relief.water(q.x, q.y)
			deepest = maxf(deepest, w)
			if w > 0.0:
				wet += 1
				_check(r.grow(-0.4).has_point(q), "the water runs over the rim at %s" % q)
	print("water %.2f m deep at most, %.0f m2 of it, %d rays" % [deepest, wet / 16.0, n])
	_check(deepest > 0.5 and deepest < DEEPEST, "the water is %.2f m deep" % deepest)
	_check(wet / 16.0 > 50.0, "a puddle of %.0f m2" % (wet / 16.0))
	for t: Array in _builder.zones["trees"].boxes:
		var o: Vector3 = t[0]
		_check(Depot6Relief.water(o.x, o.z) == 0.0, "a tree stands in the water at %s" % o)

# The Python bakes (water, props) paint and stand things by this file: it must be the hollow of the game.
func _test_ground_file(r: Rect2) -> void:
	var g := GameData.load_data("depot6/pond_ground")
	var off := 0.0
	for j in (g["h"] as Array).size():
		for i in (g["h"][j] as Array).size():
			var q := Vector2(float(g["x0"]) + i * float(g["cell"]), float(g["z0"]) + j * float(g["cell"])).min(r.end - Vector2.ONE * 0.001)
			off = maxf(off, absf(float(g["h"][j][i]) - Depot6Relief.at(q.x, q.y)))
	_check(off < 0.01, "pond_ground.json is %.2f m off: run tools/depot6_pond_ground.gd and bake the pond again" % off)

func _test_things(deck: AABB) -> void:
	var d := GameData.load_data("depot6/pond")
	var tris := 0
	var seen := 0
	for s: Dictionary in (_builder.zones["old"] as Depot6Zone).shapes:
		if s["set"] != "pond":
			continue
		seen += 1
		tris += (s["layer"]["idx"] as PackedInt32Array).size() / 3
		var turn := Transform3D(Basis(Vector3.UP, s["yaw"]), s["pos"])
		var low := INF       # over what is under it: the deck for his things, the ground or the bottom for the rest
		var walk := -INF     # the highest board where you walk
		for v: Vector3 in s["layer"]["pos"]:
			var p := turn * v
			if s["piece"] == "rod" and p.z < deck.end.z - 0.15:  # its butt lies on the boards, the twig further on is stuck between two
				low = minf(low, p.y - deck.end.y)
			elif s["piece"] != "rod":
				low = minf(low, p.y - (deck.end.y if s["piece"] == "seat" else Depot6Relief.at(p.x, p.z)))
			if s["piece"] == "jetty" and absf(p.x - deck.get_center().x) < 0.6 and p.z > deck.position.z and p.z < deck.end.z:
				walk = maxf(walk, p.y)
		_check(low < 0.03 and low > -0.6, "%s: its foot is %.2f m over what it stands on" % [s["piece"], low])
		if s["piece"] == "jetty":
			_check(absf(walk - deck.end.y) < 0.03, "the boards lie at %.3f m, you walk at %.3f" % [walk, deck.end.y])
	_check(seen == (d["things"] as Dictionary).size(), "%d things of %d" % [seen, (d["things"] as Dictionary).size()])
	for g: MeshInstance3D in _builder.find_children("*", "MeshInstance3D", true, false):
		if g.mesh is ArrayMesh and g.mesh.get_surface_count() > 0 and g.mesh.surface_get_material(0) == Depot6PondGrowth.material():
			tris += g.mesh.surface_get_array_len(0) / 3
	print("%d things, %d triangles with the reeds" % [seen, tris])
	_check(tris < MAX_TRIS, "%d triangles" % tris)
	var end := Vector2(deck.get_center().x, deck.end.z)
	for s: Array in d["solids"]:
		if float(s[2]) < 0.0:  # in the water
			_check(end.distance_to(end.clamp(Vector2(s[0], s[4]), Vector2(s[1], s[5]))) > 1.5, "no room to climb off the jetty: %s" % [s])
	for o: Vector2 in OLD_BIRCHES:
		_check(_builder.zones["trees"].boxes.any(func(t: Array) -> bool: return Vector2(t[0].x, t[0].z).distance_to(o) < 0.15), "the old birch at %s has moved" % o)

func _test_growth(deck: AABB) -> void:
	var lines := Depot6Infra.curves()
	var box := Rect2(deck.position.x, deck.position.z, deck.size.x, deck.size.z)
	var n := {}
	for g: Array in _builder.pond["grown"]:
		var q := Vector2(g[0], g[1])
		n[g[3]] = int(n.get(g[3], 0)) + 1
		_check(not box.grow(0.3).has_point(q), "%s grow on the jetty at %s" % [g[3], q])
		_check(Depot6GroundBlend.off_paths(lines, q) > 0.2, "%s grow on a path at %s" % [g[3], q])
		_check((Depot6Relief.water(q.x, q.y) > 0.0 and Depot6Relief.water(q.x, q.y) < 0.55) if g[3] == "reeds" else Depot6Relief.water(q.x, q.y) < 0.2, "%s in the wrong place: %s" % [g[3], q])
	print("grown: %s" % n)
	_check(int(n.get("reeds", 0)) > 40 and int(n.get("sedge", 0)) > 30, "bare banks: %s" % n)

func _test_sound(r: Rect2, end: Vector2) -> void:
	var s := _builder.get_node("Surface") as Depot6Surface
	var c := r.get_center()
	_check(s.surface_at(Vector3(c.x, Depot6Relief.at(c.x, c.y), c.y)) == "water", "wading sounds like %s" % s.surface_at(Vector3(c.x, Depot6Relief.at(c.x, c.y), c.y)))
	_check(s.surface_at(Vector3(r.position.x - 1.0, 0.0, c.y)) != "water", "the bank sounds like water")
	var q := PhysicsRayQueryParameters3D.create(Vector3(end.x, 1.0, end.y), Vector3(end.x, -1.0, end.y))
	q.exclude = [_player.get_rid()]
	_check(String((_space.intersect_ray(q)["collider"] as Node).get_meta("surface", "")) == "wood", "the jetty is not of wood")

func _walk(from: Vector2, points: Array[Vector2], what: String) -> void:
	_player.global_position = Vector3(from.x, Depot6Relief.at(from.x, from.y) + 0.1, from.y)
	_player.velocity = Vector3.ZERO
	for i in 10:
		await physics_frame
	await _walk_on(points, what)

func _walk_on(points: Array[Vector2], what: String) -> void:
	for to: Vector2 in points:
		var ok := false
		for i in 400:
			var p := _player.global_position
			var v := to - Vector2(p.x, p.z)
			if v.length() < 0.3:
				ok = true
				break
			_player.rotation.y = atan2(-v.x, -v.y)
			Input.action_press("move_forward")
			await physics_frame
		Input.action_release("move_forward")
		for i in 10:
			await physics_frame
		if not ok:
			_check(false, "%s: stuck at %s on the way to %s" % [what, _player.global_position, to])
			return

func _test_nav(mid: Vector2, jetty: Vector3) -> void:
	var nav: Depot6Nav = _builder.nav
	for i in 3000:
		if nav.ready_ok:
			break
		await physics_frame
	_check(nav.ready_ok, "the walkable mesh is not ready")
	var from := Vector3(50.0, 0.0, -27.0)  # the beat round the loco shed
	for to: Vector3 in [Vector3(mid.x + 1.0, Depot6Relief.at(mid.x + 1.0, mid.y), mid.y), jetty]:
		var way := nav.path(from, to)
		_check(not way.is_empty() and way[way.size() - 1].distance_to(to) < 0.7, "a guard cannot come to %s: %s" % [to, "no way" if way.is_empty() else str(way[way.size() - 1])])
