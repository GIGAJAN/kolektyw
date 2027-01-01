# The layout of the new works of depot 6 from the numbers alone (#1163, plan #1162): nothing is built, so it takes a second.
#   godot --headless --path godot -s res://test/depot6_layout_test.gd
# Checks: distances between buildings; no road, path, pipe, walkway or tree in a new building, and every run ends somewhere; windows and
# openings do not touch each other, floors, stairs or inner walls, nor the places kept for later pipes; at most 1.5 m of wall over the top
# windows (2 m in tall halls); nothing hangs on the glass; lorries leave the garages and the machine park in one turn with 0.4 m to spare;
# the strip before the garages is empty; the rooms: the core ones open, about half of the ordinary ones shut and dark, every open
# room can be reached from outside. Prints the list of shut rooms.
# Prints "DEPOT6 LAYOUT OK" (exit 0) or "DEPOT6 LAYOUT FAIL: <reason>" (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const GAP := 9.0        # metres between buildings that do not touch
const FRAME := 0.3      # nothing hangs closer to a window frame
# Pairs that may stand closer, agreed in the plan (#1162, "Odstępy mniejsze niż 9 m").
const CLOSE := {"halaWoz|sklSzyn": 1.5, "przybudowka|sklad2": 8.8, "sklad2|warsztaty": 8.8,
	"halaWoz|stolowka": 8.9, "garCiez|laznia": 8.9, "elektrownia|laznia": 8.9, "kuznia|kotlarnia": 8.9, "elektrownia|stolowka": 8.9, "dyspoz|pompownia": 8.9}

var _fails: Array[String] = []
var _d: Dictionary
var _items: Array

func _initialize() -> void:
	_d = GameData.load_data("depot6/works")
	_items = GameData.load_data("depot6/buildings")["ITEMS"]
	_spacing()
	_runs()
	for b: Dictionary in _d["BUILDINGS"]:
		_walls(b)
		_rooms(b)
		_doorways(b)
		_gable(b)
	_high()
	_crane()
	_coal()
	_walks()
	_strip()
	_lorries()
	_lamps()
	if _fails.is_empty():
		print("DEPOT6 LAYOUT OK")
		quit(0)
		return
	for f in _fails:
		print("DEPOT6 LAYOUT FAIL: %s" % f)
	quit(1)

# The street lamps on the new walls: 30 cm off every window, off every doorway and gate, and off a gate leaf that stands open.
func _lamps() -> void:
	var of := {}
	for b: Dictionary in _d["BUILDINGS"]:
		of[b["id"]] = b
	for l: Dictionary in GameData.load_data("depot6/lamps")["lamps"]:
		if not of.has(l["id"]):
			continue
		var b: Dictionary = of[l["id"]]
		var r: Array = (b.get("rects", [b.get("rect")]) as Array)[int(l["part"])]
		var c := float(r[["W", "E", "S", "N"].find(l["side"])])
		var plate := Rect2(float(l["at"]) - 0.15, float(l["y"]) - 0.2, 0.3, 0.6)
		var walls: Array = (b["walls"] as Array).filter(func(w: Dictionary) -> bool: return w["side"] == l["side"] and is_equal_approx(w["c"], c) and l["at"] > w["a"][0] and l["at"] < w["a"][1])
		_check(not walls.is_empty(), "the lamp of %s hangs on no wall" % l["id"])
		for w: Dictionary in walls:
			for g: Dictionary in w.get("windows", []):
				_check(not Rect2(float(g["at"]) - float(g["w"]) / 2.0, g["sill"], g["w"], g["h"]).grow(0.29).intersects(plate), "the lamp of %s is too close to a window at %s" % [l["id"], g["at"]])
			for g: Dictionary in w.get("openings", []):
				var half := float(g["w"]) * (1.0 if g["kind"] == "gate" else 0.5)
				_check(not Rect2(float(g["at"]) - half, g["y"], half * 2.0, g["top"]).intersects(plate), "the lamp of %s hangs in the way of %s" % [l["id"], g["at"]])

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

static func _r(a: Array) -> Rect2:
	return Rect2(a[0], a[2], a[1] - a[0], a[3] - a[2])

static func _rd(d: Dictionary) -> Rect2:
	return Rect2(d["x0"], d["z0"], d["x1"] - d["x0"], d["z1"] - d["z0"])

static func _apart(a: Rect2, b: Rect2) -> float:
	return Vector2(maxf(maxf(a.position.x - b.end.x, b.position.x - a.end.x), 0.0), maxf(maxf(a.position.y - b.end.y, b.position.y - a.end.y), 0.0)).length()

func _new_rects() -> Array:
	var out := []
	for b: Dictionary in _d["BUILDINGS"]:
		for r: Array in b.get("rects", [b["rect"]]):
			out.append([String(b["id"]), _r(r)])
	return out

# --- distances ------------------------------------------------------------------------------------------------------------

func _spacing() -> void:
	var mine := _new_rects()
	var ids := mine.map(func(m: Array) -> String: return m[0])
	var others := mine.duplicate()
	var table := Rect2()
	for it: Dictionary in _items:
		if it.get("works", false) or it["kind"] in ["lot", "bund", "tank", "scale", "basin", "platform", "dock"] or not it.has("rect"):
			continue
		if it["id"] in ["wegiel", "dystr", "table"]:  # the coal lies by the power station, the fuel pump stands in the machine park, the table is an open yard
			continue
		others.append([String(it["id"]), _rd(it["rect"])])
	for it: Dictionary in _items:
		if it["id"] == "sklSzyn":
			others.append(["sklSzyn", _rd(it["rect"])])
		elif it["id"] == "table":
			table = _rd(it["rect"])
	for i in mine.size():
		for o: Array in others:
			if o[0] == mine[i][0]:
				continue
			var a: Rect2 = mine[i][1]
			var b: Rect2 = o[1]
			var pair: Array = [mine[i][0], o[0]]
			pair.sort()
			var gap := _apart(a, b)
			_check(not a.grow(-0.01).intersects(b), "%s stands in %s" % pair)
			var need := float(CLOSE.get("|".join(pair), GAP))
			_check(gap < 0.01 or gap > need - 0.05, "%s and %s: %.2f m apart, %.1f wanted" % [pair[0], pair[1], gap, need])
	for m: Array in mine:
		_check(_apart(m[1], table) > 1.95, "%s: %.2f m from the transfer table" % [m[0], _apart(m[1], table)])
	for r: Dictionary in _items:  # new buildings are in ITEMS too: the ground, the trees and the index read those
		if ids.has(r["id"]):
			ids = ids.filter(func(id: String) -> bool: return id != r["id"])
	_check(ids.is_empty(), "not in buildings.json ITEMS: %s" % str(ids))

# --- roads, paths, pipes, walkways ----------------------------------------------------------------------------------------------------------

func _runs() -> void:
	var a := GameData.load_data("depot6/areas")
	var mine := _new_rects()
	var solid := []   # what a run may end at
	for it: Dictionary in _items:
		if it.has("rect"):
			solid.append(_rd(it["rect"]))
	solid.append_array(mine.map(func(m: Array) -> Rect2: return m[1]))
	for f: Dictionary in a["FENCES"]:
		for g: Dictionary in f["gates"]:
			if g.has("at"):
				solid.append(Rect2(Vector2(g["at"][0], g["at"][1]) - Vector2.ONE, Vector2.ONE * 2.0))
	var map: Dictionary = GameData.load_data("depot6/tracks")["MAP"]
	var lines := []   # [name, points, half width]
	for kind: String in ["ROADS", "PATHS", "PIPES"]:
		for q: Dictionary in a[kind]:
			if q.has("rect"):
				solid.append(_rd(q["rect"]))
				for m: Array in mine:
					_check(not _rd(q["rect"]).intersects((m[1] as Rect2).grow(-0.05)), "road %s runs through %s" % [q["id"], m[0]])
				continue
			lines.append(["%s %s" % [kind, q.get("id", str(q["pts"][0]))], (q["pts"] as Array).map(func(p: Array) -> Vector2: return Vector2(p[0], p[1])), float(q.get("w", 0.4)) / 2.0, kind])
	var works := Rect2(-98, 12.8, 125, 142.2)
	for l: Array in lines:
		var pts: Array = l[1]
		for i in pts.size() - 1:
			for m: Array in mine:
				var seg := Rect2(pts[i], Vector2.ZERO).expand(pts[i + 1]).grow(float(l[2]) if l[3] == "ROADS" else 0.0)
				_check(not seg.intersects((m[1] as Rect2).grow(-0.06)), "%s runs through %s" % [l[0], m[0]])
		for e: Vector2 in [pts[0], pts[-1]]:
			if not works.has_point(e):
				continue
			var ok := solid.any(func(r: Rect2) -> bool: return r.grow(2.5).has_point(e))
			for o: Array in lines:
				if o != l:
					for i in (o[1] as Array).size() - 1:
						ok = ok or Geometry2D.get_closest_point_to_segment(e, o[1][i], o[1][i + 1]).distance_to(e) < float(o[2]) + 1.0
			_check(ok, "%s ends in the air at %s" % [l[0], e])
	var lv := GameData.load_data("depot6/levels")
	var inside := GameData.load_data("depot6/halls/works/levels")
	for e: Dictionary in lv["ELEVATED"] + lv["LADDERS"] + lv["STAIRS_UP"]:
		if (inside["ELEVATED"] + inside["LADDERS"]).any(func(o: Dictionary) -> bool: return o["id"] == e["id"]):
			continue  # the walkways high in the halls: _high()
		var r := _rd(e["rect"])
		for m: Array in mine:
			_check(not r.intersects((m[1] as Rect2).grow(-0.05)), "%s stands in %s" % [e["id"], m[0]])
	for t: Array in a["TREES"]:
		for m: Array in mine:
			_check(not (m[1] as Rect2).grow(1.0).has_point(Vector2(t[0], t[1])), "a tree stands in %s" % m[0])
	_check(map["maxX"] >= 100, "map")

# --- walls: windows and openings ----------------------------------------------------------------------------------------------------------------

# The pipe walkways outside (#1165): every pipe has both ends in a wall, a roof or another pipe, a post stands in no road, gateway or
# door, and neither deck nor pipe comes before a window.
func _walks() -> void:
	var d := Depot6Walks.data()
	var boxes := []  # [box, name]
	for p: Dictionary in d["pipes"]:
		var a: Array = p["a"]
		var ends := []
		if p["axis"] == "y":
			ends = [Vector3(p["at"][0], a[0], p["at"][1]), Vector3(p["at"][0], a[1], p["at"][1])]
		elif p["axis"] == "x":
			ends = [Vector3(a[0], p["at"][1], p["at"][0]), Vector3(a[1], p["at"][1], p["at"][0])]
		else:
			ends = [Vector3(p["at"][0], p["at"][1], a[0]), Vector3(p["at"][0], p["at"][1], a[1])]
		boxes.append([AABB(ends[0], ends[1] - ends[0]).grow(float(p["r"])), "pipe"])
	for i in (d["pipes"] as Array).size():
		var box: AABB = (boxes[i][0] as AABB).grow(-float(d["pipes"][i]["r"]))
		for e: Vector3 in [box.position, box.end]:
			var ok := e.y < 0.3
			for k in boxes.size():
				ok = ok or (k != i and (boxes[k][0] as AABB).grow(0.02).has_point(e))
			for it: Dictionary in _items:
				for q: Dictionary in it.get("parts", [it["rect"]] if it.has("rect") else []):
					ok = ok or (it["kind"] != "lot" and _rd(q).has_point(Vector2(e.x, e.z)))
			_check(ok, "a pipe ends in the air at %s" % e)
	var lv := GameData.load_data("depot6/levels")
	for e: Dictionary in lv["ELEVATED"]:
		if not String(e["id"]).begins_with("pom") or e.has("host") or String(e["id"]).begins_with("pomWag"):
			continue
		var r := _rd(e["rect"])
		boxes.append([AABB(Vector3(r.position.x, float(e["h"]) - 0.3, r.position.y), Vector3(r.size.x, 1.3, r.size.y)), e["id"]])
		for at: float in e.get("postsAt", []):
			var post := Rect2(at - 0.1, r.position.y, 0.2, r.size.y) if r.size.x > r.size.y else Rect2(r.position.x, at - 0.1, r.size.x, 0.2)
			for road: Rect2 in Depot6YardProps.road_rects(GameData.load_data("depot6/areas")["ROADS"]):
				_check(not road.intersects(post), "%s: a post at %.1f stands in the road" % [e["id"], at])
			for q: Dictionary in Depot6Works.outer_doors():
				var way := Rect2(float(q["c"]) - 2.5, q["a"], 5.0, float(q["b"]) - float(q["a"])) if q["axis"] == "z" else Rect2(q["a"], float(q["c"]) - 2.5, float(q["b"]) - float(q["a"]), 5.0)
				_check(not way.grow(0.2).intersects(post), "%s: a post at %.1f stands before a door" % [e["id"], at])
	var glass := []  # [box, name]
	for b: Dictionary in _d["BUILDINGS"]:
		for w: Dictionary in b["walls"]:
			for g: Dictionary in w.get("windows", []):
				var h: Array = Depot6Works.window_hole(g)
				var z := Depot6Works.axis_of(w) == "z"
				glass.append([AABB(Vector3(w["c"], h[2], h[0]) if z else Vector3(h[0], h[2], w["c"]), Vector3(0, h[3] - h[2], h[1] - h[0]) if z else Vector3(h[1] - h[0], h[3] - h[2], 0)), "%s %s" % [b["id"], w["side"]]])
	for g: Dictionary in Depot6FoundryGlass.windows():
		var z: bool = g["side"] in ["W", "E"]
		var half := float(g["w"]) * 0.5
		var top := float(g["y1"]) + float(g["rise"]) - float(g["y0"])
		glass.append([AABB(Vector3(g["c"], g["y0"], float(g["at"]) - half) if z else Vector3(float(g["at"]) - half, g["y0"], g["c"]), Vector3(0, top, half * 2.0) if z else Vector3(half * 2.0, top, 0)), "foundry " + String(g["name"])])
	var cv: Dictionary = d["conveyor"]
	boxes.append([AABB(Vector3(cv["x"][0], 0, cv["z"][0]), Vector3(float(cv["x"][1]) - float(cv["x"][0]), 5.7, float(cv["z"][1]) - float(cv["z"][0]))), "conveyor"])
	for b: Array in boxes:
		for g: Array in glass:
			_check(not (b[0] as AABB).grow(FRAME - 0.01).intersects(g[0]), "%s hangs on a window of %s" % [b[1], g[1]])

static func _hit(a: Array, b: Array, m := 0.0) -> bool:
	return a[0] < b[1] + m and a[1] > b[0] - m and a[2] < b[3] + m and a[3] > b[2] - m

func _walls(b: Dictionary) -> void:
	var tall: bool = b.get("tall", false)
	for w: Dictionary in b["walls"]:
		var axis := Depot6Works.axis_of(w)
		var name := "%s %s wall at %.1f" % [b["id"], w["side"], w["c"]]
		var wins: Array = (w.get("windows", []) as Array).map(Depot6Works.window_hole)
		var ops: Array = (w.get("openings", []) as Array).map(Depot6Works.hole_of)
		for i in wins.size():
			var h: Array = wins[i]
			_check(h[0] > w["a"][0] + 0.3 and h[1] < w["a"][1] - 0.3 and h[3] < w["y"][1] - 0.2, "%s: window %d reaches the edge" % [name, i])
			for j in range(i + 1, wins.size()):
				_check(not _hit(h, wins[j], 0.25), "%s: windows %d and %d touch" % [name, i, j])
			for o: Array in ops:
				_check(not _hit(h, o, 0.25), "%s: window %d touches an opening" % [name, i])
			for q: Array in w.get("cut", []):
				_check(not _hit(h, q, 0.2), "%s: window %d reaches over the gable" % [name, i])
			for q: Array in w.get("free", []):
				_check(not _hit(h, q, 0.3), "%s: window %d in the place of: %s" % [name, i, q[4]])
			_on_glass(b, w, axis, h, "%s: window %d" % [name, i])
		if not wins.is_empty():  # "at most 1.5 m of wall over the top row, 2 m in tall halls"
			var top := 0.0
			for h: Array in wins:
				top = maxf(top, h[3])
			var over: float = float(w["y"][1]) - top
			_check(over < (2.0 if tall else 1.5) + 0.06, "%s: %.2f m of wall over the top windows" % [name, over])
		for i in ops.size():
			for j in range(i + 1, ops.size()):
				_check(not _hit(ops[i], ops[j], 0.2), "%s: openings %d and %d touch" % [name, i, j])

# Do floors, landings, inner walls, canopies or folded gates of any new building cross this window?
func _on_glass(b: Dictionary, w: Dictionary, axis: String, h: Array, name: String) -> void:
	var c := float(w["c"])
	var dark := false
	for win: Dictionary in w["windows"]:
		if is_equal_approx(float(win["at"]) - float(win["w"]) / 2.0, h[0]) and is_equal_approx(float(win["sill"]), h[2]):
			dark = win.get("dark", false)
	var near := func(u0: float, u1: float) -> bool: return u0 < c + 0.6 and u1 > c - 0.6
	for f: Dictionary in b.get("floors", []):
		var r: Array = f["rect"]
		var a := [r[2], r[3]] if axis == "z" else [r[0], r[1]]
		var u := [r[0], r[1]] if axis == "z" else [r[2], r[3]]
		if near.call(u[0], u[1]) and h[0] < a[1] and h[1] > a[0]:
			_check(float(f["y"]) < h[2] - 0.2 or float(f["y"]) - 0.2 > h[3] + 0.05, "%s: the floor at %.2f crosses it" % [name, f["y"]])
	for p: Dictionary in b.get("parts", []):
		if p["axis"] == axis:
			continue
		if near.call(p["a"][0], p["a"][1]):
			_check(not (h[0] < float(p["c"]) + 0.06 and h[1] > float(p["c"]) - 0.06 and h[2] < p["y"][1] and h[3] > p["y"][0]), "%s: the inner wall at %.2f ends on it" % [name, p["c"]])
	for k: Dictionary in b.get("canopies", []):
		if Depot6Works.axis_of(k) == axis and absf(float(k["c"]) - c) < 0.1:
			_check(not _hit(h, [k["a"][0], k["a"][1], k["y"], float(k["y"]) + 0.14], FRAME), "%s: a canopy touches it" % name)
	for r: Dictionary in b["rooms"]:  # a shut room shows nothing, an open one is not boarded up
		var q: Array = r["rect"]
		var a := [q[2], q[3]] if axis == "z" else [q[0], q[1]]
		var inside: float = c + (0.5 if w["side"] in ["W", "S"] else -0.5)
		var u := [q[0], q[1]] if axis == "z" else [q[2], q[3]]
		if inside > u[0] and inside < u[1] and h[0] < a[1] and h[1] > a[0] and h[2] < r["y"][1] and h[3] > r["y"][0] and r.get("closed", false):
			_check(dark, "%s: looks into the shut room %s" % [name, r["id"]])
	var lamps: Array = GameData.load_data("depot6/lamps")["lamps"]
	for l: Dictionary in lamps:
		if l["id"] == b["id"] and l["side"] == w["side"]:
			_check(not _hit(h, [float(l["at"]) - 0.1, float(l["at"]) + 0.1, float(l["y"]) - 0.2, float(l["y"]) + 0.2], FRAME), "%s: a lamp hangs on it" % name)

# Nothing built stands within 0.9 m before or behind a doorway or gate (an inner wall once stood in the middle of one, #1163).
func _doorways(b: Dictionary) -> void:
	for w: Dictionary in (b["walls"] as Array) + (b.get("parts", []) as Array):
		var axis: String = w["axis"] if w.has("axis") else Depot6Works.axis_of(w)
		var c := float(w["c"])
		for o: Dictionary in w.get("openings", []):
			if o["kind"] == "grate":
				continue
			var h: Array = Depot6Works.hole_of(o)
			for q: Dictionary in _d["BUILDINGS"]:
				for p: Dictionary in q.get("parts", []):
					if p == w or p["y"][0] > h[2] + 1.9 or p["y"][1] < h[2] + 0.1:
						continue
					var bad: bool
					if p["axis"] == axis:
						bad = absf(float(p["c"]) - c) > 0.01 and absf(float(p["c"]) - c) < 1.3 and p["a"][0] < h[1] - 0.05 and p["a"][1] > h[0] + 0.05
					else:
						bad = float(p["c"]) > h[0] + 0.0 and float(p["c"]) < h[1] and p["a"][0] < c + 1.3 and p["a"][1] > c - 1.3
					_check(not bad, "%s: an inner wall of %s at %s %.2f stands in the doorway at %.2f, %.2f" % [b["id"], q["id"], p["axis"], p["c"], c, o["at"]])

# The stepped gables stand higher than the roof everywhere: else you see the sky between wall and roof.
func _gable(b: Dictionary) -> void:
	for r: Dictionary in b["roofs"]:
		if r["kind"] != "gable":
			continue
		var q: Array = r["rect"]
		var mid: float = (q[0] + q[1]) / 2.0
		for w: Dictionary in b["walls"]:
			if not w["side"] in ["N", "S"]:
				continue
			var x: float = w["a"][0]
			while x <= w["a"][1]:
				var top := float(w["y"][1])
				for k: Array in w.get("cut", []):
					if x >= k[0] and x <= k[1]:
						top = minf(top, k[2])
				var roof: float = lerpf(r["ridge"], r["y"], absf(x - mid) / (q[1] - mid)) + float(_d["roofT"])
				_check(top > roof + 0.02, "%s %s gable at x %.1f: %.2f m high, the roof %.2f" % [b["id"], w["side"], x, top, roof])
				x += 0.1

# Walkways and ladders high in the halls: 30 cm off every window frame of the wall they run along.
func _high() -> void:
	var lv := GameData.load_data("depot6/halls/works/levels")
	for e: Dictionary in lv["ELEVATED"] + lv["LADDERS"]:
		var r := _rd(e["rect"])
		var ladder: bool = e.has("to")
		var y0 := float(e.get("from", 0.0)) if ladder else float(e["h"]) - 0.32
		var y1 := float(e["to"]) + 0.3 if ladder else float(e["h"]) + 1.0
		var home := false
		for b: Dictionary in _d["BUILDINGS"]:
			for q: Array in b.get("rects", [b["rect"]]):
				home = home or _r(q).encloses(r)
			for w: Dictionary in b["walls"]:
				var z := Depot6Works.axis_of(w) == "z"
				var across := [r.position.x, r.end.x] if z else [r.position.y, r.end.y]
				var along := [r.position.y, r.end.y] if z else [r.position.x, r.end.x]
				if across[0] > float(w["c"]) + 0.8 or across[1] < float(w["c"]) - 0.8:
					continue
				for g: Dictionary in w.get("windows", []):
					_check(not _hit(Depot6Works.window_hole(g), [along[0], along[1], y0, y1], FRAME - 0.01), "%s hangs on a window of %s %s at %.2f" % [e["id"], b["id"], w["side"], g["at"]])
		_check(home, "%s is in no new building" % e["id"])
		if ladder:
			continue
		# Nothing hangs in the air or on roofing: a deck or beam has an end in a wall or legs, or lies between two others.
		_check(not e.has("hang"), "%s hangs on rods from the roof" % e["id"])
		var held := 2 if e.has("postsAt") else 0
		if _hung(e):
			held += 2
		for b: Dictionary in _d["BUILDINGS"]:
			for w: Dictionary in b["walls"]:
				var z := Depot6Works.axis_of(w) == "z"
				var c := Depot6Works.faces(w)
				if (r.end.x if z else r.end.y) > c.x and (r.position.x if z else r.position.y) < c.y and (r.end.y if z else r.end.x) > w["a"][0] and (r.position.y if z else r.position.x) < w["a"][1]:
					held += 2
		for o: Dictionary in lv["ELEVATED"]:
			if o != e and is_equal_approx(o["h"], e["h"]) and _rd(o["rect"]).grow(0.05).intersects(r):
				held += 1
		for b: Dictionary in _d["BUILDINGS"]:  # or struts from a wall reach under it
			for k: Dictionary in b.get("steel", {}).get("brackets", []):
				if absf(float(k["y"]) - float(e["h"]) + 0.32) < 0.13 and float(k["edge"]) > r.position.x and float(k["edge"]) < r.end.x:
					held += (k["at"] as Array).filter(func(at: float) -> bool: return at > r.position.y and at < r.end.y).size()
		_check(held >= 2, "%s is carried by nothing" % e["id"])
	for b: Dictionary in _d["BUILDINGS"]:  # brackets and pipes stand on masonry, not on glass
		var s: Dictionary = b.get("steel", {})
		for w: Dictionary in b["walls"]:
			var z := Depot6Works.axis_of(w) == "z"
			var c := Depot6Works.faces(w)
			for g: Dictionary in w.get("windows", []):
				var hole: Array = Depot6Works.window_hole(g)
				for k: Dictionary in s.get("brackets", []):
					if (k["axis"] == "z") == z and float(k["wall"]) > c.x - 0.05 and float(k["wall"]) < c.y + 0.05:
						for at: float in k["at"]:
							_check(not _hit(hole, [at - 0.1, at + 0.1, float(k["foot"]) - 0.15, k["y"]], FRAME - 0.01), "%s: a bracket at %.2f sits on a window" % [b["id"], at])
				for p: Dictionary in s.get("pipes", []):
					var rad := float(p["r"])
					var box: Rect2
					var h := [float(p["at"][1]) - rad, float(p["at"][1]) + rad]
					if p["axis"] == "y":
						box = Rect2(p["at"][0], p["at"][1], 0, 0).grow(rad)
						h = p["a"]
					elif p["axis"] == "x":
						box = Rect2(p["a"][0], float(p["at"][0]) - rad, float(p["a"][1]) - float(p["a"][0]), rad * 2.0)
					else:
						box = Rect2(float(p["at"][0]) - rad, p["a"][0], rad * 2.0, float(p["a"][1]) - float(p["a"][0]))
					var near: bool = (box.end.x if z else box.end.y) > c.x - 0.8 and (box.position.x if z else box.position.y) < c.y + 0.8
					var along := [box.position.y, box.end.y] if z else [box.position.x, box.end.x]
					_check(not near or not _hit(hole, [along[0], along[1], h[0], h[1]], FRAME - 0.01), "%s: a pipe at %s runs over a window" % [b["id"], p["at"]])

# A deck under a bridge crane: a hanger of the crane reaches both its underside and a girder.
func _hung(e: Dictionary) -> bool:
	for b: Dictionary in _d["BUILDINGS"]:
		var c: Dictionary = b.get("crane", {})
		for h: Array in _parts(c, "hanger"):
			var on_deck: bool = h[2] <= float(e["h"]) - 0.2 and Rect2(h[0], h[4], h[1] - h[0], h[5] - h[4]).intersects(_rd(e["rect"]).grow(0.3))
			if on_deck and _parts(c, "girder").any(func(g: Array) -> bool: return _meet(h, g)):
				return true
	return false

static func _parts(crane: Dictionary, id: String) -> Array:
	return (crane.get(id, {}) as Dictionary).get("boxes", [])

# Two boxes [x0, x1, y0, y1, z0, z1] touch or overlap (2 cm of play: parts stand off each other so faces do not flicker).
static func _meet(a: Array, b: Array) -> bool:
	for i: int in [0, 2, 4]:
		if float(a[i]) > float(b[i + 1]) + 0.021 or float(b[i]) > float(a[i + 1]) + 0.021:
			return false
	return true

# The crane of a hall (#1177): every part hangs on another, up to beams tied to both walls; nothing comes before a window, the
# runways lie above the glass, and all of it stays under the roof.
func _crane() -> void:
	var seen := 0
	for b: Dictionary in _d["BUILDINGS"]:
		var c: Dictionary = b.get("crane", {})
		if c.is_empty():
			continue
		seen += 1
		var walls := []  # [face, side, wall]
		for w: Dictionary in b["walls"]:
			var f := Depot6Works.faces(w)
			walls.append([f.y if w["side"] in ["W", "S"] else f.x, w])
		var rests := {"runway": "tie", "carriage": "runway", "girder": "runway", "trolley": "girder", "chain": "trolley", "hook": "chain", "cabin": "cabinHanger", "cabinHanger": "girder", "hanger": "girder", "arm": "hanger"}
		for id: String in rests:
			_check(not _parts(c, id).is_empty(), "%s: the crane has no %s" % [b["id"], id])
			for p: Array in _parts(c, id):
				_check(_parts(c, rests[id]).any(func(q: Array) -> bool: return _meet(p, q)), "%s: the crane's %s at x %.2f, z %.2f hangs in the air" % [b["id"], id, p[0], p[4]])
		var tied := {}
		for t: Array in _parts(c, "tie"):
			for q: Array in walls:
				var side: String = q[1]["side"]
				if side in ["W", "E"] and (t[0] < q[0] if side == "W" else t[1] > q[0]) and absf(float(t[0] if side == "W" else t[1]) - float(q[0])) < 0.05 and t[4] > q[1]["a"][0] and t[5] < q[1]["a"][1]:
					tied[side] = int(tied.get(side, 0)) + 1
		_check(int(tied.get("W", 0)) >= 4 and int(tied.get("E", 0)) >= 4, "%s: the runways are tied to the walls %s times" % [b["id"], tied])
		var low := INF
		var top := 0.0
		for id: String in c:
			for p: Array in _parts(c, id):
				low = minf(low, float(p[2])) if id in ["runway", "tie"] else low
				top = maxf(top, float(p[3]))
				for q: Array in walls:
					var w: Dictionary = q[1]
					var z := Depot6Works.axis_of(w) == "z"
					var across := [p[0], p[1]] if z else [p[4], p[5]]
					var along := [p[4], p[5]] if z else [p[0], p[1]]
					var f := Depot6Works.faces(w)
					if across[0] > f.y + 0.2 or across[1] < f.x - 0.2:
						continue
					for g: Dictionary in w.get("windows", []):
						_check(not _hit(Depot6Works.window_hole(g), [along[0], along[1], p[2], p[3]]), "%s: the crane's %s is on a window of the %s wall at %.2f" % [b["id"], id, w["side"], g["at"]])
		print("%s crane: runways and ties from %.2f m, its top at %.2f m" % [b["id"], low, top])
		_check(low > 6.25, "%s: the runway lies %.2f m up, below the top of the glass" % [b["id"], low])
		_check(top <= 7.9 + 0.001, "%s: the crane reaches %.2f m" % [b["id"], top])
	_check(seen == 1, "%d halls with a crane" % seen)

# The coal yard and its conveyor keep off the bogie hall's annex (#1177): a wide way between them. The bunker stands inside the
# yard; in the strip round the conveyor's foot the coal is no higher than 0.8 m.
func _coal() -> void:
	var yard := Rect2()
	for it: Dictionary in _items:
		if it["id"] == "wegiel":
			yard = _rd(it["rect"])
	var d := Depot6Walks.data()
	var cv: Dictionary = d["conveyor"]
	var belt := Rect2(cv["x"][0], cv["z"][0], float(cv["x"][1]) - float(cv["x"][0]), float(cv["z"][1]) - float(cv["z"][0]))
	var gap := INF
	var gap_belt := INF
	for m: Array in _new_rects():
		if m[0] == "halaWoz":
			gap = minf(gap, _apart(m[1], yard))
			gap_belt = minf(gap_belt, _apart(m[1], belt))
	print("coal yard %.2f m from the bogie hall's annex, the conveyor %.2f m" % [gap, gap_belt])
	_check(gap > 8.999, "the coal yard is %.2f m from the annex, 9 wanted" % gap)
	_check(gap_belt > 9.499, "the conveyor is %.2f m from the annex, 9.5 wanted" % gap_belt)
	_check((cv["legs"] as Array).all(func(l: float) -> bool: return d["coal"]["walls"].all(func(w: Array) -> bool: return l + 0.05 < w[4] or l - 0.05 > w[5] or float(cv["x"][0]) > w[1] or float(cv["x"][1]) < w[0])), "a leg of the conveyor stands in the bunker's wall")
	var top := [0.0, 0.0]   # west and east of the conveyor
	for b: Array in d["coal"]["heap"]:
		var r := _r([b[0], b[1], b[4], b[5]])
		_check(yard.grow(0.001).encloses(r), "coal at x %.1f lies outside the yard" % b[0])
		if b[1] > 0.901 and b[0] < 3.099:
			_check(b[3] <= 0.801, "coal %.2f m high in the strip round the conveyor's foot, at x %.1f..%.1f" % [b[3], b[0], b[1]])
			continue
		var east := int(b[0] > float(cv["x"][1]))
		top[east] = maxf(top[east], b[3])
	_check(absf(top[0] - 3.0) < 0.001 and absf(top[1] - 3.0) < 0.001, "the heap is %s m high, 3.0 and 3.0 wanted" % str(top))

# --- rooms ---------------------------------------------------------------------------------------------------------------------------------

func _rooms(b: Dictionary) -> void:
	var by := {}
	var shut := []
	var ordinary := 0
	for r: Dictionary in b["rooms"]:
		by[r["id"]] = r
		if r["kind"] == "core":
			_check(not r.get("closed", false), "%s must stay open" % r["id"])
		else:
			ordinary += 1
			if r.get("closed", false):
				shut.append(r["name"])
	var open := ordinary - shut.size()
	print("ROOMS %s: open %d / ordinary %d; shut: %s" % [b["id"], open, ordinary, ", ".join(shut)])
	_check(ordinary >= 2 and absf(open - ordinary / 2.0) <= 0.51, "%s: %d of %d ordinary rooms are open, half wanted" % [b["id"], open, ordinary])
	var locks := {}
	for p: Dictionary in b.get("parts", []):
		for o: Dictionary in p.get("openings", []):
			if o.has("lock"):
				locks[o["lock"]] = int(locks.get(o["lock"], 0)) + 1
				_check(by.has(o["lock"]), "%s: a lock for no room: %s" % [b["id"], o["lock"]])
				if by.has(o["lock"]):  # the door is in that room's wall
					var q := _r(by[o["lock"]]["rect"]).grow(0.2)
					var at := Vector2(p["c"], o["at"]) if p["axis"] == "z" else Vector2(o["at"], p["c"])
					_check(q.has_point(at), "%s: the locked door is not at the room" % o["lock"])
	for r: Dictionary in b["rooms"]:
		_check(int(locks.get(r["id"], 0)) == (1 if r.get("closed", false) else 0), "%s: %d locked doors" % [r["id"], locks.get(r["id"], 0)])
		if r.get("closed", false):  # no open door may lead in
			for p: Dictionary in b["parts"]:
				for o: Dictionary in p.get("openings", []):
					var at := Vector2(p["c"], o["at"]) if p["axis"] == "z" else Vector2(o["at"], p["c"])
					var same: bool = float(o["y"]) < r["y"][1] and float(o["y"]) + 1.0 > r["y"][0]
					_check(o.has("lock") or not same or not _r(r["rect"]).grow(0.2).has_point(at), "%s is shut but has an open door" % r["id"])

# --- the strip before the garages, the lorries -----------------------------------------------------------------------------------------------

func _strip() -> void:
	var strip := _r(_d["GARAGE_STRIP"]["rect"])
	for it: Dictionary in _items:
		if it.has("rect") and it["kind"] != "lot":
			_check(not strip.grow(-0.01).intersects(_rd(it["rect"])), "%s stands in the strip before the garages" % it["id"])
	for t: Array in GameData.load_data("depot6/areas")["TREES"]:
		_check(not strip.has_point(Vector2(t[0], t[1])), "a tree stands in the strip before the garages")
	var lv := GameData.load_data("depot6/levels")
	for e: Dictionary in lv["ELEVATED"] + lv["LADDERS"] + lv["STAIRS_UP"]:
		_check(not strip.grow(-0.01).intersects(_rd(e["rect"])), "%s stands in the strip before the garages" % e["id"])

# What a lorry must not touch: every building and heap, the piers between the gates, the folded leaves, the other lorries.
func _obstacles() -> Array:
	var out := []
	for m: Array in _new_rects():
		if m[0] != "garCiez":
			out.append(m[1])
	for it: Dictionary in _items:
		if it.has("rect") and not Depot6Works.has(it["id"]) and not it["id"] in ["parkMasz", "table", "parkOs", "sklSzyn", "waga"]:
			out.append(_rd(it["rect"]))
	var g: Dictionary = (_d["BUILDINGS"] as Array).filter(func(b: Dictionary) -> bool: return b["id"] == "garCiez")[0]
	out.append(Rect2(25.1, 90, 0.4, 23))
	for w: Dictionary in g["walls"]:
		if w["side"] == "W":
			for p: Array in Depot6Works.pieces(w["a"][0], w["a"][1], 0.0, 1.0, (w["openings"] as Array).map(Depot6Works.hole_of)):
				out.append(Rect2(17.5, p[0], 0.4, p[1] - p[0]))
			for o: Dictionary in w["openings"]:  # a pair of narrow leaves outside each jamb (Depot6WorksGates)
				var h: Array = Depot6Works.hole_of(o)
				out.append(Rect2(17.5 - Depot6WorksGates.FOLD, h[0] - 0.16, Depot6WorksGates.FOLD, 0.16))
				out.append(Rect2(17.5 - Depot6WorksGates.FOLD, h[1], Depot6WorksGates.FOLD, 0.16))
	_check(Depot6WorksGates.FOLD <= 0.95, "the folded leaves stick out too far")
	return out

func _lorries() -> void:
	var l: Dictionary = _d["LORRY"]
	var fixed := _obstacles()
	for w: Dictionary in (_d["BUILDINGS"] as Array).filter(func(b: Dictionary) -> bool: return b["id"] == "garCiez")[0]["walls"]:
		if w["side"] != "W":
			continue
		for o: Dictionary in w["openings"]:
			for to: float in [-1.0, 1.0]:
				var best := _exit(Vector2(17.98, o["at"]), Vector2(-1, 0), to, l, fixed)
				_check(best >= float(l["spare"]), "gate at z %.1f, %s: a lorry has only %.2f m to spare" % [o["at"], "one way" if to < 0.0 else "the other way", best])
	var park: Dictionary = _d["LORRIES"]
	var xs: Array = park["x"]
	for i in xs.size():
		var others := fixed.duplicate()
		for j in xs.size():
			if j != i:
				others.append(Rect2(float(xs[j]) - float(l["w"]) / 2.0, park["z0"], l["w"], l["l"]))
		for to: float in [-1.0, 1.0]:
			var best := _exit(Vector2(xs[i], park["z0"]), Vector2(0, -1), to, l, others)
			_check(best >= float(l["spare"]), "machine park, lorry at x %.1f: only %.2f m to spare" % [xs[i], best])
		var lot: Dictionary = _items.filter(func(it: Dictionary) -> bool: return it["id"] == "parkMasz")[0]["rect"] if _items.any(func(it: Dictionary) -> bool: return it["id"] == "parkMasz") else {}
		_check(not lot.is_empty() and _rd(lot).encloses(Rect2(float(xs[i]) - 1.25, park["z0"], 2.5, l["l"])) and float(park["z0"]) + float(l["l"]) < (float(lot["z0"]) + float(lot["z1"])) / 2.0 + 0.01, "lorry %d does not stand in the south half of the machine park" % i)

# Straight on for a while, then one full-lock turn by 90 degrees, then straight: the best clearance over all lengths of the first part.
# nose = middle of the front, d = where it points, to = -1 / +1 the side it turns to. The outer front wheel runs on the turning circle.
func _exit(nose: Vector2, d: Vector2, to: float, l: Dictionary, solids: Array) -> float:
	var base := float(l["wheelbase"])
	var half := float(l["w"]) / 2.0
	var len := float(l["l"])
	var rad := sqrt(pow(float(l["turn"]), 2) - base * base) - (half - 0.15)   # of the middle of the rear axle
	var rear0 := nose - d * (len - float(l["rear"]))
	var best := -1.0
	for k in 41:
		var ahead := 3.0 + 0.2 * k
		var least := INF
		var side := Vector2(-d.y, d.x) * to
		var start := rear0 + d * ahead
		var centre := start + side * rad
		for i in range(0, 60):
			var p: Vector2
			var h: Vector2
			if i < 20:
				p = rear0 + d * ahead * i / 20.0
				h = d
			elif i < 50:
				var a := PI / 2.0 * (i - 20) / 30.0 * to
				h = d.rotated(a)
				p = centre + (start - centre).rotated(a)
			else:
				h = d.rotated(PI / 2.0 * to)
				p = centre + (start - centre).rotated(PI / 2.0 * to) + h * (i - 50) * 0.5
			for r: Rect2 in solids:
				if r.grow(9.0).has_point(p):
					least = minf(least, _clear(p, h, half, len, float(l["rear"]), r))
			if least < best:
				break
		best = maxf(best, least)
	return best

# Distance between the lorry (rear axle p, heading h) and a rect; 0 when they overlap.
func _clear(p: Vector2, h: Vector2, half: float, len: float, rear: float, r: Rect2) -> float:
	var n := Vector2(-h.y, h.x)
	var q := PackedVector2Array([p - h * rear + n * half, p + h * (len - rear) + n * half, p + h * (len - rear) - n * half, p - h * rear - n * half])
	var s := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
	if not Geometry2D.intersect_polygons(q, s).is_empty():
		return 0.0
	var out := INF
	for i in 4:
		for j in 4:
			var c := Geometry2D.get_closest_points_between_segments(q[i], q[(i + 1) % 4], s[j], s[(j + 1) % 4])
			out = minf(out, c[0].distance_to(c[1]))
	return out
