# The new works buildings of depot 6 as grey blocks (#1163, plan #1162): walls with real holes for windows and gates, floors,
# stairs, rooms, roofs. All sizes: data/depot6/works.json (how to read it: its _comment). The numbers are checked by
# test/depot6_layout_test.gd, the built thing by test/depot6_works_test.gd. Not part of Depot6Walls: these walls need openings
# above each other (loading hatches, a window band over a door), stepped gables and rooms on several floors.
# What stands outside the buildings (lorries, the old boiler, the slab path) is in depot6_works_yard.gd.
class_name Depot6Works
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const Crane := preload("res://scripts/depot6/depot6_works_crane.gd")
const PULL := 0.02   # faces in one plane flicker: inner things stop this much short of an outer face
const LEAF := 0.06   # thickness of a gate leaf

static func data() -> Dictionary:
	return GameData.load_data("depot6/works")

static func has(id: String) -> bool:
	return (data()["BUILDINGS"] as Array).any(func(b: Dictionary) -> bool: return b["id"] == id)

# The footprints, in the shape Depot6Walls.rects_of() gives: for lamps, keep-outs, levels.
static func rects() -> Array:
	var out := []
	for b: Dictionary in data()["BUILDINGS"]:
		var list: Array = b.get("rects", [b["rect"]])
		for i in list.size():
			var r: Array = list[i]
			out.append({"id": b["id"], "idx": i, "item": b, "color": "concrete", "h": float((b.get("heights", [b["h"]]) as Array)[i]), "T": float(data()["wallT"]),
				"x0": float(r[0]), "x1": float(r[1]), "z0": float(r[2]), "z1": float(r[3])})
	return out

# The doors and gates in the outer walls at ground level, in the shape Depot6Walls.norm_door() gives.
static func outer_doors() -> Array:
	var out := []
	for b: Dictionary in data()["BUILDINGS"]:
		for w: Dictionary in b["walls"]:
			var axis := axis_of(w)
			for o: Dictionary in w.get("openings", []):
				if float(o["y"]) > 1.5:
					continue
				var a := float(o["at"]) - float(o["w"]) / 2.0
				var c := float(w["c"])
				out.append({"axis": axis, "c": c, "a": a, "b": a + float(o["w"]), "top": float(o["y"]) + float(o["top"]), "x": c if axis == "z" else float(o["at"]), "z": float(o["at"]) if axis == "z" else c})
	return out

static func axis_of(w: Dictionary) -> String:
	return "z" if w["side"] in ["W", "E"] else "x"

# The middle of an outer wall along its line: tells two walls on one line apart (skins "only").
static func _mid(w: Dictionary) -> float:
	return (float(w["a"][0]) + float(w["a"][1])) / 2.0

# The two faces of an outer wall, low coordinate first.
static func faces(w: Dictionary) -> Vector2:
	var t := float(data()["wallT"])
	var c := float(w["c"])
	return Vector2(c, c + t) if w["side"] in ["W", "S"] else Vector2(c - t, c)

# zone_of: Callable(id) -> Depot6Zone. Returns {gaps: leaves for Depot6Doors, locked: [{room, axis, a, b, c, y, top}], windows, gates}.
static func build(zone_of: Callable, cfg: Dictionary) -> Dictionary:
	var d := data()
	var info := {"gaps": [], "locked": [], "windows": 0, "gates": [], "stairs": [], "glass": []}
	var touched := {}
	for b: Dictionary in d["BUILDINGS"]:
		var z: Depot6Zone = zone_of.call(String(b["id"]))
		touched[z] = true
		_ground_floor(z, b, d)
		for w: Dictionary in b["walls"]:
			_outer_wall(z, b, w, d, cfg, info)
		for p: Dictionary in b.get("parts", []):
			_part(z, p, d, info)
		for f: Dictionary in b.get("floors", []):
			var r: Array = f["rect"]
			var y := float(f["y"])
			z.box_cut(r[0], r[1], y - float(d["slabT"]), y, r[2], r[3], _col(d, "floor"), _holes(f))
		for i in (b.get("flights", []) as Array).size():
			var f: Dictionary = b["flights"][i]
			var r: Array = f["rect"]
			info["stairs"].append(Depot6Levels._stairs(z, "%s_%d" % [b["id"], i], Rect2(r[0], r[2], r[1] - r[0], r[3] - r[2]), f["up"], float(f["from"]), float(f["to"]), false, cfg["levels"], _col(d, "floor")))
		for r: Dictionary in b.get("rails", []):
			_rail(z, r, d)
		for r: Dictionary in b["roofs"]:
			Depot6WorksRoofs.build(z, b, r, d, cfg, info)
		if b.has("chimney"):
			Depot6WorksRoofs.chimney(z, b["chimney"], _col(d, "steel"))
		for q: Array in b.get("fallen", []):  # the piece of a high walkway that broke off lies under its gap; low enough to walk over
			z.box(q[0], q[1], 0.1, 0.2, q[2], q[3], _col(d, "steel"))
		Depot6WorksSteel.build(z, b.get("steel", {}))
		Crane.build(z, b.get("crane", {}))
		if b.has("mast"):
			Depot6WorksRoofs.mast(z, b, _col(d, "steel"))
		_extras(z, b, d, cfg, info)
	for z: Depot6Zone in touched:
		Depot6SteelWindows.flush(z)
	return info

static func _col(d: Dictionary, what: String) -> String:
	return String(d["colors"][what])

static func _holes(f: Dictionary) -> Array:
	return (f.get("holes", []) as Array).map(func(h: Array) -> Rect2: return Rect2(h[0], h[2], h[1] - h[0], h[3] - h[2]))

# --- walls ------------------------------------------------------------------------------------------------------------------

# A wall as boxes round its holes: strips between the edges of the holes, neighbours with the same pieces joined.
# holes: [a0, a1, y0, y1]. Returns [[a0, a1, y0, y1], ...].
static func pieces(a0: float, a1: float, y0: float, y1: float, holes: Array) -> Array:
	var cuts: Array[float] = [a0, a1]
	for h: Array in holes:
		for e: float in [h[0], h[1]]:
			if e > a0 + 0.001 and e < a1 - 0.001:
				cuts.append(e)
	cuts.sort()
	var out := []
	var open := []   # pieces of the strip before, still growing
	for i in cuts.size() - 1:
		var p := cuts[i]
		var q := cuts[i + 1]
		if q - p < 0.001:
			continue
		var spans := []
		var from := y0
		var hs := holes.filter(func(h: Array) -> bool: return h[0] < q - 0.001 and h[1] > p + 0.001)
		hs.sort_custom(func(g: Array, h: Array) -> bool: return g[2] < h[2])
		for h: Array in hs:
			if h[2] > from + 0.001:
				spans.append(Vector2(from, minf(h[2], y1)))
			from = maxf(from, h[3])
		if from < y1 - 0.001:
			spans.append(Vector2(from, y1))
		if open.size() == spans.size() and range(spans.size()).all(func(k: int) -> bool: return is_equal_approx(open[k][2], spans[k].x) and is_equal_approx(open[k][3], spans[k].y)):
			for o: Array in open:
				o[1] = q
			continue
		out.append_array(open)
		open = spans.map(func(s: Vector2) -> Array: return [p, q, s.x, s.y])
	return out + open

static func _box(z: Depot6Zone, axis: String, a0: float, a1: float, y0: float, y1: float, c0: float, c1: float, colour: String, solid: bool) -> void:
	if axis == "z":
		z._piece(c0, c1, y0, y1, a0, a1, colour, solid)
	else:
		z._piece(a0, a1, y0, y1, c0, c1, colour, solid)

# seen: holes of the mesh, walked: holes of the collider (glass is hard, so a window is not one).
# mesh: the drawn boxes if they do not lie where the collider does: [[along, across, height], ...].
static func _emit(z: Depot6Zone, axis: String, a: Vector2, y: Vector2, c: Vector2, colour: String, seen: Array, walked: Array, mesh: Array = []) -> void:
	z.merge.wall_data = Vector2(y.y, z.wall_seed)
	for m: Array in ([[a, c, y]] if mesh.is_empty() else mesh):
		for p: Array in pieces(m[0].x, m[0].y, m[2].x, m[2].y, seen):
			_box(z, axis, p[0], p[1], p[2], p[3], m[1].x, m[1].y, Depot6Zone.WEAR_WALL.get(colour, colour), false)
	z.merge.wall_data = Vector2(INF, 0.5)
	for p: Array in pieces(a.x, a.y, y.x, y.y, walked):
		_box(z, axis, p[0], p[1], p[2], p[3], c.x, c.y, "", true)

static func hole_of(o: Dictionary) -> Array:
	return [float(o["at"]) - float(o["w"]) / 2.0, float(o["at"]) + float(o["w"]) / 2.0, float(o["y"]), float(o["y"]) + float(o["top"])]

static func window_hole(w: Dictionary) -> Array:
	return [float(w["at"]) - float(w["w"]) / 2.0, float(w["at"]) + float(w["w"]) / 2.0, float(w["sill"]), float(w["sill"]) + float(w["h"])]

static func _outer_wall(z: Depot6Zone, b: Dictionary, w: Dictionary, d: Dictionary, cfg: Dictionary, info: Dictionary) -> void:
	var axis := axis_of(w)
	var c := faces(w)
	var ops: Array = (w.get("openings", []) as Array).map(hole_of) + (w.get("cut", []) as Array)
	var wins: Array = w.get("windows", [])
	var skin := Depot6Skins.drawn(b["id"], cfg, w["side"], w["c"], _mid(w))
	var hole := func(win: Dictionary) -> Array: return Depot6WorksGlass.hole(b["id"], w, win) if skin else window_hole(win)
	_emit(z, axis, Vector2(w["a"][0], w["a"][1]), Vector2(w["y"][0], w["y"][1]), c, _col(d, "wall"), ops + wins.map(hole), ops, _seen(b, w, cfg))
	var s := {"axis": axis, "side": w["side"], "c": float(w["c"]), "r": {"id": b["id"]}, "T": float(d["wallT"])}
	for win: Dictionary in wins:
		if skin:
			Depot6WorksGlass.window(z, b["id"], w, win, cfg, _col(d, "wall"))
		else:
			_window(z, s, win, c, d, cfg)
		info["windows"] += 1
		if win.get("sight", false):  # a guard sees through this one (see_through.gd); the collider stays whole
			info["glass"].append({"axis": axis, "c": c, "hole": window_hole(win)})
	for o: Dictionary in w.get("openings", []):
		var h := hole_of(o)
		if o["kind"] == "door":
			_gap(info, axis, h, c, o)
		elif o["kind"] == "gate":
			Depot6WorksGates.leaves(z, axis, 1.0 if w["side"] in ["E", "N"] else -1.0, float(w["c"]), h, o, _col(d, "steel"), Depot6WorksGates.look(b["id"]))
			info["gates"].append({"id": b["id"], "side": w["side"], "at": o["at"], "y": o["y"], "state": o["state"]})

# The boxes of a wall by height, [[along, across, height], ...]: usually one. A shape that begins over a lower house (skins "from") leaves
# the whole wall below it, and the walls round its corners change there too. The same behind a lower house (skins "cover").
static func _seen(b: Dictionary, w: Dictionary, cfg: Dictionary) -> Array:
	if b["id"] == "sklad2":  # two lower houses against one wall (#1272)
		return Depot6Magazyn.seen(b, w, cfg)
	var ys: Array[float] = [float(w["y"][0]), float(w["y"][1])]
	for o: Dictionary in b["walls"]:
		var from := Depot6Skins.from(b["id"], cfg, o["side"], o["c"], _mid(o))
		var edges := [from] if o == w or axis_of(o) != axis_of(w) else []
		var hidden := Depot6Skins.cover(b["id"], cfg, o["side"], o["c"], _mid(o))
		if not hidden.is_empty() and (o == w or (axis_of(o) != axis_of(w) and float(w["c"]) > hidden[0] - 0.01 and float(w["c"]) < hidden[1] + 0.01)):
			edges += [float(hidden[2]), float(hidden[3])]
		for y: float in edges:
			if y > ys[0] and y < float(w["y"][1]) and not ys.has(y):
				ys.append(y)
	ys.sort()
	var own := Depot6Skins.cover(b["id"], cfg, w["side"], w["c"], _mid(w))
	var out := []
	for i in ys.size() - 1:
		var mid := (ys[i] + ys[i + 1]) / 2.0
		var cuts: Array[float] = [float(w["a"][0]), float(w["a"][1])]
		if not own.is_empty() and mid > own[2] and mid < own[3]:
			for a: float in [own[0], own[1]]:
				if a > cuts[0] + 0.01 and a < cuts[-1] - 0.01:
					cuts.insert(cuts.size() - 1, a)
		for k in cuts.size() - 1:
			var part := Vector2(cuts[k], cuts[k + 1])
			out.append([_seen_along(b, w, cfg, mid, part), _seen_across(b, w, cfg, mid, (part.x + part.y) / 2.0), Vector2(ys[i], ys[i + 1])])
	return out

# Is the outside of this wall a baked shape at the height y and the place `a` along it?
static func _shaped(b: Dictionary, w: Dictionary, cfg: Dictionary, y: float, a: float) -> bool:
	if not Depot6Skins.drawn(b["id"], cfg, w["side"], w["c"], _mid(w)) or y < Depot6Skins.from(b["id"], cfg, w["side"], w["c"], _mid(w)):
		return false
	var h := Depot6Skins.cover(b["id"], cfg, w["side"], w["c"], _mid(w))
	return h.is_empty() or a < h[0] - 0.01 or a > h[1] + 0.01 or y < h[2] or y > h[3]

# What is still drawn as a box of a wall whose outside is a baked shape (#1175, shells.json "skins"): the inner strip. y = how high up we ask, a = where along it.
static func _seen_across(b: Dictionary, w: Dictionary, cfg: Dictionary, y: float, a: float) -> Vector2:
	var c := faces(w)
	if not _shaped(b, w, cfg, y, a):
		return c
	var depth := float(Depot6Skins.of(b["id"], cfg)["depth"])
	return Vector2(c.x + depth, c.y) if w["side"] in ["W", "S"] else Vector2(c.x, c.y - depth)

# A wall round the corner from such a wall ends at its strip, or its end would show in the face of the shape. a = from, to: the wall or a part.
# Only at the wall's own ends: where a lower house's wall meets it half way along (the bogie hall's annex) it goes on whole behind it.
static func _seen_along(b: Dictionary, w: Dictionary, cfg: Dictionary, y: float, a: Vector2) -> Vector2:
	# where both have a shape the strip along x fills the corner, short of the other shape's face
	var both := axis_of(w) == "x" and _shaped(b, w, cfg, y, (a.x + a.y) / 2.0)
	var pull := float(Depot6Skins.of(b["id"], cfg)["depth"]) if both else float(data()["wallT"])
	for o: Dictionary in b.get("walls", []):
		if axis_of(o) == axis_of(w) or not _shaped(b, o, cfg, y, float(w["c"])) or float(w["c"]) < float(o["a"][0]) - 0.01 or float(w["c"]) > float(o["a"][1]) + 0.01:
			continue
		if absf(float(o["c"]) - a.x) < 0.01 and absf(float(w["a"][0]) - a.x) < 0.01:
			a.x += pull
		elif absf(float(o["c"]) - a.y) < 0.01 and absf(float(w["a"][1]) - a.y) < 0.01:
			a.y -= pull
	return a

static func _window(z: Depot6Zone, s: Dictionary, win: Dictionary, c: Vector2, d: Dictionary, cfg: Dictionary) -> void:
	var h := window_hole(win)
	var style: Dictionary = (d["tallStyle"] if float(win["h"]) > 4.0 else d["windowStyle"]).duplicate()
	if win.get("arch", false):
		style["lintelH"] = 0.02
	Depot6SteelWindows.emit(z, s, {"a0": h[0], "a1": h[1], "y0": h[2], "y1": h[3], "kind": "steel", "style": style}, cfg)
	if win.get("arch", false):
		_arch(z, s["axis"], h, c, _col(d, "wall"))
	if win.get("dark", false):  # nobody looks into a shut room: a board right behind the frame
		var inner := c.y if s["side"] in ["W", "S"] else c.x
		var into := -0.06 if s["side"] in ["W", "S"] else 0.06
		_box(z, s["axis"], h[0], h[1], h[2], h[3], minf(inner, inner + into), maxf(inner, inner + into), _col(d, "dark"), false)

# The two corners over a round window head, as thick as the wall.
static func _arch(z: Depot6Zone, axis: String, h: Array, c: Vector2, colour: String) -> void:
	var r: float = (h[1] - h[0]) / 2.0
	var mid: float = (h[0] + h[1]) / 2.0
	var spring: float = h[3] - r
	const N := 4
	z.merge.wall_data = Vector2(h[3], z.wall_seed)
	for sg: float in [-1.0, 1.0]:
		for i in N:  # each piece is a trapezoid hanging from the head
			var p := PI / 2.0 * i / N
			var q := PI / 2.0 * (i + 1) / N
			var u0 := mid + sg * r * sin(p)
			var u1 := mid + sg * r * sin(q)
			var prof := PackedVector2Array([Vector2(u0, h[3]), Vector2(u1, h[3]), Vector2(u1, spring + r * cos(q))])
			if i > 0:
				prof.append(Vector2(u0, spring + r * cos(p)))
			z.merge.extrude(prof, "x" if axis == "z" else "z", c.x, c.y, z.palette_name(Depot6Zone.WEAR_WALL.get(colour, colour)))
	z.merge.wall_data = Vector2(INF, 0.5)

static func _gap(info: Dictionary, axis: String, h: Array, c: Vector2, o: Dictionary) -> void:
	var g := {"axis": axis, "a": h[0], "b": h[1], "c0": c.x, "c1": c.y, "y": h[2], "top": h[3] - h[2]}
	if o.has("lock"):
		g["room"] = o["lock"]
		info["locked"].append(g)
	else:
		info["gaps"].append(g)

# An inner wall: `c` is its middle.
static func _part(z: Depot6Zone, p: Dictionary, d: Dictionary, info: Dictionary) -> void:
	var t := float(p.get("t", d["partT"]))
	var c := Vector2(float(p["c"]) - t / 2.0, float(p["c"]) + t / 2.0)
	var holes: Array = (p.get("openings", []) as Array).map(hole_of)
	_emit(z, p["axis"], Vector2(p["a"][0], p["a"][1]), Vector2(p["y"][0], p["y"][1]), c, _col(d, "part"), holes, holes)
	for o: Dictionary in p.get("openings", []):
		var h := hole_of(o)
		if o["kind"] == "door":
			_gap(info, p["axis"], h, c, o)
		elif o["kind"] == "grate":  # you see through, you do not fall through
			_bars(z, p["axis"], h[0], h[1], h[2], h[3], c.x + 0.06, _col(d, "steel"))
			_box(z, p["axis"], h[0], h[1], h[2], h[3], c.x, c.y, "", true)

# Upright bars between two rails; no collider.
static func _bars(z: Depot6Zone, axis: String, a0: float, a1: float, y0: float, y1: float, c: float, colour: String) -> void:
	for y: float in [y0 + 0.08, y1 - 0.12]:
		_box(z, axis, a0, a1, y, y + 0.05, c, c + 0.04, colour, false)
	var n := maxi(1, roundi((a1 - a0) / 0.16))
	for i in n + 1:
		var a := a0 + 0.012 + (a1 - a0 - 0.024) * i / n
		_box(z, axis, a - 0.012, a + 0.012, y0, y1, c + 0.008, c + 0.032, colour, false)

# A railing round a stair hole: pipes to look at, one low upright box to stop you.
static func _rail(z: Depot6Zone, r: Dictionary, d: Dictionary) -> void:
	var y := float(r["y"])
	var a0 := float(r["a"][0])
	var a1 := float(r["a"][1])
	var c := float(r["c"])
	for h: float in [0.5, 0.96]:
		_box(z, r["axis"], a0, a1, y + h, y + h + 0.04, c - 0.02, c + 0.02, _col(d, "steel"), false)
	var n := maxi(1, ceili((a1 - a0) / 1.4))
	for i in n + 1:
		var a := a0 + 0.02 + (a1 - a0 - 0.04) * i / n
		_box(z, r["axis"], a - 0.02, a + 0.02, y, y + 0.96, c - 0.02, c + 0.02, _col(d, "steel"), false)
	_box(z, r["axis"], a0, a1, y, y + 1.0, c - 0.03, c + 0.03, "", true)

# --- the rest of a building -----------------------------------------------------------------------------------------------------

# What you stand on inside: the same height as in the old buildings (shells.json floorH), over the ground patches and roads.
static func _ground_floor(z: Depot6Zone, b: Dictionary, d: Dictionary) -> void:
	if b.has("plinth"):
		var p: Array = b["plinth"]["rect"]
		z.box(p[0], p[1], 0.0, float(b["plinth"]["y"]), p[2], p[3], _col(d, "floor"))
	for r: Array in b.get("rects", [b["rect"]]):
		if b.has("plinth") and r == b["rects"][0]:
			continue
		z.box_cut(r[0] + PULL, r[1] - PULL, 0.0, 0.1, r[2] + PULL, r[3] - PULL, _col(d, "floor"), Depot6Under.rects("open"), false)

static func _extras(z: Depot6Zone, b: Dictionary, d: Dictionary, cfg: Dictionary, info: Dictionary) -> void:
	var steel := _col(d, "steel")
	var plain := Depot6MagazynYard.blocks(z, b)  # the warehouse's yard is baked shapes (#1272): its blocks are only colliders
	for k: Dictionary in b.get("canopies", []):
		var od := 1.0 if k["side"] in ["E", "N"] else -1.0
		var c := float(k["c"])
		_box(plain, axis_of(k), k["a"][0], k["a"][1], float(k["y"]), float(k["y"]) + 0.14, minf(c, c + od * float(k["out"])), maxf(c, c + od * float(k["out"])), _col(d, "roof"), true)
	if b.has("ramp"):
		var q: Dictionary = b["ramp"]
		var r: Array = q["rect"]
		plain.box(r[0], r[1], 0.0, float(q["y"]), r[2], r[3], _col(d, "floor"))
		var s: Array = q["steps"]["rect"]
		info["stairs"].append(Depot6Levels._stairs(plain, String(b["id"]) + "_ramp", Rect2(s[0], s[2], s[1] - s[0], s[3] - s[2]), q["steps"]["up"], 0.0, float(q["y"]), false, cfg["levels"], _col(d, "floor")))
	if b.has("lift"):  # the cage hangs at the first floor: you can walk under it and into it
		var l: Array = b["lift"]["rect"]
		var y := float(b["lift"]["y"])
		var top := y + float(b["lift"]["h"])
		var x0: float = l[0] + 0.06
		var x1: float = l[1] - 0.06
		var z0: float = l[2] + 0.06
		var z1: float = l[3] - 0.06
		z.box(l[0], x1, y - 0.12, y, z0, z1, steel)
		z.box(x0, x1, top - 0.06, top, z0, z1, steel)
		for zz: float in [z0, z1 - 0.04]:
			z.box(x0, x1, y, top, zz, zz + 0.04, steel)
		z.box(x1 - 0.04, x1, y, top, z0, z1, steel)
	if b.has("hoist"):  # a beam over the hatches with a hook
		var o: Dictionary = b["hoist"]
		var hz := float(o["z"])
		var hx := float(o["x"])
		var hy := float(o["y"])
		plain.box(hx, hx + float(o["out"]), hy, hy + 0.24, hz - 0.1, hz + 0.1, steel)
		var tip := hx + float(o["out"]) - 0.25
		plain.box(tip - 0.02, tip + 0.02, hy - 0.9, hy, hz - 0.02, hz + 0.02, steel, false)
		plain.box(tip - 0.1, tip + 0.1, hy - 1.15, hy - 0.9, hz - 0.07, hz + 0.07, steel, false)
	if b.has("yardGate"):
		Depot6WorksGates.yard_gate(plain, b["yardGate"], steel, _col(d, "wall"))
	Depot6MagazynYard.finish(z, b, plain)

# The leaves nobody can open: they say so (like the one in the workshops' cellar) and are not among the doors of Depot6Doors.
static func add_locked(parent: Node3D, info: Dictionary) -> void:
	var holder := Node3D.new()
	holder.name = "WorksLocked"
	parent.add_child(holder)
	info["locked_doors"] = []
	for g: Dictionary in info["locked"]:
		var door := SwingDoor.new()
		door.name = "Locked_" + String(g["room"])
		door.setup(g["axis"], g["a"], g["b"], (g["c0"] + g["c1"]) / 2.0, g["y"], g["top"], "wood", false, float(GameData.load_data("doors")["DOORS"]["drawIndoor"]))
		holder.add_child(door)
		door.interactable.prompt_text = String(data()["lockText"])
		info["locked_doors"].append(door)
