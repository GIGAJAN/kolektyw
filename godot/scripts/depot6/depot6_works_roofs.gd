# Roofs, chimney and mast of the new works buildings (#1163, depot6_works.gd): flat slabs, the pitched roof between the stepped gables of the
# boiler house, the low arch of the bogie hall with its vents, the head of the lift shaft. Sizes: works.json "roofs".
# The boiler works', the power station's, the bogie hall's (#1177) and the tall chimney's outside are baked shapes (#1175, works_roofs.json, tools/depot_works_roofs_shapes.py):
# under such a roof only a thin plain one is drawn, the ceiling of the hall. Colliders never change.
class_name Depot6WorksRoofs
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const ARCH_N := 8
const INSET := 0.05  # the plain slab ends this far inside the baked cornice; where a higher neighbour stands it runs up to that wall

# How the outside of this building (or "chimney") looks as baked shapes; {} = none, the plain blocks stay.
static func look(what: String) -> Dictionary:
	return GameData.load_data("depot6/works_roofs").get(what, GameData.load_data("depot6/works_garage")["roofs"].get(what, {}))  # the truck garages' roof (#1273)

static func _shapes(z: Depot6Zone, of: Dictionary) -> void:
	for s: Array in of["shapes"]:
		Depot6Shapes.place(z, s[0], s[1], {"o": Vector2(s[2], s[4]), "vv": Depot6Skins.OUT[s[5]], "fy": float(s[3])})

static func build(z: Depot6Zone, b: Dictionary, r: Dictionary, d: Dictionary, cfg: Dictionary, info: Dictionary) -> void:
	if b["id"] == "sklad2":  # the warehouse: a flat roof with a hole and the shaft as baked shapes (#1272)
		Depot6MagazynRoofs.build(z, b, r, d, cfg, info)
		return
	var q: Array = r["rect"]
	var y := float(r["y"])
	var t := float(d["roofT"])
	var roof := Depot6Works._col(d, "roof")
	var baked := look(b["id"])
	if not baked.is_empty() and r == b["roofs"][0]:   # the shapes are all the roofs of a building, placed once
		_shapes(z, baked)
	match String(r["kind"]):
		"flat" when not baked.is_empty():
			var over := func(i: int) -> float: return INSET if absf(float(q[i]) - float(b["rect"][i])) > 0.01 else 0.0
			z.box(q[0] + over.call(0), q[1] - over.call(1), y, y + float(baked["inner"]), q[2] + over.call(2), q[3] - over.call(3), roof, false)
			z.collider(q[0], q[1], y, y + t, q[2], q[3])
		"flat":
			z.box_cut(q[0], q[1], y, y + t, q[2], q[3], roof, Depot6Works._holes(r))
		"gable":
			var mid: float = (q[0] + q[1]) / 2.0
			var top := float(r["ridge"])
			var line := PackedVector2Array([Vector2(q[0], y), Vector2(mid, top), Vector2(q[1], y)])
			if not baked.is_empty():  # over the wall and its eave there are the shape's own boards
				var x := float(b["rect"][0]) + INSET
				line[0] = Vector2(x, lerpf(y, top, (x - q[0]) / (mid - q[0])))
			_shell(z, line, float(baked.get("inner", t)), q[2], q[3], roof)
			z.collider(q[0], q[1], y, y + t, q[2], q[3])
		"arch":
			_arch(z, b, r, t, d, baked)
		"shaft":
			_shaft(z, b, r, t, d, cfg, info)

# A thin roof along z: `line` is its underside from west to east, `t` its height.
static func _shell(z: Depot6Zone, line: PackedVector2Array, t: float, z0: float, z1: float, colour: String) -> void:
	for i in line.size() - 1:
		var p := line[i]
		var q := line[i + 1]
		z.merge.extrude(PackedVector2Array([p, q, q + Vector2(0, t), p + Vector2(0, t)]), "z", z0, z1, z.palette_name(colour))

static func arch_y(x: float, x0: float, x1: float, y: float, top: float) -> float:
	var half := (x1 - x0) / 2.0
	var rise := top - y
	var rad := (half * half + rise * rise) / (2.0 * rise)
	var u := x - (x0 + x1) / 2.0
	return y + sqrt(maxf(0.0, rad * rad - u * u)) - (rad - rise)

static func _arch(z: Depot6Zone, b: Dictionary, r: Dictionary, t: float, d: Dictionary, baked: Dictionary) -> void:
	var q: Array = r["rect"]
	var y := float(r["y"])
	var top := float(r["top"]) - t
	var line := PackedVector2Array()
	for i in ARCH_N + 1:
		var x := lerpf(q[0], q[1], float(i) / ARCH_N)
		line.append(Vector2(x, arch_y(x, q[0], q[1], y, top)))
	var wall: Array = b["rects"][0]
	if baked.is_empty():
		_shell(z, line, t, q[2], q[3], Depot6Works._col(d, "roof"))
	else:  # only the ceiling between the walls: over them and outside there is the shape's own under side
		_shell(z, _between(line, wall[0] + INSET, wall[1] - INSET), float(baked["inner"]), wall[2] + INSET, wall[3] - INSET, Depot6Works._col(d, "roof"))
	for i in ARCH_N:  # solid along the arch, not flat across: you stand up on the walkway under it
		z.collider(line[i].x, line[i + 1].x, minf(line[i].y, line[i + 1].y), maxf(line[i].y, line[i + 1].y) + t, q[2], q[3])
	var w := float(d["wallT"])   # the ends of the building go up to the arch
	var prof := PackedVector2Array([Vector2(wall[1], y), Vector2(wall[0], y)])
	for i in ARCH_N + 1:
		var x := clampf(line[i].x, wall[0], wall[1])
		prof.append(Vector2(x, maxf(y + 0.01, arch_y(x, q[0], q[1], y, top) + t / 2.0)))
	# an end whose outside is a baked shape goes up to the arch by itself (works_looks.json "arch"): here only the strip behind it
	var cfg: Dictionary = GameData.load_data("depot6/shells")
	var mid_x: float = (wall[0] + wall[1]) / 2.0
	var depth := float(Depot6Skins.of(b["id"], cfg).get("depth", 0.0))
	var s := depth if Depot6Skins.drawn(b["id"], cfg, "S", wall[2], mid_x) else 0.0
	var n := depth if Depot6Skins.drawn(b["id"], cfg, "N", wall[3], mid_x) else 0.0
	for e: Array in [[wall[2] + s, wall[2] + w], [wall[3] - w, wall[3] - n]]:
		z.merge.extrude(prof, "z", e[0], e[1], z.palette_name(Depot6Zone.WEAR_WALL.get(Depot6Works._col(d, "wall"), "concrete")))
	if not baked.is_empty():
		return
	var mid: float = (q[0] + q[1]) / 2.0
	for v: float in r["vents"]:
		z.box(mid - 0.6, mid + 0.6, top, top + t + 0.8, v - 0.6, v + 0.6, Depot6Works._col(d, "steel"), false)
		z.box(mid - 0.85, mid + 0.85, top + t + 0.8, top + t + 0.88, v - 0.85, v + 0.85, Depot6Works._col(d, "roof"), false)

# The part of `line` (from west to east) between two x.
static func _between(line: PackedVector2Array, x0: float, x1: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in line.size() - 1:
		var p := line[i]
		var q := line[i + 1]
		if q.x <= x0 or p.x >= x1:
			continue
		if out.is_empty():
			out.append(p.lerp(q, maxf(0.0, (x0 - p.x) / (q.x - p.x))))
		out.append(p.lerp(q, minf(1.0, (x1 - p.x) / (q.x - p.x))))
	return out

# The head of the lift shaft over the roof, with one window [side, at, sill, w, h].
static func _shaft(z: Depot6Zone, b: Dictionary, r: Dictionary, t: float, d: Dictionary, cfg: Dictionary, info: Dictionary) -> void:
	var q: Array = r["rect"]
	var top := float(r["to"]) - t
	for wall: Dictionary in shaft_walls(r, t):
		Depot6Works._outer_wall(z, b, wall, d, cfg, info)
	z.box(q[0] - 0.2, q[1] + 0.2, top, top + t, q[2] - 0.2, q[3] + 0.2, Depot6Works._col(d, "roof"))

static func shaft_walls(r: Dictionary, t: float) -> Array:
	var q: Array = r["rect"]
	var win: Array = r["window"]
	var out := []
	for w: Array in [["W", q[0], [q[2], q[3]]], ["E", q[1], [q[2], q[3]]], ["S", q[2], [q[0], q[1]]], ["N", q[3], [q[0], q[1]]]]:
		out.append({"side": w[0], "c": w[1], "a": w[2], "y": [float(r["y"]), float(r["to"]) - t]})
		if w[0] == win[0]:
			out[-1]["windows"] = [{"at": win[1], "sill": win[2], "w": win[3], "h": win[4]}]
	return out

# The tall chimney: one baked shape with its hoops, crown and rungs. Without one: only the hoops and the cap, and Depot6Props.chimney draws the shaft.
static func chimney(z: Depot6Zone, c: Dictionary, hoop: String) -> void:
	var baked := look("chimney")
	if not baked.is_empty():
		_shapes(z, baked)
		return
	const N := 5
	var h := float(c["h"])
	var r := float(c["r"])
	var at := Vector2(c["at"][0], c["at"][1])
	for i in range(1, N):
		_drum(z, at, r + 0.14, h * i / N - 0.12, h * i / N + 0.12, hoop)
	_drum(z, at, r + 0.25, h - 0.9, h + 0.05, hoop)

static func _drum(z: Depot6Zone, at: Vector2, r: float, y0: float, y1: float, colour: String) -> void:
	var pts := PackedVector2Array()
	for i in 12:
		pts.append(at + Vector2.from_angle(TAU * i / 12) * r)
	z.merge.prism(pts, y0, y1, z.palette_name(colour))

# The dispatcher's aerial and two loudspeakers on the roof.
static func mast(z: Depot6Zone, b: Dictionary, colour: String) -> void:
	if look(b["id"]).has("mast"):   # baked, placed with the roof (#1273); it never had colliders
		return
	var m: Dictionary = b["mast"]
	var x := float(m["at"][0])
	var zz := float(m["at"][1])
	var roof := float(b["h"])
	var h := float(m["h"])
	z.box(x - 0.05, x + 0.05, roof, h, zz - 0.05, zz + 0.05, colour, false)
	for y: float in [h - 0.5, h - 1.1, h - 1.7]:
		z.box(x - 0.7, x + 0.7, y, y + 0.03, zz - 0.015, zz + 0.015, colour, false)
	var p := Vector2(m["horns"][0], m["horns"][1])
	z.box(p.x - 0.04, p.x + 0.04, roof, roof + 1.4, p.y - 0.04, p.y + 0.04, colour, false)
	for sg: float in [-1.0, 1.0]:  # a horn: three boxes growing outwards
		for i in 3:
			var r := 0.08 + 0.09 * i
			z.merge.extrude(PackedVector2Array([Vector2(p.y - r, roof + 1.2 - r), Vector2(p.y + r, roof + 1.2 - r), Vector2(p.y + r, roof + 1.2 + r), Vector2(p.y - r, roof + 1.2 + r)]), "x",
				minf(p.x + sg * (0.04 + 0.14 * i), p.x + sg * (0.18 + 0.14 * i)), maxf(p.x + sg * (0.04 + 0.14 * i), p.x + sg * (0.18 + 0.14 * i)), z.palette_name(colour))
