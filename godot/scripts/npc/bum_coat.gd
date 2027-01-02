# The kloszard's coat (#1237): how the flat picture of the whole garment is wrapped round the boxes, cylinders and cloth of
# bum_figure.gd (on foot) and bum_ride_pose.gd (in the saddle). One picture for both, laid out like a coat taken apart: the body
# unrolled from the front closing all the way round, two sleeves, shoulders seen from above, collar, pockets, lining. Every
# point of the cloth has its own place on it, so a stain is on the coat once, and stays where it was when he gets on the bike.
# Two layers, painted by bum_coat_art.gd, baked by tools/bake_bum_coat.gd, 512 px at 256 px to the metre (the bike: 300):
#   bum_coat.png       the cloth in greys (threads, folds, seams), multiplied by the friend's room colour
#   bum_coat_dirt.png  mud, grease, fading and patches in their own colours, laid over it (the material's "detail" layer)
extends RefCounted

const CLOTH := "res://materials/bum/bum_coat.png"
const DIRT := "res://materials/bum/bum_coat_dirt.png"
const SIZE := 512
const KIT_CLOTH := "res://materials/bum/bum_kit.png"        # bum_kit.gd
const KIT_DIRT := "res://materials/bum/bum_kit_dirt.png"
const KIT_SIZE := Vector2(512, 640)
const PPM := 256.0

# The body: its outline is that of the long coat's box, `u` = metres round it from the middle of the front towards his left.
const WIDE := 0.60
const DEEP := 0.38
const ROUND := 1.96
const TOP := 1.48        # the height in the figure at the strip's upper edge
const HEM := 0.60        # where the torn hem ends, whatever it hangs from
const BODY := Rect2i(0, 0, 512, 230)
# A sleeve: round it from the back seam to the back seam (the elbow's side in the middle), s = metres down from the shoulder joint.
const SLEEVES := [Rect2i(0, 234, 160, 190), Rect2i(164, 234, 160, 190)]   # his left, his right
const SLEEVE_PAD := 12   # the cloth goes on past the seam, for triangles that cross it
const SLEEVE_TOP := 0.10
const CROWNS := [Rect2i(0, 462, 48, 48), Rect2i(52, 462, 48, 48)]   # the round top of a sleeve, seen from above
const YOKE := Rect2i(330, 234, 170, 108)
const LINING := Rect2i(330, 346, 94, 64)
const POCKETS := [Rect2i(430, 346, 40, 40), Rect2i(430, 388, 40, 40)]
const PATCH := Rect2i(474, 346, 30, 30)
const COLLAR := Rect2i(0, 430, 512, 28)
const ZIP := Rect2i(504, 234, 8, 142)
const UNDER := [Rect2i(104, 460, 202, 52), Rect2i(310, 460, 202, 52)]   # the inside of the long coat: back half, front half
const UNDER_PPM := Vector2(250.0, 187.0)
const UNDER_TOP := 0.80       # its heights: over the highest tear...
const UNDER_MID := 0.740      # ...down to here close behind the hem (UNDER_WIDE)...
const UNDER_LOW := 0.726      # ...a hair under the lower edge of the skirt, at the back further in (under_edge)
const UNDER_WIDE := Vector2(0.322, 0.200)     # 8 mm inside the skirt: the strips hang between
const UNDER_HALF := Vector2(0.318, 0.198)     # the edge of its bottom
const UNDER_BACK := 0.18                     # the same at the back

static var _mats := {}

## The coat's material in one colour; colour null = the colours are in the vertices (merged parts); kit = the picture with the
## rest of him (bum_kit.gd) instead of the coat's.
static func material(colour: Variant, double_sided := false, kit := false) -> StandardMaterial3D:
	var key := "%s%s%s" % [colour, double_sided, kit]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		if colour == null:
			m.vertex_color_use_as_albedo = true
			m.vertex_color_is_srgb = true
		else:
			m.albedo_color = colour
		m.albedo_texture = load(KIT_CLOTH if kit else CLOTH)
		m.detail_enabled = true
		m.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MIX
		m.detail_albedo = load(KIT_DIRT if kit else DIRT)
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR   # the frayed hem
		m.alpha_scissor_threshold = 0.5
		m.roughness = 1.0
		m.metallic_specular = 0.0
		if double_sided:
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mats[key] = m
	return _mats[key]

## Lays a flat-coloured mesh of guard_gfx.gd on the picture. way: point, normal, middle of its triangle (in the mesh's
## parent's space) -> pixel on the picture.
static func dress(mi: MeshInstance3D, way: Callable, kit := false) -> MeshInstance3D:
	var sheet := KIT_SIZE if kit else Vector2(SIZE, SIZE)
	var old := mi.material_override as StandardMaterial3D
	var src: Array = mi.mesh.get_meta("arrays")
	var v: PackedVector3Array = src[0]
	var n: PackedVector3Array = src[1]
	var uv := PackedVector2Array()
	var turn := mi.basis.inverse().transposed()
	for i in range(0, v.size(), 3):
		var tri := [mi.transform * v[i], mi.transform * v[i + 1], mi.transform * v[i + 2]]
		var mid: Vector3 = (tri[0] + tri[1] + tri[2]) / 3.0
		for k in 3:
			uv.append((way.call(tri[k], (turn * n[i + k]).normalized(), mid) as Vector2) / sheet)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_TEX_UV] = uv
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.set_meta("arrays", [v, n, uv])
	mi.mesh = mesh
	mi.material_override = material(old.albedo_color, old.cull_mode == BaseMaterial3D.CULL_DISABLED, kit)
	mi.set_meta("coat", 2 if kit else 0)
	return mi

# ---- the ways round the garment ----

# Metres round the body from the middle of the front; q = place on the outline, 1 = its edge.
static func _round(q: Vector2) -> float:
	q /= maxf(maxf(absf(q.x), absf(q.y)), 0.0001)
	if q.y > 0.9999:
		return q.x * WIDE / 2.0
	if q.x > 0.9999:
		return WIDE / 2.0 + (1.0 - q.y) / 2.0 * DEEP
	if q.y < -0.9999:
		return WIDE / 2.0 + DEEP + (1.0 - q.x) / 2.0 * WIDE
	return -WIDE / 2.0 - (1.0 - q.y) / 2.0 * DEEP

static func _near(x: float, to: float, turn: float) -> float:
	return x - roundf((x - to) / turn) * turn

static func _on_top(p: Vector3) -> Vector2:
	return Vector2(YOKE.get_center()) + Vector2(p.x, p.z) * PPM

static func _under(p: Vector3) -> Vector2:
	return Vector2(LINING.get_center()) + Vector2(p.x, p.z) * 90.0

## The body. half: height -> Vector3(half width, front, back) of the part there; up: added to y to get the height in the figure.
static func body(half: Callable, up := 0.0) -> Callable:
	return func(p: Vector3, n: Vector3, mid: Vector3) -> Vector2:
		if absf(n.y) > 0.85:
			return _on_top(p) if n.y > 0.0 else _under(p)
		var at := func(a: Vector3) -> float:
			var h: Vector3 = half.call(a.y)
			return _round(Vector2(a.x / h.x, a.z / (h.y if a.z > 0.0 else h.z)))
		return Vector2(_near(at.call(p), at.call(mid), ROUND), TOP - p.y - up) * Vector2(BODY.size.x / ROUND, PPM)

static func box_body(w: float, d: float) -> Callable:
	return body(func(_y: float) -> Vector3: return Vector3(w, d, d) / 2.0)

## The skirt of the long coat, from the waist seam to its lower edge: shorter than the cloth, which is pressed together so
## that the muddy, frayed hem is at the edge of the sides and the back too.
static func skirt(w: float, d: float, top: float, low: float) -> Callable:
	var way := box_body(w, d)
	return func(p: Vector3, n: Vector3, mid: Vector3) -> Vector2:
		if n.y > 0.85:       # the ledge at the waist: the dark of the seam, no sunlit shoulder
			return way.call(Vector3(p.x, top - 0.01, p.z), Vector3.BACK, mid)
		var at: Vector2 = way.call(p, n, mid)
		if n.y > -0.85:
			at.y = (TOP - remap(p.y, low, top, HEM + 0.01, top)) * PPM
		return at

## A torn strip hanging in front, `low` = the height of its end: that end is the hem's frayed edge.
static func strip(low: float) -> Callable:
	return func(p: Vector3, n: Vector3, _mid: Vector3) -> Vector2:
		return _under(p) if absf(n.y) > 0.85 else Vector2(p.x * 0.68 * BODY.size.x / ROUND,   # the frayed part of the front
				 (TOP - HEM - (p.y - low)) * PPM)

## A piece of cloth of bum_ride_pose.gd hanging round the y axis: u = the coat's place at its middle, per_rad = metres of coat
## to a radian round it, low / next = its two lowest rows. The hem is frayed along the tears, whatever they are.
static func flap(u: float, middle: float, per_rad: float, low: float, next: float) -> Callable:
	return func(p: Vector3, _n: Vector3, _mid: Vector3) -> Vector2:
		var y := low if p.y < next - 0.001 else p.y
		return Vector2((u + angle_difference(middle, atan2(p.x, p.z)) * per_rad) * BODY.size.x / ROUND, (TOP - HEM - (y - low)) * PPM)

## The inside of the skirt on foot, sewn of a back and a front half (0, 1), each laid out flat from the seam between his legs to
## the rim and on up the inside of the hem.
static func under() -> Callable:
	return func(p: Vector3, _n: Vector3, mid: Vector3) -> Vector2:
		var at := Vector2(p.x, absf(p.z))
		if p.y > UNDER_LOW + 0.001:
			var q := at / UNDER_WIDE
			at = q * (UNDER_HALF if mid.z > 0.0 else Vector2(UNDER_HALF.x, UNDER_BACK)) + q.normalized() * ((0.042 if mid.z < 0.0 else 0.026) + maxf(0.0, p.y - UNDER_MID)) * 0.7      # pressed together: only its shade is seen
		var r: Rect2i = UNDER[0 if mid.z < 0.0 else 1]
		return Vector2(r.position) + Vector2(r.size.x / 2.0, 0.0) + at * UNDER_PPM

## A point of the edge of the bottom; q = the place on the outline, -1..1.
static func under_edge(q: Vector2) -> Vector3:
	return Vector3(q.x * UNDER_HALF.x, 0.0, q.y * (UNDER_HALF.y if q.y > 0.0 else UNDER_BACK))

## Gives the corners of a flat-faceted mesh of guard_gfx.gd other normals. way: point -> normal.
static func soften(mi: MeshInstance3D, way: Callable) -> MeshInstance3D:
	var src: Array = mi.mesh.get_meta("arrays")
	var n := PackedVector3Array()
	for p: Vector3 in src[0]:
		n.append(way.call(p))
	mi.mesh.set_meta("arrays", [src[0], n])
	return mi

static func lining(middle: float, low: float, next: float) -> Callable:
	return func(p: Vector3, _n: Vector3, _mid: Vector3) -> Vector2:
		var y := low if p.y < next - 0.001 else p.y
		return Vector2(LINING.get_center().x + angle_difference(middle, atan2(p.x, p.z)) * 24.0, LINING.end.y - (y - low) * PPM)

## What the flat end of a sleeve's part shows (a cylinder's lid, the top of a ball): laid on flat, never wrapped round its middle,
## which would be a star of wedges. INSIDE = it is in the next part, only a dark rim can show; CROWN = the shoulder; ELBOW = cloth.
enum End { INSIDE, CROWN, ELBOW }

## A sleeve hanging down -y; from = metres from the shoulder joint to this part's own, scale = its cloth to the coat's.
static func sleeve(side: float, from := 0.0, scale := 1.0, end := End.INSIDE) -> Callable:
	var i := 0 if side > 0.0 else 1
	var r: Rect2i = SLEEVES[i]
	return func(p: Vector3, n: Vector3, mid: Vector3) -> Vector2:
		if absf(n.y) > (0.6 if end == End.CROWN else 0.85):
			if end == End.INSIDE or n.y < 0.0:
				return Vector2(r.get_center().x, r.position.y + 160.0) + Vector2(p.x, p.z) * PPM * 0.6      # the black of the cuff
			if end == End.CROWN:
				return Vector2(CROWNS[i].get_center()) + Vector2(p.x, p.z) * PPM
			return Vector2(r.get_center().x + p.x * PPM, r.position.y + (from + SLEEVE_TOP + p.z) * PPM)
		var a := atan2(mid.x, mid.z)
		if Vector2(p.x, p.z).length() > 0.005:
			a = _near(atan2(p.x, p.z), a, TAU)
		var s := clampf(from - p.y * scale + SLEEVE_TOP, 0.004, r.size.y / PPM - 0.004)
		return Vector2(r.position) + Vector2(SLEEVE_PAD + (a / TAU + 0.5) * (r.size.x - 2 * SLEEVE_PAD), s * PPM)

static func collar(w: float, d: float) -> Callable:
	return func(p: Vector3, n: Vector3, mid: Vector3) -> Vector2:
		if absf(n.y) > 0.85:
			return _on_top(p)
		var u := _near(_round(Vector2(p.x / w, p.z / d) * 2.0), _round(Vector2(mid.x / w, mid.z / d) * 2.0), ROUND)
		return Vector2(u * COLLAR.size.x / ROUND, COLLAR.get_center().y - (p.y - 1.47) * PPM)

## A small thing sewn on the front: pocket, patch, zip. Its own piece of the picture from edge to edge.
static func sewn(r: Rect2i, at: Transform3D, size: Vector2) -> Callable:
	var back := at.affine_inverse()
	return func(p: Vector3, _n: Vector3, _mid: Vector3) -> Vector2:
		var q := back * p
		return Vector2(r.position) + Vector2(0.5, 0.5) + Vector2(q.x / size.x + 0.5, 0.5 - q.y / size.y) * Vector2(r.size - Vector2i.ONE)

# ---- in the saddle ----

## What GuardGfx.merge_parts does for the flat parts, for the coat: one mesh per pivot. Call it first and give the returned
## meshes to merge_parts as `skip`.
static func merge(root: Node3D, pivots: Array) -> Array:
	var groups := {}   # pivot -> [one-sided, double-sided] of the coat, then of the rest; each [vertices, normals, colours, places on the picture]
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if not mi.has_meta("coat"):
			continue
		var xf := mi.transform
		var pivot := mi.get_parent() as Node3D
		while pivot != root and not pivots.has(pivot):
			xf = pivot.transform * xf
			pivot = pivot.get_parent() as Node3D
		if not groups.has(pivot):
			groups[pivot] = []
			for _i in 4:
				groups[pivot].append([PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedVector2Array()])
		var src := mi.material_override as StandardMaterial3D
		var g: Array = groups[pivot][int(mi.get_meta("coat")) + (1 if src.cull_mode == BaseMaterial3D.CULL_DISABLED else 0)]
		var from: Array = mi.mesh.get_meta("arrays")
		var turn := xf.basis.inverse().transposed()
		for i in (from[0] as PackedVector3Array).size():
			g[0].append(xf * from[0][i])
			g[1].append((turn * from[1][i]).normalized())
			g[2].append(src.albedo_color)
		g[3].append_array(from[2])
		mi.get_parent().remove_child(mi)
		mi.free()
	var out := []
	for pivot: Node3D in groups:
		var mesh := ArrayMesh.new()
		for side in 4:
			var g: Array = groups[pivot][side]
			if g[0].is_empty():
				continue
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = g[0]
			arrays[Mesh.ARRAY_NORMAL] = g[1]
			arrays[Mesh.ARRAY_COLOR] = g[2]
			arrays[Mesh.ARRAY_TEX_UV] = g[3]
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			mesh.surface_set_material(mesh.get_surface_count() - 1, material(null, side % 2 == 1, side >= 2))
		var whole := MeshInstance3D.new()
		whole.name = "Coat"
		whole.mesh = mesh
		pivot.add_child(whole)
		out.append(whole)
	return out
