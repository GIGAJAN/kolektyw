# Depot 6: the warehouse yard is paved with old Soviet road slabs (6 x 3 m, brick bond), sunk and tilted by a centimetre or two,
# with chipped edges, broken corners and bare rebar. One merged mesh and one material (shaders/yard_slabs.gdshader), no colliders:
# the player still walks on the one flat floor box. Numbers: data/depot6/yard_slabs.json. Everything is seeded.
class_name Depot6YardSlabs
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const COLORS := {"c_light": "CONCRETE", "c_dark": "CONCRETE_DARK", "c_mossy": "CONCRETE_MOSSY", "c_dirt": "DIRT", "c_mud": "MUD",
	"c_moss": "MOSS", "c_moss_light": "MOSS_LIGHT", "c_rust": "RUST", "c_rust_bright": "RUST_BRIGHT", "c_tar": "TAR"}
const MAX_OIL := 12  # size of the shader's array

# Plan rectangle of the paved yard (areas.json yardGround).
static func yard_rect(areas: Dictionary) -> Rect2:
	for a in areas["AREAS"]:
		if a["kind"] == "yardGround":
			return _rect(a["rect"])
	return Rect2()

static func _rect(r: Dictionary) -> Rect2:
	return Rect2(float(r["x0"]), float(r["z0"]), float(r["x1"]) - float(r["x0"]), float(r["z1"]) - float(r["z0"]))

# What stands on the yard and hides slabs: every building part and the dock (not the weighbridge, it lies in the track).
static func covers(items: Array, yard: Rect2) -> Array:
	var out := []
	for it in items:
		if it["kind"] == "scale":
			continue
		for r in it.get("parts", [it["rect"]]):
			if _rect(r).intersects(yard):
				out.append(_rect(r))
	return out

# Every slab: {full: Rect2 (the uncut 6 x 3 m place), rect: Rect2 (after the cut), poly: PackedVector2Array (x, z), h, tx, tz (top plane:
# height at the centre and slopes), seed, corner (-1 = no broken corner), cut: Vector2, rebar: Array}.
static func layout(cfg: Dictionary, areas: Dictionary, items: Array) -> Array:
	var yard := yard_rect(areas)
	var hide := covers(items, yard)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(cfg["seed"])
	var l := float(cfg["length"])
	var w := float(cfg["width"])
	var inner := yard.grow(-float(cfg["fenceGap"]))
	var strip: Array = cfg["trackStrip"]
	var gate: Dictionary = cfg["gate"]
	var rows := [[float(strip[0]) - w, inner.position.y, float(strip[0])]]  # [z of the full slab, cut from, cut to]
	var z := float(strip[1])
	while z < inner.end.y - 0.3:
		rows.append([z, z, minf(z + w, inner.end.y)])
		z += w
	var out := []
	for i in rows.size():
		var row: Array = rows[i]
		var at_gate: bool = float(row[1]) < float(gate["z"][1]) and float(row[2]) > float(gate["z"][0])
		var from := yard.position.x if at_gate else inner.position.x
		var x := yard.position.x - (float(cfg["bond"]) if i % 2 == 1 else 0.0)
		while x < inner.end.x - 0.3:
			var full := Rect2(x, row[0], l, w)
			var r := Rect2(maxf(x, from), row[1], minf(x + l, inner.end.x) - maxf(x, from), float(row[2]) - float(row[1]))
			x += l
			var s := _slab(cfg, rng, full, r, at_gate and r.position.x < float(gate["x"]))  # drawn before the check: moving a building must not reshuffle the yard
			if r.size.x > 0.3 and not _hidden(r, hide, float(cfg["minShow"])):
				out.append(s)
	return out

static func _hidden(r: Rect2, hide: Array, show: float) -> bool:
	for h in hide:
		if (h as Rect2).grow(show).encloses(r):
			return true
	return false

static func _slab(cfg: Dictionary, rng: RandomNumberGenerator, full: Rect2, r: Rect2, at_gate: bool) -> Dictionary:
	var jh: Array = cfg["jointHalf"]
	var tilt := float(cfg["tilt"]) * (float(cfg["gate"]["tiltShare"]) if at_gate else 1.0)
	var share := rng.randf_range(-1.0, 1.0)  # how the tilt splits between the two axes; |x part| + |z part| <= tilt
	var amount := tilt * rng.randf_range(0.35, 1.0)
	var out := {"full": full, "rect": r, "seed": rng.randf(), "corner": -1, "cut": Vector2.ONE, "rebar": [],
		"h": float(cfg["gate"]["top"]) if at_gate else float(cfg["top"]) + rng.randf_range(-1.0, 1.0) * float(cfg["wobble"]),
		"tx": amount * share / r.size.x, "tz": amount * (1.0 - absf(share)) * (1.0 if rng.randf() < 0.5 else -1.0) / r.size.y}
	var c: Array[Vector2] = []
	for k in 4:  # each corner sits in its own spot of the joint, so no joint is a ruled line
		var sx := 1.0 if k in [1, 2] else -1.0
		var sz := 1.0 if k >= 2 else -1.0
		var jx := 0.0 if at_gate and sx < 0.0 else rng.randf_range(jh[0], jh[1])  # butts against the ring road
		c.append(Vector2((r.end.x if sx > 0.0 else r.position.x) - sx * jx, (r.end.y if sz > 0.0 else r.position.y) - sz * rng.randf_range(jh[0], jh[1])))
	var br: Dictionary = cfg["break"]
	var broken := rng.randi_range(0, 3)
	var cut := Vector2(rng.randf_range(br["x"][0], br["x"][1]), rng.randf_range(br["z"][0], br["z"][1]))
	if rng.randf() < float(br["share"]) and r.size.x > 2.0 and r.size.y > 1.5 and not at_gate:
		out["corner"] = broken
		out["cut"] = cut
	var chip: Dictionary = cfg["chip"]
	var bite: Dictionary = cfg["bite"]
	var bite_side := rng.randi_range(0, 3) if rng.randf() < float(bite["share"]) else -1
	var poly := PackedVector2Array()
	for k in 4:
		var to_prev := (c[(k + 3) % 4] - c[k]).normalized()
		var to_next := (c[(k + 1) % 4] - c[k]).normalized()
		if k == out["corner"]:
			var a := c[k] + to_prev * (cut.x if absf(to_prev.x) > 0.5 else cut.y)
			var b := c[k] + to_next * (cut.x if absf(to_next.x) > 0.5 else cut.y)
			var inward := (to_prev + to_next).normalized()
			poly.append(a)
			for t in [0.3, 0.68]:
				poly.append(a.lerp(b, t + rng.randf_range(-0.08, 0.08)) + inward * rng.randf_range(-0.6, 1.0) * float(br["rag"]))
			poly.append(b)
			out["rebar"] = _rebar(cfg["rebar"], rng, a, b, inward, r)
		elif rng.randf() < float(chip["share"]):
			poly.append(c[k] + to_prev * rng.randf_range(chip["min"], chip["max"]))
			poly.append(c[k] + to_next * rng.randf_range(chip["min"], chip["max"]))
		else:
			poly.append(c[k])
		if k == bite_side:  # a bite out of the edge that starts at this corner, near its middle (clear of any broken corner)
			var side := c[(k + 1) % 4] - c[k]
			var along := side.normalized()
			var into := Vector2(-along.y, along.x)  # the ring runs x+ then z+: this points into the slab
			var at := c[k] + side * rng.randf_range(0.42, 0.55)
			var bl := minf(rng.randf_range(bite["len"][0], bite["len"][1]), side.length() * 0.2) * 0.5
			var deep := rng.randf_range(bite["deep"][0], bite["deep"][1])
			poly.append(at - along * bl)
			poly.append(at - along * bl * 0.4 + into * deep)
			poly.append(at + along * bl * 0.5 + into * deep * 0.7)
			poly.append(at + along * bl)
	out["poly"] = poly
	return out

# Bent bars sticking out of a broken corner: [[from, middle, to], ...] in plan coordinates. They start inside the slab.
static func _rebar(rb: Dictionary, rng: RandomNumberGenerator, a: Vector2, b: Vector2, inward: Vector2, r: Rect2) -> Array:
	var out := []
	var n := rng.randi_range(rb["bars"][0], rb["bars"][1])
	var draw := rng.randf() < float(rb["share"])
	for i in n:
		var p := a.lerp(b, (float(i) + rng.randf_range(0.35, 0.65)) / float(n))
		var dir := Vector2(-signf(inward.x), 0.0) if i % 2 == 0 else Vector2(0.0, -signf(inward.y))  # the mesh runs along the slab's sides
		var side := Vector2(-dir.y, dir.x) * rng.randf_range(-1.0, 1.0) * float(rb["bend"])
		var len := rng.randf_range(rb["out"][0], rb["out"][1])
		if draw:
			var bar := [p - dir * 0.12, p + dir * len * 0.55, p + dir * len + side]
			out.append(bar.map(func(q: Vector2): return q.clamp(r.position + Vector2(0.02, 0.02), r.end - Vector2(0.02, 0.02))))  # never past the slab's own place
	return out

# Height of a slab's top at a plan point.
static func top_at(s: Dictionary, p: Vector2) -> float:
	var c: Vector2 = (s["rect"] as Rect2).get_center()
	return float(s["h"]) + float(s["tx"]) * (p.x - c.x) + float(s["tz"]) * (p.y - c.y)

# Adds the paving to `zone` as one ready mesh. Returns {slabs, tris}.
static func build(zone: Depot6Zone, areas: Dictionary, items: Array) -> Dictionary:
	var cfg := GameData.load_data("depot6/yard_slabs")
	var slabs := layout(cfg, areas, items)
	var yard := yard_rect(areas)
	var origin := Vector3(yard.get_center().x, 0.0, yard.get_center().y)
	var g := Geo.new(origin)
	var foot := float(cfg["foot"])
	for s in slabs:
		_emit(g, s, foot, cfg["rebar"])
	var mesh := g.mesh()
	mesh.surface_set_material(0, material(cfg))
	zone.custom_meshes.append({"mesh": mesh, "pos": origin, "radius": yard.size.length() * 0.5, "tris": g.v.size() / 3, "name": "YardSlabs"})
	return {"slabs": slabs, "tris": g.v.size() / 3}

static func _emit(g: Geo, s: Dictionary, foot: float, rb: Dictionary) -> void:
	var full: Rect2 = s["full"]
	var r: Rect2 = s["rect"]
	g.uv_org = full.position
	g.bounds = [r.position.x - full.position.x, r.position.y - full.position.y, r.end.x - full.position.x, r.end.y - full.position.y]
	g.info = [s["seed"], float(s["corner"]), (s["cut"] as Vector2).x, (s["cut"] as Vector2).y]
	g.kind = 0.0
	var poly: PackedVector2Array = s["poly"]
	var top: Array[Vector3] = []
	for p in poly:
		top.append(Vector3(p.x, top_at(s, p), p.y))
	var n := Vector3(-float(s["tx"]), 1.0, -float(s["tz"])).normalized()
	var idx := Geometry2D.triangulate_polygon(poly)
	if idx.is_empty():
		push_error("depot6 yard slabs: a slab at %s has a crossed outline" % r)
	for i in range(0, idx.size(), 3):
		g.tri(top[idx[i]], top[idx[i + 1]], top[idx[i + 2]], n)
	for i in poly.size():
		var a := top[i]
		var b := top[(i + 1) % poly.size()]
		var out_n := Vector3(b.z - a.z, 0.0, a.x - b.x).normalized()  # outward for the ring x+ then z+
		g.quad(a, b, Vector3(b.x, foot, b.z), Vector3(a.x, foot, a.z), out_n)
	g.kind = 1.0
	var t := float(rb["t"]) * 0.5
	for bar in s["rebar"]:
		var y := top_at(s, bar[0]) - float(rb["under"])
		for i in 2:
			var p: Vector2 = bar[i]
			var q: Vector2 = bar[i + 1]
			var d := (q - p).normalized()
			var side := Vector3(-d.y, 0.0, d.x)
			var a := Vector3(p.x, y - 0.004 * i, p.y)
			var b := Vector3(q.x, y - 0.004 * (i + 1), q.y)
			var up := Vector3.UP * t
			g.quad(a + side * t - up, b + side * t - up, b + up, a + up, (side + Vector3.UP * 0.5).normalized())  # a little roof of two faces: the bottom is never seen
			g.quad(a - side * t - up, b - side * t - up, b + up, a + up, (-side + Vector3.UP * 0.5).normalized())

static func material(cfg: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/yard_slabs.gdshader") as Shader
	var pal: Dictionary = (Palette.new().get_script() as GDScript).get_script_constant_map()
	for k in COLORS:
		m.set_shader_parameter(k, pal[COLORS[k]])
	m.set_shader_parameter("photo", load("res://textures/photo/panel_cc0.png"))
	var sh: Dictionary = cfg["shader"]
	for k in sh:
		if String(k).begins_with("_"):
			continue
		var val: Variant = sh[k]
		if val is Array:
			val = Vector4(val[0], val[1], val[2], val[3]) if (val as Array).size() == 4 else Vector3(val[0], val[1], val[2])
		m.set_shader_parameter(k, val)
	var oil := PackedVector3Array()
	for o in cfg["oil"]:
		oil.append(Vector3(o[0], o[1], o[2]))
	m.set_shader_parameter("oil_count", mini(oil.size(), MAX_OIL))
	oil.resize(MAX_OIL)
	m.set_shader_parameter("oil", oil)
	return m

# Vertex buffers of the one mesh. UV = metres from the corner of the UNCUT slab, UV2.x = part (0 slab, 1 rebar),
# CUSTOM0 = seed, broken corner (-1 none), its cut in x and z, CUSTOM1 = the cut slab's bounds in UV metres.
class Geo:
	var org: Vector3
	var uv_org := Vector2.ZERO
	var bounds: Array = [0.0, 0.0, 0.0, 0.0]
	var info: Array = [0.0, -1.0, 1.0, 1.0]
	var kind := 0.0
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var c0 := PackedFloat32Array()
	var c1 := PackedFloat32Array()

	func _init(o: Vector3) -> void:
		org = o

	func tri(p: Vector3, q: Vector3, r: Vector3, nn: Vector3) -> void:
		var pts := [p, r, q] if (q - p).cross(r - p).dot(nn) > 0.0 else [p, q, r]  # Godot: front face = clockwise
		for a: Vector3 in pts:
			v.append(a - org)
			n.append(nn)
			uv.append(Vector2(a.x, a.z) - uv_org)
			uv2.append(Vector2(kind, 0.0))
			for i in 4:
				c0.append(info[i])
				c1.append(bounds[i])

	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, nn: Vector3) -> void:
		tri(a, b, c, nn)
		tri(a, c, d, nn)

	func mesh() -> ArrayMesh:
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_TEX_UV] = uv
		arr[Mesh.ARRAY_TEX_UV2] = uv2
		arr[Mesh.ARRAY_CUSTOM0] = c0
		arr[Mesh.ARRAY_CUSTOM1] = c1
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT))
		return m
