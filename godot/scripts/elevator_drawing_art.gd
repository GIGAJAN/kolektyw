# Painter of the elevator's build board (#688): the blueprint, the bill of materials, the planks, the ground and the pallet.
# Same rules and the same brush as the scrapyard (scrapyard_scale_art.gd) and the title stairwell (class Sheet): one whole
# picture per thing, colours only from Palette. Baked once by tools/bake_elevator_drawing.gd to materials/elevator/.
# What changes with the game is drawn at open time on the baked papers: plan() = the drawing, bill() = the list of needs.
extends RefCounted

const Title := preload("res://scripts/title_stairwell_art.gd")
const Scale := preload("res://scripts/scrapyard_scale_art.gd")

const DIR := "res://materials/elevator/"
const NAMES := ["blueprint", "bill", "board", "board_edge", "stake", "ground", "yard", "pallet", "pallet_edge", "sack", "bucket", "shovel", "shaft", "brick", "notes"]
const PPM := 430.0  # of the two papers: one of their pixels is about one pixel of the small picture

# Letters neither the stairwell nor the scrapyard needed.
const MORE := {
	"Ф": [[2, 0, 2, 6], [1, 1, 0, 2, 0, 3.4, 1, 4.4, 3, 4.4, 4, 3.4, 4, 2, 3, 1, 1, 1]], "У": [[0, 0, 2, 3.4], [4, 0, 1.4, 6, 0.4, 6]],
	"Й": [[0, 0, 0, 6, 4, 0, 4, 6], [1.2, -1.8, 2, -1.2, 2.8, -1.8]],
}

static func paint(n: String) -> Image:
	var me: RefCounted = (load("res://scripts/elevator_drawing_art.gd") as GDScript).new()
	return (me.call("_" + n) as Title.Sheet).image()

static func _s(wm: float, hm: float, ppm: float, rnd_seed: int) -> Title.Sheet:
	return Title.Sheet.new(wm, hm, ppm, rnd_seed)

static func _glyph(ch: String) -> Array:
	return MORE.get(ch, Scale.glyph(ch))

# ---- the drawing: strokes in pixels of the blueprint (344 x 256), one list per stage ----

const GROUND_Y := 204.0

static func _box(x: float, y: float, w: float, h: float) -> Array:
	return [x, y, x + w, y, x + w, y + h, x, y + h, x, y]

static func _circle(x: float, y: float, rx: float, ry := 0.0, a0 := 0.0, a1 := TAU, n := 20) -> Array:
	var out := []
	for i in n + 1:
		var a := lerpf(a0, a1, float(i) / n)
		out.append_array([x + cos(a) * rx, y + sin(a) * (ry if ry > 0.0 else rx)])
	return out

# What each stage looks like on paper (0 foundation .. 5 launch).
static func strokes(stage: int) -> Array:
	var out := []
	match stage:
		0:  # the slab on its footing, rails standing in it
			out = [_box(84, 204, 92, 12), [96, 216, 102, 232, 158, 232, 164, 216]]
			for i in 7:
				out.append([88 + i * 13, 216, 97 + i * 13, 204])
			for x: int in [112, 130, 148]:
				out.append([x, 204, x, 226])
				out.append([x - 4, 226, x + 4, 226])
		1:  # the lattice, narrower to the top
			out = [[104, 204, 122, 74], [156, 204, 138, 74], [118, 74, 142, 74], [118, 70, 142, 70], [118, 70, 118, 74], [142, 70, 142, 74]]
			var ys := [204.0, 172.0, 143.0, 117.0, 94.0, 74.0]
			for i in 5:
				var a: float = 18.0 * (204.0 - ys[i]) / 130.0
				var b: float = 18.0 * (204.0 - ys[i + 1]) / 130.0
				out.append([104 + a, ys[i], 156 - b, ys[i + 1]])
				out.append([156 - a, ys[i], 104 + b, ys[i + 1]])
				out.append([104 + b, ys[i + 1], 156 - b, ys[i + 1]])
		2:  # a pole, the transformer on it, the fat cable to the tower
			out = [[44, 204, 44, 122], [48, 204, 48, 122], [34, 128, 58, 128], [36, 128, 36, 122], [56, 128, 56, 122], _box(33, 146, 26, 24), [33, 151, 59, 151]]
			for x: int in [38, 43, 48, 53]:
				out.append([x, 154, x, 167])
			for x: int in [38, 46, 54]:
				out.append([x, 146, x, 140])
			var sag := []
			for i in 11:
				var t := i / 10.0
				sag.append_array([57 + 53 * t, 128 + 24 * t + sin(t * PI) * 15.0])
			out.append(sag)
		3:  # the tether, off the sheet; beside it what it is braided of
			out = [[128, 70, 128, 36], [132, 70, 132, 36], [128, 28, 128, 12], [132, 28, 132, 12], [122, 38, 138, 34], [122, 30, 138, 26], _circle(186, 40, 21), [133, 50, 160, 44, 165, 41]]
			for i in 6:
				out.append(_circle(186 + cos(i * TAU / 6) * 12.5, 40 + sin(i * TAU / 6) * 12.5, 6.0, 0.0, 0.0, TAU, 10))
			out.append(_circle(186, 40, 6.0, 0.0, 0.0, TAU, 10))
		4:  # the control cabin, a dish on its roof
			out = [_box(182, 172, 40, 32), [178, 172, 226, 172, 222, 166, 182, 166, 178, 172], _box(187, 178, 15, 11), [194.5, 178, 194.5, 189], _box(208, 180, 10, 24), [212, 166, 212, 146], [205, 135, 207, 143, 213, 147, 220, 146, 205, 135], [213, 140, 217, 136]]
		5:  # the capsule on the tether, drawn larger
			out = [[286, 10, 286, 40], [290, 10, 290, 40], [286, 146, 286, 158], [290, 146, 290, 158], [280, 40, 296, 40, 296, 48, 280, 48, 280, 40],
				[280, 48, 270, 62, 264, 84, 262, 112, 314, 112, 312, 84, 306, 62, 296, 48], _circle(288, 80, 9), _circle(288, 80, 6), [262, 104, 314, 104],
				[262, 112, 268, 124, 308, 124, 314, 112], [272, 124, 266, 146, 278, 146, 280, 124], [296, 124, 298, 146, 310, 146, 304, 124], [270, 62, 306, 62]]
	return out

const BALLOONS := [Vector2(64, 228), Vector2(174, 108), Vector2(20, 112), Vector2(108, 22), Vector2(238, 150), Vector2(330, 50)]
const LEADERS := [Vector2(92, 215), Vector2(146, 118), Vector2(33, 148), Vector2(127, 30), Vector2(221, 170), Vector2(306, 63)]
# The red pencil ring round a stage: middle and half sizes.
const RINGS := [[130, 215, 56, 25], [130, 138, 38, 74], [47, 157, 30, 51], [160, 39, 58, 33], [203, 172, 35, 43], [288, 84, 38, 80]]

# The drawing at this moment: stages before `done` are inked over and ticked, `ringed` has the red ring (-1 = none), the rest is faint.
static func plan(paper: Image, done: int, ringed: int) -> Image:
	var img := paper.duplicate() as Image
	var rng := RandomNumberGenerator.new()
	rng.seed = 688
	for i in 6:
		var inked := i < done
		var c := Palette.TEXT_PAPER if inked else Palette.WHITEWASH_LIGHT
		var al := 1.0 if inked else (0.85 if i == ringed else 0.42)
		for s: Array in strokes(i):
			for k in range(0, s.size() - 2, 2):
				Scale._pen(img, Vector2(s[k], s[k + 1]), Vector2(s[k + 2], s[k + 3]), c, al, rng, inked)
		# Its number in a circle, on a thin line
		var b: Vector2 = BALLOONS[i]
		var way: Vector2 = (LEADERS[i] - b).normalized()
		Scale._pen(img, b + way * 9.0, LEADERS[i], c, al * 0.8, rng, false)
		var ring := _circle(b.x, b.y, 9.0)
		for k in range(0, ring.size() - 2, 2):
			Scale._pen(img, Vector2(ring[k], ring[k + 1]), Vector2(ring[k + 2], ring[k + 3]), c, al, rng, inked)
		Scale.hand(img, str(i + 1), b - Vector2(3, 5), 8.0, Vector2(6, 10), c, maxf(al, 0.6), rng, inked or i == ringed)
	for i in done:
		_tick(img, BALLOONS[i] + Vector2(-2, 1), 1.0, rng)
	if ringed >= 0 and ringed < 6:
		var r: Array = RINGS[ringed]
		for turn in 2:  # a fat red pencil, round twice, never the same way
			var o := Vector2(r[0], r[1]) + Vector2(rng.randf_range(-2, 2), rng.randf_range(-2, 2))
			var half := Vector2(r[2], r[3]) * (1.0 + turn * 0.05)
			var from := rng.randf_range(3.6, 4.4)
			var last := o + Vector2(cos(from) * half.x, sin(from) * half.y)
			for k in range(1, 43):
				var a := from + k / 40.0 * TAU
				var p := o + Vector2(cos(a) * half.x, sin(a) * half.y) * (1.0 + sin(a * 3.0 + turn) * 0.025 + k * 0.0008)
				_crayon(img, last, p, rng)
				last = p
	img.generate_mipmaps()
	return img

# Fat red pencil: two pixels wide, broken by the grain of the paper.
static func _crayon(img: Image, a: Vector2, b: Vector2, rng: RandomNumberGenerator) -> void:
	for i in int(a.distance_to(b) * 1.3) + 1:
		var q := a.lerp(b, i / maxf(1.0, a.distance_to(b) * 1.3))
		for o: Vector2i in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
			var p := Vector2i(q) + o
			if p.x >= 0 and p.y >= 0 and p.x < img.get_width() and p.y < img.get_height() and rng.randf() < 0.8:
				img.set_pixelv(p, img.get_pixelv(p).lerp(Palette.WARNING_RED, rng.randf_range(0.65, 0.95)))

static func _tick(img: Image, at: Vector2, k: float, rng: RandomNumberGenerator) -> void:
	_crayon(img, at + Vector2(-7, -1) * k, at + Vector2(-1, 7) * k, rng)
	_crayon(img, at + Vector2(-1, 7) * k, at + Vector2(12, -13) * k, rng)

# ---- the bill ----

const LINE_TOP := 70
const LINE_STEP := 40

# `head` = [small line, name of the stage]; `entries` = [{id, text, amounts, full}]; `stamp` = the stage has just been finished.
static func bill(paper: Image, head: Array, entries: Array, stamp: bool) -> Image:
	var img := paper.duplicate() as Image
	var rng := RandomNumberGenerator.new()
	rng.seed = 1688
	var pen := Palette.GUARD_ARMBAND.lerp(Palette.NEAR_BLACK, 0.35)
	var wide := img.get_width()
	Scale.hand(img, head[0], Vector2(22, 24), 10.0, Vector2(6.6, 11), pen, 0.95, rng)
	var name_pitch := minf(13.0, (wide - 26.0) / maxf(1.0, String(head[1]).length()))
	Scale.hand(img, head[1], Vector2(16, 43), name_pitch, Vector2(name_pitch * 0.68, 14), Palette.EYE_VEIN, 0.95, rng)
	var under := 17.0 + String(head[1]).length() * name_pitch
	Scale._pen(img, Vector2(14, 62), Vector2(under, 61), Palette.EYE_VEIN, 0.8, rng, false)
	for i in entries.size():
		var e: Dictionary = entries[i]
		var y := float(LINE_TOP + i * LINE_STEP)
		var al := 0.6 if e["full"] else 0.95
		var text := String(e["text"])
		var amounts := String(e["amounts"])
		var p1 := minf(10.0, (wide - 28.0) / maxf(1.0, text.length()))
		var p2 := minf(12.0, (wide - 30.0) / maxf(1.0, amounts.length()))
		Scale.hand(img, text, Vector2(18, y), p1, Vector2(p1 * 0.66, 11), pen, al, rng)
		Scale.hand(img, amounts, Vector2(22, y + 16), p2, Vector2(p2 * 0.66, 13), pen, al, rng)
		if e["full"]:  # delivered: struck through and ticked
			Scale._pen(img, Vector2(14, y + 7), Vector2(20 + text.length() * p1, y + 4), Palette.EYE_VEIN, 0.95, rng)
			Scale._pen(img, Vector2(17, y + 25), Vector2(24 + amounts.length() * p2, y + 21), Palette.EYE_VEIN, 0.95, rng)
			_tick(img, Vector2(wide - 18, y + 17), 1.1, rng)
	if stamp:
		_stamp(img, "ZROBIONE", Vector2(wide * 0.5 - 2, minf(195.0, LINE_TOP + entries.size() * LINE_STEP + 22.0)), rng)  # under the last line
	img.generate_mipmaps()
	return img

# A home-made rubber stamp: a word in a frame, askew, the ink not everywhere.
static func _stamp(img: Image, word: String, at: Vector2, rng: RandomNumberGenerator) -> void:
	var lean := -0.2
	var letter := Vector2(9.0, 18.0)
	var pitch := 14.0
	var half := Vector2(word.length() * pitch * 0.5 + 5.0, 17.0)
	var lines := []
	for f: Vector2 in [half, half + Vector2(4, 4)]:
		lines.append([-f.x, -f.y, f.x, -f.y, f.x, f.y, -f.x, f.y, -f.x, -f.y])
	for i in word.length():
		for g: Array in _glyph(word[i]):
			var out := []
			for k in range(0, g.size(), 2):
				out.append_array([(i - word.length() * 0.5) * pitch + 2.0 + g[k] / 4.0 * letter.x, g[k + 1] / 6.0 * letter.y - letter.y * 0.5])
			lines.append(out)
	for l: Array in lines:
		for k in range(0, l.size() - 2, 2):
			_crayon(img, at + Vector2(l[k], l[k + 1]).rotated(lean), at + Vector2(l[k + 2], l[k + 3]).rotated(lean), rng)

# ---- the papers ----

# Painted lettering, with the letters of MORE.
static func _letters(s: Title.Sheet, text: String, x: float, y: float, cw: float, ch: float, gap: float, rm: float, c: Color, al: float) -> void:
	for i in text.length():
		for p: Array in _glyph(text[i]):
			for k in range(0, p.size() - 2, 2):
				var o := Vector2(x + i * (cw + gap), y)
				s.line(o + Vector2(p[k] / 4.0 * cw, p[k + 1] / 6.0 * ch), o + Vector2(p[k + 2] / 4.0 * cw, p[k + 3] / 6.0 * ch), rm, c, al, 0.0004, 0.1)

# A fold that was opened a hundred times: the colour is gone along it, worst where two folds cross.
static func _fold(s: Title.Sheet, a: Vector2, b: Vector2, c: Color, crosses: Array) -> void:
	var n := s.noise(0.05, 71)
	var steps := int(a.distance_to(b) * s.ppm)
	for i in steps:
		var q := a.lerp(b, float(i) / steps) * s.ppm
		var near := 99.0
		for k: Vector2 in crosses:
			near = minf(near, (q / s.ppm).distance_to(k))
		var v := n[clampi(int(q.y), 0, s.h - 1) * s.w + clampi(int(q.x), 0, s.w - 1)] + maxf(0.0, 0.05 - near) * 9.0
		var side := Vector2i(1, 0) if absf(a.x - b.x) < 0.02 else Vector2i(0, 1)
		s.mix(int(q.x), int(q.y), c, 0.75)
		if v > 0.45:
			s.mix(int(q.x) + side.x, int(q.y) + side.y, c, 0.7)
		if v > 0.58:
			s.mix(int(q.x) - side.x, int(q.y) - side.y, c, 0.6)
		s.mix(int(q.x) + side.x * 2, int(q.y) + side.y * 2, Palette.NIGHT_SKY, 0.35)

# Torn edge and corners: the paper is simply not there. `bites` = [x, y, radius] in metres.
static func _tear(s: Title.Sheet, reach: float, bites: Array) -> void:
	var n := s.noise(0.11, 72, Vector2.ONE, 5)
	var gone := PackedByteArray()
	gone.resize(s.w * s.h)
	for y in s.h:
		for x in s.w:
			var i := y * s.w + x
			var d := minf(minf(x, s.w - 1 - x), minf(y, s.h - 1 - y)) / s.ppm
			var cut := d < reach * maxf(0.0, n[i] - 0.42) * 6.0
			for b: Array in bites:
				cut = cut or Vector2(x / s.ppm - b[0], y / s.ppm - b[1]).length() < b[2] * (0.6 + n[i] * 0.8)
			gone[i] = 1 if cut else 0
	for y in s.h:
		for x in s.w:
			var i := y * s.w + x
			if gone[i]:
				s.p[i].a = 0.0
			elif (x > 0 and gone[i - 1]) or (x < s.w - 1 and gone[i + 1]) or (y > 0 and gone[i - s.w]) or (y < s.h - 1 and gone[i + s.w]):
				s.mix(x, y, Palette.WHITEWASH_LIGHT, 0.7)  # the white core of the paper

# Rust out of a nail, soaked into paper: a ragged halo and a few runs.
static func _nail(s: Title.Sheet, x: float, y: float, r: float) -> void:
	var n := s.noise(0.02, 73)
	for j in range(int((y - r) * s.ppm), int((y + r * 1.6) * s.ppm)):
		for i in range(int((x - r) * s.ppm), int((x + r) * s.ppm)):
			if i < 0 or j < 0 or i >= s.w or j >= s.h:
				continue
			var d := Vector2(i / s.ppm - x, (j / s.ppm - y) * (1.0 if j / s.ppm < y else 0.65)).length() / r
			var v := 1.0 - d + (n[j * s.w + i] - 0.5) * 0.9
			if v > 0.12:
				s.mix(i, j, Palette.RUST_BRIGHT if v < 0.42 else Palette.RUST, 0.45 if v < 0.42 else 0.75)
	s.run(x, y, r * 2.6, 0.007, Palette.RUST, 0.75)
	s.run(x + 0.006, y, r * 1.8, 0.004, Palette.RUST_BRIGHT, 0.6)

func _blueprint() -> Title.Sheet:  # 0.8 x 0.595, landscape
	var s := _s(0.8, 0.595, PPM, 6881)
	var blue := Palette.BLUEPRINT
	s.base([blue.lerp(Palette.GUARD_ARMBAND, 0.7), blue.lerp(Palette.GUARD_ARMBAND, 0.5), blue.lerp(Palette.GUARD_ARMBAND, 0.35)], 0.3)
	# The sun had the right upper part for a summer, the fold kept its shade; the left lower part got damp
	s.wash(Palette.EYE_IRIS_LIGHT, 0.5, func(x: float, y: float) -> float: return clampf(0.3 + (x - 0.35) * 0.8 - y * 0.55 + (0.2 if x > 0.667 else 0.0) - (0.12 if y > 0.5 else 0.0), 0.0, 1.0))
	s.wash(Palette.CONCRETE_DARK, 0.45, func(_x: float, _y: float) -> float: return 0.6)
	s.dirt(blue.lerp(Palette.EYE_IRIS_LIGHT, 0.35), 0.35, 0.14, 21, 0.55, func(_x: float, _y: float) -> float: return 0.8)
	s.dirt(Palette.WALLPAPER_DARK, 0.4, 0.13, 22, 0.5, func(x: float, y: float) -> float: return clampf(0.45 + (y - 0.55) * 0.9 - x * 0.5, 0.0, 0.9))
	var ink := Palette.WHITEWASH_LIGHT
	# The frame, the ground line with its hatching, the title block
	var px := 1.0 / PPM
	for f: Array in [[9, 7, 335, 7], [335, 7, 335, 249], [335, 249, 9, 249], [9, 249, 9, 7], [14, 204, 84, 204], [176, 204, 236, 204], [236, 212, 335, 212], [236, 212, 236, 249], [240, 216, 331, 216], [331, 216, 331, 245], [331, 245, 240, 245], [240, 245, 240, 216]]:
		s.line(Vector2(f[0], f[1]) * px, Vector2(f[2], f[3]) * px, 0.0, ink, 0.6)
	for i in 23:
		var x := 18.0 + i * 9.4
		if x < 82.0 or x > 178.0:
			s.line(Vector2(x, 204) * px, Vector2(x - 6, 211) * px, 0.0, ink, 0.4)
	# How high it is, and the middle line
	for f: Array in [[78, 70, 78, 204], [74, 70, 116, 70], [75, 73, 81, 67], [75, 207, 81, 201]]:
		s.line(Vector2(f[0], f[1]) * px, Vector2(f[2], f[3]) * px, 0.0, ink, 0.42)
	for i in 14:
		s.line(Vector2(130, 58 + i * 11) * px, Vector2(130, 64 + i * 11) * px, 0.0, ink, 0.3)
	_letters(s, "37 М", 64 * px, 58 * px, 5 * px, 8 * px, 2.5 * px, 0.0, ink, 0.6)
	_letters(s, "КОСМОЛИФТ", 245 * px, 223 * px, 6.6 * px, 14 * px, 2.9 * px, 0.002, ink, 0.9)
	# Somebody asked himself in pencil
	_letters(s, "ПОЧЕМУ", 246 * px, 176 * px, 7 * px, 10 * px, 4 * px, 0.0, Palette.PAPER, 0.75)
	_letters(s, "БЫ И НЕТ?", 243 * px, 191 * px, 7 * px, 10 * px, 3 * px, 0.0, Palette.PAPER, 0.75)
	# A glass of coffee, twice
	for q: Array in [[0.485, 0.27, 0.052, 0.55], [0.515, 0.255, 0.05, 0.3]]:
		for i in 560:
			var a := i / 560.0 * TAU
			if sin(a + q[0] * 9.0) > -0.93:
				s.disc(q[0] + cos(a) * q[2], q[1] + sin(a) * q[2], 0.002 + 0.0016 * maxf(0.0, sin(a * 2.0 + 1.0)), Palette.WOOD_DARK, q[3], 0.5)
	s.dirt(Palette.WOOD_DARK, 0.4, 0.05, 61, 0.5, func(x: float, y: float) -> float: return clampf(1.2 - Vector2((x - 0.62) * 9.0, (y - 0.43) * 6.0).length() * 0.8, 0.0, 0.85))
	for i in 9:
		s.disc(0.5 + s.rng.randfn(0.0, 0.06), 0.32 + s.rng.randfn(0.0, 0.04), s.rng.randf_range(0.002, 0.005), Palette.WOOD_DARK, 0.55, 0.3)
	var crosses := [Vector2(0.266, 0.298), Vector2(0.533, 0.298)]
	_fold(s, Vector2(0.266, 0.0), Vector2(0.268, 0.595), Palette.WHITEWASH_LIGHT, crosses)
	_fold(s, Vector2(0.533, 0.0), Vector2(0.531, 0.595), Palette.WHITEWASH_LIGHT, crosses)
	_fold(s, Vector2(0.0, 0.297), Vector2(0.8, 0.299), Palette.WHITEWASH_LIGHT, crosses)
	s.edge_wear(Palette.WHITEWASH_LIGHT, 0.5, 0.012, 51)
	for q: Array in [[0.022, 0.024, 0.03], [0.776, 0.022, 0.024], [0.02, 0.572, 0.018], [0.4, 0.014, 0.02]]:
		_nail(s, q[0], q[1], q[2])
	_tear(s, 0.005, [[0.8, 0.595, 0.02], [0.0, 0.3, 0.014], [0.533, 0.595, 0.016], [0.0, 0.0, 0.012], [0.266, 0.298, 0.006]])
	s.grain(0.05)
	return s

func _bill() -> Title.Sheet:  # a sheet out of a squared notebook, 0.37 x 0.53
	var s := _s(0.37, 0.53, PPM, 6882)
	s.base([Palette.TEXT_PAPER.lerp(Palette.PAPER, 0.45), Palette.TEXT_PAPER.lerp(Palette.PAPER, 0.6), Palette.PAPER.lerp(Palette.TEXT_PAPER, 0.25)], 0.12)
	for y in s.h:
		for x in s.w:
			if x % 10 == 0 or y % 10 == 0:
				s.mix(x, y, Palette.GUARD_OLD_CAP_TOP, 0.24)
	s.dirt(Palette.WALLPAPER_DARK, 0.4, 0.09, 31, 0.5, func(x: float, y: float) -> float: return 0.22 + absf(y - 0.45) * 0.6 + absf(x - 0.5) * 0.35)
	# The rain got under the top edge once
	s.dirt(Palette.WALLPAPER, 0.4, 0.08, 32, 0.5, func(x: float, y: float) -> float: return clampf(1.05 - y * 5.0 + x * 0.2, 0.0, 0.9))
	Scale.letters(s, "CO DANE,", 0.09, 0.457, 0.015, 0.021, 0.008, 0.0, Palette.STEEL_DARK, 0.8, 0.0006)
	Scale.letters(s, "TO DANE", 0.13, 0.487, 0.015, 0.021, 0.008, 0.0, Palette.STEEL_DARK, 0.8, 0.0006)
	_fold(s, Vector2(0.0, 0.262), Vector2(0.37, 0.266), Palette.TEXT_PAPER, [])
	for k in 26:  # a black thumb at the lower left
		var a := k / 26.0 * TAU
		for j in 4:
			s.disc(0.03 + cos(a) * 0.004 * (j + 1), 0.45 + sin(a) * 0.0055 * (j + 1), 0.0012, Palette.SOOT, 0.35)
	s.edge_wear(Palette.WALLPAPER_DARK, 0.6, 0.005, 51)
	_nail(s, 0.19, 0.02, 0.022)
	_tear(s, 0.004, [[0.37, 0.53, 0.024], [0.0, 0.0, 0.018], [0.0, 0.264, 0.01]])
	s.grain(0.04)
	return s

# ---- the board ----

static func _planks(s: Title.Sheet, light: Color, dark: Color) -> void:
	s.base([dark, light, dark.lerp(light, 0.5)], 0.35)
	var gr := s.noise(0.3, 4, Vector2(3.0, 0.045))
	for i in s.p.size():
		if gr[i] > 0.56:
			s.mix(i % s.w, i / s.w, Palette.FOG_CELLAR, 0.4)
		elif gr[i] < 0.36:
			s.mix(i % s.w, i / s.w, Palette.CONCRETE, 0.22)

func _board() -> Title.Sheet:  # five wet planks off a formwork, 1.4 x 0.68
	var s := _s(1.4, 0.68, 330.0, 6883)
	_planks(s, Palette.WOOD, Palette.WOOD_DARK)
	# Cement stuck to them from the last pour, and what is left of green paint on one that was a fence
	s.dirt(Palette.CONCRETE, 0.6, 0.12, 21, 0.5, func(x: float, y: float) -> float: return clampf(1.05 - Vector2((x - 0.98) * 2.4, (y - 0.95) * 1.6).length() * 1.1, 0.0, 0.95))
	s.dirt(Palette.CONCRETE_DARK, 0.6, 0.06, 22, 0.55, func(x: float, _y: float) -> float: return 0.72 - absf(x - 0.1) * 0.4)
	for y in range(int(0.272 * 330.0), int(0.408 * 330.0)):
		for x in s.w:
			if s.p[y * s.w + x].get_luminance() > 0.25 and s.rng.randf() < 0.9:
				s.mix(x, y, Palette.PAINT_GREEN_FADED, 0.45)
	for k in range(1, 5):
		var y := k * 0.136
		s.line(Vector2(0.0, y), Vector2(1.4, y + s.rng.randf_range(-0.006, 0.006)), 0.0042, Palette.NEAR_BLACK, 0.95, 0.001)
		s.line(Vector2(0.0, y + 0.007), Vector2(1.4, y + 0.007), 0.0, Palette.CONCRETE, 0.35, 0.0, 0.0, 0.4)
	for k in 5:
		for x: float in [0.17, 1.23]:
			s.bolt(x + s.rng.randf_range(-0.012, 0.012), 0.045 + k * 0.136 + s.rng.randf_range(-0.01, 0.01), 0.0045, 0.07)
			s.bolt(x + s.rng.randf_range(-0.012, 0.012), 0.1 + k * 0.136, 0.0045, 0.05)
	s.wash(Palette.FOG_CELLAR, 0.7, func(_x: float, y: float) -> float: return (y - 0.72) * 2.6)
	s.edge_wear(Palette.NEAR_BLACK, 0.7, 0.012, 51)
	s.grain(0.07)
	return s

func _board_edge() -> Title.Sheet:  # the sawn ends and the upper edge
	var s := _s(0.7, 0.03, 330.0, 6884)
	s.base([Palette.WOOD_DARK, Palette.WOOD, Palette.MORTAR_DARK], 0.03)
	s.dirt(Palette.MOSS, 0.6, 0.05, 31, 0.5, func(x: float, _y: float) -> float: return 0.75 - absf(x - 0.3) * 0.5)
	s.grain(0.1)
	return s

func _stake() -> Title.Sheet:  # a post driven into the yard, mud from below; 0.06 x 1.0
	var s := _s(0.2, 1.0, 300.0, 6885)
	s.base([Palette.WOOD_DARK, Palette.WOOD, Palette.MORTAR_DARK], 0.08)
	var gr := s.noise(0.2, 4, Vector2(0.08, 2.0))
	for i in s.p.size():
		if gr[i] > 0.56:
			s.mix(i % s.w, i / s.w, Palette.FOG_CELLAR, 0.6)
	s.dirt(Palette.MUD, 0.9, 0.06, 41, 0.45, func(_x: float, y: float) -> float: return clampf((y - 0.55) * 2.2, 0.0, 1.0))
	s.grain(0.08)
	return s

# ---- the yard ----

# A boot that walked through mud: sole with bars, heel apart. `c` over whatever is there.
static func _boot(s: Title.Sheet, x: float, y: float, ang: float, size: float, c: Color, al: float) -> void:
	for j in 30:
		for i in 13:
			var u := (i / 12.0 - 0.5) * 2.0
			var v := j / 29.0
			var half := 0.78 + 0.22 * sin(v * PI * 1.2 + 0.2) if v < 0.66 else 0.72
			if absf(u) > half or (v > 0.63 and v < 0.7) or (j % 4 == 3 and absf(u) < half * 0.85) or s.rng.randf() < 0.14:
				continue
			var q := Vector2(u * 0.05, (v - 0.5) * 0.28).rotated(ang) * size + Vector2(x, y)
			s.disc(q.x, q.y, 0.0048 * size, c, al, 0.3)

func _ground() -> Title.Sheet:  # the trodden yard from above, 3.0 x 2.3; the board stands along y 1.3
	var s := _s(3.0, 2.3, 230.0, 6886)
	s.base([Palette.MUD, Palette.FLOOR_DARK, Palette.CINDER, Palette.MUD.lerp(Palette.DIRT, 0.35)], 0.4)
	s.dirt(Palette.DIRT, 0.5, 0.25, 21, 0.52, func(_x: float, y: float) -> float: return 0.55 + y * 0.2)
	s.dirt(Palette.CONCRETE_DARK, 0.6, 0.18, 22, 0.55, func(x: float, y: float) -> float: return clampf(1.05 - Vector2((x - 0.68) * 2.6, (y - 0.66) * 3.0).length(), 0.0, 0.9))  # spilt cement
	# Water in the low places: the night in it, a pale rim
	var n := s.noise(0.45, 23)
	for y in s.h:
		for x in s.w:
			var v := n[y * s.w + x] - 0.25 * absf(y / float(s.h) - 0.72)
			if v > 0.63:
				s.p[y * s.w + x] = Palette.NIGHT_SKY.lerp(Palette.FLOOR_DARK, 0.45 if v > 0.68 else 0.7)
			elif v > 0.612:
				s.mix(x, y, Palette.CONCRETE, 0.35)
			elif v > 0.57:
				s.mix(x, y, Palette.FOG_CELLAR, 0.5)
	for i in 900:  # gravel
		var o := Vector2(s.rng.randf() * 3.0, s.rng.randf() * 2.3)
		var r := s.rng.randf_range(0.003, 0.009)
		s.disc(o.x + r * 0.5, o.y + r * 0.7, r, Palette.NEAR_BLACK, 0.6)
		s.disc(o.x, o.y, r, [Palette.CONCRETE_DARK, Palette.SILICATE_DARK, Palette.CINDER, Palette.BRICK_DARK][i % 4], 0.9, 0.2)
	for i in 9:  # to the board and back
		_boot(s, 1.35 + s.rng.randfn(0.0, 0.3), 1.45 + s.rng.randf_range(0.0, 0.6), s.rng.randfn(0.0, 0.5) + (PI if i % 2 else 0.0), 1.0, Palette.NEAR_BLACK, 0.6)
	# A line snapped in chalk: here it will stand
	s.line(Vector2(0.0, 1.62), Vector2(3.0, 1.56), 0.006, Palette.WHITEWASH_LIGHT, 0.5, 0.002, 0.6, 0.25)
	s.grain(0.08)
	return s

func _yard() -> Title.Sheet:  # what stands behind it at night: two panel blocks in the haze, a few windows awake; 4.4 x 1.9
	var s := _s(4.4, 1.9, 150.0, 6887)
	var sky := Palette.NIGHT_SKY.lerp(Palette.GUARD_COAT, 0.7)
	s.base([sky, sky.lerp(Palette.GUARD_OLD_COAT, 0.1), sky], 0.6)
	s.wash(Palette.GUARD_OLD_COAT, 0.4, func(_x: float, y: float) -> float: return y * 1.1 - 0.3)
	for b: Array in [[-0.1, 0.18, 1.55, 6], [2.7, 0.05, 1.9, 7]]:
		var c := sky.lerp(Palette.CONCRETE_DARK, 0.13)
		s.rect(b[0], b[1], b[2], 1.9, c)
		var cols := int(b[2] / 0.2)
		for f in 9:
			s.rect(b[0], b[1] + 0.19 * f, b[2], 0.007, Palette.FOG_CELLAR, 0.7)
			for i in cols:
				var x: float = b[0] + 0.06 + i * 0.2
				var y: float = b[1] + 0.05 + f * 0.19
				if i % 3 == 0:
					s.rect(x - 0.045, b[1] + 0.19 * f, 0.006, 0.19, Palette.FOG_CELLAR, 0.6)
				s.rect(x, y, 0.085, 0.1, sky.lerp(Palette.NEAR_BLACK, 0.65))
				if Ps1Draw.hash01(i, f, int(b[3])) > 0.9:
					var lit := Palette.FLASHLIGHT.lerp(Palette.RUST, 0.62 + 0.25 * Ps1Draw.hash01(f, i, 3))
					s.rect(x, y, 0.085, 0.1, lit)
					s.rect(x + 0.05, y, 0.03, 0.1, lit.lerp(Palette.RUST, 0.6))  # the curtain
				s.rect(x + 0.04, y, 0.007, 0.1, Palette.FOG_CELLAR)
		s.dirt(Palette.FOG_CELLAR, 0.5, 0.35, 31, 0.5, func(x: float, y: float) -> float: return 0.55 + y * 0.25 if absf(x - 0.48) > 0.13 else 0.0)
	s.wash(Palette.NEAR_BLACK, 0.95, func(_x: float, y: float) -> float: return (y - 0.3) * 2.3)  # the yard itself is dark
	s.grain(0.05)
	return s

# ---- on the ground ----

func _pallet() -> Title.Sheet:  # the whole top of the pallet, 0.72 x 0.4: people stand on it to reach the board
	var s := _s(0.72, 0.4, 420.0, 6888)
	_planks(s, Palette.VARNISH.lerp(Palette.CONCRETE_DARK, 0.4), Palette.WOOD)
	_boot(s, 0.2, 0.17, 0.3, 0.9, Palette.MUD, 0.85)
	_boot(s, 0.33, 0.25, 0.15, 0.9, Palette.MUD, 0.6)
	_boot(s, 0.58, 0.15, -2.7, 0.9, Palette.NEAR_BLACK, 0.55)
	s.dirt(Palette.RUST, 0.6, 0.09, 31, 0.5, func(x: float, y: float) -> float: return clampf(0.95 - Vector2((x - 0.55) * 1.6, y - 0.5).length() * 1.1, 0.0, 0.9))  # the steel that lay here
	s.scratches(0.0, 0.0, 0.72, 0.4, 60, Palette.VARNISH_LIGHT, 0.5, 0.07)
	s.edge_wear(Palette.FOG_CELLAR, 0.7, 0.012, 51)
	for k in 5:
		for x: float in [0.04, 0.36, 0.68]:
			s.bolt(x + s.rng.randf_range(-0.008, 0.008), 0.035 + k * 0.082, 0.0035, 0.018)
	s.grain(0.08)
	return s

func _pallet_edge() -> Title.Sheet:
	var s := _s(0.72, 0.08, 360.0, 6889)
	_planks(s, Palette.WOOD, Palette.WOOD_DARK)
	s.dirt(Palette.MUD, 0.9, 0.05, 41, 0.45, func(_x: float, y: float) -> float: return y)
	s.grain(0.09)
	return s

func _sack() -> Title.Sheet:  # an old tarpaulin spread on the mud, 0.76 x 0.44
	var s := _s(0.76, 0.44, 400.0, 6890)
	s.base([Palette.GUARD_GREEN, Palette.GUARD_GREEN_DARK, Palette.GUARD_GREEN.lerp(Palette.STRAW, 0.25)], 0.16)
	for y in s.h:
		for x in s.w:
			if (x + y) % 3 == 0:
				s.mix(x, y, Palette.FOG_CELLAR, 0.18)
	s.rect(0.44, 0.24, 0.13, 0.1, Palette.GAS_BOTTLE_GREEN.lerp(Palette.STRAW, 0.35))  # a patch, sewn with string
	for i in 13:
		for q: Vector2 in [Vector2(0.44 + i * 0.01, 0.24), Vector2(0.44 + i * 0.01, 0.34), Vector2(0.44, 0.24 + i * 0.0078), Vector2(0.57, 0.24 + i * 0.0078)]:
			s.disc(q.x, q.y, 0.002, Palette.PAPER, 0.7 * float(i % 2))
	_fold(s, Vector2(0.25, 0.0), Vector2(0.253, 0.44), Palette.STRAW, [])
	_fold(s, Vector2(0.0, 0.2), Vector2(0.76, 0.205), Palette.STRAW, [])
	s.dirt(Palette.NEAR_BLACK, 0.6, 0.09, 31, 0.5, func(x: float, y: float) -> float: return clampf(0.95 - Vector2(x - 0.4, y - 0.45).length() * 1.2, 0.0, 0.85))  # oil
	s.dirt(Palette.MUD, 0.85, 0.06, 41, 0.47, func(x: float, y: float) -> float: return clampf(1.1 - minf(minf(x, 1.0 - x), minf(y, 1.0 - y)) * 7.0, 0.0, 1.0))
	_tear(s, 0.006, [[0.0, 0.0, 0.02], [0.76, 0.44, 0.03]])
	s.grain(0.07)
	return s

func _bucket() -> Title.Sheet:  # a zinc bucket unrolled, 0.3 x 0.09
	var s := _s(0.3, 0.09, 420.0, 6891)
	s.base([Palette.FENCE_GREY, Palette.GUARD_CUFF_STEEL, Palette.LEAD_GREY], 0.03)
	s.rect(0.0, 0.0, 0.3, 0.007, Palette.ALUMINIUM_LIGHT, 0.6)
	s.rect(0.0, 0.007, 0.3, 0.003, Palette.NEAR_BLACK, 0.7)
	s.rect(0.0, 0.03, 0.3, 0.003, Palette.STEEL_DARK, 0.7)
	s.dirt(Palette.CONCRETE, 0.8, 0.035, 31, 0.5, func(_x: float, y: float) -> float: return 0.75 - absf(y - 0.5) * 0.5)  # cement
	s.dirt(Palette.RUST, 0.8, 0.03, 32, 0.5, func(_x: float, y: float) -> float: return y * 0.95)
	for i in 5:
		s.run(s.rng.randf() * 0.3, 0.008, s.rng.randf_range(0.03, 0.07), 0.005, Palette.RUST_BRIGHT, 0.6)
	s.grain(0.07)
	return s

func _shovel() -> Title.Sheet:  # the blade, 0.14 x 0.21: mud dried on it, bare at its lower edge
	var s := _s(0.14, 0.21, 400.0, 6892)
	s.base([Palette.STEEL_DARK, Palette.RUST, Palette.STEEL_DARK.lerp(Palette.RUST, 0.5), Palette.GUARD_ZIP], 0.04)
	s.scratches(0.0, 0.05, 0.14, 0.16, 50, Palette.GUARD_CUFF_STEEL, 0.6, 0.05)
	s.dirt(Palette.DIRT, 0.9, 0.06, 31, 0.5, func(x: float, y: float) -> float: return 0.45 + y * 0.45 - absf(x - 0.5) * 0.3)
	s.rect(0.0, 0.195, 0.14, 0.015, Palette.GUARD_CUFF_STEEL, 0.6)
	s.grain(0.09)
	return s

func _shaft() -> Title.Sheet:  # its handle lying along the picture, 0.9 x 0.08: black where hands go, split near the blade
	var s := _s(0.9, 0.08, 330.0, 6895)
	_planks(s, Palette.VARNISH, Palette.WOOD)
	s.dirt(Palette.SOOT, 0.7, 0.07, 31, 0.5, func(x: float, _y: float) -> float: return 0.95 - minf(absf(x - 0.5), absf(x - 0.92)) * 3.0)
	s.dirt(Palette.MUD, 0.9, 0.05, 32, 0.5, func(x: float, _y: float) -> float: return 1.0 - x * 3.5)
	s.dirt(Palette.CONCRETE, 0.7, 0.03, 33, 0.6, func(_x: float, _y: float) -> float: return 0.75)
	s.line(Vector2(0.02, 0.03), Vector2(0.3, 0.036), 0.0, Palette.NEAR_BLACK, 0.8, 0.001)
	s.grain(0.09)
	return s

func _brick() -> Title.Sheet:  # old bricks with mortar still on them; each takes its own piece of the picture
	var s := _s(0.45, 0.45, 300.0, 6894)
	s.base([Palette.BRICK_SOOT, Palette.BRICK_DARK, Palette.BRICK_SOOT, Palette.OXIDE_RED], 0.05)
	s.dirt(Palette.CONCRETE, 0.8, 0.05, 31, 0.5, func(_x: float, _y: float) -> float: return 0.76)
	s.dirt(Palette.SOOT, 0.75, 0.06, 32, 0.55, func(_x: float, _y: float) -> float: return 0.72)
	s.grain(0.1)
	return s

func _notes() -> Title.Sheet:  # the cut edge of a bundle of money: leaf on leaf, a paper band round the middle
	var s := _s(0.12, 0.03, 640.0, 6893)
	s.base([Palette.PAPER, Palette.WALLPAPER_LIGHT, Palette.PAPER.lerp(Palette.TEXT_PAPER, 0.4)], 0.02)
	for y in s.h:
		if y % 2 == 0:
			for x in s.w:
				s.mix(x, y, Palette.OIL_GREEN_DARK, 0.3 + 0.3 * s.rng.randf())
	s.rect(0.047, 0.0, 0.026, 0.03, Palette.TEXT_PAPER)
	s.grain(0.05)
	return s
