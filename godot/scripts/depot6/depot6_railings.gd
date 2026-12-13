# Depot 6 handrails (#464) as see-through quads, not bars (docs/DEPOT6_BUILD.md 3.6): one vertical quad per rail piece
# with a small alpha-tested texture (handrail, knee rail, toe board, a post every tile), drawn from both sides. The
# collider is a thin solid box of the same size, so nobody walks off a walkway. Quads are merged into one mesh per
# map chunk and switched off by distance like the zones.
class_name Depot6Railings
extends RefCounted

const TEX := 64          # texture size in pixels
const TILE := 1.2        # metres of railing per texture tile (one post per tile)

var chunk := 40.0
var _quads := {}         # chunk key -> PackedVector3Array (4 corners per quad, then uv in _uvs)
var _uvs := {}
var quads := 0

static var _material: StandardMaterial3D

# A rail box (x0..x1, y0..y1, z0..z1, thin in x or z) with the rectangles `cuts` taken out of its footprint.
func add(zone: Depot6Zone, x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, cuts: Array = []) -> void:
	var tmp := Depot6Zone.new("tmp", zone.cfg, 0.0)
	tmp.box_cut(x0, x1, y0, y1, z0, z1, "", cuts)
	for b in tmp.boxes:
		zone.boxes.append(b)
		var c: Vector3 = b[0]
		var s: Vector3 = b[1]
		if s.x >= s.z:  # runs along x: the quad lies in the plane z = centre
			_quad(Vector3(c.x - s.x * 0.5, c.y - s.y * 0.5, c.z), Vector3(s.x, 0.0, 0.0), s.y)
		else:
			_quad(Vector3(c.x, c.y - s.y * 0.5, c.z - s.z * 0.5), Vector3(0.0, 0.0, s.z), s.y)

func _quad(o: Vector3, along: Vector3, h: float) -> void:
	var mid := o + along * 0.5
	var key := "%d|%d" % [floori(mid.x / chunk), floori(mid.z / chunk)]
	if not _quads.has(key):
		_quads[key] = PackedVector3Array()
		_uvs[key] = PackedVector2Array()
	var u := along.length() / TILE
	var up := Vector3(0.0, h, 0.0)
	var pts: PackedVector3Array = _quads[key]  # packed arrays are copied on read: append, then store back
	var uvs: PackedVector2Array = _uvs[key]
	pts.append_array([o, o + along, o + along + up, o + up])
	uvs.append_array([Vector2(0, 1), Vector2(u, 1), Vector2(u, 0), Vector2(0, 0)])
	_quads[key] = pts
	_uvs[key] = uvs
	quads += 1

func finish(parent: Node3D, range_end: float, margin: float) -> void:
	var node := Node3D.new()
	node.name = "Railings"
	parent.add_child(node)
	for key in _quads:
		var pts: PackedVector3Array = _quads[key]
		var uvs: PackedVector2Array = _uvs[key]
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var lo := Vector3(INF, INF, INF)
		var hi := -lo
		for q in range(0, pts.size(), 4):
			var n := (pts[q + 1] - pts[q]).cross(pts[q + 3] - pts[q]).normalized()
			for i in [0, 1, 2, 0, 2, 3]:
				st.set_normal(n)
				st.set_uv(uvs[q + i])
				st.add_vertex(pts[q + i])
				lo = lo.min(pts[q + i])
				hi = hi.max(pts[q + i])
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = material()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if range_end > 0.0:
			mi.visibility_range_end = range_end + margin + (hi - lo).length() * 0.5
		node.add_child(mi)

# Dark steel (palette STEEL_DARK through Depot6Merge) with the railing pattern as an alpha mask, both faces drawn.
static func material() -> StandardMaterial3D:
	if _material != null:
		return _material
	var base := Depot6Merge.material("STEEL_DARK")
	var m := StandardMaterial3D.new()
	m.albedo_color = base.albedo_color
	m.roughness = base.roughness
	m.albedo_texture = ImageTexture.create_from_image(_pattern())
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.5
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_material = m
	return m

# White where there is steel, clear elsewhere: handrail on top, knee rail at half height, toe board, one post at the left.
static func _pattern() -> Image:
	var img := Image.create(TEX, TEX, false, Image.FORMAT_RGBA8)
	img.fill(Color(1, 1, 1, 0))
	var steel := Color(1, 1, 1, 1)
	img.fill_rect(Rect2i(0, 0, TEX, 5), steel)           # handrail
	img.fill_rect(Rect2i(0, TEX / 2 - 2, TEX, 3), steel)  # knee rail
	img.fill_rect(Rect2i(0, TEX - 7, TEX, 7), steel)      # toe board
	img.fill_rect(Rect2i(0, 0, 4, TEX), steel)            # post
	return img
