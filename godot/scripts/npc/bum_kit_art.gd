# Painter of everything on the kloszard that is not his coat (#1237), baked by tools/bake_bum_coat.gd. Same hand as the coat
# (bum_coat_art.gd: layers, folds, seams, mud, threads), the places are in bum_kit.gd. Each part is one whole piece with its own
# story: the sack has stood in puddles and something hard sticks out in it, the beard is yellow round the mouth and matted at
# the ends, hands are black in every crease, mud goes up the trousers from the boots. Colours only from Palette.
extends "res://scripts/npc/bum_coat_art.gd"

const Kit := preload("res://scripts/npc/bum_kit.gd")
const PX := 1.0 / Kit.PPM
# The print on the sack: "МУКА 50 КГ" (flour), hand-cut stencil letters, 5 x 7
const PRINT := [
	["10001", "11011", "10101", "10001", "10001", "10001", "10001"], ["10001", "10001", "10001", "01111", "00001", "10001", "01110"],
	["10001", "10010", "10100", "11000", "10100", "10010", "10001"], ["01110", "10001", "10001", "11111", "10001", "10001", "10001"],
	["11111", "10000", "11110", "00001", "00001", "10001", "01110"], ["01110", "10001", "10001", "10001", "10001", "10001", "01110"],
	["10001", "10010", "10100", "11000", "10100", "10010", "10001"], ["11111", "10000", "10000", "10000", "10000", "10000", "10000"]]
const SACK_PATCH := [[0.11, -0.11, 0.050, 0.042, 0.14, 1], [-0.44, 0.02, 0.040, 0.055, -0.10, 0]]   # as PATCHES, from the middle of his back

## [the parts, the dirt]
static func paint() -> Array:
	var art: RefCounted = (load("res://scripts/npc/bum_kit_art.gd") as GDScript).new()
	art.call("_paint")
	return [art.get("cloth"), art.get("dirt")]

func _paint() -> void:
	_rng.seed = SEED + 1
	cloth = Image.create_empty(Kit.SIZE.x, Kit.SIZE.y, false, Image.FORMAT_RGBA8)
	dirt = Image.create_empty(Kit.SIZE.x, Kit.SIZE.y, false, Image.FORMAT_RGBA8)
	cloth.fill(Color(Color.WHITE * 0.5, 1.0))
	dirt.fill(Color(Palette.SOOT, 0.0))
	for i in 2:
		_each(Kit.LEGS[i], _leg.bind(i))
		_each(Kit.BOOTS[i], _boot.bind(i))
		_each(Kit.BOOT_TOPS[i], _boot_top.bind(i))
		_each(Kit.SOLES[i], _sole.bind(i))
		_each(Kit.OVERS[i], _strap.bind(4 + i))
	_each(Kit.BOOT_LOW, _boot_low)
	for i in 4:
		_each(Kit.STRAPS[i], _strap.bind(i))
	_each(Kit.KNEE, _knee)
	_each(Kit.SACK, _sack)
	_each(Kit.SACK_TOP, _sack_top)
	_each(Kit.SACK_LOW, _sack_low)
	_each(Kit.SACK_NECK, _sack_neck)
	_each(Kit.SACK_MOUTH, _dark.bind(0.45))
	_each(Kit.RAG, _knitted.bind(Kit.RAG, 70.0))
	_each(Kit.BOTTLE, _bottle)
	_each(Kit.HEAD, _face)
	_each(Kit.BEARD, _beard)
	_each(Kit.BEARD_LOW, _beard_low)
	_each(Kit.MOUSTACHE, _moustache)
	_each(Kit.HAIR, _hair)
	_each(Kit.EYE, _eye)
	_each(Kit.DARK, _dark.bind(0.55))
	_each(Kit.BROW, _brow)
	_each(Kit.NOSE, _nose)
	_each(Kit.NOSE_LOW, _nose_low)
	_each(Kit.KNIT, _knitted.bind(Kit.KNIT, 80.0))
	_each(Kit.BRIM, _brim)
	_each(Kit.CAP, _cap)
	_each(Kit.HAT_TOP, _hat_top)
	_each(Kit.PEAK, _peak)
	_each(Kit.SCARF, _scarf)
	_each(Kit.SCARF_TAIL, _scarf_tail)
	_each(Kit.SCARF_TOP, _knitted.bind(Kit.SCARF_TOP, 90.0))
	_each(Kit.SKIN, _skin_bit)
	_each(Kit.HANDS, _hands)
	_each(Kit.FINGERS, _fingers)
	_each(Kit.BAG, _bag)
	_each(Kit.BAG_TOP, _bag_top)
	_each(Kit.HANDLES, _handles)

# ---- shared ----

# A point of a piece in metres, far from every other piece's, for the noises; wide = how it lies round him.
func _at(x: float, y: float, r: Rect2i, wrap := false) -> Vector3:
	var off := Vector3(r.position.x * 0.11 + 9.0, r.position.y * 0.13, 0.0)
	if not wrap:
		return off + Vector3(x * PX, -y * PX, 0.0)
	var a := (x - Kit.PAD) / (r.size.x - 2.0 * Kit.PAD) * TAU
	var rad := (r.size.x - 2.0 * Kit.PAD) * PX / TAU
	return off + Vector3(sin(a) * rad, -y * PX, cos(a) * rad)

func _old(p: Vector3, grey: float) -> void:
	_v += _big.get_noise_3dv(p) * 0.14 + _mid.get_noise_3dv(p) * 0.12 + _fine.get_noise_3dv(p) * 0.08
	_lay(Palette.CONCRETE_DARK, grey + _mid.get_noise_3dv(p + Vector3(3, 1, 0)) * 0.14)

func _dark(_x: int, _y: int, v: float) -> void:
	_v = v
	_lay(Palette.SOOT, 0.55)

# 0 at a cut-off corner: px along one edge plus px along the other.
func _corner(x: int, y: int, size: Vector2i, c: int, low_only := false) -> bool:
	var dx := mini(x, size.x - 1 - x)
	var dy := size.y - 1 - y if low_only else mini(y, size.y - 1 - y)
	return dx + dy < c

# ---- the sack ----

func _weave(x: int, y: int) -> void:
	_v += 0.07 if (x / 2 + y / 2) % 2 == 0 else -0.07
	if _run.get_noise_2d(x * 0.9, y * 0.05) > 0.46 or _run.get_noise_2d(x * 0.05 + 70.0, y * 0.9) > 0.50:
		_v -= 0.13            # a thick thread, a pulled one

func _sack(x: int, y: int) -> void:
	var size := Kit.SACK.size
	var w := 97.3             # its back in px; the strip: left, front, right, back
	var u := (x + 0.5) * PX
	var h := (size.y - y - 0.5) * PX          # up from the bottom
	# Metres from the middle of its back (what is seen), going round
	var off := u - (56.3 * 2.0 + w * 1.5) * PX
	if off < -0.6:
		off += size.x * PX
	var a := off / (size.x * PX) * TAU
	var p := Vector3(sin(a) * 0.19 + 20.0, h, cos(a) * 0.19)
	_v = 0.70
	_old(p, 0.42)
	_weave(x, y)
	var at := Vector2(off, h)
	# It hangs from its tied neck: folds run down and out from there, and sag over what lies in it
	for f: Array in [[-0.04, 0.47, -0.17, 0.27, 0.020, 0.03], [0.03, 0.47, 0.06, 0.24, 0.018, 0.0], [0.08, 0.47, 0.18, 0.31, 0.017, 0.02], [-0.13, 0.46, -0.27, 0.34, 0.016, 0.02],
			[-0.18, 0.13, 0.00, 0.10, 0.017, 0.035], [0.04, 0.12, 0.19, 0.15, 0.016, 0.03], [-0.30, 0.30, -0.22, 0.08, 0.018, 0.0], [0.24, 0.38, 0.29, 0.10, 0.018, 0.0], [0.33, 0.44, 0.38, 0.16, 0.016, 0.0], [-0.42, 0.42, -0.38, 0.12, 0.018, 0.0]]:
		_v += _fold(at + Vector2(_mid.get_noise_3dv(p), _mid.get_noise_3dv(p * 1.4)) * 0.018, Vector2(f[0], f[1]), Vector2(f[2], f[3]), f[4], f[5]) * 0.9
	# Something hard sticks out: an edge of scrap under the cloth, rubbed pale on its ridge
	var hard := (at - Vector2(-0.07, 0.185)).rotated(0.5)
	if absf(hard.x) < 0.075:
		var ridge := clampf(1.0 - absf(hard.y) / 0.012, 0.0, 1.0) * (1.0 - absf(hard.x) / 0.085)
		_v += ridge * 0.22 - (0.20 if hard.y < -0.012 and hard.y > -0.045 else 0.0) * (1.0 - absf(hard.x) / 0.08)
	_print(at - Vector2(-0.125, 0.355), p)
	for q: Array in SACK_PATCH:
		_sewn_patch(at - Vector2(q[0], q[1] + 0.20), q)
	_seam(absf(off) - 0.315, h, PX)
	# Dirt: wet black bottom, tide lines over it, runs from the top, the sides black from his arms
	var big := _big.get_noise_3dv(p * 1.5 + Vector3(0, 5, 0))
	var mid := _mid.get_noise_3dv(p)
	var fine := _fine.get_noise_3dv(p)
	if _run.get_noise_2d(off * 55.0, h * 5.0) + mid * 0.2 > 0.36:
		_lay(Palette.SOOT, 0.34)
	_lay(Palette.SOOT, clampf((absf(off) - 0.19) * 3.0 + mid * 0.4, 0.0, 0.40))
	var wet := 1.0 - h / 0.17 + big * 0.5 + mid * 0.35 + fine * 0.15
	if wet > 0.0:
		_lay(Palette.MUD, clampf(0.25 + wet * 0.75, 0.0, 0.85))
	elif wet > -0.07:
		_lay(Palette.LOCUST_POD, 0.55)    # the tide line
	if fine > 0.60:
		_lay(Palette.DIRT, 0.5)
	_lay(Palette.SOOT, clampf((h - 0.41) * 6.0 + mid * 0.5, 0.0, 0.45))   # greasy where he grabs it
	var face := 0 if x < 56 else (1 if x < 154 else (2 if x < 210 else 3))
	var from: int = [0, 56, 154, 210][face]
	_hole = _corner(x - from, y, Vector2i([56, 98, 56, 98][face], size.y), 7 + int(mid * 5.0))

func _print(off: Vector2, p: Vector3) -> void:
	var cell := 0.0098
	for line in 2:
		var at := (off + Vector2(-0.014 * line, 0.088 * line)).rotated(0.05)
		var i := floori(at.x / (cell * 6.2))
		if i < 0 or i > 3 or at.y > 0.0 or at.y < -7.0 * cell:
			continue
		var col := floori((at.x - i * cell * 6.2) / cell)
		if col < 5 and str(PRINT[line * 4 + i][floori(-at.y / cell)])[col] == "1" and _mid.get_noise_3dv(p * 1.7) + _fine.get_noise_3dv(p) * 0.3 < 0.40:
			_lay(Palette.GUARD_TIDY_COAT, 0.72)

func _sack_top(x: int, y: int) -> void:
	var size := Kit.SACK_TOP.size
	var off := Vector2(x - size.x / 2.0, y - size.y / 2.0)
	_v = 0.66
	_old(_at(x, y, Kit.SACK_TOP), 0.42)
	_weave(x, y)
	_v += sin(off.angle() * 9.0 + _mid.get_noise_2d(x * 0.03, y * 0.03) * 2.0) * 0.16    # gathered to the neck
	_lay(Palette.SOOT, clampf(0.75 - off.length() / 46.0, 0.08, 0.6))
	_hole = _corner(x, y, size, 8)

func _sack_low(x: int, y: int) -> void:
	_v = 0.55
	_old(_at(x, y, Kit.SACK_LOW), 0.35)
	_weave(x, y)
	_mud(0.62 + _big.get_noise_3dv(_at(x, y, Kit.SACK_LOW)) * 0.6, _fine.get_noise_3dv(_at(x, y, Kit.SACK_LOW)))
	_hole = _corner(x, y, Kit.SACK_LOW.size, 8)

func _sack_neck(x: int, y: int) -> void:
	var p := _at(x, y, Kit.SACK_NECK, true)
	_v = 0.68
	_old(p, 0.40)
	_weave(x, y)
	_v += sin((x - Kit.PAD) / 136.0 * TAU * 11.0 + _mid.get_noise_3dv(p) * 2.5) * 0.20       # pleats
	_lay(Palette.SOOT, 0.30 + (0.3 if y > 15 and y < 26 else 0.0))
	_hole = y < 3.0 + absf(_run.get_noise_2d(x * 0.35, 3.0)) * 11.0

# ---- straps, scarf, hats ----

func _strap(x: int, y: int, i: int) -> void:
	var long := Kit.STRAPS[0].size.y as int if i < 4 else Kit.OVERS[0].size.y as int
	var p := Vector3(40.0 + i * 3.0 + x * PX, -y * PX, 0.0)
	var mid := _mid.get_noise_3dv(p)
	var fine := _fine.get_noise_3dv(p)
	_v = 0.9
	# Old webbing: brown-grey, ribbed along, polished black down the middle, threads pulled at the rims
	_lay(Palette.GUARD_STUBBLE, 0.58 + mid * 0.16)
	if x in [3, 9]:
		_lay(Palette.DIRT, 0.7 if (y + i) % 4 < 2 else 0.1)     # stitching
	if x > 4 and x < 8 and mid > -0.25:
		_lay(Palette.SOOT, 0.45)
	if y % 3 == 0:
		_lay(Palette.SOOT, 0.35)
	var worn := 1.0 - absf(y - long * (0.3 + 0.13 * (i % 3))) / 15.0 + mid * 0.8 + fine * 0.4
	_lay(Palette.DIRT, clampf(worn * 0.5, 0.0, 0.5))
	if fine > 0.6:
		_lay(Palette.DIRT, 0.4)
	_hole = mini(x, 12 - x) < int(clampf(_run.get_noise_2d(y * 0.3, i * 20.0 + (0.0 if x < 6 else 9.0)) * 3.4, 0.0, 2.0))
	# One has a rusty buckle, one is mended with a knot of wire
	var buckle := 84 if i == 0 else (40 if i == 3 else -99)
	if absi(y - buckle) < 7:
		_hole = false
		var rim := absi(y - buckle) > 4 or x < 2 or x > 10 or y == buckle
		_over = Color(Palette.GUARD_STUBBLE if rim else Palette.SOOT, 1.0)
		if rim and mid + fine > -0.2:
			_lay(Palette.RUST, 0.55)
	if i == 1 and absi(y - 58 - x / 3) < 6 and (y + x) % 3 == 0:
		_over = Color(Palette.RUST, 0.9)

# Knitted wool, pilled and matted: ribs, rows of loops, moth holes, faded and greasy.
func _wool(x: int, y: int, p: Vector3, rib: int) -> void:
	_old(p, 0.20)
	_v += [0.12, 0.04, -0.24, -0.04, 0.08, -0.16][posmod(x, rib) % 6] * (0.85 + _mid.get_noise_3dv(p) * 0.8)
	_v += 0.07 if (y + (x / rib) % 2) % 3 == 0 else -0.03
	var mid := _mid.get_noise_3dv(p * 1.3 + Vector3(0, 9, 0))
	if _fine.get_noise_3dv(p * 1.4) > 0.52:
		_lay(Palette.TEXT_GREY, 0.45)      # pills
	_lay(Palette.SOOT, clampf(0.10 + mid * 0.55, 0.0, 0.36))
	_lay(Palette.DIRT, clampf(-0.05 - mid * 0.5, 0.0, 0.28))

func _knitted(x: int, y: int, r: Rect2i, moth: float) -> void:
	var p := _at(x, y, r, r.size.x > 200)
	_v = 0.74
	if r == Kit.KNIT:      # thick ribs 3 cm wide: from a few metres they are all that is seen of the knitting
		_old(p * 0.6, 0.06)
		_v += [0.20, 0.14, 0.04, -0.10, -0.36, -0.30, -0.06, 0.10][posmod(x + int(_run.get_noise_2d(y * 0.12, 20.0) * 3.0), 8)]
		_v += 0.06 if (y + (x / 8) % 2) % 3 == 0 else -0.03
		_lay(Palette.DIRT, 0.10)
	else:
		_wool(x, y, p, 4)
	if r == Kit.KNIT:
		_lay(Palette.CONCRETE_DARK, clampf(0.22 - y / 60.0 + _mid.get_noise_3dv(p) * 0.2, 0.0, 0.24))
		var bend := _run.get_noise_2d(x * 0.04, 50.0) * 7.0        # it has slipped down in rolls
		for row: float in [13.0, 27.0]:
			_v += _fold(Vector2(0, -y), Vector2(-1, -row - bend), Vector2(1, -row - bend), 4.0, 0.0) * 1.1
		if Vector2(x - moth - 62.0, y - 21.0).length() < 3.2 or Vector2(x - moth - 110.0, (y - 12.0) * 1.5).length() < 2.6:
			_lay(Palette.SOOT, 0.95)
		# Darned with the wrong wool
		var darn := Vector2(x - 104.0, y - 20.0).rotated(0.2)
		if absf(darn.x) < 8.0 and absf(darn.y) < 6.0 and (posmod(int(darn.x), 3) == 0 or posmod(int(darn.y), 3) == 0):
			_lay(Palette.BUM_PATCH_A, 0.9)
			_v += 0.1

func _brim(x: int, y: int) -> void:
	var p := _at(x, y, Kit.BRIM, true)
	_v = 0.74
	_wool(x, y, p, 3)
	_lay(Palette.SOOT, 0.45 if y > 8 + _mid.get_noise_3dv(p) * 6.0 else 0.12)       # greasy from his forehead
	if y == 0:
		_v += 0.2
	_hole = y > 11 and _run.get_noise_2d(x * 0.3, 0.0) > 0.15

func _tweed(x: int, y: int, p: Vector3) -> void:
	_old(p, 0.20)
	_v += 0.10 if (x + y * 2) % 5 < 2 else -0.07
	_lay(Palette.DIRT, 0.30 + _mid.get_noise_3dv(p) * 0.25)

func _cap(x: int, y: int) -> void:
	var p := _at(x, y, Kit.CAP, true)
	_v = 0.85
	_tweed(x, y, p)
	_lay(Palette.SOOT, 0.55 if y > 11 + _mid.get_noise_3dv(p) * 6.0 else 0.0)
	_seam((y - 9) * PX, x * PX, PX)

func _hat_top(x: int, y: int) -> void:
	var off := Vector2(x - 39.5, y - 39.5)
	var p := _at(x, y, Kit.HAT_TOP)
	_v = 0.72
	_old(p, 0.14)
	# The ribs go over the top side by side, slipping; drawn to the middle they would be a star of wedges
	var mid := _mid.get_noise_3dv(p * 0.8)
	_v += [0.10, 0.08, 0.02, -0.06, -0.18, -0.15, -0.03, 0.05][posmod(floori(x + sin(y * 0.05) * 4.0 + mid * 5.0), 8)] * clampf(0.8 + mid, 0.3, 1.2)
	_v += 0.05 if y % 3 == 0 else -0.02
	_lay(Palette.CONCRETE_DARK, clampf(0.26 - off.length() / 150.0 + mid * 0.3, 0.0, 0.3))
	for f: Array in [[14, 30, 62, 46, 5.0, 5.0], [30, 62, 66, 22, 4.0, -4.0]]:       # sunk in, as it was pulled off and on
		_v += _fold(Vector2(x, -y) + Vector2(mid, mid) * 5.0, Vector2(f[0], -f[1]), Vector2(f[2], -f[3]), f[4], f[5]) * 0.8
	_lay(Palette.SOOT, clampf(0.30 - Vector2((off.x + 6.0) / 26.0, (off.y - 4.0) / 17.0).length() * 0.3 + mid * 0.3, 0.0, 0.4))

func _peak(x: int, y: int) -> void:
	var p := _at(x, y, Kit.PEAK)
	_v = 0.85
	_tweed(x, y, p)
	_lay(Palette.SOOT, 0.5 if absf(x - 30.0) < 13.0 + _mid.get_noise_3dv(p) * 12.0 else 0.15)   # his thumb
	if y > 23:
		_lay(Palette.TEXT_GREY, 0.45)
	_hole = _corner(x, y, Kit.PEAK.size, 6, true)

func _scarf(x: int, y: int) -> void:
	var p := _at(x, y, Kit.SCARF, true)
	_v = 0.72
	_wool(x + y, y, p, 5)
	for turn: float in [7.0, 17.0]:       # wound twice
		_v += _fold(Vector2(0, -y), Vector2(-1, -turn - sin(x * 0.045) * 4.0), Vector2(1, -turn - sin(x * 0.045) * 4.0), 3.0, 0.0)
	_lay(Palette.SOOT, 0.22)

func _scarf_tail(x: int, y: int) -> void:
	var p := _at(x, y, Kit.SCARF_TAIL)
	var mid := _mid.get_noise_3dv(p)
	_v = 0.76
	_wool(x, y, p, 4)
	_lay(Palette.CONCRETE_DARK, clampf(0.12 + mid * 0.4, 0.0, 0.28))
	if y > 47 and y < 52 or y > 55 and y < 60:    # two stripes that were light once
		_lay(Palette.WOOL_DARK, 0.75)
	for f: Array in [[10, 3, 24, 40, 3.0, 0.0], [22, 30, 12, 62, 2.5, 0.0], [40, 4, 46, 50, 3.0, 0.0]]:
		_v += _fold(Vector2(x, -y), Vector2(f[0], -f[1]), Vector2(f[2], -f[3]), f[4], f[5])
	var spill := Vector2((x - 20.0) / 9.0, (y - 26.0) / 15.0).length() + mid * 0.8
	if spill < 0.9:
		_lay(Palette.SOOT, 0.38)
	_lay(Palette.SOOT, clampf((y - 40) / 80.0 + mid * 0.3, 0.0, 0.42))
	# Torn edges, and a fringe with gaps
	var front := posmod(x - 7, 61)        # from the left edge of its front
	var edge := mini(front, 22 - front) if front < 23 else 9
	_hole = edge < int(clampf(_run.get_noise_2d(y * 0.25, 7.0 if front < 11 else 30.0) * 4.2, 0.0, 2.0))
	if y > 64:
		_hole = _hole or posmod(x, 3) == 2 or y > 69.0 + _run.get_noise_2d(floorf(x / 3.0) * 31.0, 2.0) * 9.0

# ---- his head ----

func _skin(p: Vector3) -> void:
	_v = 0.84 + _big.get_noise_3dv(p * 2.0) * 0.16 + _mid.get_noise_3dv(p * 2.0) * 0.14 + _fine.get_noise_3dv(p * 2.0) * 0.12
	_lay(Palette.DIRT, 0.60)              # weathered and unwashed: no pink
	_lay(Palette.GUARD_STUBBLE, clampf(0.16 + _mid.get_noise_3dv(p * 1.5 + Vector3(4, 0, 0)) * 0.5, 0.0, 0.42))

func _line(at: Vector2, a: Vector2, b: Vector2, wide: float) -> bool:
	return at.distance_to(Geometry2D.get_closest_point_to_segment(at, a, b)) < wide

func _face(x: int, y: int) -> void:
	var a := (x + 0.5) / 226.0 * TAU - PI       # 0 = between the eyes, + = his left
	var h := (0.5 - (y + 0.5) / 92.0) * 0.28    # up from the middle of the head
	var p := Vector3(sin(a) * 0.14 + 30.0, h, cos(a) * 0.14)
	_skin(p)
	_lay(Palette.DIRT, 0.30)                    # the reddest of the three skins must not come out pink
	var mid := _mid.get_noise_3dv(p * 1.6)
	var fine := _fine.get_noise_3dv(p * 1.3)
	var s := absf(a)
	# Sunk eyes, bags under them, crow's feet, a line from the nose down
	var eye := Vector2((s - 0.42) / 0.30, (h - 0.018) / 0.034).length() + mid * 0.25
	if eye < 1.0:
		_lay(Palette.EYE_BAG, 0.62 if eye < 0.72 else 0.34)
	if absf(h + 0.006 + (s - 0.42) * (s - 0.42) * -0.16) < 0.0026 and absf(s - 0.42) < 0.26:
		_lay(Palette.SOOT, 0.6)
	var at := Vector2(s, h * 7.0)
	for q: Array in [[0.74, 0.16, 0.98, 0.27], [0.76, 0.10, 1.02, 0.09], [0.73, 0.03, 0.96, -0.11], [0.22, -0.04, 0.42, -0.36], [0.55, -0.10, 0.74, -0.30]]:
		if _line(at + Vector2(mid * 0.04 + (0.03 if a > 0.0 else 0.0), fine * 0.03), Vector2(q[0], q[1]), Vector2(q[2], q[3]), 0.022):
			_lay(Palette.GUARD_STUBBLE, 0.7)
	# Cheeks: burst veins, not pink paint
	if Vector2((s - 0.62) / 0.26, (h + 0.030) / 0.026).length() + mid * 0.5 < 0.9 and fine > -0.05:
		_lay(Palette.GUARD_LIP, 0.38)
	# Ears: a rim, a dark hollow
	var ear := Vector2((s - 1.62) / 0.13, (h + 0.004) / 0.030).length()
	if ear < 1.0:
		_v += 0.06
		_lay(Palette.SOOT, 0.55 if ear < 0.5 else 0.10)
	elif ear < 1.25:
		_lay(Palette.SOOT, 0.6)
	# Stubble climbing to the ears, grime on the temples and the neck
	if h < 0.0 - s * 0.004 + mid * 0.03 and s < 1.5 and s > 0.2 and fine > -0.25:
		_lay(Palette.GUARD_STUBBLE, 0.55)
	if s > 1.9:
		_lay(Palette.GUARD_STUBBLE, 0.5 + mid * 0.4)
	if mid > 0.30:
		_lay(Palette.SOOT, 0.42)
	_lay(Palette.SOOT, clampf((h - 0.045) * 14.0 + mid * 0.4, 0.0, 0.5))      # the shade and dirt under the hat

# Hair, matted: locks of different lengths; n = its place for the noise. Returns how far this lock reaches, 0..1.
func _locks(x: float, y: float, n: float) -> float:
	var bend := _run.get_noise_2d(y * 0.06, n + x * 0.03) * 7.0
	var lock := _run.get_noise_2d((x + bend) * 0.16, n)
	var hair := _run.get_noise_2d((x + bend) * 0.75, n + y * 0.05)
	_v = 0.62 + lock * 0.40 + hair * 0.46
	if lock < -0.36:
		_lay(Palette.SOOT, 0.55)          # the gap between two locks
	return clampf(0.5 + lock * 0.9 + hair * 0.35, 0.0, 1.0)

func _beard(x: int, y: int) -> void:
	var size := Kit.BEARD.size
	var up := size.y - 1 - y
	var long := _locks(x, y, 11.0)
	var p := _at(x, y, Kit.BEARD)
	var mid := _mid.get_noise_3dv(p * 1.3)
	_lay(Palette.GUARD_MOUSTACHE, 0.34 + mid * 0.35)        # never white: grey-brown, in streaks
	# Yellow-brown round the mouth from the papirosa, old soup down the middle
	var mouth := 1.0 - Vector2((x - 64.0) / 21.0, (y - 8.0) / 15.0).length() + mid * 0.5
	if mouth > 0.0:
		_lay(Palette.VARNISH, 0.5 if mouth > 0.45 else 0.3)
	if absi(x - 64) < 9 - absi(y - 11) * 3:
		_lay(Palette.GUARD_MOUTH, 0.85)
	if _run.get_noise_2d(x * 0.2, 44.0) > 0.2 and y > 14:
		_lay(Palette.LOCUST_POD, 0.42)
	_lay(Palette.SOOT, clampf(0.55 - up / 26.0 + mid * 0.35, 0.0, 0.6))
	if mid > 0.38:
		_lay(Palette.DIRT, 0.6)
	_hole = up < (1.0 - long) * 11.0

func _beard_low(x: int, y: int) -> void:
	_locks(x * 1.3, y, 23.0)
	_lay(Palette.SOOT, 0.6)

func _moustache(x: int, y: int) -> void:
	var long := _locks(x * 1.4, y, 31.0)
	_lay(Palette.VARNISH, 0.46)
	_lay(Palette.SOOT, 0.30 if y > 5 else 0.0)
	_hole = y > 4.0 + long * 5.0

func _hair(x: int, y: int) -> void:
	var long := _locks(x, y, 53.0)
	_lay(Palette.GUARD_MOUSTACHE, 0.40)
	_lay(Palette.SOOT, 0.45 if y < 6 or y > 17 else 0.15)
	_hole = Kit.HAIR.size.y - 1 - y < (1.0 - long) * 10.0

func _brow(x: int, y: int) -> void:
	_locks(y * 3.0 + x, x, 61.0)
	_lay(Palette.SOOT, 0.25)
	_hole = absf(y - 5.5) > 2.0 and _run.get_noise_2d(x * 0.6, y * 0.3) > 0.25

# The front of the eye: the yellowed white is paint here, the part's own colour is his skin, so the lids are skin like his face.
func _eye(x: int, y: int) -> void:
	_skin(_at(x, y, Kit.EYE))
	_lay(Palette.DIRT, 0.30)
	_lay(Palette.GUARD_STUBBLE, 0.50)    # lids as dark and dirty as the face round them
	var lid := 3 if x > 3 and x < 12 else 4
	if y < lid or y > 7 or x < 1 or x > 14:
		if y == lid - 1 or y == 8:
			_lay(Palette.SOOT, 0.55)     # lashes, the wet line
		return
	_v = 0.95
	_over = Color(Palette.GUARD_EYE_WHITE, 1.0)
	_lay(Palette.EYE_BAG, 0.45 if y == lid else 0.18)
	if (x in [3, 12] and y > 4) or (x in [4, 11] and y == 5):
		_lay(Palette.GUARD_VEINS, 0.6)

func _nose(x: int, y: int) -> void:
	var p := _at(x, y, Kit.NOSE)
	_skin(p * 1.0)
	_v -= 0.06
	var mid := _mid.get_noise_3dv(p * 2.2)
	_lay(Palette.DIRT, 0.42)
	_lay(Palette.GUARD_STUBBLE, clampf(0.30 + mid * 0.9, 0.0, 0.66))      # grime in patches, his red skin only shows through
	_lay(Palette.SOOT, clampf(mid * 0.9 + _fine.get_noise_3dv(p * 1.2) * 0.5 - 0.10, 0.0, 0.42))
	if _fine.get_noise_3dv(p * 1.8) > 0.25:
		_lay(Palette.GUARD_STUBBLE, 0.5)             # pores
	_lay(Palette.GUARD_MOUTH, clampf((y - 8) * 0.06 + mid * 0.2, 0.0, 0.30))      # red only towards the tip
	if y > 14:
		_lay(Palette.SOOT, 0.55)
	if x < 15 or x > 28:
		_lay(Palette.GUARD_STUBBLE, 0.34)            # the sides in shade

# The bridge between his eyes and the nostrils: its two small ends, in the shade and full of dirt.
func _nose_low(x: int, y: int) -> void:
	_skin(_at(x, y, Kit.NOSE_LOW))
	_v -= 0.25
	_lay(Palette.DIRT, 0.60)
	_lay(Palette.SOOT, 0.34 + _fine.get_noise_3dv(_at(x, y, Kit.NOSE_LOW)) * 0.3)

# ---- hands ----

func _skin_bit(x: int, y: int) -> void:
	var p := _at(x, y, Kit.SKIN)
	_skin(p)
	_lay(Palette.SOOT, 0.34 + _mid.get_noise_3dv(p * 2.0) * 0.4)
	if absf(_run.get_noise_2d(x * 0.03, y * 0.12)) < 0.07 or absf(_run.get_noise_2d(x * 0.10 + 90.0, y * 0.04)) < 0.06:
		_lay(Palette.SOOT, 0.6)                      # creases

# Hanging hands: fingers side by side all round, curled under; the gaps between them cut in at the bottom.
func _hands(x: int, y: int) -> void:
	var p := _at(x, y, Kit.HANDS)
	_skin(p)
	var mid := _mid.get_noise_3dv(p * 2.0)
	var wide := 10.9
	var i := floorf(x / wide)
	var in_it := x - i * wide
	var long := 17.5 + _run.get_noise_2d(i * 37.0, 3.0) * 4.0
	_v += sin(in_it / wide * PI) * 0.22 - 0.12
	_lay(Palette.SOOT, 0.26 + mid * 0.35)
	if y > 5 and (in_it < 1.2):
		_lay(Palette.SOOT, 0.9)
		_hole = y > 13
	if absf(y - 7.0 - _run.get_noise_2d(i * 50.0, 8.0) * 2.0) < 1.1:      # knuckles, black in the folds
		_lay(Palette.SOOT, 0.55)
	elif absf(y - 4.5) < 1.5:
		_v += 0.1
		_lay(Palette.GUARD_LIP, 0.22)
	if y > long - 5.0 and in_it > 2.8 and in_it < 8.8:
		_lay(Palette.GUARD_STUBBLE if y < long - 1.5 else Palette.MUD, 0.85)   # nails with black rims
	if mid > 0.32:
		_lay(Palette.SOOT, 0.5)
	_hole = _hole or y > long

# Shut round a grip: 4 fingers across, round it from the nails (ends) over the knuckles (middle).
func _fingers(x: int, y: int) -> void:
	var p := _at(x, y, Kit.FINGERS)
	_skin(p * 1.6)
	var mid := _mid.get_noise_3dv(p * 2.0)
	_lay(Palette.SOOT, 0.28 + mid * 0.4)
	for joint: float in [20.0, 33.0, 44.0]:
		if absf(y - joint - sin(x * 0.9) * 1.2) < 1.2:
			_lay(Palette.SOOT, 0.6)
	if y < 9 or y > 54:
		_lay(Palette.GUARD_STUBBLE, 0.7)
	if y in [9, 10, 53, 54]:
		_lay(Palette.MUD, 0.9)

# ---- trousers, boots ----

func _leg(x: int, y: int, i: int) -> void:
	var r: Rect2i = Kit.LEGS[i]
	var t := (x + 0.5 - Kit.PAD) / (r.size.x - 2.0 * Kit.PAD) - 0.5      # 0 = the front, + = his left
	var s := (y + 0.5) * PX
	var p := _at(x, y, r, true)
	_v = 0.84
	_v += _big.get_noise_3dv(p) * 0.16 + _mid.get_noise_3dv(p) * 0.10 + _fine.get_noise_3dv(p) * 0.05
	_v += 0.05 if (x + y) % 4 < 2 else -0.04                             # twill
	_lay(Palette.GUARD_STUBBLE, 0.34 + _mid.get_noise_3dv(p + Vector3(2, 0, 0)) * 0.20)
	var mid := _mid.get_noise_3dv(p * 1.2)
	var fine := _fine.get_noise_3dv(p)
	var big := _big.get_noise_3dv(p + Vector3(0, 3, 0))
	var side := 1.0 if i == 0 else -1.0
	var at := Vector2(t * 0.56 * side, -s) + Vector2(mid, _mid.get_noise_3dv(p * 1.3 + Vector3(5, 0, 0))) * 0.012
	# Cloth pulled from the crotch, bunched over the knee and behind it, sagging on the boot
	for f: Array in [[-0.16, 0.06, 0.02, 0.15, 0.014, 0.02], [-0.18, 0.12, 0.00, 0.24, 0.015, 0.02], [0.18, 0.10, 0.10, 0.30, 0.016, 0.0], [-0.13, 0.33, 0.03, 0.30, 0.013, -0.015], [0.13, 0.29, 0.02, 0.33, 0.012, -0.02],
			[-0.12, 0.45, 0.06, 0.48, 0.014, 0.02], [0.15, 0.43, -0.02, 0.50, 0.013, 0.02], [0.20, 0.36, 0.28, 0.40, 0.014, 0.01], [-0.20, 0.39, -0.28, 0.36, 0.014, 0.01], [0.24, 0.46, 0.14, 0.58, 0.013, 0.0],
			[-0.16, 0.60, 0.05, 0.64, 0.015, 0.025], [0.17, 0.62, -0.04, 0.68, 0.014, 0.02], [-0.06, 0.54, -0.11, 0.66, 0.012, 0.0], [0.27, 0.64, 0.13, 0.67, 0.014, 0.02], [-0.27, 0.62, -0.14, 0.67, 0.014, 0.02]]:
		_v += _fold(at, Vector2(f[0], -f[1]), Vector2(f[2], -f[3]), f[4], f[5])
	# The baggy cloth lies in rolls: loose under the hip, tight over the knee, piled up on the boot
	var roll := s + _mid.get_noise_3dv(p * Vector3(0.7, 0.3, 0.7)) * 0.05 + sin(t * TAU + i * 1.7) * 0.022
	var piled := smoothstep(0.42, 0.66, s)
	_v += sin(roll * lerpf(46.0, 92.0, piled)) * lerpf(0.05, 0.26, maxf(piled, smoothstep(0.34, 0.28, absf(s - 0.02)) * 0.3)) * clampf(0.7 + big, 0.2, 1.2)
	_seam((absf(t) - 0.25) * 0.56, s, PX)
	_seam(s - 0.70 - mid * 0.005, x * PX, PX)
	# The knee: bald and pale, black dirt knelt into it
	var knee := 1.0 - Vector2(t / 0.17, (s - 0.385) / 0.085).length() + mid * 0.35 + fine * 0.3
	_lay(Palette.TEXT_GREY, clampf(knee * 0.55, 0.0, 0.42))
	if knee > 0.05 and mid > 0.05:
		_lay(Palette.SOOT, 0.5)
	# Hands wiped on the thighs
	var wiped := 1.0 - Vector2((t - side * 0.10) / 0.10, (s - 0.20) / 0.10).length() + mid * 0.6 + fine * 0.3
	if wiped > 0.35:
		_lay(Palette.SOOT, 0.5)
	# Mud: caked on the cuffs, splashed to the knee, higher behind
	var mud := (s - 0.54) / 0.24 + absf(t) * 0.5 + big * 0.5 + mid * 0.45 + fine * 0.2
	_mud(mud - 0.15 + fine * 0.2, fine * 0.55 + mid * 0.2)
	if mud < 0.35 and fine > 0.72 - maxf(0.0, s - 0.3) * 0.8:
		_lay(Palette.DIRT, 0.75)
	_hole = s > 0.757 - absf(_run.get_noise_2d(x * 0.4, i * 9.0)) * 0.034 and s > 0.735

func _knee(x: int, y: int) -> void:
	var size := Kit.KNEE.size
	var p := _at(x, y, Kit.KNEE)
	var mid := _mid.get_noise_3dv(p * 1.4)
	_v = 0.82 + mid * 0.25 + _fine.get_noise_3dv(p) * 0.15 + (0.07 if (x / 2 + y / 2) % 2 == 0 else -0.07)
	_lay(Palette.DIRT, 0.34)
	var edge := mini(mini(x, size.x - 1 - x), mini(y, size.y - 1 - y))
	if edge in [2, 3] and (x + y) % 8 < 4:
		_lay(Palette.STRAW, 0.8)
	elif edge < 3:
		_lay(Palette.SOOT, 0.5)
	if Vector2((x - 19.0) / 14.0, (y - 18.0) / 11.0).length() + mid * 0.7 < 0.9:
		_lay(Palette.SOOT, 0.5)
	if mid < -0.3:
		_lay(Palette.LOCUST_POD, 0.6)
	_hole = edge < int(clampf(1.2 + _run.get_noise_2d(x * 0.25, y * 0.25) * 3.0, 0.0, 2.0)) or (x > 33 and y < 4 + (x - 33))   # a corner has gone

func _leather(p: Vector3) -> void:
	_v = 0.9
	# Black once; grey-brown now, cracked
	_lay(Palette.GUARD_STUBBLE, 0.20 + _mid.get_noise_3dv(p * 1.5) * 0.25)
	if _fine.get_noise_3dv(p * 1.1) > 0.50:
		_lay(Palette.CONCRETE_DARK, 0.45)            # scuffs

func _boot(x: int, y: int, i: int) -> void:
	var r: Rect2i = Kit.BOOTS[i]
	var p := _at(x, y, r)
	_leather(p)
	var mid := _mid.get_noise_3dv(p * 1.2)
	var fine := _fine.get_noise_3dv(p)
	# The strip: from the middle of the heel round his right side, the toe, his left side; "toe" = px from the middle of the toe, 340 to the metre
	var toe := absf(x - 117.5)
	if toe < 34.0:
		_lay(Palette.CONCRETE_DARK, 0.24 + mid * 0.35 + (0.2 if fine > 0.45 else 0.0))     # the toe cap kicked grey
	if absf(toe - 34.0 - (y - 22.0) * 0.5) < 1.2:
		_lay(Palette.SOOT, 0.9)                      # the cap's seam
	for crease: float in [44.0, 52.0]:          # where the foot bends
		if absf(toe - crease - sin(y * 0.5) * 2.0) < 0.9 and y < 25:
			_lay(Palette.SOOT, 0.75)
		elif absf(toe - crease - 2.0 - sin(y * 0.5) * 2.0) < 0.9 and y < 25:
			_lay(Palette.TEXT_GREY, 0.16)
	var quarter := toe - 64.0 - (29.0 - y) * 0.55      # the side piece with the eyelets, sewn over the front
	if absf(quarter) < 1.0:
		_lay(Palette.SOOT, 0.85)
	elif absf(quarter - 2.0) < 0.6 and y % 2 == 0:
		_lay(Palette.TEXT_GREY, 0.45)
	if absf(toe - 92.0 + sin(y * 0.2) * 3.0) < 1.0:     # the piece round the heel
		_lay(Palette.SOOT, 0.85)
	elif toe > 93.0:
		_lay(Palette.CONCRETE_DARK, 0.12 + mid * 0.4)
	if y < 9:
		_lay(Palette.SOOT, 0.45)                     # in the shade of the trousers
	# The welt: a dark groove over the sole, its thread grey
	if y >= 29:
		_lay(Palette.SOOT, 0.8)
	elif y == 28 and x % 3 > 0:
		_lay(Palette.TEXT_GREY, 0.30)
	# Mud dries pale along its upper edge; more of it behind
	var mud := (y - 27.0) / 9.0 + toe * 0.0022 + _big.get_noise_3dv(p * 2.0) * 0.7 + mid * 0.5 + fine * 0.15
	if mud > 0.60:
		_lay(Palette.LOCUST_POD if mud > 0.85 else Palette.DIRT, 0.8)
	elif mud > 0.44:
		_lay(Palette.DIRT, 0.4)
	if fine > 0.7:
		_lay(Palette.DIRT, 0.5)

func _boot_top(x: int, y: int, i: int) -> void:
	var p := _at(x, y, Kit.BOOT_TOPS[i])
	_leather(p)
	var mid := _mid.get_noise_3dv(p * 1.2)
	var off := absf(x - 20.5 + mid * 2.0)
	if y > 60:
		_lay(Palette.CONCRETE_DARK, 0.24 + mid * 0.35 + (0.2 if _fine.get_noise_3dv(p) > 0.45 else 0.0))     # the toe cap (the front is down the piece), as on the sides
	if absf(y - 60.0 + off * 0.1) < 1.2:
		_lay(Palette.SOOT, 0.9)
	for crease: float in [53.0, 56.5]:
		if absf(y - crease - sin(x * 0.4) * 1.2) < 0.8:
			_lay(Palette.SOOT, 0.7)
	if off < 7.0 and y < 50 and y > 20:
		_lay(Palette.SOOT, 0.55)                     # the tongue
		if absf(fposmod(y + off * 0.7 * (1.0 if (y / 9) % 2 == 0 else -1.0), 9.0) - 4.0) < 1.2 and not (i == 1 and y > 34 and y < 43):
			_lay(Palette.WOOL_DARK, 0.9)             # string for laces; the right one has lost some
	elif off < 9.0 and y < 50 and y > 20 and y % 9 in [3, 4]:
		_lay(Palette.RUST, 0.8)
	if mid > 0.40:
		_lay(Palette.LOCUST_POD, 0.55)

func _sole(x: int, y: int, i: int) -> void:
	var p := _at(x, y, Kit.SOLES[i])
	_v = 0.7 + _mid.get_noise_3dv(p) * 0.3
	if y < 2:
		_lay(Palette.SOOT, 0.75)
	elif x % 7 < 2 and y > 5:
		_lay(Palette.SOOT, 0.8)                      # the tread
	_lay(Palette.LOCUST_POD if _fine.get_noise_3dv(p) < 0.1 else Palette.DIRT, 0.55 + _mid.get_noise_3dv(p * 1.5) * 0.5)
	_lay(Palette.DIRT, 0.35)
	if absf(x - 112.0 - i * 9.0) < 13.0 and y < 4:
		_lay(Palette.SOOT, 0.9)                      # coming off at the toe

func _boot_low(x: int, y: int) -> void:
	_v = 0.6
	_lay(Palette.SOOT, 0.7 if y % 6 < 2 else 0.2)
	_mud(0.6 + _mid.get_noise_3dv(_at(x, y, Kit.BOOT_LOW)) * 0.8, 0.0)

# ---- bottle and bag ----

func _bottle(x: int, y: int) -> void:
	var p := _at(x, y, Kit.BOTTLE)
	_v = 0.80 + _mid.get_noise_3dv(p) * 0.25
	_lay(Palette.DIRT, 0.34 + _mid.get_noise_3dv(p * 1.5) * 0.4)
	if x % 21 in [5, 6] and y > 8:
		_v += 0.3
	if y < 7:
		_lay(Palette.GUARD_STUBBLE, 0.9)             # a rag stuffed in the neck
	elif y > 26 and y < 48 and x > 14 and x < 52 and _mid.get_noise_3dv(p * 1.3 + Vector3(3, 0, 0)) < 0.25:
		_lay(Palette.WHITEWASH_DARK, 0.7)            # what is left of the label
		if y in [30, 31, 36, 40] and x % 9 < 6:
			_lay(Palette.SOOT, 0.6)
	_lay(Palette.SOOT, clampf((y - 34) / 34.0, 0.0, 0.5))

func _crumple(p: Vector3) -> void:
	# Facets: every patch of the crumpled film turns its own way, a sharp bright or black line between two
	var at := p + Vector3(_mid.get_noise_3dv(p), _mid.get_noise_3dv(p + Vector3(0, 0, 4)), 0.0) * 0.02
	var best := 9.0
	var next := 9.0
	var shade := 0.0
	var cell := Vector2i(floori(at.x / 0.045), floori(at.y / 0.045))
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var c := cell + Vector2i(dx, dy)
			var h := absi(hash(c * 7 + Vector2i(SEED, 3)))
			var d := Vector2(at.x, at.y).distance_to((Vector2(c) + Vector2(h % 97, h / 97 % 89) / 97.0) * 0.045) / 0.045
			if d < best:
				next = best
				best = d
				shade = (h / 9000 % 100) / 100.0
			else:
				next = minf(next, d)
	_v = 0.56 + shade * 0.30
	if next - best < 0.07:
		_v += 0.24 if shade > 0.45 else -0.24

func _bag(x: int, y: int) -> void:
	var size := Kit.BAG.size
	var p := _at(x, y, Kit.BAG)
	_crumple(p)
	var mid := _mid.get_noise_3dv(p * 1.2)
	var fine := _fine.get_noise_3dv(p)
	_lay(Palette.CONCRETE_DARK, 0.45)
	# A print, nearly rubbed off: a sun over two stripes (front and back)
	for middle: float in [56.5, 138.0]:
		var off := Vector2(x - middle, y - 24.0)
		if fine * 0.7 + mid < 0.16:
			if off.length() < 9.0 or (off.length() < 14.0 and off.length() > 10.5 and posmod(int(off.angle() * 14.0 / TAU * 2.0 + 40.0), 2) == 0):
				_lay(Palette.BUM_SCARF, 0.55)
			elif absf(off.x) < 21.0 and y in [42, 43, 44, 47, 48]:
				_lay(Palette.BLUEPRINT, 0.5)
	# Pulled from the handles: creases fanning down; what is in it sags and is wet
	for middle: float in [56.5, 138.0]:
		var fan := Vector2(x - middle, y + 4.0)
		if y < 26 and absf(fan.x) < 27.0 and posmod(int(fan.angle() * 13.0), 2) == 0:
			_v -= 0.14
	_lay(Palette.SOOT, 0.45 if y < 4 + mid * 4.0 else 0.0)
	var wet := (y - 36.0) / 26.0 + mid * 0.8 + fine * 0.25
	if wet > 0.25:
		_lay(Palette.LOCUST_POD if wet > 0.6 else Palette.DIRT, clampf(wet * 0.8, 0.3, 0.72))
	if fine > 0.55:
		_lay(Palette.DIRT, 0.55)
	# No square corners: the strip is side, front, side, back
	var face := 0 if x < 31 else (1 if x < 82 else (2 if x < 113 else 3))
	var from: int = [0, 31, 82, 113][face]
	_hole = _corner(x - from, y, Vector2i([31, 51, 31, 51][face], size.y), 7 + int(mid * 4.0))

func _bag_top(x: int, y: int) -> void:
	_crumple(_at(x, y, Kit.BAG_TOP))
	_lay(Palette.SOOT, 0.45)
	_hole = _corner(x, y, Kit.BAG_TOP.size, 7)

func _handles(x: int, y: int) -> void:
	_v = 0.6 + (0.2 if (x + y / 5) % 3 == 0 else -0.1)
	_lay(Palette.CONCRETE_DARK, 0.5)
	_lay(Palette.SOOT, 0.3 if y % 7 < 3 else 0.0)
