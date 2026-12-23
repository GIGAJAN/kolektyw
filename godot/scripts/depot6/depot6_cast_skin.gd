# The last concrete of depot 6 that code had painted (#1020) wears the halls' photo concrete: the transfer-table pit, the inspection pits,
# the tunnel, bare floors and slabs, stairs, sills, lintels, plinths, kerbs. One pass over every finished merge buffer, so the builders keep
# asking for "concrete" as before; it only hands triangles to another material: shapes, colliders and footstep sounds stay.
# Where a triangle lies decides what it becomes. Few shared materials, so there are no more draw calls than before (dark and light
# concrete of one chunk are one mesh now). Numbers: data/hall_photo.json "cast".
class_name Depot6CastSkin
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const OLD := ["js:js_concrete", "js:js_concrete_dark", "js:js_concrete_wall", "js:js_concrete_dark_wall", "js:js_floor", "js:js_floor_light", "js:js_floor_heavy"]
const SHADERS := {"floor": preload("res://shaders/hall_floor_photo.gdshader"), "pit": preload("res://shaders/hall_concrete_photo.gdshader"), "ceil": preload("res://shaders/hall_concrete_photo.gdshader")}
const TRIM := "layer:cast_trim_pit"
const SLAB := "layer:cast_slab_floor"
const CEIL := "layer:cast_slab_ceil"
const TUNNEL := "layer:cast_tunnel_pit"
const TABLE := "layer:cast_table_pit"

static var _areas: Array = []  # [Rect2, y from, y to, material] of the floors in the data list

static func cfg() -> Dictionary:
	return GameData.load_data("hall_photo")["cast"]

# Runs last, on zones that are complete but not yet nodes.
static func build(zones: Array) -> void:
	_materials()
	for z: Depot6Zone in zones:
		_zone(z)

# --- materials ------------------------------------------------------------------------------------------------------------

static func _materials() -> void:
	var base := GameData.load_data("hall_photo")
	var c := cfg()
	_make("cast_trim", "pit", c["trim"], {"roof": false, "states": Depot6OldSkin.CAST.map(_pic)})  # no oil pit up here: the cleaner pictures of the small old buildings
	_make("cast_table", "pit", c["table"], {"roof": false})
	_make("cast_tunnel", "pit", c["tunnel"], {"roof": false})
	_make("cast_shed", "pit", c["shed_pit"], {"roof": false})
	_make("cast_slab", "ceil", c["ceil"], {"roof": true, "gutters": false, "valley_z": -500.0, "pitch": 1000.0})
	var slab: Dictionary = (base["floor"] as Dictionary).merged(c["slab"], true)
	_make("cast_slab", "floor", slab, {"hall": Vector4(-500, -500, 500, 500), "tracks": 0})  # anywhere, so no walls to gather dust at
	_areas = []
	for f: Dictionary in c["floors"]:
		var r: Array = f["rect"]
		var rails := Vector3.ZERO
		var tz: Array = f.get("track_z", [])
		for i in tz.size():
			rails[i] = float(tz[i])
		var own := {"hall": Vector4(float(r[0]), float(r[2]), float(r[1]), float(r[3])), "track_z": rails, "tracks": tz.size()}
		if f.has("water"):  # stands under the open sky: puddles
			var xs := PackedVector2Array([Vector2(float(r[0]), float(r[1]))])
			var wear := PackedVector4Array([Vector4(0.0, float(f["water"]), 0.0, 0.0)])
			xs.resize(8)
			wear.resize(8)
			own.merge({"rooms": 1, "room_x": xs, "room_wear": wear})
		_make("cast_" + String(f["id"]), "floor", slab.merged(f.get("wear", {}), true), own)
		var y: Array = f.get("y", [-0.05, 0.12])
		_areas.append([Rect2(float(r[0]), float(r[2]), float(r[1]) - float(r[0]), float(r[3]) - float(r[2])).grow(0.02), float(y[0]), float(y[1]), "layer:cast_%s_floor" % f["id"]])

static func _pic(n: String) -> Texture2D:
	return load(Depot6HallSkin.TEX + n + ".png")

static func _make(id: String, what: String, numbers: Dictionary, extra: Dictionary) -> void:
	var key := "layer:%s_%s" % [id, what]
	if not Depot6Merge._materials.has(key):  # made here instead of a .tres: only this pass uses them
		var m := ShaderMaterial.new()
		m.shader = SHADERS[what]
		m.resource_name = key
		Depot6Merge._materials[key] = m
	Depot6HallSkin._dress(what, {"id": id, what: numbers}, extra)

# --- who gets what --------------------------------------------------------------------------------------------------------

static func _zone(zone: Depot6Zone) -> void:
	var b := zone.merge._b
	var table := _rect_of(cfg()["table_rect"]).grow(0.45)  # with its coping
	for key: String in b.keys():
		var from: Dictionary = b[key]
		if not OLD.has(from["colour"]):
			continue
		var chunk := key.trim_prefix(String(from["colour"]))  # stays in its chunk, so it is switched off by distance as before; the few slabs of a zone are one mesh
		var v: PackedVector3Array = from["v"]
		var n: PackedVector3Array = from["n"]
		b.erase(key)
		var to := {}  # material -> [points, normals]
		for i in range(0, v.size(), 3):
			var name := _pick(zone.zone_name, table, v[i], v[i + 1], v[i + 2], n[i])
			if not to.has(name):
				to[name] = [PackedVector3Array(), PackedVector3Array()]
			var tv: PackedVector3Array = to[name][0]
			var tn: PackedVector3Array = to[name][1]
			for k in 3:
				tv.append(v[i + k])
				tn.append(n[i + k])
		for name: String in to:
			_give(b, name, "" if name in [SLAB, CEIL] else chunk, to[name][0], to[name][1])

static func _pick(zone: String, table: Rect2, p: Vector3, q: Vector3, r: Vector3, n: Vector3) -> String:
	var c := (p + q + r) / 3.0
	var at := Vector2(c.x, c.z)
	for a: Array in _areas:
		if c.y > float(a[1]) and c.y < float(a[2]) and (a[0] as Rect2).has_point(at):
			return a[3]
	if table.has_point(at) and c.y < 0.07:
		return TABLE
	if c.y < 0.001:  # inspection pits and the tunnel
		return TUNNEL if zone == "cell_hale" and n.x < -0.5 else String(cfg()["below"].get(zone, TRIM))
	var span := p.max(q).max(r) - p.min(q).min(r)
	if absf(n.y) > 0.5 and minf(span.x, span.z) >= float(cfg()["slab_min"]):
		return SLAB if n.y > 0.0 else CEIL
	return TRIM

static func _rect_of(r: Array) -> Rect2:
	return Rect2(float(r[0]), float(r[2]), float(r[1]) - float(r[0]), float(r[3]) - float(r[2]))

static func _give(b: Dictionary, name: String, chunk: String, v: PackedVector3Array, n: PackedVector3Array) -> void:
	var into: Dictionary = b.get_or_add(name + chunk, {"colour": name, "v": PackedVector3Array(), "n": PackedVector3Array(), "lo": Vector3(1e9, 1e9, 1e9), "hi": Vector3(-1e9, -1e9, -1e9)})
	for part: Array in [["v", v], ["n", n]]:
		var all: PackedVector3Array = into[part[0]]
		all.append_array(part[1])
		into[part[0]] = all
	for p in v:
		into["lo"] = (into["lo"] as Vector3).min(p)
		into["hi"] = (into["hi"] as Vector3).max(p)

# --- the exported old buildings (depot6_old_models.gd) ----------------------------------------------------------------------

# Concrete of an old model: its tile was named "concrete" or "concrete_dark".
static func is_model_concrete(mat: Material) -> bool:
	return mat != null and mat.resource_path.get_file().get_basename() in ["js_concrete", "js_concrete_dark"]

static func trim() -> Material:
	if not Depot6Merge._materials.has(TRIM):
		_materials()
	return Depot6Merge._materials[TRIM]

# Its broad tops (the station's floor, landings) are floors, the rest is trim. pos.y is 0 for all of these models.
static func model(mesh: ArrayMesh, st: SurfaceTool) -> void:
	st.deindex()
	var arr := st.commit_to_arrays()
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var to := {}
	for i in range(0, v.size(), 3):
		var span := v[i].max(v[i + 1]).max(v[i + 2]) - v[i].min(v[i + 1]).min(v[i + 2])
		var name := SLAB if n[i].y > 0.5 and minf(span.x, span.z) >= float(cfg()["slab_min"]) else TRIM
		if not to.has(name):
			var tool := SurfaceTool.new()
			tool.begin(Mesh.PRIMITIVE_TRIANGLES)
			to[name] = tool
		for k in 3:
			(to[name] as SurfaceTool).set_normal(n[i + k])
			(to[name] as SurfaceTool).add_vertex(v[i + k])
	for name: String in to:
		(to[name] as SurfaceTool).commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, Depot6Merge.material(name))
