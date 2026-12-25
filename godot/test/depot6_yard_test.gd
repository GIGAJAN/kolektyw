# Headless test of depot 6 stage 6d (#508): the warehouse yard, the weigher's hut, the loco shed interior and the sand tower
# (scripts/depot6/depot6_yard.gd, depot6_shed.gd, data/depot6/yard.json).
#   godot --headless --path godot -s res://test/depot6_yard_test.gd
# Checks: nothing the yard, the hut, the warehouse, the shed or the sand tower stands in the track corridors (+-1.7 m) of the
# siding and the shed tracks, in the shed pits, or in front of a gate, a door or the warehouse aisle; the data drops no prop;
# prop counts per area; the wagon at siding s=43 has both bogies over the weighbridge plate and the one at s=29 clears the
# ramp edge; the player WALKS up the ramp steps to the dock height; the aisle from the warehouse gate is free; the shed pits
# and the weigher's hut door are free to stand in.
# Prints "DEPOT6 YARD OK" (exit 0) or "DEPOT6 YARD FAIL: <reason>" (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const MIN_PROPS := {"budkaWag": 4, "magazyn": 15, "lokomotywownia": 20}
const CORRIDOR := 1.7
const TIMEOUT_MS := 120000

var _fails: Array[String] = []
var _b: Node3D
var _player: CharacterBody3D
var _space: PhysicsDirectSpaceState3D
var _started_ms := 0

func _initialize() -> void:
	load("res://scripts/depot6/depot6_guards.gd").set("roll_places", false)  # walks laid out with the guards on their own beats (#1117)
	_started_ms = Time.get_ticks_msec()
	DirAccess.remove_absolute("user://save.json")
	_run()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _ticks(n: int) -> void:
	for i in n:
		await physics_frame

func _floor_y(x: float, z: float, from: float) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, from, z), Vector3(x, from - 30.0, z))
	var hit := _space.intersect_ray(q)
	return float((hit["position"] as Vector3).y) if not hit.is_empty() else -INF

func _capsule_free(p: Vector3) -> bool:
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.8
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	q.transform = Transform3D(Basis(), p + Vector3(0, 0.95, 0))
	return _space.intersect_shape(q, 1).is_empty()

# Puts the player at `from` facing `to`, holds W until it is past `to` (or time runs out). Returns where it ended.
func _walk(from: Vector3, to: Vector3, seconds: float) -> Vector3:
	_player.global_position = from
	_player.velocity = Vector3.ZERO
	_player.rotation.y = atan2(-(to.x - from.x), -(to.z - from.z))
	await _ticks(3)
	Input.action_press("move_forward")
	var d := Vector2(to.x - from.x, to.z - from.z)
	for i in int(seconds * 60.0):
		await physics_frame
		var p := _player.global_position
		if Vector2(p.x - from.x, p.z - from.z).dot(d) >= d.length_squared():
			break
	Input.action_release("move_forward")
	await _ticks(10)
	return _player.global_position

func _run() -> void:
	_b = (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(_b)
	await _ticks(3)
	_player = _b.get_node("Player") as CharacterBody3D
	_space = root.get_world_3d().direct_space_state
	var trk := GameData.load_data("depot6/tracks")
	var lv := GameData.load_data("depot6/levels")
	var lh: Dictionary = Depot6Levels.holes(lv, trk["TRACKS"])
	var yard: Dictionary = _b.yard
	var shed: Dictionary = _b.shed
	_test_counts(yard, shed)
	_test_clear_of_ways(yard, shed, trk["TRACKS"], lh)
	_test_wagons(trk["TRACKS"])
	await _test_ramp_steps(yard)
	_test_walkable(yard, trk["TRACKS"])
	_finish()

func _test_counts(yard: Dictionary, shed: Dictionary) -> void:
	for res in [yard, shed]:
		for id in res["props"]:
			if MIN_PROPS.has(id):
				_check(int(res["props"][id]) >= int(MIN_PROPS[id]), "%s: only %d props (want %d)" % [id, res["props"][id], MIN_PROPS[id]])
			_check((res["skipped"][id] as Array).is_empty(), "%s: the data drops props: %s" % [id, str(res["skipped"][id])])
	for id in MIN_PROPS:
		_check(yard["props"].has(id) or shed["props"].has(id), "area %s was not built" % id)
	_check((shed["tower"] as Array).size() == 4, "the sand tower has %d legs" % (shed["tower"] as Array).size())

# Every collider of every area against the corridors of the tracks, the pits and the areas' own no-go rectangles.
func _test_clear_of_ways(yard: Dictionary, shed: Dictionary, tracks: Array, lh: Dictionary) -> void:
	var ways := []  # [Rect2, what]
	for t in tracks:
		if ["whSiding", "shed1", "shed2"].has(String(t["id"])):
			var pts: Array = t["pts"]
			var z := float(pts[0]["z"])
			var xa := minf(float(pts[0]["x"]), float(pts[-1]["x"]))
			var xb := maxf(float(pts[0]["x"]), float(pts[-1]["x"]))
			ways.append([Rect2(xa, z - CORRIDOR, xb - xa, 2.0 * CORRIDOR), "track " + String(t["id"])])
	for h in lh["open"]:
		ways.append([(h as Rect2).grow(0.3), "a pit"])
	for d in _b.info["doors"]:  # gates and doors of the hut and the shed: 2.5 m in front
		var r := Rect2(float(d["c"]) - 2.5, float(d["a"]), 5.0, float(d["b"]) - float(d["a"])) if d["axis"] == "z" else Rect2(float(d["a"]), float(d["c"]) - 2.5, float(d["b"]) - float(d["a"]), 5.0)
		if Rect2(56.0, -30.0, 40.0, 60.0).intersects(r):  # only the doors of the yard and the shed are ours
			ways.append([r, "a door at (%.1f, %.1f)" % [d["x"], d["z"]]])
	var boxes := []
	for res in [yard, shed]:
		for id in res["boxes"]:
			for o in res["outs"][id]:
				if str(o["what"]) != "a prop of the old model":
					ways.append([o["r"], "%s: %s" % [id, o["what"]]])
			for bx in res["boxes"][id]:
				boxes.append([id, bx])
	for leg in shed["tower"]:
		boxes.append(["tower", [Vector3((leg as Rect2).get_center().x, 1.0, (leg as Rect2).get_center().y), Vector3((leg as Rect2).size.x, 2.0, (leg as Rect2).size.y)]])
	_check(boxes.size() >= 60, "only %d prop colliders in the yard and the shed" % boxes.size())
	for e in boxes:
		var c: Vector3 = e[1][0]
		var s: Vector3 = e[1][1]
		var r := Rect2(c.x - s.x / 2.0, c.z - s.z / 2.0, s.x, s.z)
		for w in ways:
			if str(w[1]).begins_with("track ") or str(w[1]) == "a pit" or str(w[1]).begins_with("a door"):
				_check(not (w[0] as Rect2).intersects(r), "%s: collider at (%.1f, %.1f) blocks %s" % [e[0], c.x, c.z, w[1]])
			elif str(w[1]).begins_with(str(e[0]) + ": "):
				_check(not (w[0] as Rect2).intersects(r), "collider at (%.1f, %.1f) blocks %s" % [c.x, c.z, w[1]])

func _test_wagons(tracks: Array) -> void:
	var rolling := GameData.load_data("depot6/rolling")
	var items := GameData.load_data("depot6/buildings")["ITEMS"] as Array
	var plate := Rect2()
	var ramp := Rect2()
	for it in items:
		var r: Dictionary = it["rect"]
		if it["id"] == "waga":
			plate = Rect2(r["x0"], r["z0"], r["x1"] - r["x0"], r["z1"] - r["z0"])
		if it["id"] == "rampa":
			ramp = Rect2(r["x0"], r["z0"], r["x1"] - r["x0"], r["z1"] - r["z0"])
	_check(plate.size.x > 11.0, "no weighbridge plate in the plan")
	var sid: Variant = Depot6Tracks.find(tracks, "whSiding")
	var pts := Depot6Tracks.vec_pts(sid["pts"])
	for pl in rolling["placements"]:
		if pl["track"] != "whSiding":
			continue
		var k: Dictionary = rolling["kinds"][pl["kind"]]
		var s := float(pl["s"])
		var z := float((Depot6Tracks.at(pts, s)[0] as Vector2).y)
		_check(ramp.position.y - (z + float(k["w"]) / 2.0) >= 0.3, "wagon at s=%.0f: only %.2f m from the ramp edge" % [s, ramp.position.y - (z + float(k["w"]) / 2.0)])
		if s > 40.0:  # the open wagon stands on the scale: both bogies (their wheels) over the plate
			for sg in [-1.0, 1.0]:
				var bx := float((Depot6Tracks.at(pts, s + sg * float(k["bogieAt"]))[0] as Vector2).x)
				var half := float(k["bogieLen"]) / 2.0
				_check(bx - half >= plate.position.x and bx + half <= plate.end.x, "wagon at s=%.0f: bogie at x %.1f (+-%.1f) is off the plate %.0f..%.0f" % [s, bx, half, plate.position.x, plate.end.x])

# The player walks from the ground over the steps onto the dock and ends up at its height.
func _test_ramp_steps(yard: Dictionary) -> void:
	var st: Dictionary = yard["steps"]
	var lo: Vector3 = st["lo"]
	var hi: Vector3 = st["hi"]
	var end := await _walk(Vector3(lo.x - 0.6, 0.05, lo.z), Vector3(hi.x + 0.8, hi.y, hi.z), 8.0)
	_check(absf(end.y - hi.y) < 0.15 and end.x > hi.x, "ramp steps: walked from x %.1f, ended at %s (top %s)" % [lo.x - 0.6, end, hi])

# The aisle from the warehouse gate runs free over its raised floor, the hut door opens to a standing capsule.
func _test_walkable(yard: Dictionary, tracks: Array) -> void:
	var fl := float(yard["floors"]["magazyn"])
	_check(absf(fl - 1.1) < 0.05, "warehouse floor is at %.2f, wanted 1.1" % fl)
	var z := 33.0
	while z <= 41.0:
		var fy := _floor_y(76.3, z, 3.0)
		_check(absf(fy - fl) < 0.06, "aisle at z %.0f: floor %.2f, wanted %.2f" % [z, fy, fl])
		_check(_capsule_free(Vector3(76.3, fl + 0.05, z)), "aisle at z %.0f is blocked" % z)
		z += 1.0
	_check(_capsule_free(Vector3(62.8, 0.05, 31.1)), "the weigher's hut: no room to stand inside its door")
	_check(_capsule_free(Vector3(60.5, 0.05, 31.1)), "the weigher's hut: the door front is blocked")
	for t in tracks:  # shed pits: floor at -1.4 where nothing stands
		if t.has("pit") and ["shed1", "shed2"].has(String(t["id"])):
			var p: Dictionary = t["pit"]
			var x := float(p["x1"]) - 3.0
			var pz := float(t["pts"][0]["z"])
			var fy := _floor_y(x, pz, -0.2)
			_check(absf(fy + 1.4) < 0.05, "pit of %s at x %.0f: floor %.2f, wanted -1.4" % [t["id"], x, fy])
	var plate_y := _floor_y(69.0, 24.9, 0.5)  # beside the rail, on the plate (from inside the wagon box: rays ignore it)
	_check(absf(plate_y - 0.115) < 0.03, "weighbridge plate top at %.3f, wanted 0.115" % plate_y)

func _finish() -> void:
	if _fails.is_empty():
		print("DEPOT6 YARD OK")
		quit(0)
	else:
		print("DEPOT6 YARD FAIL: " + "; ".join(_fails.slice(0, 8)))
		quit(1)

func _process(_delta: float) -> bool:
	if Time.get_ticks_msec() - _started_ms > TIMEOUT_MS:
		print("DEPOT6 YARD FAIL: timed out")
		quit(1)
	return false
