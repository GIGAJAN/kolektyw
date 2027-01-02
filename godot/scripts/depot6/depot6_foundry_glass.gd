# See-through windows of the depot 6 foundry. The outside of the wall, the frame, the bars, the arch, the bricked-up parts and the tin are
# the baked shape (depot6_skins.gd, tools/depot_foundry_shapes.py). Here: a hole in the strip of wall behind it, the brick and the sill
# round that hole, real glass pane by pane, and the half of the steel that shows in the hall (the shape has no back).
# Look only: the wall collider stays whole, glass is hard.
# Where every pane, bar and sheet lies: data/depot6/foundry_windows.json, written by tools/depot_foundry_windows.py from the numbers the
# shape is made of. How the glass looks: shells.json "steelWindow", the same as in the halls; "foundry" -> "glass" = how many panes are gone.
class_name Depot6FoundryGlass
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const ID := "odlewnia"
const RIM := 0.02   # the hole in the strip of wall is this much bigger all round; the brick of the reveal fills it
const BACK := 0.02  # how far the bars stand out of the glass on the hall side

static var records: Array = []  # the tall windows as built, for the test and the moonlight
static var rounds: Array = []  # the two round ones in the gables

static func windows() -> Array:
	return GameData.load_data("depot6/foundry_windows")["windows"]

static func _along_z(w: Dictionary) -> bool:
	return w["side"] in ["W", "E"]

# How high the window is bricked up at u, its own lower edge where it is not.
static func _foot(w: Dictionary, u: float) -> float:
	for f: Array in w["fill"]:
		if u > float(f[0]) and u < float(f[1]):
			return f[2]
	return w["y0"]

static func _lowest(w: Dictionary) -> float:
	return (w["fill"] as Array).reduce(func(y: float, f: Array) -> float: return minf(y, f[2]), INF) if not (w["fill"] as Array).is_empty() else float(w["y0"])

# The holes in the strip of wall behind a baked shape, in the shape of Depot6Facade.plan_windows (kind "steel" = cut out of the wall).
static func plan(s: Dictionary, cfg: Dictionary) -> Array:
	if s["r"]["id"] != ID or not Depot6Skins.cuts(s, cfg):
		return []
	var side: String = Depot6Skins.as_outer(s)["side"]
	var out := []
	for w: Dictionary in windows():
		var half := float(w["w"]) * 0.5 + RIM
		if w["side"] == side and absf(float(w["c"]) - float(s["c"])) < 0.3 and float(w["at"]) - half > float(s["a0"]) and float(w["at"]) + half < float(s["a1"]):
			out.append({"a0": float(w["at"]) - half, "a1": float(w["at"]) + half, "y0": _lowest(w) - RIM, "y1": float(w["y1"]) + float(w["rise"]) + RIM, "kind": "steel", "foundry": true})
	return out

# Points on the wall line: near them the hall behind the glass must be drawn (Depot6Cells).
static func openings(id: String) -> Array:
	if id != ID:
		return []
	return windows().map(func(w: Dictionary) -> Vector2: return Vector2(w["c"], w["at"]) if _along_z(w) else Vector2(w["at"], w["c"]))

static func build(zone: Depot6Zone, cfg: Dictionary) -> void:
	records = []
	rounds = []
	for w: Dictionary in windows():
		if Depot6Skins.drawn(ID, cfg, w["side"], w["c"]):
			records.append(draw(zone, cfg, w, float(cfg["wallT"])))
	for w: Dictionary in GameData.load_data("depot6/foundry_windows")["round"]:
		if Depot6Skins.drawn(ID, cfg, w["side"], w["c"]):
			_round(zone, cfg, w)
	Depot6SteelWindows.flush(zone)  # the walls were flushed before this

# One window; returns its record. T = the wall's thickness, inside = the material of the reveal ("" = the hall's own brick). Also for the works (#1175).
static func draw(zone: Depot6Zone, cfg: Dictionary, w: Dictionary, T: float, inside := "") -> Dictionary:
	var s := {"side": w["side"], "axis": "z" if _along_z(w) else "x", "c": float(w["c"]), "T": T, "inside": inside}
	var deep := float(GameData.load_data("depot6/foundry_windows")["glass"])
	# a point of the window: u to the right of its middle as seen from outside, o out of the wall's face
	var at := func(u: float, y: float, o: float) -> Vector3: return Depot6SteelWindows._p(s, float(w["at"]) + float(w["dir"]) * u, o, y)
	_reveal(zone, s, w, at, deep)
	_steel(zone, s, w, at, deep)
	return _glass(zone, cfg, s, w, at, deep)

# The hole's own brick: sides, the soffit under the arch with the wall over its corners, a concrete sill or the bricked-up part.
static func _reveal(zone: Depot6Zone, s: Dictionary, w: Dictionary, at: Callable, deep: float) -> void:
	var inside: String = s["inside"] if s["inside"] != "" else WallPhoto.INSIDE
	for q: Dictionary in WallPhoto.walls:
		if s["inside"] == "" and q["id"] == ID and q["side"] == s["side"] and absf(float(q["c"]) - float(s["c"])) < 0.5 and float(w["at"]) > float(q["a0"]) and float(w["at"]) < float(q["a1"]):
			inside = q["inside"]
			zone.merge.wall_data = Vector2(float(q["h"]), float(hash(ID) % 1000) / 1000.0)  # the wall's own top and building seed: its dirt runs on
	var m := zone.merge
	var T := float(s["T"])
	var half := float(w["w"]) * 0.5
	var low := _lowest(w) - RIM
	var top := float(w["y1"]) + float(w["rise"]) + RIM
	var room := -Depot6SteelWindows._out_normal(s)
	for k: float in [-1.0, 1.0]:
		var u := half * k
		var n: Vector3 = (at.call(0.0, 0.0, 0.0) - at.call(k, 0.0, 0.0))
		m.quad(at.call(u, low, -deep), at.call(u, low, -T), at.call(u, w["y1"], -T), at.call(u, w["y1"], -deep), n, inside)
		m.quad(at.call(u, low, -T), at.call(u + RIM * k, low, -T), at.call(u + RIM * k, top, -T), at.call(u, top, -T), room, inside)
	var arc: Array = w["arc"]
	for i in arc.size() - 1:
		var a: Array = arc[i]
		var b: Array = arc[i + 1]
		var n := Vector3(0, -1, 0) * absf(float(b[0]) - float(a[0])) + (at.call(b[1] - a[1], 0.0, 0.0) as Vector3) - (at.call(0.0, 0.0, 0.0) as Vector3)
		m.quad(at.call(a[0], a[1], -deep), at.call(b[0], b[1], -deep), at.call(b[0], b[1], -T), at.call(a[0], a[1], -T), n.normalized(), inside)
		m.quad(at.call(a[0], a[1], -T), at.call(b[0], b[1], -T), at.call(b[0], top, -T), at.call(a[0], top, -T), room, inside)
	for f: Array in w["fill"]:
		_box(zone, s, w, maxf(f[0], -half) - (RIM if f[0] < 0.01 - half else 0.0), minf(f[1], half) + (RIM if f[1] > half - 0.01 else 0.0), low, f[2], -deep, -T, inside)
	m.wall_data = Vector2(INF, 0.5)
	if (w["fill"] as Array).is_empty():
		_box(zone, s, w, -half - RIM, half + RIM, low, float(w["y0"]) + RIM, -deep, -T - 0.05, "concrete")

static func _box(zone: Depot6Zone, s: Dictionary, w: Dictionary, u0: float, u1: float, y0: float, y1: float, o0: float, o1: float, col: String) -> void:
	var a := float(w["at"]) + float(w["dir"]) * u0
	var b := float(w["at"]) + float(w["dir"]) * u1
	Depot6Facade._b(zone, s, minf(a, b), maxf(a, b), y0, y1, o0, o1, col)

# The hall side of the bars, and of what hangs before the glass outside: a bar that rusted through, sheets of tin.
static func _steel(zone: Depot6Zone, s: Dictionary, w: Dictionary, at: Callable, deep: float) -> void:
	for b: Array in w["bars"]:
		var upright: bool = float(b[3]) - float(b[2]) > float(b[1]) - float(b[0])
		_box(zone, s, w, b[0], b[1], b[2], b[3], -deep, -deep - (BACK if upright else BACK * 0.8), "steel")  # not in one plane where they cross
	for h: Array in w["hung"]:
		var c := cos(deg_to_rad(h[4])) * float(h[2]) * 0.5
		var d := sin(deg_to_rad(h[4])) * float(h[2]) * 0.5
		var t := float(h[3]) * 0.5
		_back(zone, s, [at.call(h[0] - c, h[1] - d - t, 0.012 - deep), at.call(h[0] + c, h[1] + d - t, 0.012 - deep), at.call(h[0] + c, h[1] + d + t, 0.012 - deep), at.call(h[0] - c, h[1] - d + t, 0.012 - deep)], "steel")
	for t: Array in w["tin"]:
		var x := Vector2.from_angle(deg_to_rad(t[4]))
		var p := Vector2(t[0], t[1])
		var pts := [p, p + x * float(t[2]), p + x * float(t[2]) + x.orthogonal() * -float(t[3]), p + x.orthogonal() * -float(t[3])]
		_back(zone, s, pts.map(func(q: Vector2) -> Vector3: return at.call(q.x, q.y, 0.052 - deep)), "rust")

static func _back(zone: Depot6Zone, s: Dictionary, p: Array, col: String) -> void:
	zone.merge.quad(p[0], p[1], p[2], p[3], -Depot6SteelWindows._out_normal(s), zone.palette_name(col))

static func _glass(zone: Depot6Zone, cfg: Dictionary, s: Dictionary, w: Dictionary, at: Callable, deep: float) -> Dictionary:
	var SW: Dictionary = cfg["steelWindow"]
	var few: Dictionary = cfg["foundry"]["glass"]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([int(SW["seed"]), int(w["seed"])])
	var nc := int(w["cols"])
	var nr := int(w["rows"])
	var pw := float(w["w"]) / nc
	var ph := (float(w["y1"]) - float(w["y0"])) / nr
	var half := float(w["w"]) * 0.5
	var letters: PackedStringArray = String(w["panes"]).split(" ")
	# [column from the left, row from the top] of the smashed ones; people asked for few holes, so the others are only cracked
	var gone := []
	for j in nr:
		for i in nc:
			if letters[j][i] == "g" and float(w["y1"]) - (j + 1) * ph > _foot(w, (i + 0.5) * pw - half) - 0.01:
				gone.append(Vector2i(i, j))
	var most: Array = few["broken"] if nc * nr >= int(few["smallUnder"]) else few["brokenSmall"]
	var keep := rng.randi_range(int(most[0]), int(most[1]))
	while gone.size() > keep:
		gone.remove_at(rng.randi_range(0, gone.size() - 1))
	var g := Depot6SteelWindows._bucket(zone, Depot6SteelWindows.META_GLASS)
	var out := Depot6SteelWindows._out_normal(s)
	var glass: Color = (Palette.GLASS_DIRTY as Color).darkened(float(SW.get("dust", 0.0)))  # dust: only windows with their own "pane" (#1273)
	var wid := absi(rng.seed) % 100003
	var seed := int(SW["seed"])
	var cracks := Depot6SteelWindows.block_cfg(SW, "wezel")
	var cracked := []
	var papered := []
	for j in nr:
		for i in nc:
			var cell := Vector2i(i, j)
			var ua := i * pw - half
			var top := float(w["y1"]) - j * ph
			var parts := _parts(w, ua, ua + pw, top - ph, top, j == 0)
			if parts.is_empty():
				continue  # bricked up
			var up := nr - 1 - j
			if letters[j][i] == "p":
				papered.append(cell)  # the shape still has its picture; this is the paper from behind
				for q: Array in parts:
					_back(zone, s, _pts(q, at, -deep - 0.01), "sootBlack")
				continue
			if gone.has(cell):
				if j > 0 and rng.randf() < float(SW["shardShare"]):
					_shard(g, SW, rng, glass, out, at, ua, top - ph, pw, ph, -deep)
				continue
			var whole: bool = parts.size() == 1 and j > 0
			if whole:
				var a := float(w["at"]) + float(w["dir"]) * (ua + pw * 0.5)
				Depot6SteelWindows._glass_pane(g, s, SW, glass, wid, i, up, nr, a - pw * 0.5, a + pw * 0.5, parts[0][2], parts[0][4], -deep, out, seed)
			else:
				var col := Depot6SteelWindows._pane_color(SW, glass, wid, i, up, nr, seed)
				for q: Array in parts:
					var p := _pts(q, at, -deep)
					Depot6SteelWindows._quad(g, p[0], p[1], p[2], p[3], out, col)
			if letters[j][i] in ["c", "g"] and parts[0][2] < top - ph + 0.01:
				cracked.append(cell)
				Depot6BrokenBlocks.cracks(g, func(x: float, y: float) -> Vector3: return at.call(ua + x * pw, top - ph + y * ph, 0.004 - deep), 1.0, out, rng, cracks.merged({"crackW": float(cracks["crackW"]) / pw}, true))
	_face_out(g)
	return {"name": w["name"], "side": w["side"], "axis": s["axis"], "c": s["c"], "out": 1.0 if w["side"] in ["N", "E"] else -1.0, "at": float(w["at"]), "dir": float(w["dir"]),
		"a0": float(w["at"]) - half, "a1": float(w["at"]) + half, "y0": float(w["y0"]), "low": _lowest(w), "yt": float(w["y1"]), "rise": float(w["rise"]), "nc": nc, "nr": nr,
		"fill": w["fill"], "tin": w["tin"], "broken": gone, "cracked": cracked, "papered": papered}  # panes: [column from the left seen from outside, row from the top]

# What there is of the pane ua..ub, y0..y1: pieces [ua, ub, y0, top at ua, top at ub], over the bricked-up part and, in the top row, up to the arch.
static func _parts(w: Dictionary, ua: float, ub: float, y0: float, y1: float, arched: bool) -> Array:
	var cuts := [ua, ub]
	for f: Array in w["fill"]:
		cuts.append(f[0])
	if arched:
		cuts.append_array((w["arc"] as Array).map(func(p: Array) -> float: return p[0]))
	cuts = cuts.filter(func(u: float) -> bool: return u > ua - 0.001 and u < ub + 0.001)
	cuts.sort()
	var out := []
	for k in cuts.size() - 1:
		var a: float = cuts[k]
		var b: float = cuts[k + 1]
		var foot := maxf(y0, _foot(w, (a + b) * 0.5))
		if b - a > 0.002 and foot < y1 - 0.01:
			var piece := [a, b, foot, _arch(w, a) if arched else y1, _arch(w, b) if arched else y1]
			if not out.is_empty() and not arched and is_equal_approx(out.back()[2], foot):
				out.back()[1] = b
			else:
				out.append(piece)
	return out

static func _arch(w: Dictionary, u: float) -> float:
	var arc: Array = w["arc"]
	for i in arc.size() - 1:
		if u <= float(arc[i + 1][0]) + 0.001:
			return lerpf(arc[i][1], arc[i + 1][1], clampf(inverse_lerp(arc[i][0], arc[i + 1][0], u), 0.0, 1.0))
	return w["y1"]

static func _pts(q: Array, at: Callable, o: float) -> Array:
	return [at.call(q[0], q[2], o), at.call(q[1], q[2], o), at.call(q[1], q[4], o), at.call(q[0], q[3], o)]

# A round window: the back of the gable under the roof with its hole (the shape is only the outside), the brick of the reveal, nine panes.
static func _round(zone: Depot6Zone, cfg: Dictionary, w: Dictionary) -> void:
	var s := {"side": w["side"], "axis": "x", "c": float(w["c"]), "T": float(cfg["foundry"]["hall"]["gableT"])}
	var deep := float(GameData.load_data("depot6/foundry_windows")["glass"])
	var T := float(s["T"])
	var at := func(u: float, v: float, o: float) -> Vector3: return Depot6SteelWindows._p(s, float(w["at"]) + float(w["dir"]) * u, o, float(w["y"]) + v)
	var ring := PackedVector2Array()
	for i in 12:
		ring.append(Vector2.from_angle(TAU * i / 12.0) * float(w["r"]))
	var out := Depot6SteelWindows._out_normal(s)
	var h: Dictionary = cfg["foundry"]["hall"]
	var m := zone.merge
	m.wall_data = Vector2(float(h["eave"]), float(hash(ID) % 1000) / 1000.0)  # as the wall under it: over its eave it is black with soot
	var ey := float(h["eave"]) - float(w["y"])
	var half := float(h["x1"]) - float(h["ridgeX"])
	var slope := float(h["rise"]) / (half + float(h["overhang"]))
	var back := PackedVector3Array()
	for k: float in [-1.0, 1.0]:  # two halves, each round its side of the ring
		var p := PackedVector2Array([Vector2(half * k, ey), Vector2(half * k, ey + float(h["overhang"]) * slope), Vector2(0, ey + float(h["rise"]))])
		for i in 7:
			p.append(ring[(3 + i) % 12] if k < 0.0 else ring[(15 - i) % 12])
		p.append(Vector2(0, ey))
		for i in Geometry2D.triangulate_polygon(p):
			back.append(at.call(p[i].x, p[i].y, -T))
	m.crooked(back, -out, WallPhoto.INSIDE)
	for i in 12:
		var a := ring[i]
		var b := ring[(i + 1) % 12]
		var mid := (a + b) * -0.5
		m.quad(at.call(a.x, a.y, -deep), at.call(b.x, b.y, -deep), at.call(b.x, b.y, -T), at.call(a.x, a.y, -T), ((at.call(mid.x, mid.y, 0.0) as Vector3) - (at.call(0.0, 0.0, 0.0) as Vector3)).normalized(), WallPhoto.INSIDE)
	m.wall_data = Vector2(INF, 0.5)
	for b: Array in w["bars"]:
		var upright: bool = float(b[3]) - float(b[2]) > float(b[1]) - float(b[0])
		_box(zone, s, w, b[0], b[1], float(w["y"]) + float(b[2]), float(w["y"]) + float(b[3]), -deep, -deep - (BACK if upright else BACK * 0.8), "steel")
	var SW: Dictionary = cfg["steelWindow"]
	var g := Depot6SteelWindows._bucket(zone, Depot6SteelWindows.META_GLASS)
	var lines := [-2.0, (float(w["bars"][0][0]) + float(w["bars"][0][1])) * 0.5, (float(w["bars"][2][0]) + float(w["bars"][2][1])) * 0.5, 2.0]
	var gone := []
	for i in 3:
		for j in 3:
			if (w["smashed"] as Array).any(func(q: Array) -> bool: return int(q[0]) == i and int(q[1]) == j):
				gone.append(Vector2i(i, j))
				continue
			var cell := PackedVector2Array([Vector2(lines[i], lines[j]), Vector2(lines[i + 1], lines[j]), Vector2(lines[i + 1], lines[j + 1]), Vector2(lines[i], lines[j + 1])])
			var col := Depot6SteelWindows._pane_color(SW, Palette.GLASS_DIRTY, 16 if w["side"] == "N" else 61, i, j, 3, int(SW["seed"]))
			for piece: PackedVector2Array in Geometry2D.intersect_polygons(ring, cell):
				for k in range(1, piece.size() - 1):
					Depot6SteelWindows._tri(g, at.call(piece[0].x, piece[0].y, -deep), at.call(piece[k].x, piece[k].y, -deep), at.call(piece[k + 1].x, piece[k + 1].y, -deep), out, col)
	_face_out(g)
	rounds.append({"side": w["side"], "axis": "x", "c": s["c"], "out": 1.0 if w["side"] == "N" else -1.0, "at": float(w["at"]), "dir": float(w["dir"]), "y": float(w["y"]), "r": float(w["r"]), "lines": lines, "broken": gone})  # panes: [column, row from below]

# The glass is drawn from both sides, and Godot turns the normal round on the back of a triangle: with the corners in the wrong order the
# torch lights a pane only from the side it does not stand on (west and north walls), and the glass is black. So the order follows the normal.
static func _face_out(g: Dictionary) -> void:
	var v: Array = g["v"]
	for i in range(0, v.size(), 3):
		if (v[i + 1] - v[i]).cross(v[i + 2] - v[i]).dot(g["n"][i]) > 0.0:
			var keep: Vector3 = v[i + 1]
			v[i + 1] = v[i + 2]
			v[i + 2] = keep

# A piece of glass left in one corner of a broken pane.
static func _shard(g: Dictionary, SW: Dictionary, rng: RandomNumberGenerator, glass: Color, out: Vector3, at: Callable, ua: float, y0: float, pw: float, ph: float, o: float) -> void:
	var left := rng.randf() < 0.5
	var low := rng.randf() < 0.7
	var u := ua if left else ua + pw
	var y := y0 if low else y0 + ph
	var col := glass
	col.a = float(SW["glassAlphaLow"])
	Depot6SteelWindows._tri(g, at.call(u, y, o), at.call(u + pw * (0.6 if left else -0.6), y, o), at.call(u, y + ph * (0.5 if low else -0.5), o), out, col)
