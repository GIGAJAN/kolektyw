# The small models only the stash has (#679): metal ready to sell, the tins, the notes, the padlock, the standing sack. Built
# with the same blocks as the things in the bag (bag_sack_items.gd), but painted from the wardrobe's own picture.
# y 0 is what a thing rests on, z is towards you.
extends "res://scripts/bag_sack_items.gd"

const Paint := preload("res://scripts/stash_cupboard_art.gd")

static var _skin: StandardMaterial3D

static func skin() -> StandardMaterial3D:
	if _skin == null:
		_skin = material().duplicate()
		_skin.albedo_texture = load(Paint.PATH)
	return _skin

static func make(id: String) -> ArrayMesh:
	if not _meshes.has("stash_" + id):
		var me: RefCounted = load("res://scripts/stash_cupboard_things.gd").new()
		_meshes["stash_" + id] = me.build(func() -> void: me.call("_s_" + id), 679 + absi(id.hash()) % 10000)
	return _meshes["stash_" + id]

func build(shape: Callable, rnd := 679) -> ArrayMesh:
	_rng.seed = rnd
	_st = SurfaceTool.new()
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	shape.call()
	return _st.commit()

# Runs the bag's building blocks with one of our pictures: they are built with a stand-in part ("parcel") and moved over.
func on(part: String, shape: Callable) -> void:
	var whole := _st
	_st = SurfaceTool.new()
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	shape.call()
	var a := _st.commit_to_arrays()
	_st = whole
	var from := Art.rect("parcel")
	var to := Paint.rect(part)
	for i in (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size():
		_st.set_normal(a[Mesh.ARRAY_NORMAL][i])
		_st.set_uv(to.position + (a[Mesh.ARRAY_TEX_UV][i] - from.position) / from.size * to.size)
		_st.add_vertex(a[Mesh.ARRAY_VERTEX][i])

# A flat picture: `c` its middle, `u` half its width (picture right), `v` half its height (picture down).
func face(part: String, c: Vector3, u: Vector3, v: Vector3, n: Vector3, cut := Rect2(0, 0, 1, 1)) -> void:
	on(part, func() -> void: _flat("parcel", c, u, v, n, cut))

func block(part: String, c: Vector3, s: Vector3, b := Basis.IDENTITY) -> void:
	on(part, func() -> void: _box("parcel", "parcel", c, s, b))

func rod(part: String, path: Array, r: float, sides := 5, cap := "") -> void:
	var p := PackedVector3Array(path)
	on(part, func() -> void: _tube("parcel", p, r, sides))
	if cap != "":
		on(cap, func() -> void:
			_disc("parcel", p[0], (p[0] - p[1]).normalized(), r, sides)
			_disc("parcel", p[p.size() - 1], (p[p.size() - 1] - p[p.size() - 2]).normalized(), r, sides))

# ---- metal ready to sell ----

func _s_steel() -> void:  # a sawn-off square bar
	block("steel_bar", Vector3(0, 0.0135, 0), Vector3(0.027, 0.027, 0.3))
	face("steel_end", Vector3(0, 0.0135, 0.151), Vector3(0.0135, 0, 0), Vector3(0, -0.0135, 0), Vector3.BACK)

# A cast bar: wider at the bottom, as it came out of the mould.
func _pig(part: String, w: float, h: float, l: float) -> void:
	var a := [Vector3(-w, 0, l), Vector3(w, 0, l), Vector3(w, 0, -l), Vector3(-w, 0, -l)]
	var t := a.map(func(p: Vector3) -> Vector3: return Vector3(p.x * 0.74, h, p.z * 0.88))
	on(part, func() -> void:
		var r := Art.rect("parcel")
		for i in 4:
			var j := (i + 1) % 4
			var n: Vector3 = ((a[j] - a[i]) as Vector3).cross(t[i] - a[i]).normalized()
			_quad4([t[i], t[j], a[j], a[i]], [n, n, n, n], [_uv(r, 0, 0), _uv(r, 1, 0), _uv(r, 1, 0.5), _uv(r, 0, 0.5)])
		_quad4([t[3], t[2], t[1], t[0]], [Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP], [_uv(r, 0, 0), _uv(r, 1, 0), _uv(r, 1, 1), _uv(r, 0, 1)]))

func _s_lead() -> void:
	_pig("lead_pig", 0.056, 0.044, 0.1)
func _s_copper_ingot() -> void:
	_pig("ingot", 0.05, 0.034, 0.085)

func _hank(part: String, mess: float, wire := 0.0062) -> void:
	on(part, func() -> void: _coil("parcel", 0.054, wire, 5, 10, 4, "", mess, 0.95))
func _s_aluminium() -> void:
	_hank("wire_alu", 1.2)
func _s_copper_burnt() -> void:
	_hank("wire_burnt", 2.3)
func _s_copper_bright() -> void:
	_hank("wire_bright", 0.7)

func _s_brass() -> void:  # a tap's body: a nut, a neck, a thread
	var b := Basis(Vector3.BACK, PI * 0.5)
	on("brass", func() -> void:
		_lathe("parcel", [Vector2(0.0, -0.03), Vector2(0.017, -0.03), Vector2(0.017, -0.012), Vector2(0.01, -0.008), Vector2(0.01, 0.01), Vector2(0.013, 0.012), Vector2(0.013, 0.032), Vector2(0.0, 0.032)], 6, Vector3(0, 0.015, 0), b)
		_lathe("parcel", [Vector2(0.007, 0.0), Vector2(0.007, 0.016), Vector2(0.012, 0.018), Vector2(0.012, 0.024), Vector2(0.0, 0.024)], 6, Vector3(0, 0.02, 0)))

# Precious ones: melted drops in the tray of a matchbox, the box itself stood up behind as a label.
func _drop(part: String) -> void:
	on(part, func() -> void: _lathe("parcel", [Vector2(0.0085, 0.0), Vector2(0.0098, 0.0028), Vector2(0.0065, 0.0068), Vector2(0.0, 0.008)], 8, Vector3(0, 0.004, 0.012)))
func _s_silver() -> void:
	_drop("b_silver")
func _s_gold() -> void:
	_drop("b_gold")
func _s_palladium() -> void:
	_drop("b_palladium")
func _s_platinum() -> void:
	_drop("b_platinum")

func _tray(metal: String) -> void:
	block("matchbox", Vector3(0, 0.002, 0.012), Vector3(0.09, 0.004, 0.046))
	for e: Array in [[Vector3(0, 0.004, 0.034), Vector3(0.09, 0.008, 0.003)], [Vector3(-0.044, 0.004, 0.012), Vector3(0.003, 0.008, 0.046)], [Vector3(0.044, 0.004, 0.012), Vector3(0.003, 0.008, 0.046)]]:
		block("matchbox", e[0], e[1])
	var b := Basis(Vector3.RIGHT, -0.16)
	block("matchbox", Vector3(0, 0.027, -0.018), Vector3(0.094, 0.054, 0.015), b)
	face("l_" + metal, Vector3(0, 0.027, -0.018) + b.z * 0.0082, Vector3(0.046, 0, 0), b.y * -0.0265, b.z)
func _s_tray_silver() -> void:
	_tray("silver")
func _s_tray_gold() -> void:
	_tray("gold")
func _s_tray_palladium() -> void:
	_tray("palladium")
func _s_tray_platinum() -> void:
	_tray("platinum")

# ---- what always stands there ----

func _s_tin() -> void:  # the biscuit tin, its rim a little bent; y is out of its bottom
	face("tin_in", Vector3(0, 0.004, 0), Vector3(0.185, 0, 0), Vector3(0, 0, 0.125), Vector3.UP)
	face("tin_in", Vector3(0, -0.001, 0), Vector3(0.185, 0, 0), Vector3(0, 0, 0.125), Vector3.DOWN)
	for e: Array in [[Vector3(0, 0.014, 0.126), Vector3(0.374, 0.034, 0.004), 0.0], [Vector3(0, 0.014, -0.126), Vector3(0.374, 0.034, 0.004), 0.02], [Vector3(0.186, 0.014, 0), Vector3(0.004, 0.034, 0.252), 0.0], [Vector3(-0.186, 0.014, 0), Vector3(0.004, 0.034, 0.252), 0.0]]:
		block("tin_out", e[0], e[1], Basis(Vector3.RIGHT, e[2]))

func _s_caddy() -> void:
	on("caddy", func() -> void: _lathe("parcel", [Vector2(0.046, 0.108), Vector2(0.046, 0.0)], 12, Vector3.ZERO, Basis(Vector3.UP, 2.0)))
	on("caddy_in", func() -> void: _disc("parcel", Vector3(0, 0.07, 0), Vector3.UP, 0.045, 12))
	on("tin_out", func() -> void: _lathe("parcel", [Vector2(0.0465, 0.111), Vector2(0.0465, 0.104)], 12))

func _s_note_roll() -> void:
	rod("note_roll", [Vector3(0, 0.0, 0), Vector3(0, 0.068, 0)], 0.0135, 8, "note")

func _s_note() -> void:  # a loose one, bent
	for i in 3:
		var x := (i - 1) * 0.03
		var y: float = [0.004, 0.0, 0.007][i]
		var y2: float = [0.0, 0.007, 0.002][i]
		face("note", Vector3(x, (y + y2) * 0.5 + 0.001, 0), Vector3(0.015, (y2 - y) * 0.5, 0), Vector3(0, 0, 0.021), Vector3(-(y2 - y), 0.03, 0).normalized(), Rect2(i / 3.0, 0, 1 / 3.0, 1))

func _s_hook() -> void:  # a big nail bent up, w = out of the board
	rod("nail", [Vector3(0, 0, -0.004), Vector3(0, -0.002, 0.1), Vector3(0, 0.012, 0.165), Vector3(0, 0.034, 0.178)], 0.0045, 4)

func _s_padlock() -> void:
	block("lock", Vector3(0, -0.055, 0), Vector3(0.05, 0.05, 0.022))
	rod("nail", [Vector3(-0.016, -0.034, 0), Vector3(-0.016, -0.004, 0), Vector3(-0.004, 0.009, 0), Vector3(0.01, 0.006, 0), Vector3(0.016, -0.008, 0), Vector3(0.016, -0.018, 0)], 0.0042, 4)

# ---- the sack from the bag screen, standing on the floor ----

# Sacking gathered in pleats; `f` = how full (0..1). Three surfaces of the bag's own cloth pictures.
static func sack(f: float, cfg: Dictionary) -> ArrayMesh:
	var r := lerpf(cfg["radius"][0], cfg["radius"][1], f)
	var tall := lerpf(cfg["tall"][0], cfg["tall"][1], f)
	var segs := 28
	var mesh := ArrayMesh.new()
	# [radius, height] from the floor up: slumped belly, then the mouth rolled over once
	var out := [[0.8, 0.0], [1.02, 0.1], [1.1, 0.28], [1.04, 0.5], [0.9, 0.7], [0.8, 0.86], [0.86, 0.92], [0.9, 0.98], [0.82, 1.0]]
	var inside := [[0.82, 1.0], [0.7, 0.9], [0.68, 0.72]]
	for skin_of: Array in [[out, "cloth_out", 1.0, 0.0], [inside, "cloth_in", 0.0, 0.8], [[[0.68, 0.72], [0.0, 0.66]], "cloth_floor", 0.0, 1.0]]:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var rings: Array = skin_of[0]
		for i in rings.size() - 1:
			for k in segs:
				for e: Vector2i in [Vector2i(i, k), Vector2i(i + 1, k), Vector2i(i + 1, k + 1), Vector2i(i, k), Vector2i(i + 1, k + 1), Vector2i(i, k + 1)]:
					var a := TAU * (e.y % segs) / segs
					var h: float = rings[e.x][1]
					var pleat := (absf(sin(a * 3.5 + 0.6 * sin(a * 2.0))) - 0.5) * lerpf(0.05, 0.2, h) * (1.35 - f * 0.5)
					var rr: float = r * rings[e.x][0] * (1.0 + pleat)
					var sag := 0.05 * sin(a + 0.7) * h - 0.035 * absf(sin(a * 2.0 + 1.0)) * h
					st.set_uv(Vector2(0.5 + cos(a) * rings[e.x][0] * 0.5, 0.5 + sin(a) * rings[e.x][0] * 0.5) if skin_of[1] == "cloth_floor" else Vector2(float(e.y) / segs, lerpf(skin_of[2], skin_of[3], float(e.x) / (rings.size() - 1))))
					st.set_smooth_group(0)
					st.add_vertex(Vector3(cos(a) * rr, (h + sag) * tall, sin(a) * rr * 0.88))
		st.generate_normals()
		st.commit(mesh)
		var m := material().duplicate() as StandardMaterial3D
		m.albedo_texture = load(Art.DIR + skin_of[1] + ".png")
		mesh.surface_set_material(mesh.get_surface_count() - 1, m)
	return mesh
