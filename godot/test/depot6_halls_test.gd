# Headless test of the depot 6 hall interiors (#466, scripts/depot6/depot6_halls.gd).
#   godot --headless --path godot -s res://test/depot6_halls_test.gd
# Checks, for the wagon hall, the loco hall and the paint shop: enough props; every collider of the props keeps clear of
# the track corridors (+-1.7 m), the pits, the stairs (+1.5 m), the ladder feet (+1.2 m), the doors and gates (2.5 m in front)
# and the tunnel stairs; nothing stands taller than a walkway's underside above it; the interiors are drawn only near.
# Prints "DEPOT6 HALLS OK" (exit 0) or "DEPOT6 HALLS FAIL: <reason>" (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const MIN_PROPS := {"halaWag": 40, "halaLok": 35, "lakiernia": 30}
const HALL_RECT := {"halaWag": Rect2(-88, 31.5, 54, 20.8), "halaLok": Rect2(-88, 57.2, 54, 16), "lakiernia": Rect2(-88, 23, 54, 8.5)}

var _fails: Array[String] = []

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	_run()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _run() -> void:
	var b: Node3D = (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(b)
	await physics_frame
	var trk := GameData.load_data("depot6/tracks")
	var lv := GameData.load_data("depot6/levels")
	var lh: Dictionary = Depot6Levels.holes(lv, trk["TRACKS"])
	for id in HALL_RECT:
		var n: int = b.halls["props"].get(id, 0)
		_check(n >= int(MIN_PROPS[id]), "%s: only %d props (want %d)" % [id, n, MIN_PROPS[id]])
		_check((b.halls["boxes"][id] as Array).size() >= 15, "%s: too few colliders" % id)
		_check((b.halls["skipped"][id] as Array).size() == 0, "%s: data drops props: %s" % [id, str(b.halls["skipped"][id])])
		var outs := _blockers(id, trk["TRACKS"], lv, lh, b.info["doors"])
		var walks: Array = []
		for e in lv["ELEVATED"]:
			var wr := Depot6Levels.rect(e["rect"])
			if HALL_RECT[id].encloses(wr):
				walks.append([wr, float(e["h"])])
		for bx in b.halls["boxes"][id]:
			var c: Vector3 = bx[0]
			var s: Vector3 = bx[1]
			var r := Rect2(c.x - s.x / 2.0, c.z - s.z / 2.0, s.x, s.z)
			_check(HALL_RECT[id].grow(-0.45).encloses(r), "%s: collider at (%.1f, %.1f) outside the hall" % [id, c.x, c.z])
			for o in outs:
				_check(not (o[0] as Rect2).intersects(r), "%s: collider at (%.1f, %.1f) blocks %s" % [id, c.x, c.z, o[1]])
			for w in walks:
				if (w[0] as Rect2).intersects(r):
					_check(c.y + s.y / 2.0 <= float(w[1]) - 0.5, "%s: collider at (%.1f, %.1f) pokes into walkway at %.1f m" % [id, c.x, c.z, w[1]])
	# the interiors are hidden from far away and shown inside
	b.cells.update(31.5, 33.0)
	for id in ["hale", "lakiernia"]:
		_check(not (b.cells.get_cell(id)["interior"] as Node3D).visible, "%s interior is drawn from the east gate" % id)
	b.cells.update(-60.0, 42.0)
	_check((b.cells.get_cell("hale")["interior"] as Node3D).visible, "hale interior is not drawn inside the wagon hall")
	b.cells.update(-60.0, 28.0)
	_check((b.cells.get_cell("lakiernia")["interior"] as Node3D).visible, "paint shop interior is not drawn inside")
	# Floors vary by bay (#466): >= 3 materials per big hall, same on every build.
	var sh := GameData.load_data("depot6/shells")
	for id in ["halaWag", "halaLok"]:
		var r: Rect2 = HALL_RECT[id]
		var rd := {"x0": r.position.x, "x1": r.end.x, "z0": r.position.y, "z1": r.end.y}
		var p1 := Depot6Floor.pieces(rd, sh["hallFloor"][id])
		var kinds := {}
		for pc in p1:
			kinds[pc[4]] = true
		_check(kinds.size() >= 3, "%s floor uses only %d materials" % [id, kinds.size()])
		_check(str(p1) == str(Depot6Floor.pieces(rd, sh["hallFloor"][id])), "%s floor choice is not deterministic" % id)
	if _fails.is_empty():
		print("DEPOT6 HALLS OK")
		quit(0)
	else:
		print("DEPOT6 HALLS FAIL: " + "; ".join(_fails.slice(0, 8)))
		quit(1)

# Plain re-statement of the rules (own numbers, not the builder's): [Rect2, what].
func _blockers(id: String, tracks: Array, lv: Dictionary, lh: Dictionary, doors: Array) -> Array:
	var out := []
	for t in tracks:
		if str(t.get("host", "")) == id:
			var z := float(t["pts"][0]["z"])
			var x0 := float(t["pts"][-1]["x"])
			var x1 := float(t["pts"][0]["x"])
			out.append([Rect2(x0, z - 1.7, x1 - x0, 3.4), "track " + str(t["id"])])
	for h in lh["open"]:
		out.append([h, "a pit or stairs down"])
	for s in lv["STAIRS_UP"]:
		if s.get("host", "") == id:
			out.append([Depot6Levels.rect(s["rect"]).grow(1.5), "stairs " + str(s["id"])])
	for l in lv["LADDERS"]:
		if l.get("host", "") == id:
			out.append([Depot6Levels.rect(l["rect"]).grow(1.2), "ladder " + str(l["id"])])
	for d in doors:
		var r := Rect2(float(d["c"]) - 2.5, float(d["a"]), 5.0, float(d["b"]) - float(d["a"])) if d["axis"] == "z" else Rect2(float(d["a"]), float(d["c"]) - 2.5, float(d["b"]) - float(d["a"]), 5.0)
		if HALL_RECT[id].grow(0.2).intersects(r):
			out.append([r, "a door at (%.1f, %.1f)" % [d["x"], d["z"]]])
	return out
