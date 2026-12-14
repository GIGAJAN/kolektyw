# Depot 6: collects flat-shaded boxes, prisms and extrusions and turns them into FEW meshes:
# one ArrayMesh per (palette colour x spatial chunk), so a whole zone costs a handful of draw calls (DEPOT6_BUILD.md 3.4).
# Raw arrays instead of SurfaceTool: a map has thousands of boxes and the build must stay under 1.5 s.
class_name Depot6Merge
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const WALL_MATERIALS := ["js:js_brick_red", "js:js_brick_dark", "js:js_silicate"]  # use shaders/wall_wear.gdshader

static var _materials := {}  # palette constant name -> shared StandardMaterial3D (one per colour for the whole map)
static var _palette := {}
static var _map := {}  # DEPOT6 block of data/wear_materials.json

var cell := 40.0  # chunk size in metres; 0 = one chunk per colour (small groups, huge ground plane)
var remap := {}  # palette name -> "ps1:<name>", set while hall props are built (interiors.json "ps1")
var prop_pt := Vector2(INF, INF)  # while set, wear variants are picked once per prop from this point (#466)
var _b := {}  # "COLOUR|cx|cz" -> { mat, v, n, lo, hi }
var wall_data := Vector2(INF, 0.5)  # (top y of the whole wall, building seed 0..1) while a brick wall is emitted (#501); INF = use the piece top
var _piece_top := 0.0  # top y of the shape being emitted, the wall_data fallback

# Flat colour like godot/materials/*.tres (roughness .95, specular .2), looked up by palette constant name.
static func material(colour: String) -> Material:
	if _materials.has(colour):
		return _materials[colour]
	if colour.begins_with("layer:"):  # wear-layer shader material (#481): calm base + dirt by position, one shared material per name
		var lname := colour.trim_prefix("layer:")
		var lm := load("res://materials/layers/%s.tres" % lname) as Material
		if lm == null:
			push_error("Depot6Merge: no layer material '%s'" % colour)
			return material("CONCRETE")
		_materials[colour] = lm
		return lm
	if colour.begins_with("flat:"):  # plain painted colour, no tiled texture (VL10, #494): same look as the other flat materials
		if _palette.is_empty():
			_palette = (Palette.new().get_script() as GDScript).get_script_constant_map()
		var fname := colour.trim_prefix("flat:")
		if not _palette.has(fname):
			push_error("Depot6Merge: no colour '%s' in palette.gd" % colour)
			fname = "CONCRETE"
		var fm := StandardMaterial3D.new()
		fm.albedo_color = _palette[fname]
		fm.roughness = 0.9
		fm.metallic_specular = 0.2
		_materials[colour] = fm
		return fm
	if colour.begins_with("js:"):  # JS-depot style painted brick (#483): shared world-triplanar material, baked by tools/bake_js_bricks.gd
		var jm := load("res://materials/js/%s.tres" % colour.trim_prefix("js:")) as Material
		if jm == null:
			push_error("Depot6Merge: no JS brick material '%s'" % colour)
			return material("CONCRETE")
		_materials[colour] = jm
		return jm
	if colour.begins_with("ps1:"):  # PS1 texture pack (#472): shared world-triplanar material, no UVs needed
		var p := load("res://materials/ps1/%s.tres" % colour.trim_prefix("ps1:")) as Material
		if p == null:
			push_error("Depot6Merge: no PS1 material '%s'" % colour)
			return material("CONCRETE")
		var k := _tile_scale(colour.trim_prefix("ps1:"))
		if k != 1.0 and p is StandardMaterial3D:  # bigger bricks: a copy with a bigger tile (data: wear_materials.json DEPOT6 "scale")
			p = p.duplicate()
			(p as StandardMaterial3D).uv1_scale /= k
		var tint := _tile_scale(colour.trim_prefix("ps1:"), "tint")
		if tint != 1.0 and p is StandardMaterial3D:  # darker rustic red brick (data: DEPOT6 "tint" = albedo multiplier)
			if p == load("res://materials/ps1/%s.tres" % colour.trim_prefix("ps1:")):
				p = p.duplicate()
			(p as StandardMaterial3D).albedo_color = Color(tint, tint, tint)
		_materials[colour] = p
		return p
	if _palette.is_empty():
		_palette = (Palette.new().get_script() as GDScript).get_script_constant_map()
	var glow := colour.ends_with("@glow")  # fake lamp glow (#466): unshaded and dimmed, never a real light
	var base := colour.trim_suffix("@glow")
	if not _palette.has(base):
		push_error("Depot6Merge: no colour '%s' in palette.gd" % colour)
		base = "CONCRETE"
	var m: StandardMaterial3D = null if glow else _wear(base)  # lamp glow stays a flat unshaded colour, no wear texture
	if m == null:
		m = StandardMaterial3D.new()
		m.albedo_color = (_palette[base] as Color).darkened(0.35) if glow else _palette[base]
		if glow:
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.roughness = 0.95
		m.metallic_specular = 0.2
	_materials[colour] = m
	return m

# Tile size factor of a PS1 material from data (the _light/_heavy variants share their base's factor).
static func _tile_scale(ps1_name: String, what := "scale") -> float:
	var table: Dictionary = _d6().get(what, {})
	for suffix in ["_light", "_heavy", ""]:
		if ps1_name.ends_with(suffix) and table.has(ps1_name.trim_suffix(suffix)):
			return float(table[ps1_name.trim_suffix(suffix)])
	return 1.0

static func _d6() -> Dictionary:
	if _map.is_empty():
		_map = GameData.load_data("wear_materials").get("DEPOT6", {})
	return _map

# Mapped colours borrow the shared wear material (#445): world triplanar, so merged meshes need no UVs.
# albedo = palette colour x the material's stored lift, so colour x texture averages back to the palette colour.
static func _wear(colour: String) -> StandardMaterial3D:
	if _map.is_empty():
		_map = GameData.load_data("wear_materials").get("DEPOT6", {})
	if not _map.has(colour):
		return null
	var src := load("res://materials/%s.tres" % _map[colour]) as StandardMaterial3D
	if src == null or src.albedo_texture == null:
		return null
	var m := src.duplicate() as StandardMaterial3D
	var lift: Vector3 = src.get_meta("lift", Vector3.ONE)
	var lin := (_palette[colour] as Color).srgb_to_linear()
	m.albedo_color = Color(lin.r * lift.x, lin.g * lift.y, lin.b * lift.z).linear_to_srgb()
	return m

func _bucket(colour: String, cx: float, cz: float) -> Dictionary:
	var rm: Variant = remap.get(colour, colour.trim_suffix("@duct"))
	var vl: Variant = _d6().get("variants", {}).get(colour) if not remap.has(colour) else null
	if vl is Array:  # brick walls: a stable pick per 2 m spot of the piece centre, see wear_materials.json
		var a2 := floori(cx / 2.0)
		var c2 := floori(cz / 2.0)
		var h2 := float(absi(((a2 * 73856093) ^ (c2 * 19349663)) * 1274126177 >> 7) % 1000) / 1000.0
		rm = (vl as Array)[mini(floori(h2 * (vl as Array).size()), (vl as Array).size() - 1)]
	if rm is Array:  # [light, base, heavy]: stable pick per 2 m spot, heavier toward the gates (east end, #466)
		var vx := cx if prop_pt.x == INF else prop_pt.x  # a multi-box prop keeps one variant for all its boxes
		var vz := cz if prop_pt.x == INF else prop_pt.y
		var a := floori(vx / 2.0)
		var c := floori(vz / 2.0)
		var h := float(absi(((a * 73856093) ^ (c * 19349663)) * 1274126177 >> 7) % 1000) / 1000.0
		var i := 0 if h < 0.25 else (1 if h < 0.75 else 2)
		if vx > -42.0 and vx < -30.0:
			i = mini(i + 1, (rm as Array).size() - 1)
		rm = (rm as Array)[mini(i, (rm as Array).size() - 1)]
	colour = String(rm)
	var key := colour
	if cell > 0.0:
		key = "%s|%d|%d" % [colour, floori(cx / cell), floori(cz / cell)]
	var b: Dictionary = _b.get(key, {})
	if b.is_empty():
		b = { "colour": colour, "v": PackedVector3Array(), "n": PackedVector3Array(), "lo": Vector3(1e9, 1e9, 1e9), "hi": Vector3(-1e9, -1e9, -1e9) }
		if colour in WALL_MATERIALS:  # wall shader reads UV2 = (wall top, building seed), see shaders/wall_wear.gdshader
			b["uv2"] = PackedVector2Array()
		_b[key] = b
	return b

# One triangle; the winding is fixed here so every caller only has to give the OUTWARD normal (Godot: front face = clockwise).
func _tri(b: Dictionary, p: Vector3, q: Vector3, r: Vector3, n: Vector3) -> void:
	if (q - p).cross(r - p).dot(n) > 0.0:
		var t := q
		q = r
		r = t
	var v: PackedVector3Array = b["v"]
	var nn: PackedVector3Array = b["n"]
	v.append(p)
	v.append(q)
	v.append(r)
	nn.append(n)
	nn.append(n)
	nn.append(n)
	if b.has("uv2"):
		var d := wall_data if wall_data.x != INF else Vector2(_piece_top, 0.5)
		var u2: PackedVector2Array = b["uv2"]
		u2.append(d)
		u2.append(d)
		u2.append(d)

# One flat-shaded triangle with its own outward normal (fence pyramids). Winding is fixed by _tri.
func tri(p: Vector3, q: Vector3, r: Vector3, n: Vector3, colour: String) -> void:
	var b := _bucket(colour, (p.x + q.x + r.x) / 3.0, (p.z + q.z + r.z) / 3.0)
	_piece_top = maxf(p.y, maxf(q.y, r.y))
	_grow(b, Vector3(minf(p.x, minf(q.x, r.x)), minf(p.y, minf(q.y, r.y)), minf(p.z, minf(q.z, r.z))), Vector3(maxf(p.x, maxf(q.x, r.x)), maxf(p.y, maxf(q.y, r.y)), maxf(p.z, maxf(q.z, r.z))))
	_tri(b, p, q, r, n)

func _grow(b: Dictionary, lo: Vector3, hi: Vector3) -> void:
	var l: Vector3 = b["lo"]
	var h: Vector3 = b["hi"]
	b["lo"] = Vector3(minf(l.x, lo.x), minf(l.y, lo.y), minf(l.z, lo.z))
	b["hi"] = Vector3(maxf(h.x, hi.x), maxf(h.y, hi.y), maxf(h.z, hi.z))

# Axis-aligned box. The bottom face is skipped when the box stands on the ground (nobody sees it).
func box(x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, colour: String) -> void:
	prism(PackedVector2Array([Vector2(x0, z0), Vector2(x1, z0), Vector2(x1, z1), Vector2(x0, z1)]), y0, y1, colour)

# Vertical prism over a CONVEX footprint (x, z points in order, either winding): boxes, strips, round tanks.
func prism(pts: PackedVector2Array, y0: float, y1: float, colour: String) -> void:
	var n := pts.size()
	var lo := Vector2(1e9, 1e9)
	var hi := Vector2(-1e9, -1e9)
	var c := Vector2.ZERO
	for p in pts:
		lo = Vector2(minf(lo.x, p.x), minf(lo.y, p.y))
		hi = Vector2(maxf(hi.x, p.x), maxf(hi.y, p.y))
		c += p
	c /= n
	var b := _bucket(colour, (lo.x + hi.x) * 0.5, (lo.y + hi.y) * 0.5)
	_piece_top = y1
	_grow(b, Vector3(lo.x, y0, lo.y), Vector3(hi.x, y1, hi.y))
	for i in n:
		var p := pts[i]
		var q := pts[(i + 1) % n]
		var e := q - p
		if e.length_squared() < 1e-10:
			continue
		var nrm2 := Vector2(e.y, -e.x).normalized()
		if nrm2.dot((p + q) * 0.5 - c) < 0.0:
			nrm2 = -nrm2
		var nrm := Vector3(nrm2.x, 0, nrm2.y)
		var a0 := Vector3(p.x, y0, p.y)
		var a1 := Vector3(q.x, y0, q.y)
		var a2 := Vector3(q.x, y1, q.y)
		var a3 := Vector3(p.x, y1, p.y)
		_tri(b, a0, a1, a2, nrm)
		_tri(b, a0, a2, a3, nrm)
	for i in range(1, n - 1):
		_tri(b, Vector3(pts[0].x, y1, pts[0].y), Vector3(pts[i].x, y1, pts[i].y), Vector3(pts[i + 1].x, y1, pts[i + 1].y), Vector3.UP)
		if y0 > 0.001:
			_tri(b, Vector3(pts[0].x, y0, pts[0].y), Vector3(pts[i].x, y0, pts[i].y), Vector3(pts[i + 1].x, y0, pts[i + 1].y), Vector3.DOWN)

# A polygon profile pushed along an axis: gable ends and the sawtooth roof (concave is fine).
# axis "x": profile points are (z, y), pushed from x = a0 to a1.  axis "z": profile points are (x, y), pushed from z = a0 to a1.
func extrude(profile: PackedVector2Array, axis: String, a0: float, a1: float, colour: String) -> void:
	var pts := profile
	var area := 0.0
	for i in pts.size():
		var p := pts[i]
		var q := pts[(i + 1) % pts.size()]
		area += p.x * q.y - q.x * p.y
	if area < 0.0:  # counter-clockwise in (u, y), so Vector2(dy, -du) points outward
		var rev := PackedVector2Array()
		for i in range(pts.size() - 1, -1, -1):
			rev.append(pts[i])
		pts = rev
	var lo := Vector2(1e9, 1e9)
	var hi := Vector2(-1e9, -1e9)
	for p in pts:
		lo = Vector2(minf(lo.x, p.x), minf(lo.y, p.y))
		hi = Vector2(maxf(hi.x, p.x), maxf(hi.y, p.y))
	var along_x := axis == "x"
	var cu := (lo.x + hi.x) * 0.5
	var ca := (a0 + a1) * 0.5
	var b := _bucket(colour, ca if along_x else cu, cu if along_x else ca)
	_piece_top = hi.y
	if along_x:
		_grow(b, Vector3(a0, lo.y, lo.x), Vector3(a1, hi.y, hi.x))
	else:
		_grow(b, Vector3(lo.x, lo.y, a0), Vector3(hi.x, hi.y, a1))
	for i in pts.size():
		var p := pts[i]
		var q := pts[(i + 1) % pts.size()]
		var e := q - p
		if e.length_squared() < 1e-10:
			continue
		var nrm2 := Vector2(e.y, -e.x).normalized()
		var nrm := Vector3(0, nrm2.y, nrm2.x) if along_x else Vector3(nrm2.x, nrm2.y, 0)
		var a := _at(p, a0, along_x)
		var bb := _at(q, a0, along_x)
		var c := _at(q, a1, along_x)
		var d := _at(p, a1, along_x)
		_tri(b, a, bb, c, nrm)
		_tri(b, a, c, d, nrm)
	var tris := Geometry2D.triangulate_polygon(pts)
	var cap0 := Vector3(-1, 0, 0) if along_x else Vector3(0, 0, -1)
	for k in range(0, tris.size(), 3):
		var p0 := pts[tris[k]]
		var p1 := pts[tris[k + 1]]
		var p2 := pts[tris[k + 2]]
		_tri(b, _at(p0, a0, along_x), _at(p1, a0, along_x), _at(p2, a0, along_x), cap0)
		_tri(b, _at(p0, a1, along_x), _at(p1, a1, along_x), _at(p2, a1, along_x), -cap0)

func _at(p: Vector2, a: float, along_x: bool) -> Vector3:
	return Vector3(a, p.y, p.x) if along_x else Vector3(p.x, p.y, a)

# One MeshInstance3D per (colour x chunk), parented to `parent`. Each mesh is centred on its own AABB, so Godot's
# distance test (it measures to the mesh centre) is exact: hidden when the nearest point is farther than range_end.
# range_end = 0 keeps the meshes always visible. Returns the instances.
func build(parent: Node3D, range_end: float, margin: float, cast_shadow: bool) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for key in _b:
		var b: Dictionary = _b[key]
		var v: PackedVector3Array = b["v"]
		if v.is_empty():
			continue
		var lo: Vector3 = b["lo"]
		var hi: Vector3 = b["hi"]
		var centre := (lo + hi) * 0.5
		for i in v.size():
			v[i] -= centre
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = v
		arrays[Mesh.ARRAY_NORMAL] = b["n"]
		if b.has("uv2"):
			arrays[Mesh.ARRAY_TEX_UV2] = b["uv2"]
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(0, material(b["colour"]))
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.position = centre
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if range_end > 0.0:
			mi.visibility_range_end = range_end + (hi - lo).length() * 0.5
			mi.visibility_range_end_margin = margin
		mi.set_meta("tris", v.size() / 3)
		parent.add_child(mi)
		out.append(mi)
	return out
