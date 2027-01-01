# Everything on the kloszard that is not his coat (#1237): sack, straps, scarf, head, beard, hat, hands, trousers, boots, plastic
# bag. Same method as the coat (bum_coat.gd): one picture with a place of its own for every part, at 256 px to the metre, in two
# layers, greys multiplied by the part's flat colour and dirt laid over it; painted by bum_kit_art.gd, baked by
# tools/bake_bum_coat.gd. Here: where each part lies on the picture, and how its box, cylinder or ball is wrapped in it.
# The shapes come from bum_figure.gd and bum_ride_pose.gd, but for his legs and boots, built here for both (thigh, shin, boot, sole). Edges that must be ragged (beard, scarf, cuffs, fingers, corners of bags) are cut out in the picture.
extends RefCounted

const Coat := preload("res://scripts/npc/bum_coat.gd")
const G := preload("res://scripts/npc/guard_gfx.gd")

const CLOTH := "res://materials/bum/bum_kit.png"
const DIRT := "res://materials/bum/bum_kit_dirt.png"
const SIZE := Vector2i(512, 640)
const PPM := 256.0
const PAD := 12          # round things: the picture goes on past the seam at the back, for triangles that cross it

# A box unrolled: its left, front, right and back in a row; round things: the front in the middle.
const LEGS := [Rect2i(0, 0, 168, 198), Rect2i(172, 0, 168, 198)]   # his left, his right; down from the hip
const LEG_LONG := 0.76
const BAG := Rect2i(344, 0, 164, 62)
const BAG_TOP := Rect2i(344, 64, 52, 32)
const KNEE := Rect2i(400, 64, 40, 34)
const BOTTLE := Rect2i(444, 64, 64, 58)
const BOOT_TOPS := [Rect2i(344, 100, 42, 78), Rect2i(390, 100, 42, 78)]
const SKIN := Rect2i(436, 126, 44, 44)
const FINGERS := Rect2i(484, 126, 22, 64)
const PEAK := Rect2i(432, 172, 50, 26)
const SACK := Rect2i(0, 202, 308, 118)
const SACK_TOP := Rect2i(312, 202, 98, 57)
const SACK_LOW := Rect2i(412, 202, 98, 57)
const SACK_NECK := Rect2i(312, 261, 160, 32)
const SACK_MOUTH := Rect2i(476, 261, 32, 32)
const RAG := Rect2i(312, 295, 98, 14)
const HEAD := Rect2i(0, 322, 226, 92)
const BEARD := Rect2i(230, 322, 180, 49)
const BEARD_LOW := Rect2i(414, 322, 52, 39)
const MOUSTACHE := Rect2i(414, 363, 72, 9)
const HAIR := Rect2i(230, 373, 170, 23)
const EYE := Rect2i(488, 322, 16, 10)
const DARK := Rect2i(488, 334, 16, 10)
const BROW := Rect2i(468, 346, 40, 12)
const NOSE := Rect2i(414, 375, 56, 18)
const NOSE_LOW := Rect2i(474, 375, 14, 16)
const KNIT := Rect2i(0, 416, 240, 39)
const BRIM := Rect2i(0, 457, 240, 13)
const CAP := Rect2i(0, 472, 240, 18)
const HAT_TOP := Rect2i(244, 398, 80, 80)
const SCARF := Rect2i(244, 480, 232, 26)
const SCARF_TAIL := Rect2i(328, 398, 61, 77)
const SCARF_TOP := Rect2i(392, 398, 70, 70)
const HANDS := Rect2i(0, 492, 174, 20)
const BOOTS := [Rect2i(0, 514, 236, 31), Rect2i(0, 558, 236, 31)]
const SOLES := [Rect2i(0, 546, 236, 10), Rect2i(0, 590, 236, 10)]
const STRAPS := [Rect2i(240, 510, 13, 128), Rect2i(256, 510, 13, 128), Rect2i(272, 510, 13, 128), Rect2i(288, 510, 13, 128)]
const OVERS := [Rect2i(304, 510, 13, 102), Rect2i(320, 510, 13, 102)]
const HANDLES := Rect2i(336, 510, 24, 30)
const BOOT_LOW := Rect2i(364, 510, 42, 78)

## Every piece, for the test: none lies on another, no triangle reaches out of its own.
static func pieces() -> Array:
	return [BAG, BAG_TOP, KNEE, BOTTLE, SKIN, FINGERS, PEAK, SACK, SACK_TOP, SACK_LOW, SACK_NECK, SACK_MOUTH, RAG, HEAD, BEARD,
			BEARD_LOW, MOUSTACHE, HAIR, EYE, DARK, BROW, NOSE, NOSE_LOW, KNIT, BRIM, CAP, HAT_TOP, SCARF, SCARF_TAIL, SCARF_TOP,
			HANDS, HANDLES, BOOT_LOW] + LEGS + BOOT_TOPS + BOOTS + SOLES + STRAPS + OVERS

# ---- putting a part on the picture ----

static func _on(mi: Node3D, way: Callable) -> MeshInstance3D:
	return Coat.dress(mi as MeshInstance3D, way, true)

# A share (0..1, 0..1) of a piece, kept off its very edge so that a neighbour never shows.
static func _in(r: Rect2i, x: float, y: float) -> Vector2:
	return Vector2(r.position) + Vector2(0.5, 0.5) + Vector2(clampf(x, 0.0, 1.0), clampf(y, 0.0, 1.0)) * Vector2(r.size - Vector2i.ONE)

static func _size(mi: Node3D) -> Vector3:
	return (mi as MeshInstance3D).mesh.get_aabb().size

## A box: the strip round it, its top and its bottom, each stretched over the whole piece. keep > 0: that many metres at the
## lower edge keep their true size, the rest is stretched (beards of three lengths on one picture).
static func box(mi: Node3D, sides: Rect2i, top: Rect2i, low: Rect2i, keep := 0.0) -> MeshInstance3D:
	var back := mi.transform.affine_inverse()
	var size := _size(mi)
	return _on(mi, func(p: Vector3, n: Vector3, _mid: Vector3) -> Vector2:
		var q := back * p
		var to := back.basis * n
		if absf(to.y) > 0.7 * to.length():
			return _in(top if to.y > 0.0 else low, q.x / size.x + 0.5, q.z / size.z + 0.5)
		var u := 0.0
		if absf(to.z) > absf(to.x):
			u = q.x if to.z > 0.0 else size.x + size.z - q.x
		else:
			u = (size.x + size.z) / 2.0 - q.z if to.x > 0.0 else -(size.x + size.z) / 2.0 + q.z
		var down := 0.5 - q.y / size.y
		if keep > 0.0:
			var up := (1.0 - down) * size.y
			var all := sides.size.y / PPM
			down = 1.0 - (up if up < keep else remap(up, keep, size.y, keep, all)) / all
		return _in(sides, (u + size.x / 2.0 + size.z) / (2.0 * (size.x + size.z)), down))

## A cylinder or a ball standing along its own y: the strip round it, and a round piece for its flat ends.
static func round_it(mi: Node3D, sides: Rect2i, ends: Rect2i, pad := PAD) -> MeshInstance3D:
	var back := mi.transform.affine_inverse()
	var size := _size(mi)
	var ball: bool = ends.size == Vector2i.ZERO
	return _on(mi, func(p: Vector3, n: Vector3, mid: Vector3) -> Vector2:
		var q := back * p
		var to := back.basis * n
		if not ball and absf(to.y) > 0.9 * to.length():
			return _in(ends, q.x / size.x + 0.5, q.z / size.z + 0.5)
		if ball and absf(to.y) > 0.93 * to.length():       # the top of the head, under the hat: no star there either
			return _in(SKIN, 0.5 + q.x * PPM / SKIN.size.x, 0.5 + q.z * PPM / SKIN.size.y)
		var x := _turned(q, back * mid) * (sides.size.x - 2.0 * pad) + pad
		return _in(sides, x / sides.size.x, 0.5 - q.y / size.y))

# How far round it a point is, 0.5 = the front; on the same side of the seam as its triangle.
static func _turned(q: Vector3, mid: Vector3) -> float:
	var a := atan2(mid.x, mid.z)
	if Vector2(q.x, q.z).length() > 0.002:
		a += angle_difference(a, atan2(q.x, q.z))
	return a / TAU + 0.5

## A small bit cut from the middle of a piece at its true size, whichever way a face looks.
static func cut(mi: Node3D, r: Rect2i) -> MeshInstance3D:
	var back := mi.transform.affine_inverse()
	return _on(mi, func(p: Vector3, n: Vector3, _mid: Vector3) -> Vector2:
		var q := back * p
		var to := (back.basis * n).abs()
		var at := Vector2(q.x, -q.y)
		if to.y > to.x and to.y > to.z:
			at = Vector2(q.x, q.z)
		elif to.x > to.z:
			at = Vector2(q.z, -q.y)
		return _in(r, 0.5 + at.x * PPM / r.size.x, 0.5 + at.y * PPM / r.size.y))

## A flat thing seen from its front: that whole piece on the front and the back; its thin edges take the piece's own rim.
static func flat(mi: Node3D, r: Rect2i, lying := false) -> MeshInstance3D:
	var back := mi.transform.affine_inverse()
	var size := _size(mi)
	return _on(mi, func(p: Vector3, _n: Vector3, _mid: Vector3) -> Vector2:
		var q := back * p
		return _in(r, q.x / size.x + 0.5, q.z / size.z + 0.5 if lying else 0.5 - q.y / size.y))

## An eye: the box stands out of the face, so its front is the eye and its sides are the face going on over its edges (HEAD at
## their true size). at = where the box will stand on the head.
static func eye(mi: Node3D, at: Vector3) -> MeshInstance3D:
	var size := _size(mi)
	return _on(mi, func(p: Vector3, n: Vector3, _mid: Vector3) -> Vector2:
		if n.z > 0.7:
			return _in(EYE, p.x / size.x + 0.5, 0.5 - p.y / size.y)
		var deep := (size.z / 2.0 - p.z) * PPM
		var px := Vector2(0.5 + atan2(at.x + p.x, at.z) / TAU, 0.5 - (at.y + p.y) / 0.30) * Vector2(HEAD.size)
		if absf(n.x) > 0.7:            # the temple, past the dark of the socket
			px.x += (deep + 8.0) * signf(n.x)
		elif absf(n.y) > 0.7:          # the black under the edge of his hat
			px.y -= (deep + 9.0) * signf(n.y)
		return _in(HEAD, px.x / HEAD.size.x, px.y / HEAD.size.y))

## A trouser leg hanging down -y; from = metres from the hip to this part's own joint, scale = its cloth to the picture's.
static func leg(mi: Node3D, side: float, from := 0.0, scale := 1.0) -> MeshInstance3D:
	var r: Rect2i = LEGS[0 if side > 0.0 else 1]
	return _on(mi, func(p: Vector3, n: Vector3, mid: Vector3) -> Vector2:
		if absf(n.y) > 0.85:     # the end of the cylinder, the top of the ball, seen at the bent knee: plain cloth, not a star of the bald spot
			return _in(r, 0.5 + p.x * PPM / r.size.x, 0.28 + p.z * PPM / r.size.y)
		var x := _turned(p, mid) * (r.size.x - 2.0 * PAD) + PAD
		return _in(r, x / r.size.x, (from - p.y * scale) * PPM / r.size.y))

## Fingers shut round a grip that lies along z: side by side across the piece, round the grip down it.
static func fingers(mi: Node3D, side: float) -> MeshInstance3D:
	return _on(mi, func(p: Vector3, n: Vector3, mid: Vector3) -> Vector2:
		if absf(n.z) > 0.9:      # the side of the finger
			return _in(SKIN, 0.5 + p.x * PPM / SKIN.size.x, 0.5 + p.y * PPM / SKIN.size.y)
		var a := atan2(mid.x * side, mid.y)
		if Vector2(p.x, p.y).length() > 0.005:
			a += angle_difference(a, atan2(p.x * side, p.y))
		return _in(FINGERS, p.z / 0.078 + 0.5, a / (TAU * 1.18) + 0.5))

# ---- shapes that are not a box (#1237, stage 3) ----

## The same box or ball with its corners moved: how = corner -> corner, in the mesh's own space.
static func shaped(mi: MeshInstance3D, how: Callable) -> MeshInstance3D:
	var v: PackedVector3Array = mi.mesh.get_meta("arrays")[0]
	var out := [PackedVector3Array(), PackedVector3Array()]
	for i in range(0, v.size(), 3):
		var t := [how.call(v[i]), how.call(v[i + 1]), how.call(v[i + 2])]
		var n: Vector3 = (t[2] - t[0]).cross(t[1] - t[0]).normalized()
		out[0].append_array(t)
		out[1].append_array([n, n, n])
	var solid := _solid(out, (mi.material_override as StandardMaterial3D).albedo_color)
	mi.mesh = solid.mesh
	solid.free()
	return mi

## A rounded, eight-sided body: rows = [height, half width, front, back] from the lowest up, closed on top if lidded.
const RIM := [Vector2(0.72, 1.0), Vector2(1.0, 0.5), Vector2(1.0, -0.5), Vector2(0.72, -1.0), Vector2(-0.72, -1.0), Vector2(-1.0, -0.5), Vector2(-1.0, 0.5), Vector2(-0.72, 1.0)]

static func barrel(rows: Array, colour: Color, lidded: bool, dip := Callable()) -> MeshInstance3D:
	var at := func(u: float, i: int) -> Vector3:
		var q: Vector2 = RIM[roundi(u * 8.0) % 8]
		var row: Array = rows[i]
		var p := Vector3(q.x * float(row[1]), float(row[0]), q.y * float(row[2]) if q.y > 0.0 else -q.y * float(row[3]))
		return dip.call(p, i) if dip.is_valid() else p
	var mesh := [PackedVector3Array(), PackedVector3Array()]
	var skins := [G.sheet(8, range(rows.size()), at, colour)]
	if lidded:
		skins.append(G.lid(range(8).map(func(i: int) -> Vector3: return at.call(i / 8.0, rows.size() - 1)), Vector3(0.0, float(rows[-1][0]) + 0.01, 0.0), colour, true))
	for part: MeshInstance3D in skins:
		for k in 2:
			mesh[k].append_array(part.mesh.get_meta("arrays")[k])
		part.free()
	return _solid(mesh, colour)

## A patch that lies on a round limb and bends with it. round_at: height -> Vector2(half width, front) of the limb there;
## it reaches `half` radians to both sides of the front, from `low` up to `top`, sheared by `tilt`.
static func patch(round_at: Callable, half: float, low: float, top: float, tilt: float, colour: Color) -> MeshInstance3D:
	const ROWS := 4
	const COLS := 3
	return G.sheet(COLS, range(ROWS + 1), func(u: float, i: int) -> Vector3:
		var a := (u * 2.0 - 1.0) * half
		var y := lerpf(low, top, float(i) / ROWS) + sin(a) * 0.08 * tan(tilt)
		var off := 0.003 if i in [0, ROWS] or u < 0.01 or u > 0.99 else 0.006
		var r: Vector2 = round_at.call(y)
		return Vector3(sin(a) * (r.x + off), y, cos(a) * (r.y + off)), colour)

## The place of such a patch on its piece of a picture.
static func on_patch(r: Rect2i, half: float, low: float, top: float, tilt: float) -> Callable:
	return func(p: Vector3, _n: Vector3, _mid: Vector3) -> Vector2:
		var a := atan2(p.x, p.z)
		return _in(r, a / half / 2.0 + 0.5, 1.0 - (p.y - sin(a) * 0.08 * tan(tilt) - low) / (top - low))

## The patch on a knee; the shin turns under the thigh, so it lies on the shin, over the round of the knee.
static func knee_patch(long: float, r: float, tilt: float, colour: Color) -> MeshInstance3D:
	const HALF := 0.66
	var on := func(y: float) -> Vector2:
		var s := -y / long
		for i in range(1, SHIN_ROWS.size()):
			if s <= SHIN_ROWS[i][0]:
				var t := inverse_lerp(SHIN_ROWS[i - 1][0], SHIN_ROWS[i][0], s)
				return Vector2(lerpf(SHIN_ROWS[i - 1][1], SHIN_ROWS[i][1], t), lerpf(SHIN_ROWS[i - 1][2], SHIN_ROWS[i][2], t)) * r
		return Vector2.ONE * r
	return _on(patch(on, HALF, -0.078, 0.030, tilt, colour), on_patch(KNEE, HALF, -0.078, 0.030, tilt))

## A nose: a narrow bridge, a blunt tip, its wings lying on the face.
static func nose(colour: Color) -> MeshInstance3D:
	# [height, half width in front, at the face, how far the front stands out], from below up
	const ROWS := [[-0.030, 0.013, 0.026, 0.022], [-0.013, 0.0165, 0.025, 0.035], [0.010, 0.0105, 0.019, 0.017], [0.044, 0.0085, 0.015, 0.001]]
	var at := func(u: float, i: int) -> Vector3:
		var c := roundi(u * 3.0)
		var row: Array = ROWS[i]
		return Vector3((-1.0 if c < 2 else 1.0) * float(row[2] if c in [0, 3] else row[1]), row[0], -0.03 if c in [0, 3] else row[3])
	var mesh := [PackedVector3Array(), PackedVector3Array()]
	for part: MeshInstance3D in [G.sheet(3, range(4), at, colour), G.tri_mesh(range(4).map(func(c: int) -> Vector3: return at.call(c / 3.0, 0)), [0, 2, 1, 0, 3, 2], colour)]:
		for k in 2:
			mesh[k].append_array(part.mesh.get_meta("arrays")[k])
		part.free()
	return box(_solid(mesh, colour), NOSE, NOSE_LOW, NOSE_LOW)

# ---- his legs and boots (#1237, stage 3) ----
# One shape for the walking and the riding leg; only the lengths and thicknesses differ. The joints are where they always were:
# a part hangs down -y from its own joint, its front at +z. Rows: [share of the length below the joint (minus = above it),
# half width, front, back (in leg radii), how far its front sags (radii)].

const THIGH_ROWS := [[-0.215, 0.50, 0.46, 0.62, 0.0], [-0.13, 0.95, 0.86, 1.06, 0.0], [0.02, 1.13, 1.06, 1.27, 0.0], [0.26, 1.11, 1.08, 1.17, 0.0],
		[0.62, 0.95, 0.97, 0.94, 0.0], [0.88, 0.80, 0.86, 0.76, 0.0], [1.0, 0.72, 0.74, 0.70, 0.0]]
# The round of the knee, the calf, the narrow shin, then the cloth piled up on the boot in two rolls, and the hem over its shaft
const SHIN_ROWS := [[-0.115, 0.50, 0.62, 0.40, 0.0], [-0.06, 0.78, 0.88, 0.62, 0.0], [0.02, 0.86, 0.98, 0.72, 0.0], [0.13, 0.80, 0.82, 0.78, 0.0], [0.32, 0.78, 0.69, 0.90, 0.0],
		[0.64, 0.66, 0.62, 0.74, 0.0], [0.75, 0.68, 0.70, 0.74, 0.14], [0.805, 0.84, 0.95, 0.84, 0.22], [0.85, 0.71, 0.74, 0.72, 0.16], [0.915, 0.86, 1.00, 0.92, 0.13], [0.968, 0.74, 0.84, 0.84, 0.05]]

# A leg's part from its rows, closed at both ends (bare = open at the upper and lower end of a thigh that nobody sees); side +1 = his left: the rolls lean differently on the two legs.
static func _limb(rows: Array, long: float, r: float, cols: int, side: float, bare := false) -> MeshInstance3D:
	var at := func(u: float, i: int) -> Vector3:
		var row: Array = rows[rows.size() - 1 - i]
		var a := u * TAU + PI                     # from the seam at the back
		var lean := float(row[4]) * (cos(a - side * 0.9) + 0.45 * sin(a * 2.0 + side))
		return Vector3(sin(a) * float(row[1]) * r, -float(row[0]) * long - lean * r, cos(a) * float(row[2] if cos(a) > 0.0 else row[3]) * r)
	var mesh := [PackedVector3Array(), PackedVector3Array()]
	var ring := func(i: int) -> Array: return range(cols).map(func(c: int) -> Vector3: return at.call(float(c) / cols, i))
	var last := rows.size() - 1
	var skins := [G.sheet(cols, range(rows.size()), at, Palette.BUM_TROUSERS)]
	if not bare:
		skins.append_array([G.lid(ring.call(last), Vector3(0.0, -float(rows[0][0]) * long + 0.06 * r, 0.0), Palette.BUM_TROUSERS, true),
			G.lid(ring.call(0), Vector3(0.0, -float(rows[last][0]) * long + 0.15 * r, 0.0), Palette.BUM_TROUSERS, false)])
	for part: MeshInstance3D in skins:
		for k in 2:
			mesh[k].append_array(part.mesh.get_meta("arrays")[k])
		part.free()
	return _solid(mesh, Palette.BUM_TROUSERS)

static func _solid(mesh: Array, colour: Color) -> MeshInstance3D:
	var out := MeshInstance3D.new()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = mesh[0]
	arrays[Mesh.ARRAY_NORMAL] = mesh[1]
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	m.set_meta("arrays", mesh)
	out.mesh = m
	out.material_override = G.mat(colour)
	return out

## The thigh from the hip joint to the knee, its upper end the round of the buttock; side +1 = his left. coated = its upper end
## is always under the long coat and its lower one in the knee: both are left out.
static func thigh(long: float, r: float, side: float, cols: int, scale := 1.0, coated := false) -> MeshInstance3D:
	if coated:
		return leg(_limb(THIGH_ROWS.slice(2), long, r, cols, side, true), side, 0.0, scale)
	var up := -float(THIGH_ROWS[0][0])            # the cloth of a whole thigh goes over the round of the buttock too
	var all := long * scale
	return leg(_limb(THIGH_ROWS, long, r, cols, side), side, all * up / (1.0 + up), scale / (1.0 + up))

## The knee, the shin and the cloth piled on the boot; from = where the knee is on the picture.
static func shin(long: float, r: float, side: float, cols: int, from: float, scale := 1.0, coarse := false) -> MeshInstance3D:
	var rows := SHIN_ROWS.duplicate()
	if coarse:
		rows.remove_at(3)
	return leg(_limb(rows, long, r, cols, side), side, from, scale)

# The seat of his trousers between the two thighs, round behind, flat on the leather; from the hip joints' height.
const SEAT_ROWS := [[-0.92, 1.0, 1.00, 1.00, 0.0], [-0.42, 1.50, 1.05, 1.55, 0.0], [0.25, 1.68, 1.10, 1.62, 0.0], [0.85, 1.45, 0.95, 1.38, 0.0], [1.13, 1.05, 0.75, 1.05, 0.0]]

static func seat() -> MeshInstance3D:
	return leg(_limb(SEAT_ROWS, 0.10, 0.10, 9, 1.0), 1.0, 0.125)

# The boot from the heel to the toe, in metres from the ankle, for a sole BOOT_SIZE: [z, half width at the sole, half width and height
# where the side turns into the top, height of the flat of the top, how far the middle lies towards the other foot].
const BOOT_SIZE := Vector2(0.130, 0.290)
const BOOT_MID := 0.040       # the middle of the sole is this far ahead of the ankle
const SOLE_LOW := -0.1125
const SOLE_TOP := -0.0875     # 2.5 cm of sole
const BOOT_TOP := 0.040
const BOOT_ROWS := [[-0.101, 0.026, 0.022, -0.045, -0.032, 0.000], [-0.084, 0.044, 0.036, -0.020, 0.004, 0.000], [-0.040, 0.046, 0.040, 0.010, 0.036, 0.000], [0.022, 0.046, 0.038, 0.004, 0.032, 0.000],
		[0.066, 0.053, 0.042, -0.030, -0.006, 0.002], [0.110, 0.060, 0.049, -0.054, -0.036, 0.002], [0.152, 0.053, 0.044, -0.060, -0.045, 0.006], [0.178, 0.031, 0.025, -0.068, -0.060, 0.010]]
# The sole: [z, half width, height of its underside over the ground, towards the other foot]: a heel, the waist before it, the tread, the toe turned up.
const SOLE_ROWS := [[-0.105, 0.030, 0.0, 0.0], [-0.088, 0.048, 0.0, 0.0], [-0.036, 0.049, 0.0, 0.0], [-0.032, 0.049, 0.012, 0.0], [0.028, 0.048, 0.010, 0.0],
		[0.062, 0.057, 0.0, 0.002], [0.110, 0.0645, 0.0, 0.0005], [0.156, 0.057, 0.0, 0.006], [0.185, 0.034, 0.008, 0.010]]

# Rows of points joined into a skin, both ends closed. Every row goes round from his right, over the top, to his left.
static func _skin_over(rows: Array, colour: Color, closed: bool) -> MeshInstance3D:
	var pts := []
	var n: int = rows[0].size()
	for row: Array in rows:
		pts.append_array(row)
	var tris := []
	for i in rows.size() - 1:
		for c in n if closed else n - 1:
			var a := i * n + c
			var b := i * n + (c + 1) % n
			tris.append_array([a, a + n, b, b, a + n, b + n])
	var end := (rows.size() - 1) * n
	for c in range(1, n - 1):
		tris.append_array([0, c, c + 1, end, end + c + 1, end + c])
	return G.tri_mesh(pts, tris, colour)

## A boot without its sole for a sole of this size; side +1 = the left one.
static func boot(size: Vector2, side: float) -> MeshInstance3D:
	var k := Vector2(size.x / BOOT_SIZE.x, size.y / BOOT_SIZE.y)
	var rows := BOOT_ROWS.map(func(q: Array) -> Array:
		var z: float = BOOT_MID + (q[0] - BOOT_MID) * k.y
		return [[-q[1], SOLE_TOP], [-q[2], q[3]], [-q[2] * 0.45, q[4]], [q[2] * 0.45, q[4]], [q[2], q[3]], [q[1], SOLE_TOP]].map(func(c: Array) -> Vector3:
			return Vector3((c[0] - side * q[5]) * k.x, c[1], z)))
	var i := 0 if side > 0.0 else 1
	return _on(_skin_over(rows, Palette.GUARD_BOOTS, false), func(p: Vector3, n: Vector3, mid: Vector3) -> Vector2:
		if n.y > 0.55 and absf(mid.x) < 0.036 * k.x or n.y > 0.75:                                              # laces, tongue, the top of the toe
			return _in(BOOT_TOPS[i], p.x / size.x + 0.5, (p.z - BOOT_MID) / size.y + 0.5)
		return _in(BOOTS[i], _along(p, n, mid, k), (BOOT_TOP - p.y) / (BOOT_TOP - SOLE_TOP)))

static func sole(size: Vector2, side: float) -> MeshInstance3D:
	var k := Vector2(size.x / BOOT_SIZE.x, size.y / BOOT_SIZE.y)
	var rows := SOLE_ROWS.map(func(q: Array) -> Array:
		return [[-q[1], SOLE_LOW + q[2]], [-q[1], SOLE_TOP], [q[1], SOLE_TOP], [q[1], SOLE_LOW + q[2]]].map(func(c: Array) -> Vector3:
			return Vector3((c[0] - side * q[3]) * k.x, c[1], BOOT_MID + (q[0] - BOOT_MID) * k.y)))
	var r: Rect2i = SOLES[0 if side > 0.0 else 1]
	return _on(_skin_over(rows, Palette.GUARD_STUBBLE, true), func(p: Vector3, n: Vector3, mid: Vector3) -> Vector2:
		if absf(n.y) > 0.7:
			return _in(BOOT_LOW, p.x / size.x + 0.5, (p.z - BOOT_MID) / size.y + 0.5)
		return _in(r, _along(p, n, mid, k), (SOLE_TOP - p.y) / (SOLE_TOP - SOLE_LOW)))

# How far round the boot, 0.5 = the middle of the toe, 0 and 1 = the middle of the heel, his left side after the toe.
static func _along(p: Vector3, n: Vector3, mid: Vector3, k: Vector2) -> float:
	const TIP := 0.032
	const LONG := 0.292
	var u := 0.0
	if n.z > absf(n.x) * 1.5:
		u = p.x / k.x
	elif -n.z > absf(n.x) * 1.5:
		u = signf(mid.x) * (TIP * 2.0 + LONG) - p.x / k.x
	else:
		u = signf(mid.x) * (TIP + 0.185 - BOOT_MID - (p.z - BOOT_MID) / k.y)
	return 0.5 + u / (2.0 * (TIP * 2.0 + LONG))
