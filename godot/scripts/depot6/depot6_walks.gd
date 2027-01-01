# What goes with the pipe walkways between the works buildings (#1165): the pipes under them, the plates where these go into a wall, the
# lids of the heat channel, the coal conveyor, and the door high in the foundry wall. Numbers: data/depot6/works_walks.json (how to read
# it: its _comment). The decks are ordinary walkways of levels.json. Test: test/depot6_walks_test.gd.
class_name Depot6Walks
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const STEEL := "prop:beam"
const BELT := "coal"  # rubber black with dust

static func data() -> Dictionary:
	return GameData.load_data("depot6/works_walks")

static func build(z: Depot6Zone, zone_of: Callable) -> void:
	var d := data()
	for p: Dictionary in d["pipes"]:
		Depot6WorksSteel._pipe(zone_of.call(p["in"]) if p.has("in") else z, p)
	for c: Array in d["collars"]:
		z.box(c[0], c[1], c[2], c[3], c[4], c[5], "steel", false)
	for m: Array in d["manholes"]:
		_manhole(z, m[0], m[1])
	_conveyor(z, zone_of.call("elektrownia"), d["conveyor"])
	for b: Array in d["coal"]["walls"]:
		z.box(b[0], b[1], b[2], b[3], b[4], b[5], "concrete")
	for b: Array in d["coal"]["heap"]:  # only what you bump into; the coal you see is a baked shape (#1177, tools/depot_coal_shapes.py)
		z.collider(b[0], b[1], b[2], b[3], b[4], b[5])
	var s: Array = d["coal"]["look"]["shape"]
	Depot6Shapes.place(z, s[0], s[1], {"o": Vector2(s[2], s[3]), "vv": Vector2(0, 1), "fy": 0.0})
	for g: Dictionary in d["doors"]:
		_frame(z, g["frame"])

# A concrete ring with a cast lid, almost level with the ground: nothing to trip a lorry or the player.
static func _manhole(z: Depot6Zone, x: float, y: float) -> void:
	z.box(x - 0.55, x + 0.55, -0.1, 0.03, y - 0.55, y + 0.55, "darkConcrete", false)
	var ring := PackedVector2Array()
	for i in 12:
		ring.append(Vector2(x, y) + Vector2.from_angle(TAU * i / 12.0) * 0.36)
	z.merge.prism(ring, 0.0, 0.05, "prop:metal_rust")
	for k: float in [-0.15, 0.0, 0.15]:  # ribs of the casting
		z.box(x - 0.25, x + 0.25, 0.05, 0.065, y + k - 0.02, y + k + 0.02, "prop:metal_rust", false)

# A belt on two side beams and legs, rising along z from the coal to the wall; there a frame with a rubber flap. Inside, a chute
# takes the coal down to the boilers. You can walk up the belt.
static func _conveyor(z: Depot6Zone, room: Depot6Zone, c: Dictionary) -> void:
	var x0 := float(c["x"][0])
	var x1 := float(c["x"][1])
	var z0 := float(c["z"][0])
	var z1 := float(c["z"][1])
	var y0 := float(c["y"][0])
	var y1 := float(c["y"][1])
	var side := float(c["side"])
	var at := func(q: float) -> float: return lerpf(y0, y1, (q - z0) / (z1 - z0))
	var strip := func(a: float, b: float, lo: float, hi: float, col: String) -> void:  # a plank along the slope, lo..hi over the belt
		# extrude along x takes its outline as (z, y)
		z.merge.extrude(PackedVector2Array([Vector2(z0, y0 + lo), Vector2(z1, y1 + lo), Vector2(z1, y1 + hi), Vector2(z0, y0 + hi)]), "x", a, b, z.palette_name(col))
	strip.call(x0 + 0.08, x1 - 0.08, -0.04, 0.0, BELT)
	strip.call(x0 + 0.14, x1 - 0.14, -0.34, -0.3, BELT)  # the belt coming back
	for e: float in [x0, x1 - 0.08]:
		strip.call(e, e + 0.08, -0.26, side - 0.14, STEEL)
	var q := z0 + 0.25
	while q < z1:  # rollers under the belt
		Depot6Pipes.pipe(z, "x", x0 + 0.08, x1 - 0.08, q, float(at.call(q)) - 0.12, 0.07, "prop:metal_rust")
		q += float(c["roller"])
	Depot6Pipes.pipe(z, "x", x0 - 0.12, x1 + 0.12, z0, y0 - 0.17, 0.17, STEEL)  # the end drum
	for l: float in [z0 + 0.15] + (c["legs"] as Array):
		var top: float = float(at.call(l)) - 0.2
		for e: float in [x0, x1 - 0.1]:
			z.box(e, e + 0.1, 0.0, top, l - 0.05, l + 0.05, STEEL)
		z.box(x0, x1, top * 0.5 - 0.04, top * 0.5 + 0.04, l - 0.03, l + 0.03, STEEL, false)
	var back := z0 - float(c["hopperBack"])  # the loading hopper: two cheeks against the bunker's wall
	z.box(x0 - 0.25, x0, 0.0, y0 + 0.5, back, z0 + 0.5, "steel")
	z.box(x1, x1 + 0.25, 0.0, y0 + 0.5, back, z0 + 0.5, "steel")
	Depot6Levels.ramp(z, Vector2((x0 + x1) * 0.5, z0), Vector2((x0 + x1) * 0.5, z1), y0, y1, x1 - x0, 0.3)
	var f: Array = c["flap"]
	z.box(f[0], f[1], f[2], f[3], z1 - 0.04, z1, BELT, false)
	_frame(z, [f[0] - 0.08, f[1] + 0.08, f[2] - 0.08, f[3] + 0.08, z1 - 0.1, z1])
	var h: Dictionary = c["chute"]
	room.box(h["x"][0], h["x"][1], h["y"][0], h["y"][1], h["z"][0], h["z"][1], "steel")
	for y: float in [1.2, 2.4, 3.6]:  # stiffeners round it
		room.box(float(h["x"][0]) - 0.05, float(h["x"][1]) + 0.05, y, y + 0.08, h["z"][0], float(h["z"][1]) + 0.05, STEEL, false)

# Four bars just inside a hole [x0, x1, y0, y1, z0, z1] in a wall along x.
static func _frame(z: Depot6Zone, f: Array) -> void:
	const T := 0.05
	z.box(f[0], float(f[0]) + T, f[2], f[3], f[4], f[5], STEEL, false)
	z.box(float(f[1]) - T, f[1], f[2], f[3], f[4], f[5], STEEL, false)
	z.box(f[0], f[1], float(f[3]) - T, f[3], f[4], f[5], STEEL, false)
	z.box(f[0], f[1], float(f[2]) - T, float(f[2]) + 0.004, f[4], f[5], STEEL, false)

# A baked wall (Depot6Shapes) with a rectangle [x0, x1, y0, y1] cut out of it, for a door the bake knows nothing of. at = how the shape
# stands on the map. The wall must run along x.
static func cut(m: Dictionary, at: Transform3D, hole: Array) -> Dictionary:
	var out := m.duplicate()
	var pos: PackedVector3Array = m["pos"].duplicate()
	var nrm: PackedVector3Array = m["nrm"].duplicate()
	var uv: PackedVector2Array = m["uv"].duplicate()
	var src: PackedInt32Array = m["idx"]
	var idx := PackedInt32Array()
	var back := at.affine_inverse()
	for i in range(0, src.size(), 3):
		var tri := []  # [map position, normal, uv]
		var lo := Vector3(INF, INF, INF)
		var hi := -lo
		for k in 3:
			var p: Vector3 = at * pos[src[i + k]]
			lo = lo.min(p)
			hi = hi.max(p)
			tri.append([p, nrm[src[i + k]], uv[src[i + k]]])
		if lo.x >= hole[1] or hi.x <= hole[0] or lo.y >= hole[3] or hi.y <= hole[2]:
			idx.append_array(src.slice(i, i + 3))
			continue
		for e: Array in [[0, hole[0], 1.0], [0, hole[1], -1.0], [1, hole[2], 1.0], [1, hole[3], -1.0]]:  # what lies outside this edge stays, the rest is asked again
			var keep := _side(tri, e[0], e[1], e[2])
			for k in range(1, keep.size() - 1):
				for v: Array in [keep[0], keep[k], keep[k + 1]]:
					idx.append(pos.size())
					pos.append(back * (v[0] as Vector3))
					nrm.append(v[1])
					uv.append(v[2])
			tri = _side(tri, e[0], e[1], -float(e[2]))
	out["pos"] = pos
	out["nrm"] = nrm
	out["uv"] = uv
	out["idx"] = idx
	return out

# The part of a convex polygon where sign * (its coordinate - line) <= 0.
static func _side(poly: Array, axis: int, line: float, sign: float) -> Array:
	var out := []
	for i in poly.size():
		var a: Array = poly[i]
		var b: Array = poly[(i + 1) % poly.size()]
		var da: float = sign * ((a[0] as Vector3)[axis] - line)
		var db: float = sign * ((b[0] as Vector3)[axis] - line)
		if da <= 0.0:
			out.append(a)
		if (da < 0.0 and db > 0.0) or (da > 0.0 and db < 0.0):
			var t := da / (da - db)
			out.append([(a[0] as Vector3).lerp(b[0], t), (a[1] as Vector3).lerp(b[1], t).normalized(), (a[2] as Vector2).lerp(b[2], t)])
	return out
