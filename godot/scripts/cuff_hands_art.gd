# Painter of the two pictures of the handcuff games (#955), 512 px each, hard pixels, palette colours only, nothing mixed, seeded:
#   materials/cuffs/steel.png   the bracelet: lock face with the keyhole, plates, toothed arm, link, wire, bright bare steel
#   materials/cuffs/stump.png   the torn stump of sheet steel as one whole piece, and its torn top edge
# Slow, so baked once: tools/bake_cuff_hands.gd. test/cuff_hands_test.gd compares with a fresh bake.
extends RefCounted

const DIR := "res://materials/cuffs/"
const NAMES := ["steel", "stump"]
const SIZE := 512.0
# Where things are on steel.png (pixels).
const LOCK := Rect2(0, 0, 256, 192)
const LOCK_SIDE := Rect2(0, 192, 256, 40)
const BARE := Rect2(272, 0, 80, 64)         # freshly rubbed steel
const RIVET := Rect2(368, 0, 48, 48)
const CHEEK := Rect2(0, 240, 512, 48)
const EDGE := Rect2(0, 292, 512, 20)
const JAW := Rect2(0, 316, 512, 40)
const TEETH := Rect2(0, 360, 512, 16)
const LINK := Rect2(272, 72, 160, 48)
const WIRE := Rect2(272, 128, 240, 40)
const HOLE := Vector2(0.5 - 0.0033 / 0.040, 0.5 - 0.001 / 0.030)   # the keyhole on the lock's face
# On stump.png.
const FACE := Rect2(0, 0, 512, 440)
const TORN_EDGE := Rect2(0, 448, 512, 48)
const GROOVE_U := 0.150 / 0.246             # where the groove is along the stump

const STEEL: Array[Color] = [Palette.NEAR_BLACK, Palette.FELT_BLACK, Palette.STEEL_DARK, Palette.BALLAST, Palette.LEAD_GREY, Palette.GUARD_BUCKLE, Palette.PHONE_GREY, Palette.GUARD_CUFF_STEEL, Palette.ALUMINIUM, Palette.ALUMINIUM_LIGHT]
const RUSTS: Array[Color] = [Palette.SOOT, Palette.BRICK_SOOT, Palette.RUST, Palette.OXIDE_RED, Palette.RUST_BRIGHT]
const SHEET: Array[Color] = [Palette.FELT_BLACK, Palette.SOOT, Palette.WOOD_DARK, Palette.BRICK_SOOT, Palette.RUST, Palette.OXIDE_RED, Palette.RUST_BRIGHT]

var img := Image.create(int(SIZE), int(SIZE), false, Image.FORMAT_RGB8)
var rng := RandomNumberGenerator.new()
var _n := FastNoiseLite.new()

static func paint(name: String) -> Image:
	var me: RefCounted = (load("res://scripts/cuff_hands_art.gd") as GDScript).new()
	me.call("_" + name)
	return me.get("img")

func _begin(s: int) -> void:
	rng.seed = s
	_n.seed = s
	_n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_n.frequency = 1.0

func _noise(x: float, y: float, size: float, off: float) -> float:
	return clampf(0.5 + 0.75 * _n.get_noise_3d(x / size, y / size, off * 7.3), 0.0, 1.0)

func _tone(ramp: Array[Color], v: float) -> Color:
	return ramp[clampi(floori(v + rng.randf()), 0, ramp.size() - 1)]

func _put(x: int, y: int, c: Color, r := Rect2(0, 0, 512, 512)) -> void:
	if r.has_point(Vector2(x, y)):
		img.set_pixel(x, y, c)

func _stroke(a: Vector2, b: Vector2, w: int, c: Color, r: Rect2, skip := 0.0) -> void:
	var n := int(a.distance_to(b)) + 1
	var off := 0.0
	for i in n + 1:
		off = clampf(off + rng.randf_range(-0.4, 0.4), -1.5, 1.5)
		if rng.randf() < skip:
			continue
		var p := a.lerp(b, float(i) / n) + Vector2(off, -off) * 0.5
		for k in w:
			_put(int(p.x), int(p.y) + k, c, r)

# ---- the cuffs ----

# Worn steel of one part: grey where hands and cloth rub it (edges), black grease in the middle, rust creeping out of `corners`.
func _worn(r: Rect2, edge_px: float, off: float, rust: float, long := 3.0) -> void:
	for y in int(r.size.y):
		for x in int(r.size.x):
			var in_from := minf(minf(x, r.size.x - 1 - x) * 1.0, minf(y, r.size.y - 1 - y))
			var big := _noise(x / long, y, 34.0, off)
			var fine := _noise(x / long, y, 6.0, off + 1.0)
			var v := 3.6 + (big - 0.5) * 4.2 + (fine - 0.5) * 2.2
			v += smoothstep(edge_px, 0.0, in_from) * 3.2 * _noise(x, y, 11.0, off + 2.0) * 1.5
			var c := _tone(STEEL, clampf(v, 1.0, 8.6) - 0.5)
			var eat := _noise(x / long, y, 21.0, off + 3.0) + (_noise(x, y, 4.0, off + 4.0) - 0.5) * 0.35
			if eat > 1.0 - rust:
				c = _tone(RUSTS, (eat - 1.0 + rust) * 13.0)
			_put(int(r.position.x) + x, int(r.position.y) + y, c)

func _steel() -> void:
	_begin(955)
	img.fill(Palette.STEEL_DARK)
	_lock_face()
	_worn(LOCK_SIDE, 7.0, 10.0, 0.36, 2.0)
	_worn(CHEEK, 9.0, 20.0, 0.34)
	_worn(EDGE, 5.0, 30.0, 0.30)
	_worn(JAW, 8.0, 40.0, 0.26)
	_worn(TEETH, 3.0, 50.0, 0.1)
	for x in range(0, 512, 3):   # the teeth: rubbed bright on their tips
		for y in 5:
			if rng.randf() < 0.75:
				_put(x + rng.randi_range(0, 2), int(TEETH.position.y) + rng.randi_range(0, 15), Palette.ALUMINIUM)
	for y in int(BARE.size.y):   # bare steel, drawn by the strokes that made it
		var row := _noise(0.0, y, 3.0, 60.0)
		for x in int(BARE.size.x):
			_put(int(BARE.position.x) + x, int(BARE.position.y) + y, _tone(STEEL, 7.2 + row * 1.8 + _noise(x / 9.0, y, 3.0, 61.0) - 0.9))
	for y in int(RIVET.size.y):
		for x in int(RIVET.size.x):
			_put(int(RIVET.position.x) + x, int(RIVET.position.y) + y, _tone(STEEL if _noise(x, y, 9.0, 70.0) < 0.6 else RUSTS, 1.5 + 5.0 * _noise(x, y, 14.0, 71.0)))
	_worn(LINK, 6.0, 80.0, 0.42, 1.5)
	# the wire: found in the dirt, dull and rusty, its tip filed bright by the lock (the left end)
	for y in int(WIRE.size.y):
		for x in int(WIRE.size.x):
			var t := x / WIRE.size.x
			var v := 2.0 + 4.5 * _noise(x / 4.0, y, 7.0, 90.0)
			var c := _tone(RUSTS, v) if _noise(x / 2.0, y, 15.0, 91.0) > 0.45 else _tone(STEEL, v)
			_put(int(WIRE.position.x) + x, int(WIRE.position.y) + y, c)

# The big face of the lock: a stamped number, the works' mark half rubbed off, grease round the keyhole, scratches of every key that
# slipped, one corner knocked bright, rust run out of the seam.
func _lock_face() -> void:
	_worn(LOCK, 16.0, 1.0, 0.24, 1.3)
	var hole := LOCK.position + HOLE * LOCK.size
	for y in int(LOCK.size.y):
		for x in int(LOCK.size.x):
			var p := Vector2(x, y)
			var d := p.distance_to(hole) + (_noise(x, y, 9.0, 4.5) - 0.5) * 34.0
			if d < 46.0 and rng.randf() < smoothstep(50.0, 24.0, d):
				_put(x, y, _tone(STEEL, 0.4 + d / 34.0))
			if y > 150 and _noise(x, y / 5.0, 7.0, 5.5) > 0.56 + (192.0 - y) / 200.0:   # out of the seam
				_put(x, y, _tone(RUSTS, 3.0))
	# a stamped frame, bent, broken off on one side
	for l: Array in [[Vector2(16, 20), Vector2(236, 15)], [Vector2(16, 20), Vector2(20, 128)], [Vector2(238, 18), Vector2(241, 176)]]:
		_stroke(l[0], l[1], 2, Palette.FELT_BLACK, LOCK, 0.12)
		_stroke(l[0] + Vector2(2, 2), l[1] + Vector2(2, 2), 1, Palette.GUARD_CUFF_STEEL, LOCK, 0.45)
	# number 4 1 7, struck by hand, each digit at its own height
	for g: Array in [[Vector2(30, 34), [[0, 0, 0, 5], [0, 5, 4, 5], [3, 2, 3, 9]]], [Vector2(56, 38), [[2, 0, 2, 9], [0, 2, 2, 0]]], [Vector2(74, 31), [[0, 0, 4, 0], [4, 0, 1, 9]]]]:
		for s: Array in g[1]:
			var a: Vector2 = g[0] + Vector2(s[0], s[1]) * 3.4
			var b: Vector2 = g[0] + Vector2(s[2], s[3]) * 3.4
			_stroke(a, b, 3, Palette.NEAR_BLACK, LOCK, 0.05)
			_stroke(a + Vector2(2, 3), b + Vector2(2, 3), 1, Palette.ALUMINIUM, LOCK, 0.35)
	# keys that slipped
	for i in 26:
		var a := rng.randf_range(0.0, TAU)
		var from := hole + Vector2(cos(a), sin(a)) * rng.randf_range(24.0, 36.0)
		var to := from + Vector2(cos(a + rng.randf_range(-0.5, 0.5)), sin(a + rng.randf_range(-0.5, 0.5))) * rng.randf_range(8.0, 58.0)
		_stroke(from, to, 1 if i % 4 else 2, [Palette.GUARD_CUFF_STEEL, Palette.ALUMINIUM, Palette.PHONE_GREY][i % 3], LOCK, 0.2)
	# the keyhole: a round hole with a slot, its rim rubbed bright and a little torn
	for y in range(-40, 66):
		for x in range(-40, 41):
			var p := Vector2(x, y)
			var d := minf(p.length() - 18.0, maxf(absf(x) - 7.5, absf(y - 25.0) - 25.0)) + rng.randf_range(-0.6, 0.6)
			if d < 0.0:
				_put(int(hole.x) + x, int(hole.y) + y, Palette.NEAR_BLACK, LOCK)
			elif d < 6.5:
				_put(int(hole.x) + x, int(hole.y) + y, _tone(STEEL, 9.2 - d * (0.7 if x - y < 6 else 1.5)), LOCK)

# ---- the stump ----

func _stump() -> void:
	_begin(241)
	img.fill(Palette.RUST)
	var groove := FACE.position.x + GROOVE_U * FACE.size.x
	for y in int(FACE.size.y):
		for x in int(FACE.size.x):
			var big := _noise(x, y, 120.0, 1.0)
			var mid := _noise(x, y * 0.6, 26.0, 2.0)
			var fine := _noise(x, y, 5.0, 3.0)
			var down := y / FACE.size.y
			var v := 3.9 + (big - 0.5) * 3.6 + (mid - 0.5) * 3.4 + (fine - 0.5) * 2.0 - smoothstep(0.62, 1.0, down) * 3.4
			var c := _tone(SHEET, clampf(v, 0.6, 6.6) - 0.5)
			# what is left of the paint, in flakes that let go from the edges in: only the lower, sheltered part
			var paint := _noise(x, y, 62.0, 4.0) + (_noise(x, y, 8.0, 5.0) - 0.5) * 0.3 - smoothstep(0.45, 0.1, down) * 0.4
			if paint > 0.62:
				c = _tone([Palette.OIL_GREEN_DARK, Palette.GUARD_GREEN_DARK, Palette.GUARD_GREEN, Palette.PAINT_GREEN_FADED], 0.7 + fine * 2.4)
			elif paint > 0.60:
				c = Palette.FELT_BLACK
			# the torn top is thin and orange, rubbed grey where chains and sleeves went over it
			var rub := smoothstep(74.0, 0.0, y + absf(x - groove) * 0.35 + (mid - 0.5) * 60.0)
			if rng.randf() < rub * 0.85:
				c = _tone([Palette.RUST_BRIGHT, Palette.GUARD_BUCKLE, Palette.PHONE_GREY, Palette.GUARD_CUFF_STEEL], rub * 3.2 - 0.6)
			_put(x, y, c)
	# rivets with their own rust runs, one gone and only its hole left
	for r: Array in [[Vector2(92, 170), false], [Vector2(238, 178), true], [Vector2(405, 163), false], [Vector2(150, 356), false], [Vector2(376, 362), false]]:
		var o: Vector2 = r[0]
		for i in 70:
			var y := o.y + 6 + i
			var w := 9.0 * (1.0 - i / 80.0)
			for x in range(int(o.x - w), int(o.x + w)):
				if rng.randf() < 0.75 - i / 110.0:
					_put(x, int(y), Palette.BRICK_SOOT if rng.randf() < 0.55 else Palette.RUST_BRIGHT, FACE)
		for y in range(-14, 15):
			for x in range(-14, 15):
				var d := Vector2(x, y).length() + rng.randf_range(-0.8, 0.8)
				if d < 11.0:
					var lit := 3.0 - (x + y) * 0.14
					_put(int(o.x) + x, int(o.y) + y, Palette.NEAR_BLACK if r[1] else _tone(SHEET, lit + 1.0), FACE)
				elif d < 13.5:
					_put(int(o.x) + x, int(o.y) + y, Palette.SOOT, FACE)
	# old strokes of somebody else's chain beside the groove
	for i in 9:
		var x := groove + rng.randf_range(-60.0, 60.0)
		_stroke(Vector2(x, rng.randf_range(4, 26)), Vector2(x + rng.randf_range(-16, 16), rng.randf_range(40, 86)), 1, Palette.GUARD_BUCKLE, FACE, 0.3)
	for y in int(TORN_EDGE.size.y):
		for x in 512:
			var v := _noise(x / 3.0, y, 9.0, 8.0) * 6.0 + smoothstep(90.0, 20.0, absf(x - groove)) * 2.2
			_put(x, int(TORN_EDGE.position.y) + y, _tone([Palette.SOOT, Palette.BRICK_SOOT, Palette.RUST, Palette.RUST_BRIGHT, Palette.GUARD_BUCKLE, Palette.PHONE_GREY, Palette.GUARD_CUFF_STEEL], v - 0.5))
