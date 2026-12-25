# Headless test of the depot 6 hall interiors (#466, scripts/depot6/depot6_halls.gd).
#   godot --headless --path godot -s res://test/depot6_halls_test.gd
# Checks, for the wagon hall, the loco hall and the paint shop: enough props; every collider of the props keeps clear of
# the track corridors (+-1.7 m), the pits, the stairs (+1.5 m), the ladder feet (+1.2 m), the doors and gates (2.5 m in front)
# and the tunnel stairs, the machines of the workshops hall (#609) too, which leave its aisle z 79.6..81.6 free; nothing stands taller than a walkway's underside above it; the interiors are drawn only near.
# Prints "DEPOT6 HALLS OK" (exit 0) or "DEPOT6 HALLS FAIL: <reason>" (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const MIN_PROPS := {"halaWag": 40, "halaLok": 35, "lakiernia": 30}
const HALL_RECT := {"halaWag": Rect2(-88, 31.5, 54, 20.8), "halaLok": Rect2(-88, 57.2, 54, 16), "lakiernia": Rect2(-88, 23, 54, 8.5)}

# The workshops hall (#609), in the order of its data: centre x, centre z, size of the box (and the height of its foot over the floor, if not 0). ON_BENCH = boxes standing on a bench of the list, after it:
# centre x, centre z, size, height of their foot over the floor.
const LATHE := Vector3(3.0, 1.25, 1.2)
const PRESS := Vector3(1.6, 2.9, 1.8)
const WORKSHOP := [
	[-66.0, 77.6, LATHE], [-70.4, 77.6, LATHE], [-74.8, 77.6, LATHE], [-64.2, 83.5, LATHE], [-68.6, 83.5, LATHE], [-73.0, 83.5, LATHE],
	[-57.6, 77.2, PRESS], [-53.2, 77.2, PRESS], [-61.6, 77.2, PRESS], [-52.4, 83.5, PRESS],
	[-57.1, 83.85, Vector3(3.6, 4.8, 2.5)],
	[-55.4, 76.9, Vector3(1.0, 0.6, 2.0)], [-61.2, 83.5, Vector3(1.0, 0.6, 2.0)], [-48.6, 82.9, Vector3(2.0, 0.6, 1.0)],
	[-80.55, 76.8, Vector3(4.6, 2.6, 1.3), -1.5],  # the wheel lathe, on the floor of its pit
	[-84.7, 84.5, Vector3(4.6, 2.1, 1.3)],  # the wheel press
	[-81.1, 83.2, Vector3(0.96, 0.96, 2.2)], [-79.84, 83.35, Vector3(0.96, 0.96, 2.2)],  # wheelsets
	[-77.5, 83.5, Vector3(2.2, 0.9, 0.8)],
]
const ON_BENCH := [[-77.18, 83.5, Vector3(0.4, 1.0, 0.6), 0.9]]  # the bench drill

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
	# The workshops hall (#609): the lathe is cover for a crouching player, the press for a standing one.
	var wr2 := Rect2(-88, 73.2, 46, 15)
	var bxs: Array = b.halls["boxes"].get("warsztaty", [])
	var want: Array[AABB] = []
	for m: Array in WORKSHOP + ON_BENCH:
		var ms: Vector3 = m[2]
		want.append(AABB(Vector3(float(m[0]) - ms.x / 2.0, 0.1 + (float(m[3]) if m.size() > 3 else 0.0), float(m[1]) - ms.z / 2.0), ms))
	_check(int(b.halls["props"].get("warsztaty", 0)) == WORKSHOP.size(), "warsztaty: expected %d machines and stacks, got %s" % [WORKSHOP.size(), str(b.halls["props"].get("warsztaty", 0))])
	_check(bxs.size() == WORKSHOP.size() + ON_BENCH.size(), "warsztaty: expected %d boxes, got %d" % [WORKSHOP.size() + ON_BENCH.size(), bxs.size()])
	_check((b.halls["skipped"].get("warsztaty", ["hall missing"]) as Array).is_empty(), "warsztaty: data drops props: %s" % str(b.halls["skipped"].get("warsztaty")))
	for i in mini(bxs.size(), want.size()):
		var bb := AABB((bxs[i][0] as Vector3) - (bxs[i][1] as Vector3) / 2.0, bxs[i][1])
		_check(bb.position.distance_to(want[i].position) < 0.01 and bb.size.distance_to(want[i].size) < 0.01, "warsztaty: machine box %d is %s" % [i, str(bb)])
		var r := Rect2(bb.position.x, bb.position.z, bb.size.x, bb.size.z)
		_check(wr2.grow(-0.45).encloses(r) and not r.intersects(Rect2(-88, 79.6, 46, 2.0)), "warsztaty: a machine stands in the aisle or outside")
		for d in b.info["doors"]:
			var dr := Rect2(float(d["c"]) - 2.5, float(d["a"]), 5.0, float(d["b"]) - float(d["a"])) if d["axis"] == "z" else Rect2(float(d["a"]), float(d["c"]) - 2.5, float(d["b"]) - float(d["a"]), 5.0)
			_check(not dr.intersects(r), "warsztaty: a machine blocks a door at (%.1f, %.1f)" % [d["x"], d["z"]])
	# Mercury lamps (#466): clear of walkways, floor and the crane bridge; some flicker; dead share as in the data.
	var mer: Dictionary = GameData.load_data("depot6/interiors")["mercury"]
	var inter: Dictionary = GameData.load_data("depot6/interiors")
	var lamps_n := 0
	var dead_n := 0
	var lit_n := 0  # working lamps of the halls that have them listed by name (#637)
	for id in HALL_RECT:
		var recs: Array = b.halls["lamps"].get(id, [])
		var flick := 0
		var pend := 0
		for rec in recs:
			lamps_n += 1
			dead_n += 1 if rec["dead"] else 0
			lit_n += 1 if not rec["dead"] and (mer["lit"] as Dictionary).has(id) else 0
			flick += 1 if rec["flicker"] else 0
			var lr := Rect2(float(rec["x"]) - float(rec["half"]), float(rec["z"]) - float(rec["half"]), 2.0 * float(rec["half"]), 2.0 * float(rec["half"]))
			if rec["kind"] == "pendant":
				pend += 1
				_check(float(rec["bottom"]) >= 3.1, "%s: lamp at (%.1f, %.1f) only %.1f m above the floor" % [id, rec["x"], rec["z"], rec["bottom"]])
				for w in _walkways(id, lv):
					if (w[0] as Rect2).intersects(lr):  # well over the head of a person standing up there
						_check(float(rec["bottom"]) >= float(w[1]) + 2.5, "%s: lamp at (%.1f, %.1f) hangs %.1f m over a walkway" % [id, rec["x"], rec["z"], float(rec["bottom"]) - float(w[1])])
				for c in inter["halls"][id].get("cranes", []):  # the bridge girder, its carriages and trolley
					var cb := Rect2(float(c["x"]) - 1.2, float(c["z0"]), 2.4, float(c["z1"]) - float(c["z0"]))
					if cb.intersects(lr):
						_check(float(rec["bottom"]) > float(c["y"]) + 1.2 or float(rec["top"]) < float(c["y"]), "%s: lamp at (%.1f, %.1f) is inside the crane bridge" % [id, rec["x"], rec["z"]])
		_check(pend >= 1, "%s: no pendant lamps" % id)
		if id != "lakiernia" and bool(mer.get("on", true)):
			_check(flick >= 1, "%s: no flickering lamp" % id)
	_check(lamps_n >= 40, "only %d lamps" % lamps_n)
	if bool(mer.get("on", true)):
		_check(float(dead_n) / float(maxi(lamps_n, 1)) <= float(mer["dead"]) + 0.12 and dead_n >= 1, "dead lamps %d of %d, data says %.2f" % [dead_n, lamps_n, mer["dead"]])
	else:
		_check(dead_n + lit_n == lamps_n, "hall lamps switched off, yet %d glow outside the halls of mercury.lit" % (lamps_n - dead_n - lit_n))
	# the interiors are hidden from far away and shown inside
	b.cells.update(31.5, 33.0)
	for id in ["hale", "lakiernia"]:
		_check(not (b.cells.get_cell(id)["interior"] as Node3D).visible, "%s interior is drawn from the east gate" % id)
	b.cells.update(-60.0, 42.0)
	_check((b.cells.get_cell("hale")["interior"] as Node3D).visible, "hale interior is not drawn inside the wagon hall")
	b.cells.update(-60.0, 28.0)
	_check((b.cells.get_cell("lakiernia")["interior"] as Node3D).visible, "paint shop interior is not drawn inside")
	# Hall floors are one calm concrete since #485 (variation comes from the wear-layer shader); still deterministic.
	var sh := GameData.load_data("depot6/shells")
	for id in ["halaWag", "halaLok"]:
		var r: Rect2 = HALL_RECT[id]
		var rd := {"x0": r.position.x, "x1": r.end.x, "z0": r.position.y, "z1": r.end.y}
		var p1 := Depot6Floor.pieces(rd, sh["hallFloor"][id])
		var kinds := {}
		for pc in p1:
			kinds[pc[4]] = true
		_check(kinds.size() >= 1, "%s floor has no pieces" % id)
		_check(str(p1) == str(Depot6Floor.pieces(rd, sh["hallFloor"][id])), "%s floor choice is not deterministic" % id)
	if _fails.is_empty():
		print("DEPOT6 HALLS OK")
		quit(0)
	else:
		print("DEPOT6 HALLS FAIL: " + "; ".join(_fails.slice(0, 8)))
		quit(1)

func _walkways(id: String, lv: Dictionary) -> Array:
	var out := []
	for e in lv["ELEVATED"]:
		var wr := Depot6Levels.rect(e["rect"])
		if HALL_RECT[id].encloses(wr):
			out.append([wr, float(e["h"])])
	return out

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
		if l.get("host", "") == id and float(l.get("from", 0.0)) < 2.5:  # not the ones that start up on a walkway
			out.append([Depot6Levels.rect(l["rect"]).grow(1.2), "ladder " + str(l["id"])])
	for d in doors:
		var r := Rect2(float(d["c"]) - 2.5, float(d["a"]), 5.0, float(d["b"]) - float(d["a"])) if d["axis"] == "z" else Rect2(float(d["a"]), float(d["c"]) - 2.5, float(d["b"]) - float(d["a"]), 5.0)
		if HALL_RECT[id].grow(0.2).intersects(r):
			out.append([r, "a door at (%.1f, %.1f)" % [d["x"], d["z"]]])
	return out
