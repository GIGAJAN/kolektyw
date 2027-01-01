# Everything on the kloszard that is not his coat (#1237): sack, straps, scarf, head, beard, hat, hands, trousers, boots, plastic
# bag. Same method as the coat (bum_coat.gd): one picture with a place of its own for every part, at 256 px to the metre, in two
# layers, greys multiplied by the part's flat colour and dirt laid over it; painted by bum_kit_art.gd, baked by
# tools/bake_bum_coat.gd. Here: where each part lies on the picture, and how its box, cylinder or ball is wrapped in it.
# The shapes are not changed. Edges that must be ragged (beard, scarf, cuffs, fingers, corners of bags) are cut out in the picture.
extends RefCounted

const Coat := preload("res://scripts/npc/bum_coat.gd")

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

static func boot(mi: Node3D, side: float) -> MeshInstance3D:
	var i := 0 if side > 0.0 else 1
	return box(mi, BOOTS[i], BOOT_TOPS[i], BOOT_LOW)

static func sole(mi: Node3D, side: float) -> MeshInstance3D:
	return box(mi, SOLES[0 if side > 0.0 else 1], BOOT_LOW, BOOT_LOW)
