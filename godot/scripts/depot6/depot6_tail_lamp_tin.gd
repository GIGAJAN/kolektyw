# One old railway tail lantern of dented tin (#1135): a box with cut corners, a chimney with a cap, a wire handle over an iron hook, one round
# red glass in a rim. Its picture is painted here in code from palette colours, once for two lanterns (each its own rust), so a pair is ONE draw.
# Frame: the hook's nail at zero, x to the side, y up, z away from the wall. About 0.16 m wide and 0.29 m tall without the handle.
class_name Depot6TailLampTin
extends RefCounted

const Pen := preload("res://scripts/depot6/depot6_wagon_pen.gd")

const GLASS := 0.055       # radius of the glass
const MID := 0.078         # from the wall to the middle of the box
const HALF := Vector2(0.070, 0.060)
const CUT := 0.017         # the cut corners
const FOOT := -0.342
const BROW := -0.170       # where the roof starts
const EYE := -0.262        # height of the glass
const TOP := -0.060

const W := 256
const H := 128
# cells of one lantern (px); the second one lies 64 px lower
const BOX := Rect2i(0, 0, 160, 48)       # unrolled: 0 = the middle of the back, the glass in the middle
const ROOF := Rect2i(160, 0, 64, 32)
const LENS := Rect2i(224, 0, 32, 32)
const IRON := Rect2i(160, 32, 64, 24)    # rim, wire, hook, chimney

static var _mat: StandardMaterial3D

# Draws one lantern into `p` and its lit glass into `glow`, with the red on the boards of `wall` (null = nothing behind to catch it).
static func draw(p: Pen, glow: Pen, hook: Transform3D, tilt: float, rng_seed: int, wall: TriangleMesh, wash_m: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var shift := Vector2i(0, 64 * (rng_seed % 2))
	var home := p.xf
	p.xf = home * hook
	# the hook: a flat iron nailed to the wall and a bent finger
	var from := p.v.size()
	p.box(Vector3(-0.017, -0.055, 0.0), Vector3(0.017, 0.030, 0.006), "z")
	p.tube([Vector3(0, -0.012, 0.004), Vector3(0, -0.018, MID + 0.004), Vector3(0, 0.012, MID + 0.016)], 0.005, 4, true)
	_stamp(p, from, _cell(IRON, shift), Vector3.RIGHT, Vector3.UP)
	p.xf = home * hook * Transform3D(Basis(Vector3.BACK, tilt), Vector3.ZERO)
	_box(p, shift, rng)
	from = p.v.size()
	var at := Vector3(0, 0, MID)
	var bent := rng.randf_range(-0.010, 0.010)
	p.lathe(at, Vector3.UP, Vector3.BACK, [Vector2(0.032, -0.122), Vector2(0.030, -0.084), Vector2(0.046, -0.084), Vector2(0.042, -0.072), Vector2(0.0, TOP)], 7)
	# the wire handle, from ear to ear over the hook, knocked out of shape
	p.tube([Vector3(-HALF.x - 0.004, -0.196, MID), Vector3(-HALF.x - 0.010, -0.130, MID + bent), Vector3(-0.052, -0.050, MID - bent), Vector3(0, -0.013, MID), Vector3(0.050, -0.046 + bent, MID + bent),
		Vector3(HALF.x + 0.011, -0.128, MID), Vector3(HALF.x + 0.004, -0.196, MID)], 0.0032, 3)
	_stamp(p, from, _cell(IRON, shift), Vector3.RIGHT, Vector3.UP)
	# the rim round the glass
	from = p.v.size()
	var eye := Vector3(0, EYE, 0)
	p.lathe(eye, Vector3.BACK, Vector3.UP, [Vector2(0.066, MID + 0.045), Vector2(0.064, MID + 0.082), Vector2(GLASS, MID + 0.085), Vector2(GLASS, MID + 0.074)], 12, true)
	_stamp(p, from, _cell(IRON, shift), Vector3.RIGHT, Vector3.UP)
	from = p.v.size()
	var bulge: Array = [Vector2(GLASS + 0.001, MID + 0.074), Vector2(GLASS * 0.55, MID + 0.082), Vector2(0.0, MID + 0.084)]
	p.lathe(eye, Vector3.BACK, Vector3.UP, bulge, 12, true)
	_stamp(p, from, _cell(LENS, shift), Vector3.RIGHT, Vector3.UP)
	# ---- lit
	var far := glow.xf
	glow.xf = p.xf
	from = glow.v.size()
	glow.look = Vector2(0.0, rng.randf_range(0.0, TAU))
	glow.lathe(eye, Vector3.BACK, Vector3.UP, [Vector2(GLASS, MID + 0.0865), Vector2(0.0, MID + 0.0865)], 12, true)
	var middle := glow.xf * (eye + Vector3(0, 0, MID + 0.0865))
	for i in range(from, glow.v.size()):   # the shader grows the glass by its UV
		var q := glow.v[i] - middle
		glow.uv[i] = Vector2(q.dot(glow.xf.basis.x), q.dot(glow.xf.basis.y)) / GLASS
	if wall != null:
		glow.xf = far * hook
		glow.look = Vector2(1.0, glow.look.y)
		_wash(glow, hook, wall, wash_m)
	glow.xf = far
	p.xf = home

# The red on the boards, in small pieces: half a board high, and none where a board is missing, or it would hang in the hole.
static func _wash(glow: Pen, hook: Transform3D, wall: TriangleMesh, reach: float) -> void:
	var high := Depot6WreckParts.ROW * 0.5
	var row0 := floori((hook.origin.y + EYE - reach) / high)
	var wide := reach / 6.0
	for r in range(row0, ceili((hook.origin.y + EYE + reach) / high)):
		var y0 := r * high - hook.origin.y
		for k in range(-6, 6):
			var x0 := k * wide
			var hit := wall.intersect_ray(hook * Vector3(x0 + wide * 0.5, y0 + high * 0.5, 0.2), -hook.basis.z)
			if hit.is_empty() or absf((hook.affine_inverse() * (hit["position"] as Vector3)).z) > 0.02:
				continue
			var c: Array[Vector2] = [Vector2(x0, y0), Vector2(x0 + wide, y0), Vector2(x0 + wide, y0 + high), Vector2(x0, y0 + high)]
			for t: Array in [[0, 1, 2], [0, 2, 3]]:
				var v: Array[Vector3] = []
				for i: int in t:
					v.append(Vector3(c[i].x, c[i].y, 0.007))
				var o := Vector2(0, EYE)
				glow.tri(v[0], v[1], v[2], Vector3.BACK, c[t[0]] - o, c[t[1]] - o, c[t[2]] - o)

# The box in rings of eight points, the middle ring knocked in by whatever it has been thrown against; foot, brow and roof.
static func _box(p: Pen, shift: Vector2i, rng: RandomNumberGenerator) -> void:
	var rows: Array = [[FOOT, 1.07], [FOOT + 0.012, 1.07], [FOOT + 0.013, 1.0], [-0.300, 1.0], [-0.225, 1.0], [BROW - 0.010, 1.0], [BROW - 0.009, 1.07], [BROW, 1.07], [-0.118, 0.46]]
	var ring: Array[Vector2] = [Vector2(-HALF.x + CUT, -HALF.y), Vector2(-HALF.x, -HALF.y + CUT), Vector2(-HALF.x, HALF.y - CUT), Vector2(-HALF.x + CUT, HALF.y),
		Vector2(HALF.x - CUT, HALF.y), Vector2(HALF.x, HALF.y - CUT), Vector2(HALF.x, -HALF.y + CUT), Vector2(HALF.x - CUT, -HALF.y)]
	var girth: Array[float] = [0.0]
	for i in 8:
		girth.append(girth[i] + ring[i].distance_to(ring[(i + 1) % 8]))
	var hit := rng.randi_range(0, 1) * 4 + 1   # a side, never the glass
	var pts: Array = []
	for r in rows.size():
		var line: Array[Vector3] = []
		for i in 8:
			var q := ring[i] * float(rows[r][1])
			q += Vector2(rng.randf_range(-0.0018, 0.0018), rng.randf_range(-0.0018, 0.0018))
			if (r == 3 or r == 4) and (i == hit or i == (hit + 1) % 8):
				q.x *= 0.88 if r == 3 else 0.80
			line.append(Vector3(q.x, float(rows[r][0]) + rng.randf_range(-0.0015, 0.0015), MID + maxf(q.y, 0.004 - MID)))
		pts.append(line)
	for r in rows.size() - 1:
		var roof := r == rows.size() - 2
		var cell := _cell(ROOF if roof else BOX, shift)
		var y0 := 1.0 if roof else 1.0 - (float(rows[r][0]) - FOOT) / (BROW - FOOT)
		var y1 := 0.0 if roof else 1.0 - (float(rows[r + 1][0]) - FOOT) / (BROW - FOOT)
		for i in 8:
			var j := (i + 1) % 8
			var a: Vector3 = pts[r][i]
			var b: Vector3 = pts[r][j]
			var c: Vector3 = pts[r + 1][j]
			var d: Vector3 = pts[r + 1][i]
			var u0 := (girth[i] + (girth[8] - girth[7]) * 0.5) / girth[8]
			var u1 := (girth[i + 1] + (girth[8] - girth[7]) * 0.5) / girth[8] if i < 7 else 1.0
			# ring point 7 -> 0 is the back: half of it lies at each end of the picture, nobody sees it
			var ua := _uv(cell, u0, y0)
			var ub := _uv(cell, u1, y0)
			var uc := _uv(cell, u1, y1)
			var ud := _uv(cell, u0, y1)
			var out := (a + b + c + d) * 0.25 - Vector3(0, 0, MID)
			out.y = 0.0
			if absf(float(rows[r + 1][0]) - float(rows[r][0])) < 0.002:   # the lip of a flange
				out = Vector3.UP if r < 3 else Vector3.DOWN
			p.tri(a, b, c, out, ua, ub, uc)
			p.tri(a, c, d, out, ua, uc, ud)
	var from := p.v.size()
	for i in range(1, 7):
		p.tri(pts[0][0], pts[0][i], pts[0][i + 1], Vector3.DOWN)
	_stamp(p, from, _cell(IRON, shift), Vector3.RIGHT, Vector3.BACK)

static func _cell(r: Rect2i, shift: Vector2i) -> Rect2i:
	return Rect2i(r.position + shift, r.size)

static func _uv(r: Rect2i, u: float, v: float) -> Vector2:
	return (Vector2(r.position) + Vector2(0.5, 0.5) + Vector2(u, v) * (Vector2(r.size) - Vector2.ONE)) / Vector2(W, H)

# Lays what was drawn since `from` onto a cell, seen from the front.
static func _stamp(p: Pen, from: int, r: Rect2i, across: Vector3, up: Vector3) -> void:
	var x := p.xf.basis * across
	var y := p.xf.basis * up
	var lo := Vector2(1e9, 1e9)
	var hi := -lo
	for i in range(from, p.v.size()):
		var q := Vector2(p.v[i].dot(x), p.v[i].dot(y))
		lo = lo.min(q)
		hi = hi.max(q)
	for i in range(from, p.v.size()):
		var t := (Vector2(p.v[i].dot(x), p.v[i].dot(y)) - lo) / (hi - lo).max(Vector2(0.001, 0.001))
		p.uv[i] = _uv(r, t.x, 1.0 - t.y)

# ---- the picture
static func material() -> StandardMaterial3D:
	if _mat != null:
		return _mat
	var img := Image.create(W, H, false, Image.FORMAT_RGB8)
	img.fill(Palette.STEEL_DARK)
	var noise := FastNoiseLite.new()
	noise.seed = 1135
	noise.frequency = 0.045
	for k in 2:
		var rng := RandomNumberGenerator.new()
		rng.seed = 1135 + k
		var runs: Array = []   # rust running down: x, from, length
		for i in 9:
			runs.append([rng.randi_range(4, BOX.size.x - 5), rng.randi_range(0, 14), rng.randi_range(10, 40)])
		for c in [BOX, ROOF, LENS, IRON]:
			var r := _cell(c, Vector2i(0, 64 * k))
			for y in r.size.y:
				for x in r.size.x:
					var n := noise.get_noise_2d(x + 300.0 * k, y + r.position.x * 7.0) * 1.6      # big blotches
					var g := noise.get_noise_2d(x * 5.0 + 900.0, y * 5.0 + 77.0 * k)               # grain
					img.set_pixel(r.position.x + x, r.position.y + y, _colour(c, x, y, n, g, runs))
	img.generate_mipmaps()
	_mat = StandardMaterial3D.new()
	_mat.albedo_texture = ImageTexture.create_from_image(img)
	_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	_mat.roughness = 0.85
	_mat.metallic_specular = 0.2
	return _mat

static func _colour(cell: Rect2i, x: int, y: int, n: float, g: float, runs: Array) -> Color:
	var u := (x + 0.5) / cell.size.x
	var v := (y + 0.5) / cell.size.y   # 0 = the top
	if cell == LENS:   # dead glass: ground rings, dust settled on the lower half, a smear somebody's thumb left
		var q := Vector2(u - 0.5, v - 0.5) * 2.0
		var d := q.length()
		if d > 0.93:
			return Palette.COAL
		if q.y + n * 0.5 + g * 0.6 > 0.52:
			return Palette.DIRT.darkened(0.45)
		if absf(q.y + 0.35 + q.x * 0.5) < 0.07 and q.x > -0.6 and q.x < 0.1:
			return Palette.OXIDE_RED.darkened(0.3)
		if g > 0.42:
			return Palette.SOOT
		return Palette.OXIDE_RED.darkened(0.62 if int(d * 9.0) % 3 == 0 else (0.48 if n < 0.12 else 0.55))
	if cell == IRON:
		return Palette.RUST if n + g * 0.5 > 0.10 else (Palette.SOOT if n < -0.25 else Palette.LEAD_GREY.darkened(0.35))
	var tin := Palette.LEAD_GREY if n < 0.0 else Palette.LEAD_GREY.darkened(0.22)
	if n < -0.42:
		tin = Palette.FENCE_GREY.darkened(0.15)
	if cell == ROOF:   # soot from the chimney down, rust at the brow
		if v < 0.45 + n * 0.5 + g * 0.25:
			return Palette.SOOT if g < 0.2 else Palette.COAL
		return Palette.RUST if v + n * 0.4 > 0.92 else tin.darkened(0.2)
	var out := tin
	if g > 0.30:
		out = out.darkened(0.18)
	if v + n * 0.35 + g * 0.18 > 0.80:          # it stood in wet grass, and drips gather at the foot
		out = Palette.RUST if g < 0.12 else Palette.RUST_BRIGHT.darkened(0.2)
	elif v < 0.10 + maxf(n, 0.0) * 0.35:        # soot under the brow
		out = Palette.SOOT
	if n > 0.38 and v > 0.25:                    # paint and tin gone here
		out = Palette.RUST if n < 0.52 else Palette.RUST_BRIGHT.darkened(0.25)
	for q: Array in runs:
		if absi(x - int(q[0])) <= (1 if y < int(q[1]) + int(q[2]) / 2 else 0) and y >= int(q[1]) and y < int(q[1]) + int(q[2]):
			out = Palette.RUST if (x + y) % 5 > 0 else Palette.RUST_BRIGHT.darkened(0.3)
	if x == 20 or x == 139:                      # the folded seams of the sheet, bright where they rubbed
		out = Palette.FENCE_GREY.darkened(0.1) if g < 0.15 else Palette.SOOT
	elif x == 21 or x == 138:
		out = Palette.STEEL_DARK
	return out
