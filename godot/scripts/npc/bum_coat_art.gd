# Painter of the kloszard's coat (#1237), baked once by tools/bake_bum_coat.gd. Every pixel is coloured by where it lies on the
# garment (bum_coat.gd knows), so the wear belongs to the whole coat: mud climbs from the hem and is thrown up his back by the
# wheel, grease sits at the pockets, the cuffs and the closing, the sun has eaten the shoulders, folds pull from the armpits
# and sag over the waist seam. Hard pixels, few steps of grey, colours only from Palette.
extends RefCounted

const Coat := preload("res://scripts/npc/bum_coat.gd")
const SEED := 1237
const STEPS := 9.0           # shades of cloth
const BAYER := [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]

# Folds of the body: from (u, height) to (u, height), how deep (metres wide), how far the middle sags. u < 0 = his right.
const FOLDS := [
	[0.31, 1.33, 0.19, 1.19, 0.013, 0.01], [0.21, 1.17, 0.15, 1.03, 0.010, 0.0], [0.31, 1.13, 0.24, 1.02, 0.011, 0.0],      # his left: the cloth hangs, short creases
	[-0.31, 1.27, -0.06, 1.23, 0.017, 0.035], [-0.30, 1.16, -0.19, 1.13, 0.010, 0.01], [-0.11, 1.15, -0.07, 1.00, 0.012, 0.0],    # his right: one deep sag, the sack pulls this side
	[0.30, 1.245, 0.08, 1.135, 0.016, 0.03], [0.06, 1.34, 0.13, 1.25, 0.012, 0.0], [-0.27, 1.07, -0.10, 1.10, 0.013, 0.02],
	[0.33, 1.20, 0.49, 1.25, 0.015, 0.03], [0.50, 1.15, 0.66, 1.09, 0.015, 0.02], [0.33, 1.06, 0.50, 1.03, 0.014, 0.02],         # his left side
	[-0.34, 1.10, -0.50, 1.18, 0.015, 0.02], [-0.48, 1.05, -0.64, 1.02, 0.014, 0.02], [0.36, 0.88, 0.60, 0.83, 0.014, 0.02], [-0.35, 0.82, -0.58, 0.90, 0.014, 0.02],
	[-0.27, 1.035, -0.05, 1.015, 0.012, 0.015], [0.07, 1.05, 0.16, 1.01, 0.011, 0.01],
	[-0.13, 0.98, -0.16, 0.70, 0.016, 0.0], [0.09, 0.98, 0.07, 0.68, 0.013, 0.0], [0.26, 0.97, 0.30, 0.66, 0.018, 0.0], [-0.28, 0.97, -0.31, 0.70, 0.014, 0.0],
	[0.36, 1.34, 0.42, 1.02, 0.014, 0.0], [0.55, 1.33, 0.52, 1.06, 0.016, 0.0], [0.44, 0.97, 0.41, 0.64, 0.016, 0.0], [0.57, 0.97, 0.60, 0.66, 0.014, 0.0],
	[-0.38, 1.34, -0.44, 1.04, 0.015, 0.0], [-0.56, 1.32, -0.53, 1.02, 0.013, 0.0], [-0.42, 0.97, -0.40, 0.66, 0.017, 0.0], [-0.58, 0.97, -0.62, 0.64, 0.014, 0.0],
	[0.70, 1.32, 0.90, 1.14, 0.016, 0.03], [1.26, 1.33, 1.05, 1.13, 0.017, 0.03], [0.72, 1.04, 0.95, 1.01, 0.014, 0.02], [1.02, 1.03, 1.24, 1.06, 0.013, 0.025],
	[0.78, 0.97, 0.76, 0.66, 0.016, 0.0], [0.90, 0.97, 0.92, 0.64, 0.013, 0.0], [1.08, 0.97, 1.05, 0.66, 0.015, 0.0], [1.20, 0.97, 1.22, 0.65, 0.016, 0.0]]
# Folds of a sleeve: (round -0.5..0.5, metres down) twice, width, sag. Most of them at the elbow and over the cuff.
const SLEEVE_FOLDS := [
	[-0.46, 0.10, -0.12, 0.17, 0.014, 0.02], [0.46, 0.14, 0.10, 0.09, 0.014, 0.02], [-0.10, 0.20, 0.34, 0.17, 0.013, 0.02], [0.50, 0.30, 0.22, 0.42, 0.014, 0.01], [-0.50, 0.41, -0.20, 0.45, 0.013, 0.02],
	[-0.34, 0.25, 0.02, 0.29, 0.014, 0.02], [0.30, 0.24, -0.04, 0.30, 0.014, 0.02], [-0.30, 0.36, 0.06, 0.33, 0.013, -0.02], [0.34, 0.37, 0.02, 0.34, 0.012, -0.02],
	[-0.40, 0.48, 0.05, 0.51, 0.012, 0.02], [0.42, 0.46, -0.02, 0.50, 0.011, 0.02], [-0.22, 0.56, 0.30, 0.54, 0.011, 0.015], [-0.30, 0.02, -0.16, 0.18, 0.014, 0.0], [0.26, 0.03, 0.18, 0.17, 0.013, 0.0]]
const HANDS_IN := Vector2(0.20, 0.79)   # metres round the coat, both ways from its front: no holes between these
# Patches sewn on by hand: middle (u, height), half size, tilt, colour A or B
const PATCHES := [[-0.20, 1.24, 0.045, 0.055, 0.12, 0], [0.86, 0.845, 0.060, 0.050, -0.16, 1], [-0.47, 1.10, 0.045, 0.060, 0.10, 1]]
# Torn places the yellow wadding looks out of: middle, half length, tilt
const TEARS := [[0.17, 1.33, 0.030, 0.9], [0.47, 0.86, 0.038, -0.5], [1.20, 0.90, 0.034, 0.7], [-0.10, 0.83, 0.024, -1.1]]
# Grease: middle, reach across, reach up
const GREASE := [[0.20, 0.97, 0.10, 0.07], [-0.20, 0.98, 0.10, 0.07], [0.03, 1.12, 0.055, 0.24], [0.49, 1.24, 0.07, 0.12], [-0.49, 1.24, 0.07, 0.12], [0.12, 1.14, 0.06, 0.05], [1.02, 1.36, 0.16, 0.06]]

var cloth := Image.create_empty(Coat.SIZE, Coat.SIZE, false, Image.FORMAT_RGBA8)
var dirt := Image.create_empty(Coat.SIZE, Coat.SIZE, false, Image.FORMAT_RGBA8)
var _big := _noise(3.2, 0)
var _mid := _noise(11.0, 1)
var _fine := _noise(42.0, 2)
var _run := _noise(1.0, 3)
var _rng := RandomNumberGenerator.new()
# The pixel being painted
var _v := 0.0                # the cloth's shade
var _over := Color(0, 0, 0, 0)
var _hole := false

static func _noise(per_metre: float, i: int) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = SEED + i
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.fractal_type = FastNoiseLite.FRACTAL_NONE
	n.frequency = per_metre
	return n

## [the cloth, the dirt]
static func paint() -> Array:
	var art: RefCounted = (load("res://scripts/npc/bum_coat_art.gd") as GDScript).new()
	art.call("_paint")
	return [art.get("cloth"), art.get("dirt")]

func _paint() -> void:
	_rng.seed = SEED
	cloth.fill(Color(Color.WHITE * 0.5, 1.0))
	dirt.fill(Color(Palette.SOOT, 0.0))
	_each(Coat.BODY, _body)
	for i in 2:
		_each(Coat.SLEEVES[i], _sleeve.bind(i))
		_each(Coat.POCKETS[i], _pocket.bind(i))
		_each(Coat.CROWNS[i], _crown.bind(i))
		_each(Coat.UNDER[i], _under.bind(i))
	_each(Coat.YOKE, _yoke)
	_each(Coat.LINING, _lining)
	_each(Coat.PATCH, _patch)
	_each(Coat.COLLAR, _collar)
	_each(Coat.ZIP, _zip)

func _each(r: Rect2i, how: Callable) -> void:
	for y in r.size.y:
		for x in r.size.x:
			_v = 0.72
			_over = Color(Palette.DIRT, 0.0)
			_hole = false
			how.call(x, y)
			var px := r.position + Vector2i(x, y)
			_v += _rng.randf_range(-0.06, 0.06) + (0.025 if (px.x + px.y) % 2 == 0 else -0.025)   # coarse threads
			var step := (float(BAYER[px.y % 4 * 4 + px.x % 4]) + 0.5) / 16.0
			_v = clampf(floorf(_v * STEPS + step) / STEPS, 0.12, 1.0)
			cloth.set_pixelv(px, Color(_v, _v, _v, 0.0 if _hole else 1.0))
			_over.a = floorf(_over.a * 6.0 + step) / 6.0
			dirt.set_pixelv(px, _over)

# One more layer of dirt on the pixel.
func _lay(c: Color, a: float) -> void:
	a = clampf(a, 0.0, 1.0)
	var all := a + _over.a * (1.0 - a)
	if all > 0.0:
		_over = Color(c.lerp(Color(_over, 1.0), _over.a * (1.0 - a) / all), all)

# Light on a fold: a dark line under a lit ridge. a, b = its ends, p = the pixel, all in metres.
func _fold(p: Vector2, a: Vector2, b: Vector2, wide: float, sag: float) -> float:
	var along := b - a
	var t := clampf((p - a).dot(along) / along.length_squared(), 0.0, 1.0)
	var on := a + along * t - Vector2(0.0, sag * 4.0 * t * (1.0 - t))
	var side := (p - on).dot(Vector2(-along.y, along.x).normalized() * (1.0 if along.x >= 0.0 else -1.0))
	if t <= 0.0 or t >= 1.0:
		return 0.0
	wide *= 1.5
	var ends := minf(1.0, minf(t, 1.0 - t) * 5.0)
	if side < 0.0:
		return -0.62 * ends * clampf(1.0 + side / wide, 0.0, 1.0)
	return 0.30 * ends * clampf(1.0 - absf(side - wide) / wide, 0.0, 1.0)

func _ground(p: Vector3) -> void:
	var long := p * Vector3(1.0, 0.6, 1.0)        # a little along the threads: round blotches read as camouflage by torch, long ones as planks
	_v += _big.get_noise_3dv(p) * 0.10 + _mid.get_noise_3dv(long) * 0.15 + _fine.get_noise_3dv(long) * 0.13
	# Years of sun and rain: the dye has gone grey in patches
	var faded := _big.get_noise_3dv(p * 1.3 + Vector3(7, 0, 0)) + _mid.get_noise_3dv(long + Vector3(3, 1, 0)) * 0.5
	_lay(Palette.CONCRETE_DARK, 0.30 + clampf(faded * 0.3, -0.06, 0.12))
	_lay(Palette.DIRT, 0.16)

func _seam(off: float, along: float, px: float, stitched := true) -> void:
	if off >= 0.0 and off < px:
		_v -= 0.30
	elif off >= px and off < px * 2.0:
		_v += 0.12
	elif stitched and off >= px * 3.0 and off < px * 4.0 and fposmod(along, px * 4.0) < px * 2.0:
		_v -= 0.16

func _body(x: int, y: int) -> void:
	var px := 1.0 / Coat.PPM
	var u := (x + 0.5) / Coat.BODY.size.x * Coat.ROUND
	var h := Coat.TOP - (y + 0.5) * px
	if u > Coat.ROUND / 2.0 + 0.32:
		u -= Coat.ROUND      # his right half: minus, as the lists have it
	var a := u / Coat.ROUND * TAU
	var p := Vector3(sin(a), 0.0, cos(a)) * (Coat.ROUND / TAU) + Vector3(0.0, h, 0.0)
	_ground(p)
	var mid := _mid.get_noise_3dv(p)
	# Old cloth does not crease along a ruler: every fold wanders, and is deep in one place and gone in another
	var wander := Vector2(mid * 0.016 + _fine.get_noise_3dv(p * 0.6) * 0.008, _mid.get_noise_3dv(p + Vector3(0, 8, 0)) * 0.020)
	var deep := clampf(0.80 + _mid.get_noise_3dv(p * 0.8 + Vector3(6, 0, 0)) * 1.3, 0.15, 1.25)
	for f: Array in FOLDS:
		_v += _fold(Vector2(u, h) + wander, Vector2(f[0], f[1]), Vector2(f[2], f[3]), f[4], f[5]) * deep
	var fine := _fine.get_noise_3dv(p)
	# Seams: the waist, the sides, the back, the closing, the turned-up hem
	_seam(0.992 + mid * 0.006 - h, u, px)
	for s: float in [0.49, -0.49, 0.98]:
		_seam(u - s, h, px)
	_seam(0.045 + mid * 0.004 - u, h, px)
	_seam(h - 0.668 - mid * 0.006, u, px)
	if h < 1.0 and h > 0.955:
		_v -= 0.10 * (h - 0.955) / 0.045     # the shade under the waist seam
	# The fraying: threads of different length, and a few deep ones
	var thread := absf(_run.get_noise_2d(u * 60.0, 5.0)) * 0.040 + absf(_run.get_noise_2d(u * 14.0, 9.0)) * 0.035 + maxf(0.0, _run.get_noise_2d(u * 7.0, 40.0)) * 0.05
	# Cut out only where nothing of him is behind it: at the sides his hands hang inside the coat (HANDS_IN), there the gaps
	# between the threads are painted dark instead.
	var frayed := h < Coat.HEM - 0.002 + thread
	var round_it := minf(absf(u), Coat.ROUND - absf(u))
	_hole = frayed and (round_it < HANDS_IN.x or round_it > HANDS_IN.y)
	if h < Coat.HEM + thread + 0.010:
		_v += 0.16
	_worn(Vector2(u, h), p, mid, fine)
	if frayed and not _hole:
		_lay(Palette.MUD, 1.0)
		_v = 0.5

func _worn(at: Vector2, p: Vector3, mid: float, fine: float) -> void:
	var big := _big.get_noise_3dv(p + Vector3(0, 5, 2))
	var run := _run.get_noise_2d(at.x * 42.0, at.y * 5.0)
	# The sun and the sack's straps on the shoulders
	var sun := (at.y - 1.30) * 5.5 + mid * 0.25 + fine * 0.55 + run * 0.3
	_lay(Palette.TEXT_GREY, clampf(sun * 0.30, 0.0, 0.24))
	# Rain has washed dirt down in runs
	_lay(Palette.SOOT, clampf((run - 0.25) * 0.8 + big * 0.2, 0.0, 0.32) if at.y < 1.36 + mid * 0.1 else 0.0)
	for g: Array in GREASE:
		var near := 1.0 - Vector2((at.x - g[0]) / g[2], (at.y - g[1]) / g[3]).length() + mid * 0.45 + fine * 0.2
		if near > 0.18:
			_lay(Palette.SOOT, 0.62 if near > 0.5 else 0.34)
	for q: Array in TEARS:
		_tear(at - Vector2(q[0], q[1]), q[2], q[3], fine)
	for q: Array in PATCHES:
		_sewn_patch(at - Vector2(q[0], q[1]), q)
	# Mud: from the hem up, and a stripe the wheel throws up his back
	var mud := 0.95 - (at.y - Coat.HEM) / 0.24 + big * 0.55 + mid * 0.55 + fine * 0.25
	var back := 1.0 - absf(at.x - 0.98) / 0.13 - maxf(0.0, at.y - 0.95) * 2.6 + mid * 0.7 + fine * 0.5
	mud = maxf(mud, back * 0.75)
	_mud(mud + fine * 0.25, mid * 0.3 + fine * 0.5)
	if fine > 0.80 - maxf(0.0, 1.0 - at.y) * 0.55 - maxf(0.0, back + 0.4) * 0.3 and mud < 0.3:   # splashes above it
		_lay(Palette.DIRT, 0.7)

func _mud(mud: float, clump: float) -> void:
	# One dirt getting thinner upwards, no islands of three colours (that read as camouflage on the green coat)
	if mud > 0.20:
		_lay(Palette.LOCUST_POD, clampf((mud - 0.20) * 1.7, 0.0, 0.80))
	if mud > 0.55:
		_lay(Palette.MUD, clampf((mud - 0.55) * 1.3, 0.0, 0.70))
	if mud > 0.35 and clump > 0.30:
		_lay(Palette.DIRT, 0.6)           # dried crumbs

# A tear hangs open at one side; the wadding in it, dark above.
func _tear(off: Vector2, half: float, tilt: float, fine: float) -> void:
	off = off.rotated(-tilt)
	var open := (1.0 - absf(off.x) / half) * 0.013 * (1.0 + off.x / half * 0.5)
	if absf(off.x) < half and absf(off.y) < open + 0.003:
		if absf(off.y) > open:
			_v += 0.22         # frayed lip
		else:
			_lay(Palette.SOOT if off.y > open * 0.1 else (Palette.WOOL_DARK if fine < 0.1 else Palette.WOOL), 1.0)

func _sewn_patch(off: Vector2, q: Array) -> void:
	off = off.rotated(-float(q[4]))
	var edge := Vector2(absf(off.x) - q[2], absf(off.y) - q[3])
	var out := maxf(edge.x, edge.y)
	if out > 0.006:
		return
	if out > 0.0:
		_lay(Palette.SOOT, 0.7)
		return
	_lay(Palette.BUM_PATCH_A if q[5] == 0 else Palette.BUM_PATCH_B, 0.92)
	_lay(Palette.SOOT, clampf(0.16 + _rng.randf_range(-0.2, 0.25), 0.0, 1.0))
	if out > -0.012 and out < -0.006 and fposmod(off.x + off.y, 0.018) < 0.010:
		_lay(Palette.STRAW, 0.9)         # big crooked stitches

func _sleeve(x: int, y: int, i: int) -> void:
	var r: Rect2i = Coat.SLEEVES[i]
	var px := 1.0 / Coat.PPM
	var t := fposmod((x + 0.5 - Coat.SLEEVE_PAD) / (r.size.x - 2 * Coat.SLEEVE_PAD), 1.0) - 0.5    # 0 = the elbow's side
	var s := (y + 0.5) * px - Coat.SLEEVE_TOP
	var a := t * TAU
	var p := Vector3(sin(a) * 0.085 + 4.0 + i * 3.0, s, cos(a) * 0.085)
	_ground(p)
	var mid := _mid.get_noise_3dv(p)
	var fine := _fine.get_noise_3dv(p)
	var mirror := -1.0 if i == 1 else 1.0
	for f: Array in SLEEVE_FOLDS:   # the other way up than on the body: s runs down
		for turn: float in [-1.0, 0.0, 1.0]:
			_v += _fold(Vector2((t * mirror + turn) * 0.53, -s - i * 0.012), Vector2(f[0] * 0.53, -f[1]), Vector2(f[2] * 0.53, -f[3]), f[4], f[5])
	_seam(0.5 * 0.53 - absf(t) * 0.53, s, px, false)
	_seam(s + 0.055 + mid * 0.004, t * 0.53, px)            # the shoulder seam
	_seam(s - 0.555, t * 0.53, px)
	var sun := 0.55 - (s + 0.05) * 5.0 + mid * 0.25 + fine * 0.55
	_lay(Palette.TEXT_GREY, clampf(sun * 0.30, 0.0, 0.22))
	# The elbow is rubbed to a shine-less pale, dirt lies round it
	# It thins out into the cloth, thread by thread: no edge anywhere
	var nap := _run.get_noise_2d(t * 90.0, s * 9.0 + i * 20.0)
	var elbow := 1.0 - Vector2(t / 0.30, (s - 0.30) / 0.15).length() + mid * 0.30 + fine * 0.20
	_lay(Palette.SOOT, clampf(0.26 - absf(elbow - 0.18) * 0.9, 0.0, 0.26))
	_lay(Palette.CONCRETE_DARK, clampf(elbow * 0.42 + nap * 0.16, 0.0, 0.34))
	_v += clampf(elbow, 0.0, 0.5) * (0.16 + nap * 0.34)
	_lay(Palette.SOOT, clampf((_run.get_noise_2d(t * 22.0 + i * 50.0, s * 5.0) - 0.25) * 0.8 + mid * 0.2, 0.0, 0.30))
	if i == 0:
		_tear(Vector2((t + 0.20) * 0.53, 0.14 - s), 0.03, 0.8, fine)
	# The cuff: black with years of hands in scrap, dirt climbing from it
	var cuff := (s - 0.42) / 0.16 + mid * 0.7 + fine * 0.3
	if cuff > 0.35:
		_lay(Palette.SOOT, 0.72 if cuff > 0.75 else 0.42)
	if fine > 0.62 and s > 0.38:
		_lay(Palette.DIRT, 0.6)
	if s > 0.60 + mid * 0.012:      # threadbare edge
		_v += 0.25
		_lay(Palette.DIRT, 0.45)

# The top of a sleeve: the same cloth as its side goes on over the edge (the same place in the noise), gone pale in the sun,
# puckered and dirty where it is sewn to the coat.
func _crown(x: int, y: int, i: int) -> void:
	var at := (Vector2(x + 0.5, y + 0.5) - Vector2(Coat.CROWNS[i].size) / 2.0) / Coat.PPM
	var p := Vector3(at.x + 4.0 + i * 3.0, 0.0, at.y)
	_ground(p)
	var mid := _mid.get_noise_3dv(p)
	var fine := _fine.get_noise_3dv(p)
	var inner := at.x * (-1.0 if i == 0 else 1.0)      # towards his neck
	_lay(Palette.TEXT_GREY, clampf(0.16 + mid * 0.10 + fine * 0.16, 0.0, 0.30))
	_lay(Palette.SOOT, clampf(0.10 + inner * 5.0 + mid * 0.30 + fine * 0.15, 0.0, 0.36))
	_seam(inner - 0.020 + mid * 0.004, at.y, 1.0 / Coat.PPM)
	for f: Array in [[0.018, -0.045, -0.050, -0.030, 0.008, 0.006], [0.016, 0.030 - i * 0.012, -0.030, 0.048, 0.008, -0.005]]:
		_v += _fold(Vector2(inner, at.y) + Vector2(mid, fine) * 0.006, Vector2(f[0], f[1]), Vector2(f[2], f[3]), f[4], f[5]) * 0.7

func _yoke(x: int, y: int) -> void:
	var at := (Vector2(x + 0.5, y + 0.5) - Vector2(Coat.YOKE.size) / 2.0) / Coat.PPM
	var p := Vector3(at.x, 1.45, at.y)
	_ground(p)
	var mid := _mid.get_noise_3dv(p)
	var fine := _fine.get_noise_3dv(p)
	_seam(at.y + 0.02 + mid * 0.01, at.x, 1.0 / Coat.PPM)
	_lay(Palette.TEXT_GREY, clampf(0.24 + mid * 0.08 + fine * 0.12, 0.0, 0.34))
	# Dark where the cloth dips to the collar and behind it
	var dip := 1.0 - Vector2(at.x / 0.26, at.y / 0.18).length() + mid * 0.3 + fine * 0.3
	_lay(Palette.SOOT, clampf(0.08 + dip * 0.55 + fine * 0.10, 0.0, 0.5))
	for s: float in [-1.0, 1.0]:
		_v += _fold(at, Vector2(s * 0.12, 0.13), Vector2(s * 0.27, 0.02), 0.014, 0.02) + _fold(at, Vector2(s * 0.10, -0.08), Vector2(s * 0.28, -0.13), 0.014, 0.02)

func _lining(x: int, y: int) -> void:
	var p := Vector3(x / Coat.PPM + 20.0, y / Coat.PPM, 0.0)
	_v = 0.62 + _mid.get_noise_3dv(p) * 0.2
	if x % 9 == 0:
		_v -= 0.16           # quilted
	var up := (Coat.LINING.size.y - y) / Coat.PPM
	_hole = up < absf(_run.get_noise_2d(x * 0.33, 0.0)) * 0.05
	_lay(Palette.SOOT, 0.30)
	_mud(0.75 - up / 0.10 + _mid.get_noise_3dv(p) * 0.5, _fine.get_noise_3dv(p))

# The inside of the long coat from below: thin cotton gone dark, soot and sweat where his legs rub, mud splashed up and dried at the rim.
# Folds hang from the seams to the rim, none of them straight, none the same on both sides.
const UNDER_FOLDS := [      # (x, metres back) twice, width, sag
	[-0.30, -0.16, -0.14, -0.07, 0.014, 0.02], [-0.12, -0.21, -0.07, -0.04, 0.012, 0.01], [0.10, -0.21, 0.06, -0.10, 0.012, 0.0], [0.17, -0.20, 0.14, 0.02, 0.014, -0.01],
	[0.31, -0.10, 0.20, -0.05, 0.011, 0.01], [-0.33, 0.01, -0.16, -0.01, 0.012, 0.015], [-0.26, 0.17, -0.18, 0.04, 0.013, -0.01], [0.02, 0.20, 0.05, 0.07, 0.013, 0.01], [0.30, 0.12, 0.17, 0.08, 0.012, 0.01]]

func _under(x: int, y: int, i: int) -> void:
	var at := Vector2(x + 0.5 - Coat.UNDER[i].size.x / 2.0, y + 0.5) / Coat.UNDER_PPM
	if i == 0:
		at.y = -at.y
	var p := Vector3(at.x + 80.0, 0.0, at.y)
	var big := _big.get_noise_3dv(p)
	var mid := _mid.get_noise_3dv(p)
	var fine := _fine.get_noise_3dv(p)
	_ground(Vector3(at.y + 80.0, 0.0, at.x))      # the threads run across
	var wander := Vector2(mid * 0.022 + fine * 0.008, _mid.get_noise_3dv(p + Vector3(0, 8, 0)) * 0.022)
	var crease := 0.0
	for f: Array in UNDER_FOLDS:
		crease += _fold(at + wander, Vector2(f[0], f[1]), Vector2(f[2], f[3]), f[4], f[5]) * clampf(0.85 + mid * 1.2, 0.2, 1.3)
	_v += crease
	# Sooty all over, blacker where his legs rub; the creases have kept the most of it
	_lay(Palette.SOOT, 0.31 + clampf(mid * 0.30 + big * 0.25 + fine * 0.12, -0.14, 0.24))
	var legs := 1.0 - Vector2((absf(at.x) - 0.12) / 0.11, (at.y - 0.02) / 0.13).length() + mid * 0.6 + fine * 0.25
	_lay(Palette.SOOT, clampf(legs * 0.6, 0.0, 0.34))
	_lay(Palette.SOOT, clampf(-crease * 1.3, 0.0, 0.75))
	_lay(Palette.CONCRETE_DARK, clampf(crease * 0.9, 0.0, 0.22))
	var damp := Vector2(at.x + 0.17, at.y + 0.10).length() - 0.055 - mid * 0.02      # a tide line of damp
	if absf(damp) < 0.004:
		_lay(Palette.LOCUST_POD, 0.5)
	# The seams: between the halves, down the back (a little askew), the turned-up hem
	var px := 1.0 / Coat.UNDER_PPM.y
	var rim := Vector2(absf(at.x) / Coat.UNDER_HALF.x, absf(at.y) / Coat.UNDER_HALF.y)
	var out := maxf(maxf(rim.x, rim.y), (rim.x + rim.y * 0.56) / 1.28)       # 1 = its edge (bum_kit.gd, RIM), more = up behind the hem
	_sewn(absf(at.y) - px * 0.2, at.x, px)
	if i == 0:
		_sewn(at.x - 0.025 - mid * 0.010 - at.y * 0.10, at.y, px)
	if _mid.get_noise_3dv(p * 0.5 + Vector3(0, 27, 0)) > 0.02:      # come undone in long stretches: whole, it is the rim of a shell
		_sewn((0.90 + mid * 0.04 + big * 0.05 - out) * 0.2, at.x + at.y, px)
	_mud(0.08 + (out - 0.84) * 2.2 + big * 0.5 + mid * 0.5 + fine * 0.2, mid * 0.3 + fine * 0.5)
	# The shade behind the hem: its pale torn threads are seen against it
	_lay(Palette.SOOT, clampf((out - 0.95) * 9.0 + fine * 0.15, 0.0, 0.9))
	_v -= clampf((out - 0.95) * 5.0, 0.0, 0.45)

# A seam black with dirt, pale thread beside it, here and there gone.
func _sewn(off: float, along: float, px: float) -> void:
	if absf(off) < px * 0.6:
		_lay(Palette.SOOT, 0.85)
		_v -= 0.25
	elif off >= px * 1.6 and off < px * 2.7 and fposmod(along, px * 5.0) < px * 2.5 and _run.get_noise_2d(along * 9.0, 77.0) > -0.25:
		_lay(Palette.LOCUST_POD, 0.7)

func _pocket(x: int, y: int, i: int) -> void:
	var size := Coat.POCKETS[i].size as Vector2i
	var p := Vector3(x / Coat.PPM + 30.0 + i * 5.0, -y / Coat.PPM, 0.0)
	_ground(p)
	_v += 0.16               # its own colour is dark already
	var mid := _mid.get_noise_3dv(p)
	var fine := _fine.get_noise_3dv(p)
	var edge := mini(mini(x, size.x - 1 - x), size.y - 1 - y)
	if edge == 0:
		_v -= 0.35
	elif edge == 2 and (x + y) % 4 < 2:
		_v += 0.24
	# The mouth sags and gapes, greasy from hands
	var lip := 5.0 + 5.0 * sin(float(x) / size.x * PI) + mid * 2.0
	if y < lip - 2.0:
		_lay(Palette.SOOT, 0.9)
	elif y < lip:
		_v += 0.30
	elif y < lip + 9.0 + mid * 8.0:
		_lay(Palette.SOOT, 0.55)
	_v += _fold(Vector2(x, -y), Vector2(6, -14), Vector2(24 + i * 6, -33), 3.0, 2.0) + _fold(Vector2(x, -y), Vector2(20, -15), Vector2(36, -28 + i * 5), 2.5, 1.0)
	_mud(float(y) / size.y - 0.35 + mid * 0.35 + fine * 0.15, fine * 0.55)
	if i == 1 and x > 27 and y > 28:      # a corner has come off
		_lay(Palette.SOOT, 0.75 if x + y > 62 else 0.3)

func _patch(x: int, y: int) -> void:
	var edge := mini(mini(x, Coat.PATCH.size.x - 1 - x), mini(y, Coat.PATCH.size.y - 1 - y))
	var p := Vector3(x / Coat.PPM + 50.0, y / Coat.PPM, 0.0)
	_v = 0.80 + _mid.get_noise_3dv(p) * 0.3 + (0.06 if (x / 2 + y / 2) % 2 == 0 else -0.06)
	if edge == 0:
		_v = 0.35
	elif edge in [2, 3] and (x + y) % 7 < 4:
		_lay(Palette.STRAW, 0.9)
	if _mid.get_noise_3dv(p + Vector3(0, 2, 0)) > 0.12:
		_lay(Palette.SOOT, 0.45)

func _collar(x: int, y: int) -> void:
	var a := float(x) / Coat.COLLAR.size.x * TAU
	var p := Vector3(sin(a) * 0.24 + 60.0, y / Coat.PPM, cos(a) * 0.24)
	_ground(p)
	_v += 0.10
	var mid := _mid.get_noise_3dv(p)
	var fine := _fine.get_noise_3dv(p)
	# Greasy from his neck: it has soaked down from the top, more here, less there, and ends nowhere in particular
	var thread := _run.get_noise_2d(x * 0.55, y * 0.10 + 70.0)
	_lay(Palette.SOOT, clampf(0.62 - absf(y - 6.0) / 30.0 + _big.get_noise_3dv(p * 1.6) * 0.40 + mid * 0.26 + fine * 0.20 + thread * 0.22, 0.10, 0.74))
	var rubbed := clampf(1.0 - y / 6.0 + fine * 0.5, 0.0, 1.0)      # pale along the top
	_v += rubbed * 0.16
	_lay(Palette.TEXT_GREY, rubbed * 0.26)
	_seam((y - 23) / Coat.PPM, a * 0.3, 1.0 / Coat.PPM)

func _zip(x: int, y: int) -> void:
	_v = 0.55 if x in [0, 7] else 0.80
	if x in [3, 4]:
		_v = 0.9
		_lay(Palette.GUARD_ZIP if y % 3 > 0 else Palette.SOOT, 1.0)
		if _run.get_noise_2d(y * 0.05, 30.0) > 0.0:
			_lay(Palette.RUST, 0.7)
	elif _rng.randf() < 0.3:
		_lay(Palette.DIRT, 0.5)
