# The small dead infrastructure of depot 6 (#1147), data/depot6/infra.json: poles, heat channel, well, footbridge, pump, unfinished hut.
#   godot --headless --fixed-fps 60 --path godot -s res://test/depot6_infra_test.gd   -> DEPOT6 INFRA OK
# Everything stands on the ground; solids keep off paths, tracks and the guards' beats; no tree on a path, and the trees are where they
# were; no wire hangs in your face; you can walk every path; the hut hides you, lets you in and out, and a guard finds the way in.
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const STONE := 0.05
const TRACK_FREE := 2.0
const ROUTE_FREE := 1.2
const WIRE_MIN := 2.6
const NEW_TREES := 28              # at least so many more on the hills of the graveyard (#1154)
const TREES := [54, 55, -1261.5]   # trunks of the old groves, of the first ten groves on the hills, and the sum of all x of the latter (rounded): they may not move
const MAX_TRIS := 21000
const OVER_TRACK := 6.0
const BEAT := [22.0, 22.0, 25.8, 22.0, 22.0, 7.5, 23.6]  # m a guard walked on each leg of the graveyard beat before #1154 (the last one goes round a wagon; the third is 2 m longer since #1163: the mesh is cut into other pieces, all beats together are as long as before)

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
	var d := GameData.load_data("depot6/infra")
	var curves := Depot6Infra.curves()
	_test_ground(d)
	_test_wires()
	_test_solids(d, curves)
	_test_trees(curves)
	for c: Array in curves:
		for i in range(4, c.size() - 4, 4):
			_check(Depot6GroundMap.sample("dirt", c[i][0].x, c[i][0].y) > 0.5, "the path is lost at %s" % c[i][0])
	_test_hut_sight()
	await _test_walks(d, curves)
	await _test_guard_way()
	for f in _fails:
		print("DEPOT6 INFRA FAIL: %s" % f)
	if _fails.is_empty():
		print("DEPOT6 INFRA OK")
	quit(0 if _fails.is_empty() else 1)

func _pieces() -> Array:
	return (_builder.zones["old"] as Depot6Zone).shapes.filter(func(s: Dictionary) -> bool: return s["set"] in ["infra", "infra_north"])

func _corners(s: Dictionary) -> Array:
	var turn := Transform3D(Basis(Vector3.UP, s["yaw"]), s["pos"])
	return Array(s["layer"]["pos"] as PackedVector3Array).map(func(v: Vector3) -> Vector3: return turn * v)

func _test_ground(d: Dictionary) -> void:
	var stand := Depot6Infra.standing(d) + Depot6Infra.standing(d["north"])
	var names := stand.map(func(p: Array) -> String: return p[0])
	var tris := 0
	var seen := 0
	for s: Dictionary in _pieces():
		tris += (s["layer"]["idx"] as PackedInt32Array).size() / 3
		if not names.has(s["piece"]):
			continue
		seen += 1
		var over := INF  # the lowest corner over the ground right under it
		for v: Vector3 in _corners(s):
			over = minf(over, v.y - Depot6Relief.at(v.x, v.z))
		_check(over < STONE and over > -0.45, "%s: its foot is %.2f m over the ground" % [s["piece"], over])
		_check(absf((s["pos"] as Vector3).y - Depot6Relief.at(s["pos"].x, s["pos"].z)) < STONE, "%s stands at the wrong height" % s["piece"])
	_check(seen == stand.size(), "%d things stand there, not %d" % [seen, stand.size()])
	print("%d pieces, %d triangles, %d tufts" % [seen, tris, _builder.infra["tufts"]])
	_check(tris < MAX_TRIS, "%d triangles" % tris)

# Both ends of every whole wire touch the pole or the hook they are tied to (they once hung a metre beside the insulators).
func _test_wire_ends(which: String, d: Dictionary) -> void:
	var by := {}
	for s: Dictionary in _pieces():
		by[String(s["piece"])] = s
	for i in (d["wires"] as Array).size():
		var w: Array = d["wires"][i]
		var line: Array = _corners(by["%swire%d" % [which, i]])
		for id: String in [w[0], w[2]]:
			var holder: Dictionary = by.get(id, by.get("hook_" + id, {}))
			_check(not holder.is_empty(), "%swire%d is tied to nothing: %s" % [which, i, id])
			if holder.is_empty():
				continue
			var gap := INF
			for h: Vector3 in _corners(holder):
				for v: Vector3 in line:
					gap = minf(gap, h.distance_to(v))
			_check(gap < 0.15, "%swire%d hangs %.2f m from %s" % [which, i, gap, id])

# Only the broken ends may come down to you, and never onto a path; over a track a wire hangs high above anything that ran there.
func _test_wires() -> void:
	var low := INF
	var over := INF
	var curves := Depot6Infra.curves()
	for s: Dictionary in _pieces():
		if String(s["piece"]).begins_with("north_torn"):
			for v: Vector3 in _corners(s):
				_check(v.y > WIRE_MIN or Depot6GroundBlend.off_paths(curves, Vector2(v.x, v.z)) > 0.0, "%s hangs on a path at %s" % [s["piece"], v])
				_check(v.y > Depot6Relief.at(v.x, v.z) - 0.05, "%s runs into the ground at %s" % [s["piece"], v])
		elif "wire" in String(s["piece"]):
			for v: Vector3 in _corners(s):
				low = minf(low, v.y)
				_check(v.z < -4.0 or v.z > 70.0, "%s hangs over the tracks at %s" % [s["piece"], v])
			var ends := _corners(s)
			ends.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.z < b.z)
			for i in range(1, ends.size()):  # the pieces of the wire that pass over the first track of the graveyard
				if ends[i - 1].z < 100.0 and ends[i].z > 96.0:
					over = minf(over, minf(ends[i - 1].y, ends[i].y))
	_test_wire_ends("", GameData.load_data("depot6/infra"))
	_test_wire_ends("north_", GameData.load_data("depot6/infra")["north"])
	print("the lowest whole wire hangs at %.2f m, over the first track of the graveyard at %.2f m" % [low, over])
	_check(over < 100.0 and over >= OVER_TRACK, "a wire %.2f m over the track" % over)
	_check(low > WIRE_MIN, "a wire hangs at %.2f m" % low)

func _test_solids(d: Dictionary, curves: Array) -> void:
	var all := (d["solids"] as Array) + Depot6Infra.hut_solids(d)
	var tracks := []
	for t: Dictionary in GameData.load_data("depot6/tracks")["TRACKS"]:
		for i in range(0, (t["pts"] as Array).size(), 2):
			tracks.append(Vector2(t["pts"][i]["x"], t["pts"][i]["z"]))
	var beats := []
	for g: Dictionary in GameData.load_data("depot6/guards")["pois"]:
		var ro: Array = g["route"]
		for i in ro.size():
			beats.append([Vector2(ro[i]["x"], ro[i]["z"]), Vector2(ro[(i + 1) % ro.size()]["x"], ro[(i + 1) % ro.size()]["z"])])
	for s: Array in all:
		var r := Rect2(s[0], s[4], float(s[1]) - float(s[0]), float(s[5]) - float(s[4]))
		var off := func(q: Vector2) -> float: return q.distance_to(q.clamp(r.position, r.end))
		for q: Vector2 in tracks:
			_check(off.call(q) > TRACK_FREE, "a solid by the track at %s: %s" % [q, s])
		for b: Array in beats:
			for k in 60:
				_check(off.call((b[0] as Vector2).lerp(b[1], k / 59.0)) > ROUTE_FREE, "a solid on a beat: %s" % [s])
		if float(s[3]) == 0.12 or float(s[2]) > 2.0:  # the footbridge is for walking on, the lintel for walking under
			continue
		for c: Array in curves:
			for p: Array in c:
				_check(off.call(p[0]) > float(p[1]), "a solid on a path at %s: %s" % [p[0], s])

func _test_trees(curves: Array) -> void:
	var more: Array = _builder.tree_info["more"]
	var sum := 0.0
	for t: Array in more.slice(0, TREES[1]):
		sum += float(t[0])
	print("trees: %d old, %d on the hills, sum of x %.1f" % [_builder.tree_info["trunks"], more.size(), sum])
	_check(int(_builder.tree_info["trunks"]) == TREES[0] and more.size() >= TREES[1] + NEW_TREES and absf(sum - float(TREES[2])) < 1.0, "the trees have moved")
	for b: Array in (_builder.zones["trees"] as Depot6Zone).boxes:  # every trunk, the old groves and the poplars too
		var q := Vector2(b[0].x, b[0].z)
		_check(Depot6GroundBlend.off_paths(curves, q) - float(b[1].x) * 0.5 > 0.25 and Depot6GroundBlend.off_paths(curves, q) >= 0.6, "a tree %.2f m from a path at %s" % [Depot6GroundBlend.off_paths(curves, q), q])

func _sees(from: Vector3, to: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.exclude = [_player.get_rid()]
	return _space.intersect_ray(q).is_empty()

func _test_hut_sight() -> void:
	var track := Vector3(-70.2, 1.6, -3.0)
	_check(_sees(track, Vector3(-70.2, 1.05, -14.4)), "the window hole is not open")
	_check(not _sees(track, Vector3(-68.8, 1.05, -14.4)), "seen through the wall beside the window")
	_check(not _sees(track, Vector3(-70.2, 0.6, -14.4)), "seen through the wall under the window")
	_check(_sees(track + Vector3(-1, 0, 0), Vector3(-72.4, 1.6, -15.0)), "the doorway is shut")
	_check(_sees(Vector3(-77.5, 1.6, -16.0), Vector3(-73.0, 1.05, -16.0)), "the west side is shut")

func _walk(from: Vector2, points: Array, what: String, jump := false) -> void:
	_player.global_position = Vector3(from.x, Depot6Relief.at(from.x, from.y) + 0.15, from.y)
	_player.velocity = Vector3.ZERO
	for i in 10:
		await physics_frame
	for to: Vector2 in points:
		var ok := false
		var still := 0
		for i in 600:
			var p := _player.global_position
			var v := to - Vector2(p.x, p.z)
			if v.length() < 0.3:
				ok = true
				break
			_player.rotation.y = atan2(-v.x, -v.y)
			Input.action_press("move_forward")
			await physics_frame
			still = still + 1 if _player.global_position.distance_to(p) < 0.005 else 0
			if jump and still > 5:
				Input.action_press("jump")
				await physics_frame
				Input.action_release("jump")
				still = 0
		Input.action_release("move_forward")
		if not ok:
			_check(false, "%s: stuck at %s on the way to %s" % [what, _player.global_position, to])
			return

func _test_walks(d: Dictionary, curves: Array) -> void:
	var path := {}
	for i in curves.size():
		path[d["paths"][i]["id"]] = range(0, curves[i].size(), 4).map(func(k: int) -> Vector2: return curves[i][k][0]) + [curves[i][-1][0]]
	await _walk(path["station"][0], path["station"] + path["bench"], "station road to the bench")
	await _walk(path["tower"][0], path["tower"], "tower to the signal box")
	await _walk(path["bridge"][0], path["bridge"], "over the footbridge")
	_check(_player.global_position.distance_to(Vector3(path["bridge"][-1].x, 0.0, path["bridge"][-1].y)) < 0.6, "the footbridge does not lead over the ditch")
	await _walk(Vector2(59.5, 77.6), [Vector2(59.5, 82), Vector2(60.5, 86), Vector2(63, 90.1), Vector2(64.5, 93)] + path["graveyard"] + [Vector2(91.75, 135.2)], "from the garages through the graveyard and the hole in the fence")
	await _walk(path["graveyard_road"][0], path["graveyard_road"], "from the road into the graveyard")
	await _walk(path["hut"][0], path["hut"] + [Vector2(-73.8, -16.0)], "path to the hut")
	await _walk(Vector2(-73.8, -16.0), [Vector2(-77.3, -16.2)], "out of the hut by the west", true)

func _test_guard_way() -> void:
	var nav: Depot6Nav = _builder.nav
	for i in 3000:
		if nav.ready_ok:
			break
		await physics_frame
	_check(nav.ready_ok, "the walkable mesh is not ready")
	var to := Vector3(-73.0, 0.0, -16.0)
	var way := nav.path(Vector3(-71.0, 0.0, -9.0), to)
	_check(not way.is_empty() and way[way.size() - 1].distance_to(to) < 0.8, "a guard cannot follow you into the hut: %s" % [way])
	var door := false
	for p: Vector3 in way:
		door = door or (p.x > -73.1 and p.x < -71.7 and absf(p.z + 13.5) < 1.2)
	_check(door, "the way in is not through the doorway: %s" % [way])
	for g: Dictionary in GameData.load_data("depot6/guards")["pois"]:  # the beat through the graveyard is as short as before (#1154)
		if g["id"] != "cmentarzysko":
			continue
		var ro: Array = g["route"]
		for i in ro.size():
			var a := Vector3(ro[i]["x"], 0.0, ro[i]["z"])
			var b := Vector3(ro[(i + 1) % ro.size()]["x"], 0.0, ro[(i + 1) % ro.size()]["z"])
			var leg := nav.path(a, b)
			var walked := 0.0
			for k in range(1, leg.size()):
				walked += leg[k].distance_to(leg[k - 1])
			_check(not leg.is_empty() and leg[-1].distance_to(b) < 0.6 and walked < float(BEAT[i]) + 0.5, "the guard's beat is blocked from %s to %s: %.1f m walked" % [a, b, walked])
	var gate := Vector3(91.75, 0.0, 135.2)
	var through := nav.path(Vector3(63, 0.0, 90.1), gate)
	_check(not through.is_empty() and through[-1].distance_to(gate) < 0.8, "a guard finds no way from the garages to the hole in the fence")
