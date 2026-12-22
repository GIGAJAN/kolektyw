# The travel map as a thing on the cellar wall (#680): a big folded sheet nailed and taped over damp plaster, a nail where you
# live, push-pins in the places you can go to and strings between them, a pencil stub on a string. Only the things: the walk
# up to it is wall_map_view.gd, the paint wall_map_art.gd, the writing wall_map_marks.gd, the rules location_map.gd.
# Local space of the node: middle of the sheet is 0, x right, y up, z out of the wall.
extends Node3D

const Art := preload("res://scripts/wall_map_art.gd")
const Marks := preload("res://scripts/wall_map_marks.gd")
const COLS := 24   # cells of the sheet; the folds lie between cells
const ROWS := 16
const FOLD := 0.009
const OFF := 0.012 # the sheet's lowest place over the wall

var names := {}    # id -> Rect2 of its name, pixels of the sheet
var marks: Array = []
var _paper: Node3D
var _pins: Node3D
var _sheet_mat: StandardMaterial3D
var _base: Image
var _bulge := FastNoiseLite.new()

func _ready() -> void:
	_bulge.seed = 680
	_bulge.frequency = 3.2
	_quad("mould", Vector3(0.0, -0.02, 0.0075), Vector2(1.7, 1.3), 0.0, self)
	_paper = Node3D.new()
	_paper.rotation_degrees.z = -0.8   # he never owned a level
	add_child(_paper)
	_base = _picture("sheet")
	_sheet_mat = _mat(null)
	_sheet_mesh()
	for q: Array in [[Vector2(0.01, 0.4), 82.0], [Vector2(1.13, 0.055), 47.0], [Vector2(0.71, 0.852), 6.0], [Vector2(0.5, 0.004), -4.0]]:
		_quad("tape", _on_sheet(q[0], 0.0022), Vector2(0.15, 0.036), q[1], _paper)
	_pins = Node3D.new()
	_paper.add_child(_pins)
	_stub()

static func _picture(n: String) -> Image:
	var img := (load(Art.DIR + n + ".png") as Texture2D).get_image()
	img.clear_mipmaps()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	return img

static func _mat(tex: Texture2D) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.5
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 1.0
	m.metallic_specular = 0.0
	return m

# ---- the sheet ----

# How far the paper stands off the wall at a place of the sheet (metres from its top left corner).
func height(m: Vector2) -> float:
	var u := m / Art.SIZE
	var fold := absf(fposmod(u.x * 2.0, 1.0) - 0.5) * 2.0 * FOLD + absf(u.y - 0.5) * FOLD
	var damp := (_bulge.get_noise_2d(m.x, m.y) + 0.4) * 0.007
	var curl := pow(maxf(0.0, 1.0 - (Art.SIZE - m).length() / 0.2), 2.0) * 0.085      # the loose corner, lower right
	curl += pow(maxf(0.0, 1.0 - (m - Vector2(1.13, 0.0)).length() / 0.13), 2.0) * 0.02  # what the tear left standing
	return OFF + fold + maxf(0.0, damp) + curl

func _on_sheet(m: Vector2, over := 0.0) -> Vector3:
	return Vector3(m.x - Art.SIZE.x * 0.5, Art.SIZE.y * 0.5 - m.y, height(m) + over)

func _sheet_mesh() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in ROWS:
		for i in COLS:
			var q := [Vector2(i, j), Vector2(i + 1, j), Vector2(i + 1, j + 1), Vector2(i, j + 1)]
			for k: int in [0, 1, 2, 0, 2, 3]:
				var u: Vector2 = q[k] / Vector2(COLS, ROWS)
				st.set_smooth_group((i / 6) + (j / 8) * 4)   # soft inside a panel, hard along the folds
				st.set_uv(u)
				st.add_vertex(_on_sheet(u * Art.SIZE))
	st.generate_normals()
	_mesh(st, _sheet_mat, _paper)

func _mesh(st: SurfaceTool, mat: Material, parent: Node3D) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	m.material_override = mat
	parent.add_child(m)
	return m

func _quad(n: String, at: Vector3, size: Vector2, roll: float, parent: Node3D) -> void:
	var m := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = size
	m.mesh = q
	m.material_override = _mat(load(Art.DIR + n + ".png"))
	m.position = at
	m.rotation_degrees.z = roll
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)

# ---- pins, nails, strings: small turned things, each face its own shade of wear ----

func _st() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st

# One triangle, turned so that its front is where the normal points.
func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, normal: Vector3, shade: Color) -> void:
	for v: Vector3 in ([a, b, c] if (c - a).cross(b - a).dot(normal) > 0.0 else [a, c, b]):
		st.set_color(shade)
		st.set_normal(normal)
		st.add_vertex(v)

# `rings` = [distance along the axis, radius] from the paper outwards.
func _turned(st: SurfaceTool, at: Vector3, axis: Vector3, rings: Array, c: Color, worn: Color, rng: RandomNumberGenerator) -> void:
	var x := axis.cross(Vector3.UP).normalized()
	var y := x.cross(axis).normalized()
	var n := 8
	for r in rings.size():
		for i in n:
			var a := TAU * i / n
			var b := TAU * (i + 1) / n
			var d1 := x * cos(a) + y * sin(a)
			var d2 := x * cos(b) + y * sin(b)
			var o: Vector3 = at + axis * rings[r][0]
			var pts := [o + d1 * rings[r][1], o + d2 * rings[r][1], o]
			if r < rings.size() - 1:
				var p: Vector3 = at + axis * rings[r + 1][0]
				pts = [o + d1 * rings[r][1], o + d2 * rings[r][1], p + d2 * rings[r + 1][1], o + d1 * rings[r][1], p + d2 * rings[r + 1][1], p + d1 * rings[r + 1][1]]
			var shade := c.lerp(worn, 0.75 if rng.randf() < 0.2 else rng.randf() * 0.3)
			var normal := axis if r == rings.size() - 1 else ((d1 + d2) * 0.8 + axis * 0.5).normalized()
			for t in range(0, pts.size(), 3):
				_tri(st, pts[t], pts[t + 1], pts[t + 2], normal, shade)

func _bar(st: SurfaceTool, a: Vector3, b: Vector3, r: float, c: Color) -> void:
	var x := (b - a).cross(Vector3.BACK).normalized() * r
	var z := Vector3.BACK * r
	for f: Array in [[x, z], [z, -x], [-x, -z], [-z, x]]:
		_tri(st, a + f[0], b + f[0], b + f[1], (f[0] + f[1]).normalized(), c)
		_tri(st, a + f[0], b + f[1], a + f[1], (f[0] + f[1]).normalized(), c)

func _paint_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.85
	m.metallic_specular = 0.2
	return m

func _nail(st: SurfaceTool, m: Vector2, big: float, rng: RandomNumberGenerator) -> Vector3:
	var axis := Vector3(rng.randf_range(-0.25, 0.25), rng.randf_range(0.05, 0.4), 1.0).normalized()
	_turned(st, _on_sheet(m, -0.01), axis, [[0.0, 0.0022 * big], [0.022 * big, 0.0022 * big], [0.022 * big, 0.0065 * big], [0.025 * big, 0.006 * big]], Palette.RUST, Palette.GUARD_ZIP, rng)
	return _on_sheet(m, 0.0) + axis * 0.006

func _pin(st: SurfaceTool, m: Vector2, c: Color, rng: RandomNumberGenerator) -> Vector3:
	var axis := Vector3(rng.randf_range(-0.3, 0.3), rng.randf_range(0.0, 0.45), 1.0).normalized()
	_turned(st, _on_sheet(m, -0.004), axis, [[0.0, 0.0012], [0.012, 0.0012], [0.012, 0.0085], [0.016, 0.0075], [0.021, 0.005], [0.029, 0.0055], [0.033, 0.011], [0.038, 0.0105], [0.04, 0.007]], c, c.lerp(Palette.TEXT_PAPER, 0.4), rng)
	return _on_sheet(m, 0.0) + axis * 0.008

# The marks changed: write them on the sheet again and move pins and strings.
func show_marks(list: Array) -> void:
	marks = list
	names = Marks.layout(marks)
	_sheet_mat.albedo_texture = ImageTexture.create_from_image(Marks.write(_base, marks, names))
	for n in _pins.get_children():
		n.free()
	var st := _st()
	var rng := RandomNumberGenerator.new()
	rng.seed = 6801
	for m: Vector2 in Art.NAILS:
		_nail(st, m, 1.0, rng)
	var tie := {}
	for m: Dictionary in marks:
		rng.seed = hash(m["id"])
		match m["state"]:
			"here": tie[m["at"]] = _nail(st, m["at"], 1.7, rng)
			"open": tie[m["at"]] = _pin(st, m["at"], Palette.EYE_VEIN, rng)
			"shut": _pin(st, m["at"], Palette.STEEL_DARK, rng)
	for s: Array in Marks.strings_of(marks):
		var a: Vector3 = tie[s[0]]
		var b: Vector3 = tie[s[1]]
		var last := a
		for k in range(1, 9):  # it hangs a little, and stays in front of the paper
			var t := k / 8.0
			var q := a.lerp(b, t) + Vector3.DOWN * sin(PI * t) * 0.02 * a.distance_to(b)
			q.z = maxf(q.z, height(Vector2(q.x, -q.y) + Art.SIZE * 0.5) + 0.004)
			_bar(st, last, q, 0.0013, Palette.WOOD_DARK.lerp(Palette.WOOL_DARK, 0.5 * (k % 2)))
			last = q
		_bar(st, b, b + Vector3(0.008, -0.03, 0.004), 0.0011, Palette.WOOD_DARK)  # the cut end
	_mesh(st, _paint_mat(), _pins)

# A pencil stub on a string from a nail in the wall, right of the sheet.
func _stub() -> void:
	var st := _st()
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var nail := Vector3(0.685, 0.27, 0.0)
	_turned(st, nail, Vector3(0.1, 0.35, 1.0).normalized(), [[0.0, 0.003], [0.03, 0.003], [0.03, 0.008], [0.033, 0.007]], Palette.RUST, Palette.GUARD_ZIP, rng)
	var last := nail + Vector3(0.0, 0.003, 0.018)
	for k in range(1, 7):
		var q := nail + Vector3(0.006 * sin(k * 1.4), -0.055 * k, 0.018)
		_bar(st, last, q, 0.0013, Palette.WOOL.lerp(Palette.WOOL_DARK, 0.5 * (k % 2)))
		last = q
	_mesh(st, _paint_mat(), self)
	var p := _st()
	var axis := Vector3(0.13, -1.0, 0.0).normalized()
	var x := axis.cross(Vector3.BACK).normalized()
	for i in 6:
		var a := TAU * i / 6.0
		var b := TAU * (i + 1) / 6.0
		for e: Array in [[0.0, 0.86, 1.0, 1.0], [0.86, 1.0, 1.0, 0.1]]:  # body, sharpened end
			var q: Array = []
			for c: Array in [[a, e[0], e[2]], [b, e[0], e[2]], [b, e[1], e[3]], [a, e[1], e[3]]]:
				q.append([last - axis * 0.012 + axis * 0.12 * c[1] + (x * cos(c[0]) + Vector3.BACK * sin(c[0])) * 0.0055 * c[2], Vector2(c[1], c[0] / TAU)])
			for k: int in [0, 1, 2, 0, 2, 3]:
				p.set_normal((x * cos((a + b) * 0.5) + Vector3.BACK * sin((a + b) * 0.5)).normalized())
				p.set_uv(q[k][1])
				p.add_vertex(q[k][0])
	_mesh(p, _mat(load(Art.DIR + "pencil.png")), self)

# ---- for whoever stands in front of it ----

# The places as controls of world_screen.gd: the mark and its name are one thing to point at.
func controls() -> Array:
	var out: Array = []
	for m: Dictionary in marks:
		var r := (names[m["id"]] as Rect2).merge(Rect2((m["at"] as Vector2) * Art.PPM, Vector2.ZERO).grow(Marks.RING))
		out.append({"id": m["id"], "kind": "button", "at": _paper.global_transform * _on_sheet(r.get_center() / Art.PPM), "half": r.size * 0.5 / Art.PPM})
	return out
