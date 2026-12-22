# The foreman's gallery of depot 6 wears photo surfaces (#608, #648): deck, rails, posts, stairs, crane ladder and the glass booth.
# While a part is built, a Pen stands in for the zone's merge buffer: the builders call zone.box() as before (so sizes and colliders
# stay as they are), the Pen catches the boxes whose colour is "layer:gallery_<kind>" and makes ONE mesh of them. Every face knows its
# own size and where on it a point lies, so shaders/gallery_photo.gdshader can wear edges, feet and handrail tops.
#   var g := Depot6GalleryPhoto.begin(zone)  ...build...  g.end("Name")
# Numbers: data/gallery_photo.json. Pictures: tools/bake_photo_gallery.py.
class_name Depot6GalleryPhoto
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const SHADER := preload("res://shaders/gallery_photo.gdshader")
const GLASS := preload("res://shaders/gallery_glass_photo.gdshader")
const TEX := "res://textures/photo/"
const PREFIX := "layer:gallery_"
const PIC := 256  # px of one picture, four in each file

static var _mat: ShaderMaterial
static var _glass: ShaderMaterial

# Catches the gallery's boxes, passes everything else on to the zone's own buffer.
class Pen extends Depot6Merge:
	var under: Depot6Merge
	var kinds: Array
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var kind := PackedVector2Array()   # UV: what it is, a seed 0..1 per box
	var face := PackedFloat32Array()   # CUSTOM0: u, v on the face and its width, height (m); v counts up from the lower edge
	var deck := Rect2()                # the walkway being built: its deck is measured as one whole, however many pieces it is cut into
	var trod := 0.0                    # how far the line people walk lies off its middle (m); OFF = nobody walks in one line there
	const OFF := 99.0
	var parts := {}                    # see pause()
	var noted := 0

	func lay(d: Rect2, off: float) -> void:
		deck = d
		trod = off if minf(d.size.x, d.size.y) <= 5.5 else OFF

	func box(x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, colour: String) -> void:
		if not colour.begins_with(PREFIX):
			under.box(x0, x1, y0, y1, z0, z1, colour)
			return
		var k := kinds.find(colour.trim_prefix(PREFIX))
		if k < 0:
			push_error("Depot6GalleryPhoto: no kind '%s'" % colour)
			k = 0
		add(Vector3(x0, y0, z0), Vector3(x1, y1, z1), k)

	func prism(pts: PackedVector2Array, y0: float, y1: float, colour: String) -> void:
		under.prism(pts, y0, y1, colour)

	func tri(p: Vector3, q: Vector3, r: Vector3, nrm: Vector3, colour: String) -> void:
		under.tri(p, q, r, nrm, colour)

	# A side profile pulled along an axis (the side beams of the stairs). u runs along its longest edge, so wear follows the slope.
	func extrude(profile: PackedVector2Array, axis: String, a0: float, a1: float, colour: String) -> void:
		if not colour.begins_with(PREFIX):
			under.extrude(profile, axis, a0, a1, colour)
			return
		var along_x := axis == "x"
		var pts := profile.duplicate()
		if Geometry2D.is_polygon_clockwise(pts):
			pts.reverse()
		var foot := _at(pts[0], a0, along_x)
		var at := Vector2(float(maxi(0, kinds.find(colour.trim_prefix(PREFIX)))), fposmod(sin(foot.x * 12.9898 + foot.y * 37.719 + foot.z * 78.233) * 43758.5453, 1.0))
		var across := _at(Vector2.ZERO, a1 - a0, along_x)
		var u := Vector2.ZERO
		for i in pts.size():
			var e := pts[(i + 1) % pts.size()] - pts[i]
			if e.length() > u.length():
				u = e
			var out := Vector2(e.y, -e.x).normalized()
			_face(_at(pts[i], a0, along_x), across, _at(e, 0.0, along_x), _at(out, 0.0, along_x), at)
		u = u.normalized() * (1.0 if u.x > 0.0 else -1.0)
		var up := Vector2(-u.y, u.x)
		var box := Rect2(Vector2(pts[0].dot(u), pts[0].dot(up)), Vector2.ZERO)
		for p in pts:
			box = box.expand(Vector2(p.dot(u), p.dot(up)))
		var tris := Geometry2D.triangulate_polygon(pts)
		for side in 2:
			var nrm := _at(Vector2.ZERO, -1.0 if side == 0 else 1.0, along_x)
			for i in range(0, tris.size(), 3):
				var c := [pts[tris[i]], pts[tris[i + 1]], pts[tris[i + 2]]]
				var q := c.map(func(p: Vector2) -> Vector3: return _at(p, a0 if side == 0 else a1, along_x))
				if ((q[1] - q[0]) as Vector3).cross(q[2] - q[0]).dot(nrm) > 0.0:  # Godot: the front is clockwise
					c.reverse()
					q.reverse()
				for k in 3:
					v.append(q[k])
					n.append(nrm)
					kind.append(at)
					face.append_array([c[k].dot(u) - box.position.x, c[k].dot(up) - box.position.y, box.size.x, box.size.y])

	# The six faces of a box (like Depot6Merge: no bottom when it stands on the ground).
	func add(lo: Vector3, hi: Vector3, k: int) -> void:
		var s := hi - lo
		var at := Vector2(float(k), fposmod(sin(lo.x * 12.9898 + lo.y * 37.719 + lo.z * 78.233) * 43758.5453, 1.0))
		_face(lo, Vector3(s.x, 0, 0), Vector3(0, s.y, 0), Vector3.FORWARD, at)
		_face(Vector3(lo.x, lo.y, hi.z), Vector3(s.x, 0, 0), Vector3(0, s.y, 0), Vector3.BACK, at)
		_face(lo, Vector3(0, 0, s.z), Vector3(0, s.y, 0), Vector3.LEFT, at)
		_face(Vector3(hi.x, lo.y, lo.z), Vector3(0, 0, s.z), Vector3(0, s.y, 0), Vector3.RIGHT, at)
		var first := v.size()
		_face(Vector3(lo.x, hi.y, lo.z), Vector3(s.x, 0, 0), Vector3(0, 0, s.z), Vector3.UP, at)
		if lo.y > 0.001:
			_face(lo, Vector3(s.x, 0, 0), Vector3(0, 0, s.z), Vector3.DOWN, at)
		if k == 0 and deck.has_area():
			for i in range(first, v.size()):
				kind[i].y = trod
				face[i * 4] = v[i].x - deck.position.x
				face[i * 4 + 1] = v[i].z - deck.position.y
				face[i * 4 + 2] = deck.size.x
				face[i * 4 + 3] = deck.size.y

	# A six-sided pipe from a to b (`r` = radius to its corners), shaded round. For its kinds CUSTOM0 is something else: metres round the
	# pipe from its underside, metres from a, and again the last one next to the whole length, so the shader finds both ends.
	func pipe(a: Vector3, b: Vector3, r: float, what: String, cap_a := false, cap_b := false) -> void:
		var d := (b - a).normalized()
		var side := d.cross(Vector3.UP).normalized() if absf(d.y) < 0.9 else Vector3.RIGHT
		var up := side.cross(d)
		var long := a.distance_to(b)
		var at := Vector2(float(kinds.find(what)), fposmod(sin(a.x * 12.9898 + a.y * 37.719 + a.z * 78.233) * 43758.5453, 1.0))
		var put := func(p: Vector3, nrm: Vector3, round_m: float, s: float) -> void:
			v.append(p)
			n.append(nrm)
			kind.append(at)
			face.append_array([round_m, s, r, long])
		for i in 6:
			var n0 := -up.rotated(d, TAU * i / 6.0)
			var n1 := -up.rotated(d, TAU * (i + 1) / 6.0)
			var u0 := r * TAU * i / 6.0
			var u1 := r * TAU * (i + 1) / 6.0
			for c in [[a, n0, u0, 0.0], [b, n1, u1, long], [a, n1, u1, 0.0], [a, n0, u0, 0.0], [b, n0, u0, long], [b, n1, u1, long]]:
				put.call(c[0] + c[1] * r, c[1], c[2], c[3])
			if i > 0 and i < 5:
				var first := -up
				if cap_a:
					for c in [[first, 0.0], [n0, u0], [n1, u1]]:
						put.call(a + c[0] * r, -d, c[1], 0.0)
				if cap_b:
					for c in [[first, 0.0], [n1, u1], [n0, u0]]:
						put.call(b + c[0] * r, d, c[1], long)

	func _face(o: Vector3, a: Vector3, b: Vector3, nrm: Vector3, at: Vector2) -> void:
		var c: Array[Vector2] = [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]
		if a.cross(b).dot(nrm) > 0.0:  # Godot: the front is clockwise
			c.reverse()
		var w := a.length()
		var h := b.length()
		for t in c:
			v.append(o + a * t.x + b * t.y)
			n.append(nrm)
			kind.append(at)
			face.append_array([t.x * w, t.y * h, w, h])

	func mesh(centre: Vector3) -> ArrayMesh:
		var moved := v.duplicate()
		for i in moved.size():
			moved[i] -= centre
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = moved
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_TEX_UV] = kind
		arr[Mesh.ARRAY_CUSTOM0] = face
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		m.surface_set_material(0, Depot6GalleryPhoto.look_material())
		m.set_meta("parts", parts)
		return m

var _zone: Depot6Zone
var _pen: Pen

static func cfg() -> Dictionary:
	return GameData.load_data("gallery_photo")

# The look of a walkway or a flight of stairs of levels.json: photo steel (#896), unless its data names another one; concrete stays concrete.
static func look_of(e: Dictionary) -> String:
	return String(e.get("look", "" if String(e.get("mat", "")) == "concrete" else cfg()["walkways"]))

# The material of one part ("deck", "tread"...) in a look; "" or an unknown look = `plain`.
static func part(look: String, what: String, plain: String) -> String:
	return String((cfg()["looks"] as Dictionary).get(look, {}).get(what, plain)) if look != "" else plain

# deck, trod: see Pen. A platform wider than two men passing (5.5 m) has no trodden line.
static func begin(zone: Depot6Zone, deck := Rect2(), trod := 0.0) -> Depot6GalleryPhoto:
	var g := Depot6GalleryPhoto.new()
	g._zone = zone
	g._pen = _new_pen()
	g._pen.under = zone.merge
	g._pen.lay(deck, trod)
	zone.merge = g._pen
	return g

# The buffer itself, for things that are no boxes (Depot6Rails).
func pen() -> Pen:
	return _pen

# One mesh of several things (all walkways of one hall, #896: fewer draw calls, also in every shadow pass): build one, pause(), resume()
# for the next, end() after the last. pause() notes which corners belong to `part`, for the tests (meta "parts" of the mesh).
func pause(part_name: String) -> void:
	_zone.merge = _pen.under
	_pen.parts[part_name] = Vector2i(_pen.noted, _pen.v.size())
	_pen.noted = _pen.v.size()

func resume(deck := Rect2(), trod := 0.0) -> void:
	_zone.merge = _pen
	_pen.lay(deck, trod)

func end(mesh_name: String) -> void:
	_zone.merge = _pen.under
	if _pen.v.is_empty():
		return
	var lo := _pen.v[0]
	var hi := _pen.v[0]
	for p in _pen.v:
		lo = lo.min(p)
		hi = hi.max(p)
	var centre := (lo + hi) * 0.5
	_zone.custom_meshes.append({"mesh": _pen.mesh(centre), "pos": centre, "radius": (hi - lo).length() * 0.5, "tris": _pen.v.size() / 3, "name": mesh_name})

# A ladder (scripts/ladder.gd) is built from boxes of 24 corners each: the same boxes again, with the gallery's material.
static func ladder(l: Node3D) -> void:
	var mi := l.get_node("Rails") as MeshInstance3D
	var pen := _new_pen()
	var pts: PackedVector3Array = mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for i in range(0, pts.size(), 24):
		var lo := pts[i]
		var hi := pts[i]
		for j in 24:
			lo = lo.min(pts[i + j])
			hi = hi.max(pts[i + j])
		pen.add(lo, hi, pen.kinds.find("ladder"))
	mi.mesh = pen.mesh(Vector3.ZERO)
	mi.material_override = null

static func _new_pen() -> Pen:
	var p := Pen.new()
	p.kinds = cfg()["kinds"]
	return p

static func _stack() -> Texture2DArray:
	var imgs: Array[Image] = []
	for f: String in cfg()["pictures"]:
		var img := (load(TEX + f + ".png") as Texture2D).get_image()
		img.clear_mipmaps()
		for i in 4:
			var one := img.get_region(Rect2i((i % 2) * PIC, i / 2 * PIC, PIC, PIC))
			one.convert(Image.FORMAT_RGB8)
			one.generate_mipmaps()
			imgs.append(one)
	var stack := Texture2DArray.new()
	stack.create_from_images(imgs)
	return stack

static func look_material() -> ShaderMaterial:
	if _mat == null:
		var c := cfg()
		_mat = ShaderMaterial.new()
		_mat.shader = SHADER
		_mat.set_shader_parameter("pics", _stack())
		_mat.set_shader_parameter("paint", (c["paint"] as Array).map(func(f: String) -> Texture2D: return load(TEX + f + ".png")))
		_mat.set_shader_parameter("masks", load(TEX + "wall_masks.png"))
		_mat.set_shader_parameter("hall_masks", load(TEX + "hall_masks.png"))
		for k: String in c["wear"]:
			_mat.set_shader_parameter(k, float(c["wear"][k]))
		var d: Dictionary = GameData.load_data("depot6/interiors")["halls"]["halaLok"]["booth"]
		_mat.set_shader_parameter("booth", Vector4(float(d["x0"]), float(d["z0"]), float(d["x1"]), float(d["z1"])))
		_mat.set_shader_parameter("floor_y", float(d["floor"]))
		_mat.set_shader_parameter("door", Vector2(float(d["doorC"]), float(d["doorW"]) * 0.5))
	return _mat

# Dirty panes: one file's worth of grime over glass you can still see through.
static func glass_material() -> ShaderMaterial:
	if _glass == null:
		var c: Dictionary = cfg()["glass"]
		_glass = ShaderMaterial.new()
		_glass.shader = GLASS
		_glass.set_shader_parameter("grime", load(TEX + "hall_paint_dirty.png"))
		_glass.set_shader_parameter("masks", load(TEX + "wall_masks.png"))
		for k: String in c:
			_glass.set_shader_parameter(k, float(c[k]))
		var d: Dictionary = GameData.load_data("depot6/interiors")["halls"]["halaLok"]["booth"]
		_glass.set_shader_parameter("pane", Vector4(float(d["x0"]), float(d["floor"]) + float(d["sillH"]), (float(d["x1"]) - float(d["x0"])) / roundf((float(d["x1"]) - float(d["x0"])) / float(d["mullionEvery"])), float(d["floor"]) + float(d["glassTop"])))
	return _glass
