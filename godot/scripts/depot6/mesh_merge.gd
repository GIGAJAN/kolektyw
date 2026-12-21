# Depot 6: collects flat-shaded boxes, prisms and extrusions and turns them into FEW meshes:
# one ArrayMesh per (palette colour x spatial chunk), so a whole zone costs a handful of draw calls (DEPOT6_BUILD.md 3.4).
# Raw arrays instead of SurfaceTool: a map has thousands of boxes and the build must stay under 1.5 s.
class_name Depot6Merge
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const WALL_MATERIALS := ["js:js_brick_red", "js:js_brick_dark", "js:js_silicate", "js:js_plaster_wall", "js:js_concrete_wall", "js:js_concrete_dark_wall"]  # use shaders/wall_wear.gdshader

static var _materials := {}  # palette constant name -> shared StandardMaterial3D (one per colour for the whole map)
static var _palette := {}
static var _map := {}  # DEPOT6 block of data/wear_materials.json

# Brick colours whose wall shader (bricks drawn on the face) turns into a tile scrap on a narrow box (#599): door jambs, lintels, trims.
const THIN_FLAT := ["BRICK_RED", "BRICK_DARK", "BRICK_SOOT", "BRICK_LIGHT", "SILICATE", "SILICATE_DARK", "SILICATE_LIGHT"]
const THIN := 0.15  # a box thinner than this on any axis gets the plain palette colour instead of a brick texture

var cell := 40.0  # chunk size in metres; 0 = one chunk per colour (small groups, huge ground plane)
var remap := {}  # palette name -> "ps1:<name>", set while hall props are built (interiors.json "ps1")
var prop_pt := Vector2(INF, INF)  # while set, wear variants are picked once per prop from this point (#466)
var _b := {}  # "COLOUR|cx|cz" -> { mat, v, n, lo, hi }
var roof_rect := Vector4()  # (x0, z0, x1, z1) and (eave y, ridge y) of the roof being emitted, read by shaders/roof_wear.gdshader (#553)
var roof_y := Vector2()  # shed shader (#555) reuses both: object rect and (top y, door side)
var wall_data := Vector2(INF, 0.5)  # (top y of the whole wall, building seed 0..1) while a brick wall is emitted (#501); INF = use the piece top
var wall_windows := Vector4()  # wall buckets only, CUSTOM1: (sill y, lintel y, window pitch m, first window centre along the wall, world m); 0 = no windows (#616)
var _piece_top := 0.0  # top y of the shape being emitted, the wall_data fallback
# Whole-object frame (#616): every vertex carries the world AABB of the OBJECT it belongs to plus a seed, so a procedural shader
# can lay dirt, soot, rust and cracks out by the object's shape and the pattern never restarts at a mesh join.
#   CUSTOM2 = (lo.x, lo.y, lo.z, seed 0..1), CUSTOM3 = (hi.x, hi.y, hi.z, tag)  (world metres; tag = free per-family number)
# A builder brackets one object with begin_object() / end_object(); without one, the frame is the AABB of the shape itself.
var _obj: Array = []  # stack of [lo, hi, seed, tag, registry id]
# Object registry shared by every zone of one depot build (#616 seams): pieces of ONE real surface are often bracketed as separate
# objects (a facade line running across several hall buildings, a hall floor split per hall, roof pieces). unify() joins objects
# that are flat in the same plane slab and touch edge to edge, so the shaders lay their pattern out across the join.
static var _reg_lo := PackedVector3Array()
static var _reg_hi := PackedVector3Array()
static var _reg_seed := PackedFloat32Array()
static var _reg_grew := {}  # roots whose box unify() widened
static var _reg_root: Array[int] = []  # after unify(): the id whose frame every member uses
static var _reg_key := {}
static var _unified := false
var _piece_lo := Vector3.ZERO
var _piece_hi := Vector3.ZERO
var _piece_id := -1
var _fc_id := -2  # cache of the last object's per-triangle frame data (see _tri)
var _fc_tag := 0.0
var _fc0 := PackedFloat32Array()
var _fc1 := PackedFloat32Array()  # registry id of the current loose piece, registered once on its first triangle (not per triangle: build time)

# Start an object: every shape emitted until end_object() shares this frame (nesting allowed, the innermost wins).
func begin_object(lo: Vector3, hi: Vector3, seed := -1.0, tag := 0.0) -> void:
	if seed < 0.0:
		seed = frame_seed((lo + hi) * 0.5)
	_obj.append([lo, hi, seed, tag, _register(lo, hi, seed)])

# Roof / shed families only (buckets with CUSTOM0 rect data): the frame set by the last aim(), used when no begin_object is active.
# aim() has no matching end, so it must not leak onto walls, props or ground that come after a roof.
var _aimed: Array = []

func aim_object(lo: Vector3, hi: Vector3, tag := 0.0) -> void:
	var sd := frame_seed((lo + hi) * 0.5)
	_aimed = [lo, hi, sd, tag, _register(lo, hi, sd)]

static func _register(lo: Vector3, hi: Vector3, seed: float) -> int:
	var k := "%.2f,%.2f,%.2f|%.2f,%.2f,%.2f|%.4f" % [lo.x, lo.y, lo.z, hi.x, hi.y, hi.z, seed]
	if _reg_key.has(k):
		return _reg_key[k]
	var id := _reg_lo.size()
	_reg_lo.append(lo)
	_reg_hi.append(hi)
	_reg_seed.append(seed)
	_reg_root.append(id)
	_reg_key[k] = id
	return id

# Start of a depot build: forget the objects of the previous one.
static func reset_registry() -> void:
	_reg_lo = PackedVector3Array()
	_reg_hi = PackedVector3Array()
	_reg_seed = PackedFloat32Array()
	_reg_grew = {}
	_reg_root = []
	_reg_key = {}
	_unified = false

static func _find(i: int) -> int:
	while _reg_root[i] != i:
		_reg_root[i] = _reg_root[_reg_root[i]]
		i = _reg_root[i]
	return i

# Join objects that are flat (<= UNIFY_THIN m) along one axis, share that axis' range (same plane slab, 5 cm) and touch or overlap
# along the other two with a real shared edge (> 0.1 m). Called once after every zone has emitted, before any build().
const UNIFY_THIN := 1.2
static func unify() -> void:
	var groups := {}
	for i in _reg_lo.size():
		var lo := _reg_lo[i]
		var hi := _reg_hi[i]
		for k in 3:
			if hi[k] - lo[k] <= UNIFY_THIN:
				var g := "%d|%d|%d" % [k, roundi(lo[k] * 20.0), roundi(hi[k] * 20.0)]
				if not groups.has(g):
					groups[g] = []
				(groups[g] as Array).append(i)
	for g in groups:
		var ids: Array = groups[g]
		var k := int(String(g).get_slice("|", 0))
		var a1 := (k + 1) % 3
		var a2 := (k + 2) % 3
		# sweep along a1: sorted by lo, a pair can only touch while the next lo is within the current hi (+5 cm); O(n log n) not O(n^2)
		ids.sort_custom(func(p: int, q: int) -> bool: return _reg_lo[p][a1] < _reg_lo[q][a1])
		for x in ids.size():
			var i: int = ids[x]
			var reach: float = _reg_hi[i][a1] + 0.05
			for y in range(x + 1, ids.size()):
				var j: int = ids[y]
				if _reg_lo[j][a1] > reach:
					break
				var g1 := maxf(_reg_lo[i][a1], _reg_lo[j][a1]) - minf(_reg_hi[i][a1], _reg_hi[j][a1])  # < 0: overlap
				var g2 := maxf(_reg_lo[i][a2], _reg_lo[j][a2]) - minf(_reg_hi[i][a2], _reg_hi[j][a2])
				if g1 <= 0.05 and g2 <= 0.05 and (g1 < -0.1 or g2 < -0.1):
					var ri := _find(i)
					var rj := _find(j)
					if ri != rj:
						_reg_root[maxi(ri, rj)] = mini(ri, rj)
	# each root takes the union box of its members; the seed stays the root's (the first object of the set)
	for i in _reg_lo.size():
		var r := _find(i)
		if r != i:
			_reg_grew[r] = true
			_reg_lo[r] = _reg_lo[r].min(_reg_lo[i])
			_reg_hi[r] = _reg_hi[r].max(_reg_hi[i])
	_unified = true
	var joined := 0
	for i in _reg_lo.size():
		if _find(i) != i:
			joined += 1
	print("DEPOT6 frames: %d objects, %d joined into another" % [_reg_lo.size(), joined])

func end_object() -> void:
	if not _obj.is_empty():
		_obj.pop_back()

# Stable 0..1 seed from a world point (rounded to 0.1 m), the fallback when an object has no seed of its own.
static func frame_seed(c: Vector3) -> float:
	var h := hash(Vector3i(roundi(c.x * 10.0), roundi(c.y * 10.0), roundi(c.z * 10.0)))
	return float(absi(h) % 10007) / 10007.0

# Flat colour like godot/materials/*.tres (roughness .95, specular .2), looked up by palette constant name.
static func material(colour: String) -> Material:
	if _materials.has(colour):
		return _materials[colour]
	if colour.begins_with("ground:"):  # flat ground outside the halls: ground_wear shader + ground map (#559)
		return Depot6GroundMap.material()
	if colour.begins_with("roof:"):  # tar paper / rusty sheet roofs: procedural roof_wear shader (#553)
		return Depot6Roofs.material(colour.trim_prefix("roof:"))
	if colour.begins_with("shed:"):  # sheet-metal garage walls, fence panels and posts: shed_wear shader (#555)
		return Depot6Sheds.material(colour.trim_prefix("shed:"))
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
	if colour.begins_with("roll:"):  # rolling stock (#562): the same look as its js: material, plus the rolling_wear shader
		var rm := _rolling_material(colour.trim_prefix("roll:"))
		_materials[colour] = rm
		return rm
	if colour.begins_with("obj:"):  # hall props (#499, #616): drawn whole-object by shaders/prop_wear.gdshader, no image
		var om := ObjSheets.material()
		_materials[colour] = om
		return om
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

# Rolling stock colour -> ShaderMaterial of shaders/rolling_wear.gdshader (#562, #616): painted entirely in the shader as one object, no
# texture and no tile. kind and strengths per palette name: data/wear_layers.json "rollingProc" (apply_rolling_entry).
static func _rolling_material(pname: String) -> Material:
	if _palette.is_empty():
		_palette = (Palette.new().get_script() as GDScript).get_script_constant_map()
	var m := (load("res://materials/rolling/rolling_triplanar.tres") as ShaderMaterial).duplicate() as ShaderMaterial
	if not _palette.has(pname):
		push_error("Depot6Merge: no colour '%s' in palette.gd" % pname)
		pname = "STEEL_DARK"
	m.set_shader_parameter("albedo_color", _palette[pname])
	var entry: Dictionary = GameData.load_data("wear_layers")["rollingProc"]["kinds"].get(pname, {"kind": 4})
	apply_rolling_entry(m, entry)
	return m

# Writes one "rollingProc" entry into a rolling_wear material: camelCase key -> snake_case uniform, strings are Palette names.
static func apply_rolling_entry(m: ShaderMaterial, entry: Dictionary) -> void:
	if _palette.is_empty():
		_palette = (Palette.new().get_script() as GDScript).get_script_constant_map()
	for key in entry:
		var v: Variant = entry[key]
		if v is String:
			v = _palette[v]
		m.set_shader_parameter(_snake(String(key)), v)

static func _snake(key: String) -> String:
	var out := ""
	for ch in key:
		out += ("_" + ch.to_lower()) if ch != ch.to_lower() else ch
	return out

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
		b = { "colour": colour, "v": PackedVector3Array(), "n": PackedVector3Array(), "lo": Vector3(1e9, 1e9, 1e9), "hi": Vector3(-1e9, -1e9, -1e9), "f0": PackedFloat32Array(), "f1": PackedFloat32Array() }
		if colour in WALL_MATERIALS:  # wall shader reads UV2 = (wall top, building seed), see shaders/wall_wear.gdshader
			b["uv2"] = PackedVector2Array()
			b["ww"] = PackedFloat32Array()
		if colour.begins_with("roof:") or colour.begins_with("shed:"):  # roof / shed shaders read the rect in CUSTOM0 and the slope heights in UV2
			b["rd"] = PackedFloat32Array()
			b["lv"] = PackedVector2Array()
		if colour.begins_with("obj:"):  # hall props (#499, #616): UV = place on the part face, CUSTOM0 = part index + face size
			b["uv"] = PackedVector2Array()
			b["pf"] = PackedFloat32Array()
		_b[key] = b
	return b

# One triangle; the winding is fixed here so every caller only has to give the OUTWARD normal (Godot: front face = clockwise).
# uvp/uvq/uvr: only for "obj:" buckets (#499); they follow their vertex when the winding swap happens. The face data
# (part index, width m, height m, wrap) comes from obj_face, set by prism_uv / extrude_uv before each face.
var obj_face := Vector4()
func _tri(b: Dictionary, p: Vector3, q: Vector3, r: Vector3, n: Vector3, uvp := Vector2.INF, uvq := Vector2.INF, uvr := Vector2.INF) -> void:
	if (q - p).cross(r - p).dot(n) > 0.0:
		var t := q
		q = r
		r = t
		var tu := uvq
		uvq = uvr
		uvr = tu
	if b.has("uv") != (uvp != Vector2.INF):
		push_error("Depot6Merge: bucket '%s' needs %s" % [b["colour"], "UV geometry only" if b.has("uv") else "no UVs"])
	if b.has("uv"):
		var uvs: PackedVector2Array = b["uv"]
		uvs.append(uvp)
		uvs.append(uvq)
		uvs.append(uvr)
		var pf: PackedFloat32Array = b["pf"]
		for _i in 3:
			pf.append_array([obj_face.x, obj_face.y, obj_face.z, obj_face.w])
	var v: PackedVector3Array = b["v"]
	var nn: PackedVector3Array = b["n"]
	v.append(p)
	v.append(q)
	v.append(r)
	nn.append(n)
	nn.append(n)
	nn.append(n)
	var f0: PackedFloat32Array = b["f0"]
	var f1: PackedFloat32Array = b["f1"]
	var flo := _piece_lo
	var fhi := _piece_hi
	var fseed := -1.0
	var ftag := 0.0
	var o: Array = []
	var oid := -1
	if not _obj.is_empty():
		o = _obj[_obj.size() - 1]
	elif b.has("rd") and not _aimed.is_empty():
		o = _aimed
	if not o.is_empty():
		flo = o[0]
		fhi = o[1]
		fseed = o[2]
		ftag = o[3]
		oid = o[4]
	if not b.has("oid"):
		b["oid"] = PackedInt32Array()
	var oids: PackedInt32Array = b["oid"]
	oids.append(oid)  # one per triangle
	b["oid"] = oids
	if oid < 0:  # a loose piece is an object of its own, so unify() can join it to its neighbours
		if _piece_id < 0:
			if fseed < 0.0:
				fseed = frame_seed((flo + fhi) * 0.5)
			_piece_id = _register(flo, fhi, fseed)
		oid = _piece_id
		oids[oids.size() - 1] = oid
	# the three vertices' frame data, built once per object and copied natively (per-triangle Array temporaries doubled the build time)
	if oid != _fc_id or ftag != _fc_tag:
		if oid >= 0:  # the registry's values: near-equal frames merged by key get one exact value (the seam test compares exactly)
			flo = _reg_lo[oid]
			fhi = _reg_hi[oid]
			fseed = _reg_seed[oid]
		elif fseed < 0.0:
			fseed = frame_seed((flo + fhi) * 0.5)
		var a0 := PackedFloat32Array([flo.x, flo.y, flo.z, fseed])
		var a1 := PackedFloat32Array([fhi.x, fhi.y, fhi.z, ftag])
		_fc0 = a0 + a0 + a0
		_fc1 = a1 + a1 + a1
		_fc_id = oid
		_fc_tag = ftag
	f0.append_array(_fc0)
	f1.append_array(_fc1)
	if b.has("rd"):
		var rd: PackedFloat32Array = b["rd"]
		var lv: PackedVector2Array = b["lv"]
		for _i in 3:
			rd.append(roof_rect.x)
			rd.append(roof_rect.y)
			rd.append(roof_rect.z)
			rd.append(roof_rect.w)
			lv.append(roof_y)
	if b.has("uv2"):
		var d := wall_data if wall_data.x != INF else Vector2(_piece_top, 0.5)
		var u2: PackedVector2Array = b["uv2"]
		u2.append(d)
		u2.append(d)
		u2.append(d)
	if b.has("ww"):
		var ww: PackedFloat32Array = b["ww"]
		for _i in 3:
			ww.append_array([wall_windows.x, wall_windows.y, wall_windows.z, wall_windows.w])

# One flat-shaded triangle with its own outward normal (fence pyramids). Winding is fixed by _tri.
func tri(p: Vector3, q: Vector3, r: Vector3, n: Vector3, colour: String) -> void:
	var b := _bucket(colour, (p.x + q.x + r.x) / 3.0, (p.z + q.z + r.z) / 3.0)
	_piece_top = maxf(p.y, maxf(q.y, r.y))
	_grow(b, Vector3(minf(p.x, minf(q.x, r.x)), minf(p.y, minf(q.y, r.y)), minf(p.z, minf(q.z, r.z))), Vector3(maxf(p.x, maxf(q.x, r.x)), maxf(p.y, maxf(q.y, r.y)), maxf(p.z, maxf(q.z, r.z))))
	_tri(b, p, q, r, n)

func _grow(b: Dictionary, lo: Vector3, hi: Vector3) -> void:
	var l0 := lo  # tilted strips can hand over unordered corners
	lo = Vector3(minf(lo.x, hi.x), minf(lo.y, hi.y), minf(lo.z, hi.z))
	hi = Vector3(maxf(l0.x, hi.x), maxf(l0.y, hi.y), maxf(l0.z, hi.z))
	_piece_lo = lo  # every shape calls _grow before its triangles: this is the fallback object frame
	_piece_hi = hi
	_piece_id = -1
	var l: Vector3 = b["lo"]
	var h: Vector3 = b["hi"]
	b["lo"] = Vector3(minf(l.x, lo.x), minf(l.y, lo.y), minf(l.z, lo.z))
	b["hi"] = Vector3(maxf(h.x, hi.x), maxf(h.y, hi.y), maxf(h.z, hi.z))

# Axis-aligned box. The bottom face is skipped when the box stands on the ground (nobody sees it).
func box(x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, colour: String) -> void:
	if colour in THIN_FLAT and minf(minf(x1 - x0, z1 - z0), y1 - y0) < THIN:
		colour = "flat:" + colour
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

# Place on a part face (#616: no atlas any more): the UV is t itself, 0..1 across the face; the part rides in CUSTOM0.
static func region_uv(_part: int, t: Vector2) -> Vector2:
	return t

# prism() for hall props (#499, #616). `colour` must be "obj:<name>". sides: one part index per footprint edge (or one for all);
# top: part index of the top (and bottom) face, planar along `along`. wrap: cylinders, u runs once round the drum.
# Face rules: v = 0 at the top edge, 1 at the floor; u grows toward the viewer's right (never mirrored).
func prism_uv(pts: PackedVector2Array, y0: float, y1: float, colour: String, sides: Array, top: int, along: Vector2, wrap := false) -> void:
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
	_grow(b, Vector3(lo.x, y0, lo.y), Vector3(hi.x, y1, hi.y))
	var perim := 0.0
	for i in n:
		perim += pts[i].distance_to(pts[(i + 1) % n])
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
		var tp := 0.0
		var tq := 1.0
		if wrap:
			tp = 1.0 - float(i) / n
			tq = 1.0 - float(i + 1) / n
		elif e.dot(Vector2(nrm2.y, -nrm2.x)) < 0.0:
			tp = 1.0
			tq = 0.0
		var rect: int = sides[0] if sides.size() == 1 else sides[i]
		obj_face = Vector4(rect, perim if wrap else e.length(), y1 - y0, 1.0 if wrap else 0.0)
		var a0 := Vector3(p.x, y0, p.y)
		var a1 := Vector3(q.x, y0, q.y)
		var a2 := Vector3(q.x, y1, q.y)
		var a3 := Vector3(p.x, y1, p.y)
		var u0 := region_uv(rect, Vector2(tp, 1.0))
		var u1 := region_uv(rect, Vector2(tq, 1.0))
		var u2 := region_uv(rect, Vector2(tq, 0.0))
		var u3 := region_uv(rect, Vector2(tp, 0.0))
		_tri(b, a0, a1, a2, nrm, u0, u1, u2)
		_tri(b, a0, a2, a3, nrm, u0, u2, u3)
	var ax := along.normalized()
	var cr := Vector2(-ax.y, ax.x)
	var amin := 1e9
	var amax := -1e9
	var cmin := 1e9
	var cmax := -1e9
	for p in pts:
		amin = minf(amin, p.dot(ax))
		amax = maxf(amax, p.dot(ax))
		cmin = minf(cmin, p.dot(cr))
		cmax = maxf(cmax, p.dot(cr))
	var tuv := PackedVector2Array()
	obj_face = Vector4(top, amax - amin, cmax - cmin, 0.0)
	for p in pts:
		tuv.append(region_uv(top, Vector2((p.dot(ax) - amin) / maxf(amax - amin, 1e-6), (p.dot(cr) - cmin) / maxf(cmax - cmin, 1e-6))))
	for i in range(1, n - 1):
		_tri(b, Vector3(pts[0].x, y1, pts[0].y), Vector3(pts[i].x, y1, pts[i].y), Vector3(pts[i + 1].x, y1, pts[i + 1].y), Vector3.UP, tuv[0], tuv[i], tuv[i + 1])
		if y0 > 0.001:
			_tri(b, Vector3(pts[0].x, y0, pts[0].y), Vector3(pts[i].x, y0, pts[i].y), Vector3(pts[i + 1].x, y0, pts[i + 1].y), Vector3.DOWN, tuv[0], tuv[i], tuv[i + 1])

# extrude() with atlas UVs for wheel discs (#499): the rim wraps like a cylinder (u from the ORIGINAL point order, even when
# extrude() reverses the list for winding), the two caps show `cap` planar on the profile plane.
func extrude_uv(profile: PackedVector2Array, axis: String, a0: float, a1: float, colour: String, tread: int, cap: int) -> void:
	var pts := profile
	var idx: Array[int] = []
	for i in pts.size():
		idx.append(i)
	var area := 0.0
	for i in pts.size():
		var p := pts[i]
		var q := pts[(i + 1) % pts.size()]
		area += p.x * q.y - q.x * p.y
	var flipped := area < 0.0
	if flipped:
		var rev := PackedVector2Array()
		for i in range(pts.size() - 1, -1, -1):
			rev.append(pts[i])
		pts = rev
		idx.reverse()
	var n := pts.size()
	var lo := Vector2(1e9, 1e9)
	var hi := Vector2(-1e9, -1e9)
	for p in pts:
		lo = Vector2(minf(lo.x, p.x), minf(lo.y, p.y))
		hi = Vector2(maxf(hi.x, p.x), maxf(hi.y, p.y))
	var along_x := axis == "x"
	var cu := (lo.x + hi.x) * 0.5
	var ca := (a0 + a1) * 0.5
	var b := _bucket(colour, ca if along_x else cu, cu if along_x else ca)
	if along_x:
		_grow(b, Vector3(a0, lo.y, lo.x), Vector3(a1, hi.y, hi.x))
	else:
		_grow(b, Vector3(lo.x, lo.y, a0), Vector3(hi.x, hi.y, a1))
	var perim := 0.0
	for i in n:
		perim += pts[i].distance_to(pts[(i + 1) % n])
	obj_face = Vector4(tread, perim, absf(a1 - a0), 1.0)
	for i in n:
		var p := pts[i]
		var q := pts[(i + 1) % n]
		var e := q - p
		if e.length_squared() < 1e-10:
			continue
		var nrm2 := Vector2(e.y, -e.x).normalized()
		var nrm := Vector3(0, nrm2.y, nrm2.x) if along_x else Vector3(nrm2.x, nrm2.y, 0)
		# original edge k -> k+1 (k+1 not wrapped, so the last edge ends at u = 0)
		var ip := idx[i]
		var iq := idx[(i + 1) % n]
		var k := iq if flipped else ip
		var t_k := 1.0 - float(k) / n
		var t_k1 := 1.0 - float(k + 1) / n
		var tp := t_k1 if flipped else t_k
		var tq := t_k if flipped else t_k1
		var a := _at(p, a0, along_x)
		var bb := _at(q, a0, along_x)
		var c := _at(q, a1, along_x)
		var d := _at(p, a1, along_x)
		var ua := region_uv(tread, Vector2(tp, 1.0))
		var ub := region_uv(tread, Vector2(tq, 1.0))
		var uc := region_uv(tread, Vector2(tq, 0.0))
		var ud := region_uv(tread, Vector2(tp, 0.0))
		_tri(b, a, bb, c, nrm, ua, ub, uc)
		_tri(b, a, c, d, nrm, ua, uc, ud)
	var tris := Geometry2D.triangulate_polygon(pts)
	var cap0 := Vector3(-1, 0, 0) if along_x else Vector3(0, 0, -1)
	var span := hi - lo
	obj_face = Vector4(cap, span.x, span.y, 0.0)
	for k in range(0, tris.size(), 3):
		var pp: Array[Vector2] = [pts[tris[k]], pts[tris[k + 1]], pts[tris[k + 2]]]
		var cuv: Array[Vector2] = []
		var cuv2: Array[Vector2] = []  # the other cap seen from outside is mirrored in u, so it gets 1 - u
		for p in pp:
			var tx := (p.x - lo.x) / maxf(span.x, 1e-6)
			var ty := 1.0 - (p.y - lo.y) / maxf(span.y, 1e-6)
			cuv.append(region_uv(cap, Vector2(tx, ty)))
			cuv2.append(region_uv(cap, Vector2(1.0 - tx, ty)))
		# axis x: the a0 cap faces -x (viewer's right = +z = profile u); axis z: the a1 cap faces +z (right = +x = profile u)
		var c0: Array[Vector2] = cuv if along_x else cuv2
		var c1: Array[Vector2] = cuv2 if along_x else cuv
		_tri(b, _at(pp[0], a0, along_x), _at(pp[1], a0, along_x), _at(pp[2], a0, along_x), cap0, c0[0], c0[1], c0[2])
		_tri(b, _at(pp[0], a1, along_x), _at(pp[1], a1, along_x), _at(pp[2], a1, along_x), -cap0, c1[0], c1[1], c1[2])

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
# Rewrite the frames (lo, hi, seed; the tag stays) of triangles whose object was joined to another by unify().
static func _apply_unified(b: Dictionary) -> void:
	var oids: PackedInt32Array = b["oid"]
	var f0: PackedFloat32Array = b["f0"]
	var f1: PackedFloat32Array = b["f1"]
	for t in oids.size():
		var id := oids[t]
		if id < 0:
			continue
		var r := _find(id)
		if r == id and not _reg_grew.has(r):  # untouched by unify(): _tri already wrote the registry's frame
			continue
		var lo := _reg_lo[r]
		var hi := _reg_hi[r]
		var sd := _reg_seed[r]
		for v in 3:
			var o := (t * 3 + v) * 4
			f0[o] = lo.x
			f0[o + 1] = lo.y
			f0[o + 2] = lo.z
			f0[o + 3] = sd
			f1[o] = hi.x
			f1[o + 1] = hi.y
			f1[o + 2] = hi.z
	b["f0"] = f0
	b["f1"] = f1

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
		if b.has("uv"):
			arrays[Mesh.ARRAY_TEX_UV] = b["uv"]
		if _unified and b.has("oid"):
			_apply_unified(b)
		var flags := Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT | Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM3_SHIFT
		arrays[Mesh.ARRAY_CUSTOM2] = b["f0"]
		arrays[Mesh.ARRAY_CUSTOM3] = b["f1"]
		if b.has("ww"):
			arrays[Mesh.ARRAY_CUSTOM1] = b["ww"]
			flags |= Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT
		if b.has("pf"):
			arrays[Mesh.ARRAY_CUSTOM0] = b["pf"]
			flags |= Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
		if b.has("rd"):
			arrays[Mesh.ARRAY_TEX_UV2] = b["lv"]
			arrays[Mesh.ARRAY_CUSTOM0] = b["rd"]
			flags |= Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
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
