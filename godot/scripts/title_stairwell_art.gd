# Painter of the title stairwell (#655): every surface is one whole picture (a wall, a door, a cabinet), never a tile.
# Colours only from Palette, lettering is drawn as brush strokes (no font). Slow, so it is baked once:
#   tools/bake_title_stairwell.gd writes materials/title/<name>.png, title_stairwell.gd only loads those.
# Picture rule: top of the picture = top of the thing, bottom = the floor. Sizes below are metres, `ppm` = pixels per metre.
extends RefCounted

const DIR := "res://materials/title/"
const NAMES := ["wall_left", "wall_far", "wall_right", "wall_side", "beam", "pier", "floor", "ceiling", "door_leaf", "pane",
	"mail", "mail_side", "mail_in", "board", "board_frame", "cab_in", "cab_door", "cab_side", "meter", "keyboard", "key", "tag",
	"cellar", "padlock", "beam_spot", "stove", "steel", "step_front", "step_top", "rag"]

# Letters as strokes on a 4 x 6 grid, y down. Latin and Cyrillic letters that look the same share one entry.
const GLYPHS := {
	"A": [[0, 6, 2, 0, 4, 6], [0.8, 4, 3.2, 4]], "C": [[4, 1, 3, 0, 1, 0, 0, 1.2, 0, 4.8, 1, 6, 3, 6, 4, 5]],
	"D": [[0, 0, 0, 6, 2.4, 6, 4, 4.4, 4, 1.6, 2.4, 0, 0, 0]], "E": [[4, 0, 0, 0, 0, 6, 4, 6], [0, 3, 3, 3]],
	"I": [[2, 0, 2, 6]], "K": [[0, 0, 0, 6], [4, 0, 0, 3.4], [1.2, 2.6, 4, 6]], "M": [[0, 6, 0, 0, 2, 3.4, 4, 0, 4, 6]],
	"N": [[0, 6, 0, 0, 4, 6, 4, 0]], "O": [[1, 0, 3, 0, 4, 1.2, 4, 4.8, 3, 6, 1, 6, 0, 4.8, 0, 1.2, 1, 0]],
	"R": [[0, 6, 0, 0, 3, 0, 4, 1, 4, 2.2, 3, 3.2, 0, 3.2], [1.8, 3.2, 4, 6]], "S": [[4, 0.8, 3, 0, 1, 0, 0, 1, 0, 2.2, 4, 3.8, 4, 5, 3, 6, 1, 6, 0, 5.2]],
	"U": [[0, 0, 0, 5, 1, 6, 3, 6, 4, 5, 4, 0]], "W": [[0, 0, 1, 6, 2, 2, 3, 6, 4, 0]], "Z": [[0, 0, 4, 0, 0, 6, 4, 6]],
	"Ł": [[0.8, 0, 0.8, 6, 4, 6], [-0.3, 3.9, 2.6, 2.2]], "Б": [[4, 0, 0, 0, 0, 6, 3, 6, 4, 5, 4, 3.6, 3, 2.8, 0, 2.8]],
	"В": [[0, 0, 0, 6, 3, 6, 4, 5, 4, 3.8, 3, 3, 3.6, 2.2, 3.6, 0.8, 2.8, 0, 0, 0], [0, 3, 3, 3]], "Д": [[0, 7, 0, 6, 4, 6, 4, 7], [0.6, 6, 1.4, 0, 3.4, 0, 3.4, 6]],
	"Ж": [[2, 0, 2, 6], [0, 0, 2, 3, 4, 0], [0, 6, 2, 3, 4, 6]], "И": [[0, 0, 0, 6, 4, 0, 4, 6]], "Л": [[0, 6, 1.6, 0, 4, 0, 4, 6]],
	"Н": [[0, 0, 0, 6], [4, 0, 4, 6], [0, 3, 4, 3]], "П": [[0, 6, 0, 0, 4, 0, 4, 6]], "Т": [[0, 0, 4, 0], [2, 0, 2, 6]],
	"Ц": [[0, 0, 0, 6, 4, 6, 4, 7], [3.4, 0, 3.4, 6]], "Щ": [[0, 0, 0, 6, 4, 6, 4, 7], [1.8, 0, 1.8, 6], [3.5, 0, 3.5, 6]],
	"Ь": [[0, 0, 0, 6, 3, 6, 4, 5, 4, 3.8, 3, 3, 0, 3]], "Ы": [[0, 0, 0, 6, 1.8, 6, 2.6, 5, 2.6, 4, 1.8, 3, 0, 3], [4, 0, 4, 6]], "Ю": [[0, 0, 0, 6], [0, 3, 1.4, 3], [2.4, 0, 1.4, 1.4, 1.4, 4.6, 2.4, 6, 3.2, 6, 4, 4.6, 4, 1.4, 3.2, 0, 2.4, 0]], "Ч": [[0, 0, 0, 2.6, 1, 3.4, 4, 3.4], [4, 0, 4, 6]],
	"Я": [[4, 6, 4, 0, 1, 0, 0, 1, 0, 2.2, 1, 3.2, 4, 3.2], [2, 3.2, 0, 6]],
	"0": [[1, 0, 3, 0, 4, 1.5, 4, 4.5, 3, 6, 1, 6, 0, 4.5, 0, 1.5, 1, 0]], "1": [[1, 1.4, 2.2, 0, 2.2, 6]], "2": [[0, 1, 1, 0, 3, 0, 4, 1, 4, 2.2, 0, 6, 4, 6]],
	"3": [[0, 0, 4, 0, 2, 2.4, 4, 3.6, 4, 5, 3, 6, 1, 6, 0, 5]], "4": [[3, 6, 3, 0, 0, 4, 4, 4]], "5": [[4, 0, 0.4, 0, 0, 2.6, 3, 2.4, 4, 3.6, 4, 5, 3, 6, 0, 6]],
	"6": [[3.6, 0, 1, 1.4, 0, 3.6, 0, 5, 1, 6, 3, 6, 4, 5, 4, 3.8, 3, 3, 0.4, 3]], "7": [[0, 0, 4, 0, 1.4, 6]], "8": [[1, 3, 0, 2, 0, 1, 1, 0, 3, 0, 4, 1, 4, 2, 3, 3, 1, 3, 0, 4, 0, 5, 1, 6, 3, 6, 4, 5, 4, 4, 3, 3]],
	"9": [[4, 2.6, 3, 3.2, 1, 3.2, 0, 2.2, 0, 1, 1, 0, 3, 0, 4, 1, 4, 3, 2.6, 6]], "+": [[2, 1.4, 2, 4.8], [0.3, 3, 3.7, 3]], "=": [[0.3, 2.2, 3.7, 2.2], [0.3, 4, 3.7, 4]],
}
const SAME := {"А": "A", "С": "C", "Е": "E", "К": "K", "М": "M", "О": "O"}

# One picture being painted: a plain colour buffer with helpers that take metres.
class Sheet:
	var w: int
	var h: int
	var ppm: float
	var p := PackedColorArray()
	var sd: int
	var rng := RandomNumberGenerator.new()

	func _init(wm: float, hm: float, px_per_m: float, rnd_seed: int) -> void:
		ppm = px_per_m
		w = int(roundf(wm * ppm))
		h = int(roundf(hm * ppm))
		sd = rnd_seed
		rng.seed = rnd_seed
		p.resize(w * h)

	func noise(size_m: float, off: int, squash := Vector2.ONE, octaves := 4) -> PackedFloat32Array:
		var n := FastNoiseLite.new()
		n.seed = sd * 31 + off
		n.frequency = 1.0 / maxf(1.5, size_m * ppm)
		n.fractal_octaves = octaves
		var out := PackedFloat32Array()
		out.resize(w * h)
		for y in h:
			for x in w:
				out[y * w + x] = clampf(n.get_noise_2d(x / squash.x, y / squash.y) * 0.95 + 0.5, 0.0, 1.0)
		return out

	func mix(x: int, y: int, c: Color, a: float) -> void:
		if x >= 0 and y >= 0 and x < w and y < h and a > 0.0:
			var i := y * w + x
			var al := p[i].a
			p[i] = p[i].lerp(c, minf(a, 1.0))
			p[i].a = al

	# Blotches of 2-4 tones with hard, slightly ragged edges.
	func base(cols: Array, size_m: float, x0 := 0, y0 := 0, x1 := 99999, y1 := 99999) -> void:
		var n := noise(size_m, 1)
		for y in range(y0, mini(y1, h)):
			for x in range(x0, mini(x1, w)):
				var v := (n[y * w + x] - 0.25) / 0.5 + rng.randf_range(-0.12, 0.12)
				p[y * w + x] = cols[clampi(int(v * cols.size()), 0, cols.size() - 1)]

	func rect(xm: float, ym: float, wm: float, hm: float, c: Color, a := 1.0) -> void:
		for y in range(int(ym * ppm), int((ym + hm) * ppm)):
			for x in range(int(xm * ppm), int((xm + wm) * ppm)):
				mix(x, y, c, a * rng.randf_range(0.9, 1.0) if a < 1.0 else a)

	# A panel edge: light from above, so the top/left lip is light and the bottom/right one is dark (`out` = raised).
	func lip(xm: float, ym: float, wm: float, hm: float, light: Color, dark: Color, a := 0.6, raised := true) -> void:
		var t := 1.0 / ppm * maxf(1.0, roundf(ppm / 110.0))
		var c1 := light if raised else dark
		var c2 := dark if raised else light
		rect(xm, ym, wm, t, c1, a)
		rect(xm, ym, t, hm, c1, a * 0.7)
		rect(xm, ym + hm - t, wm, t, c2, a)
		rect(xm + wm - t, ym, t, hm, c2, a)

	func disc(xm: float, ym: float, rm: float, c: Color, a := 1.0, rag := 0.0) -> void:
		var r := rm * ppm
		var o := Vector2(xm, ym) * ppm
		for y in range(int(o.y - r) - 1, int(o.y + r) + 2):
			for x in range(int(o.x - r) - 1, int(o.x + r) + 2):
				if Vector2(x + 0.5, y + 0.5).distance_to(o) <= r * (1.0 - rng.randf() * rag):
					mix(x, y, c, a)

	# Runs down from a bolt, a seam or a wet letter, thinner and paler to the end.
	func run(xm: float, ym: float, len_m: float, wide_m: float, c: Color, a: float) -> void:
		var x := xm * ppm
		var n := int(len_m * ppm)
		for j in n:
			x += rng.randf_range(-0.22, 0.22)
			var k := 1.0 - float(j) / n
			var hw := maxf(0.5, wide_m * ppm * 0.5 * (0.35 + 0.65 * k))
			for q in range(int(roundf(x - hw)), int(roundf(x + hw)) + (0 if hw > 0.5 else 1)):
				if rng.randf() < 0.45 + k * 0.6:
					mix(q, int(ym * ppm) + j, c, a * (0.35 + 0.65 * k))

	func bolt(xm: float, ym: float, rm: float, rust_len: float) -> void:
		run(xm, ym, rust_len, rm * 2.2, Palette.RUST, 0.75)
		run(xm + rm * 0.7, ym, rust_len * 0.6, rm, Palette.RUST_BRIGHT, 0.5)
		disc(xm, ym, rm * 1.5, Palette.RUST, 0.7, 0.4)
		disc(xm, ym, rm, Palette.STEEL_DARK)
		mix(int((xm - rm * 0.4) * ppm), int((ym - rm * 0.4) * ppm), Palette.ALUMINIUM, 0.8)

	# A hand's stroke: wobbly, `rag` breaks its edge up, `skip` leaves dry-brush gaps.
	func line(a: Vector2, b: Vector2, rm: float, c: Color, al: float, wob := 0.0, rag := 0.3, skip := 0.0) -> void:
		var steps := maxi(1, int(a.distance_to(b) * ppm * 1.5))
		var off := Vector2.ZERO
		for i in steps + 1:
			off = (off + Vector2(rng.randf_range(-wob, wob), rng.randf_range(-wob, wob)) * 0.35).limit_length(wob)
			if rng.randf() >= skip:
				var q := a.lerp(b, float(i) / steps) + off
				if rm * ppm < 0.8:
					mix(int(q.x * ppm), int(q.y * ppm), c, al)
				else:
					disc(q.x, q.y, rm, c, al, rag)

	func write(text: String, xm: float, ym: float, cw: float, ch: float, gap: float, rm: float, c: Color, al: float, wob := 0.0, rag := 0.3, skip := 0.0, drips := 0.0) -> void:
		var x := xm
		for i in text.length():
			var g: String = SAME.get(text[i], text[i])
			if not GLYPHS.has(g):
				x += (cw + gap) * 0.7
				continue
			var tilt := rng.randf_range(-1.0, 1.0) * wob * 3.0
			var dy := rng.randf_range(-1.0, 1.0) * wob * 2.0
			for s: Array in GLYPHS[g]:
				for k in range(0, s.size() - 2, 2):
					var a := Vector2(x + s[k] / 4.0 * cw + (3.0 - s[k + 1]) * tilt * 0.3, ym + dy + s[k + 1] / 6.0 * ch)
					var b := Vector2(x + s[k + 2] / 4.0 * cw + (3.0 - s[k + 3]) * tilt * 0.3, ym + dy + s[k + 3] / 6.0 * ch)
					line(a, b, rm, c, al, wob, rag, skip)
					if rng.randf() < drips:
						var low := a if a.y > b.y else b
						run(low.x, low.y, rng.randf_range(0.03, 0.11), rm * 0.8, c, al)
			x += (cw if g != "I" and g != "1" else cw * 0.75) + gap

	# Dirt in hard-edged blotches; `weight` says how likely it is at a height 0 (top) .. 1 (bottom).
	func dirt(c: Color, a: float, size_m: float, off: int, thr: float, weight: Callable, squash := Vector2.ONE) -> void:
		var n := noise(size_m, off, squash)
		for y in h:
			for x in w:
				var k: float = weight.call(float(x) / w, float(y) / h)
				var v := n[y * w + x] + k - 1.0
				if v > thr:
					mix(x, y, c, a if v > thr + 0.09 else a * 0.55)

	# Paint that let go in flakes: the ground colour shows, dark under the upper edge, a light lifted lip below.
	func peel(ground: Array, thr: float, size_m: float, off: int, y0m: float, y1m: float, weight: Callable) -> void:
		var n := noise(size_m, off)
		var hit := func(x: int, y: int) -> bool:
			if x < 0 or x >= w or y < int(y0m * ppm) or y >= mini(h, int(y1m * ppm)):
				return false
			return n[y * w + x] + weight.call(float(x) / w, float(y) / h) > thr
		for y in range(int(y0m * ppm), mini(h, int(y1m * ppm))):
			for x in w:
				if hit.call(x, y):
					var c: Color = ground[0] if n[((y + 11) * w + x) % (w * h)] > 0.5 else ground[1]
					if not hit.call(x, y - 1):
						mix(x, y, Palette.FOG_CELLAR, 0.75)
					elif not hit.call(x, y - 2):
						mix(x, y, c.lerp(Palette.FOG_CELLAR, 0.5), 1.0)
					else:
						mix(x, y, c, 1.0)
				elif hit.call(x, y - 1):
					mix(x, y, Palette.TEXT_PAPER, 0.3)

	func crack(xm: float, ym: float, len_m: float, ang: float, c := Palette.SOOT, a := 0.8) -> void:
		var q := Vector2(xm, ym) * ppm
		for i in int(len_m * ppm):
			ang += rng.randf_range(-0.45, 0.45)
			q += Vector2.from_angle(ang)
			mix(int(q.x), int(q.y), c, a)
			mix(int(q.x), int(q.y) + 1, Palette.WHITEWASH_LIGHT, 0.12)
			if rng.randf() < 0.03 and i > 5 and len_m > 0.15:
				crack(q.x / ppm, q.y / ppm, len_m * 0.4, ang + rng.randf_range(-1.2, 1.2), c, a * 0.8)

	func scratches(xm: float, ym: float, wm: float, hm: float, n: int, c: Color, a: float, len_m := 0.05) -> void:
		for i in n:
			var o := Vector2(xm + rng.randf() * wm, ym + rng.randf() * hm)
			line(o, o + Vector2.from_angle(rng.randf_range(-0.7, 0.7) + (PI * 0.5 if rng.randf() < 0.3 else 0.0)) * rng.randf_range(0.3, 1.0) * len_m, 0.0, c, a, 0.0, 0.0, 0.15)

	# Paint gone along the edges of a sheet-metal or wooden thing.
	func edge_wear(c: Color, a: float, reach_m: float, off: int) -> void:
		var n := noise(0.05, off)
		var r := reach_m * ppm
		for y in h:
			for x in w:
				var d := minf(minf(x, w - 1 - x), minf(y, h - 1 - y))
				if d < r and n[y * w + x] > 0.36 + 0.4 * d / r:
					mix(x, y, c, a)

	func grain(a: float) -> void:
		for i in p.size():
			var g := 1.0 + rng.randf_range(-a, a)
			var c := p[i]
			p[i] = Color(c.r * g, c.g * g, c.b * g, c.a)

	func clear_alpha() -> void:
		p.fill(Color(Palette.SOOT, 0.0))

	func image() -> Image:
		var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
		for y in h:
			for x in w:
				img.set_pixel(x, y, p[y * w + x].clamp())
		return img

static func paint(name: String) -> Image:
	return (load("res://scripts/title_stairwell_art.gd").new().call("_" + name) as Sheet).image()

static func _s(wm: float, hm: float, ppm: float, rnd_seed: int) -> Sheet:
	return Sheet.new(wm, hm, ppm, rnd_seed)

# Two-tone stairwell wall: green oil paint up to `line_y` metres from the top, dirty whitewash above it.
static func _two_tone(s: Sheet, line_y: float, peel_thr := 0.72) -> void:
	var ly := int(line_y * s.ppm)
	s.base([Palette.SILICATE_DARK, Palette.WHITEWASH_DARK, Palette.WHITEWASH_DARK, Palette.PLASTER], 0.55, 0, 0, 99999, ly)
	# Roller stripes of the last coat of whitewash
	var brush := s.noise(0.5, 5, Vector2(0.06, 1.6))
	for y in ly:
		for x in s.w:
			if brush[y * s.w + x] > 0.6:
				s.mix(x, y, Palette.WHITEWASH_DARK, 0.3)
	s.dirt(Palette.WALLPAPER_DARK, 0.32, 0.5, 11, 0.36, func(_x: float, y: float) -> float: return 1.0 - y * 1.1)
	s.peel([Palette.CONCRETE, Palette.CONCRETE_DARK], 0.88, 0.38, 12, 0.0, line_y, func(_x: float, y: float) -> float: return 0.12 - y * 0.3)
	# Decades of smoke under the ceiling
	s.dirt(Palette.SOOT, 0.45, 0.6, 13, 0.4, func(_x: float, y: float) -> float: return clampf(1.05 - y * 4.2, 0.0, 1.0))
	# Oil paint
	var n := s.noise(0.7, 21)
	var gloss := s.noise(0.5, 22, Vector2(0.09, 1.5))
	for y in range(ly, s.h):
		for x in s.w:
			var v := n[y * s.w + x] + s.rng.randf_range(-0.05, 0.05)
			var c := Palette.LAMPERIA_GREEN.lerp(Palette.GUARD_GREEN, 0.5) if v > 0.4 else Palette.OIL_GREEN_DARK.lerp(Palette.GUARD_GREEN_DARK, 0.5)
			if gloss[y * s.w + x] > 0.62:
				c = c.lerp(Palette.OIL_GREEN_LIGHT, 0.45)
			s.p[y * s.w + x] = c
	# The dark line between them, pulled by hand along a string: it wanders and is thin in places
	var wander := s.noise(0.6, 23)
	for x in s.w:
		var yy := ly + int((wander[x] - 0.5) * 0.05 * s.ppm)
		for k in range(-1, 2):
			if s.rng.randf() < 0.93:
				s.mix(x, yy + k, Palette.LAMPERIA_LINE, 0.95)
		if s.rng.randf() < 0.02:
			s.run(x / s.ppm, yy / s.ppm, s.rng.randf_range(0.03, 0.12), 0.01, Palette.LAMPERIA_LINE, 0.8)
	s.peel([Palette.PLASTER, Palette.WHITEWASH_DARK], peel_thr, 0.32, 24, line_y + 0.03, 9.0,
		func(_x: float, y: float) -> float: return maxf(0.0, y - 0.72) * 0.35)

# What the floor throws at a wall: mop marks, splashes, soot packed in the corner.
static func _wall_foot(s: Sheet) -> void:
	s.dirt(Palette.FOG_CELLAR, 0.5, 0.35, 31, 0.32, func(_x: float, y: float) -> float: return clampf((y - 0.66) * 2.1, 0.0, 0.75))
	s.dirt(Palette.MUD, 0.55, 0.12, 32, 0.4, func(_x: float, y: float) -> float: return clampf((y - 0.86) * 5.0, 0.0, 0.8))

func _wall_left() -> Sheet:  # x of the picture = distance from the camera end, 4.5 m
	var s := _s(4.5, 2.6, 96.0, 6551)
	_two_tone(s, 1.1, 0.78)
	# A leak from the flat above, dried in rings
	s.dirt(Palette.STRAW, 0.42, 0.45, 41, 0.42, func(x: float, y: float) -> float: return clampf(1.15 - absf(x - 0.56) * 5.0 - y * 1.7, 0.0, 1.0))
	for i in 16:
		s.run(2.2 + s.rng.randf() * 0.7, s.rng.randf() * 0.15, s.rng.randf_range(0.3, 1.2), 0.02, Palette.WALLPAPER_DARK, 0.4)
	# Hands and sleeves: the paint around the notice board and mailboxes is rubbed greasy-dark, then polished pale in the middle
	for c: Array in [[1.72, 1.55, 0.5], [2.6, 1.6, 0.62]]:
		for i in 260:
			var o := Vector2(c[0], c[1]) + Vector2(s.rng.randfn(0.0, 0.5), s.rng.randfn(0.0, 0.26)) * float(c[2])
			s.line(o, o + Vector2(s.rng.randf_range(0.03, 0.12), s.rng.randf_range(-0.03, 0.03)), 0.0, Palette.OIL_GREEN_LIGHT if i % 3 else Palette.FOG_CELLAR, 0.4)
	_wall_foot(s)
	for i in 5:
		s.crack(s.rng.randf_range(0.3, 4.2), s.rng.randf_range(0.0, 0.5), s.rng.randf_range(0.4, 1.0), s.rng.randf_range(0.8, 2.3))
	# Scratched with a nail through the green, down to the whitewash
	s.write("ВИТЯ+ЛЕНА", 1.25, 1.52, 0.075, 0.11, 0.028, 0.006, Palette.PLASTER, 0.85, 0.006, 0.5, 0.1)
	s.write("ДМБ 91", 2.05, 2.02, 0.1, 0.15, 0.035, 0.008, Palette.WHITEWASH_DARK, 0.85, 0.008, 0.5, 0.1)
	s.write("38 5", 1.45, 0.72, 0.06, 0.09, 0.03, 0.006, Palette.SOOT, 0.75, 0.004, 0.4, 0.1)
	# Matches stubbed out on the whitewash
	for i in 7:
		var o := Vector2(s.rng.randf_range(2.2, 3.1), s.rng.randf_range(0.1, 0.6))
		s.disc(o.x, o.y, s.rng.randf_range(0.03, 0.06), Palette.SOOT, 0.35, 0.7)
		s.line(o, o + Vector2(0.01, -0.09), 0.012, Palette.FOG_CELLAR, 0.7, 0.003, 0.5)
	s.grain(0.05)
	return s

func _wall_far() -> Sheet:  # x -2.9 .. 1.3, the wall with the entrance door
	var s := _s(4.2, 2.6, 80.0, 6552)
	_two_tone(s, 1.1, 0.77)
	# Frost and damp around the door frame (door x -0.7 .. 0.6 = 2.2 .. 3.5 in the picture)
	s.dirt(Palette.WALLPAPER_DARK, 0.45, 0.25, 41, 0.5, func(x: float, _y: float) -> float: return clampf(1.1 - absf(x * 4.2 - 2.85) * 0.7, 0.0, 0.8))
	for x: float in [2.12, 3.5]:
		s.rect(x, 0.5, 0.08, 2.1, Palette.CONCRETE_DARK, 0.8)
	_wall_foot(s)
	s.crack(2.2, 0.5, 0.7, -2.2)
	s.crack(3.5, 0.5, 0.5, -0.8)
	s.grain(0.05)
	return s

func _wall_right() -> Sheet:  # the wall at x 1.3 behind the beam and the pier's side; x of the picture = from the far end
	var s := _s(2.0, 2.6, 96.0, 6553)
	_two_tone(s, 1.1, 0.77)
	_wall_foot(s)
	s.crack(1.2, 0.0, 0.9, 1.4)
	s.grain(0.05)
	return s

func _wall_side() -> Sheet:  # wall with the cellar door, x 1.3 .. 2.3, y -0.68 .. 2.6, facing the camera
	var s := _s(1.0, 3.28, 112.0, 6554)
	_two_tone(s, 1.1, 0.77)
	# Soot and warm grease breathed out of the cellar over the door top (1.38 m from the top)
	s.dirt(Palette.SOOT, 0.6, 0.22, 41, 0.42, func(x: float, y: float) -> float: return clampf(1.05 - absf(x - 0.5) * 0.9 - absf(y * 3.28 - 1.25) * 1.3, 0.0, 1.0))
	s.dirt(Palette.FOG_CELLAR, 0.55, 0.3, 42, 0.4, func(_x: float, y: float) -> float: return clampf((y - 0.6) * 1.8, 0.0, 0.8))
	s.write("ПОДВАЛ", 0.36, 0.4, 0.056, 0.1, 0.03, 0.012, Palette.OXIDE_RED, 0.85, 0.002, 0.4, 0.15, 0.1)
	s.crack(0.1, 0.0, 0.9, 1.2)
	# Corner knocked by crates carried down
	for i in 14:
		s.disc(s.rng.randf_range(0.0, 0.02), s.rng.randf_range(1.2, 2.6), s.rng.randf_range(0.01, 0.045), Palette.CONCRETE if i % 2 else Palette.BRICK_DARK, 0.95, 0.4)
	s.grain(0.05)
	return s

func _beam() -> Sheet:  # the lintel across the stairwell, 2.6 x 0.45 m: the game's name, sprayed
	var s := _s(2.6, 0.45, 224.0, 6555)
	s.base([Palette.WHITEWASH_DARK, Palette.PLASTER, Palette.WHITEWASH_LIGHT, Palette.PLASTER], 0.3)
	s.dirt(Palette.WALLPAPER_DARK, 0.35, 0.3, 11, 0.42, func(_x: float, y: float) -> float: return 0.95 - y * 0.6)
	s.peel([Palette.CONCRETE, Palette.CONCRETE_DARK], 0.85, 0.2, 12, 0.0, 0.45, func(x: float, _y: float) -> float: return absf(x - 0.5) * 0.16)
	s.crack(0.4, 0.0, 0.5, 1.2)
	s.crack(2.1, 0.45, 0.5, -1.9)
	# Overspray first, then the strokes, then runs where the can stood still
	var red := Palette.OXIDE_RED.lerp(Palette.EYE_VEIN_DARK, 0.45)
	var x := 0.09
	for pass_no in 2:
		s.rng.seed = 77
		if pass_no == 0:
			s.write("ZŁOMIARZ", x, 0.075, 0.2, 0.225, 0.07, 0.036, red, 0.13, 0.004, 0.95, 0.3)
		else:
			s.write("ZŁOMIARZ", x, 0.075, 0.2, 0.225, 0.07, 0.0175, red, 0.95, 0.004, 0.22, 0.0, 0.3)
	s.write("WINDA KOSMICZNA ZE ZŁOMU", 0.17, 0.348, 0.043, 0.064, 0.028, 0.0072, Palette.FOG_CELLAR, 1.0, 0.0012, 0.15, 0.0)
	# The bulb hangs under the beam: soot above it
	s.dirt(Palette.SOOT, 0.45, 0.12, 41, 0.62, func(px: float, y: float) -> float: return clampf(0.98 - absf(px - 0.93) * 4.0 - (1.0 - y) * 0.25, 0.0, 1.0))
	s.edge_wear(Palette.CONCRETE_DARK, 0.7, 0.025, 51)
	s.grain(0.05)
	return s

func _pier() -> Sheet:
	var s := _s(0.6, 2.6, 112.0, 6556)
	_two_tone(s, 1.1, 0.78)
	# Rust under the cabinet's four bolts (cabinet spans y 0.8 .. 1.5 m from the top)
	for x: float in [0.09, 0.51]:
		s.run(x, 1.48, 0.6, 0.03, Palette.RUST, 0.7)
		s.run(x + 0.02, 1.48, 0.35, 0.015, Palette.RUST_BRIGHT, 0.6)
	s.dirt(Palette.SOOT, 0.5, 0.15, 41, 0.45, func(_x: float, y: float) -> float: return clampf(1.0 - absf(y * 2.6 - 0.7) * 2.4, 0.0, 1.0))
	_wall_foot(s)
	s.grain(0.05)
	return s

func _floor() -> Sheet:  # x left to right, top of the picture = the entrance door
	var s := _s(2.6, 4.5, 96.0, 6557)
	s.base([Palette.CONCRETE_DARK, Palette.CONCRETE_DARK, Palette.SILICATE_DARK], 0.4)
	# Metlakh tiles, 12 cm, laid straight once; some gone, some cracked, the pattern patched with odd ones
	var t := 0.12
	var gone := s.noise(0.5, 3)
	for j in 38:
		for i in 22:
			var c := Vector2(i * t, j * t)
			var k := mini(int((c.y + 0.06) * s.ppm), s.h - 1) * s.w + mini(int((c.x + 0.06) * s.ppm), s.w - 1)
			if gone[k] > 0.7:
				continue
			var dark := (i + j) % 2 == 0
			if s.rng.randf() < 0.04:
				dark = not dark
			var col := (Palette.OXIDE_RED if dark else Palette.WHITEWASH_DARK).lerp(Palette.CONCRETE_DARK, s.rng.randf_range(0.3, 0.6))
			s.rect(c.x + 0.011, c.y + 0.011, t - 0.01, t - 0.01, col)
			if s.rng.randf() < 0.12:
				s.crack(c.x + 0.02, c.y + 0.06, 0.1, s.rng.randf_range(-0.6, 0.6))
	# Worn pale track from the door towards the camera and to the cellar steps
	s.dirt(Palette.CONCRETE, 0.35, 0.3, 41, 0.45, func(x: float, y: float) -> float: return clampf(1.0 - absf(x - 0.5 - (y - 0.3) * 0.25) * 2.4, 0.0, 1.0))
	# Dirt pushed to the walls, melted snow by the door
	s.dirt(Palette.FOG_CELLAR, 0.65, 0.3, 42, 0.42, func(x: float, _y: float) -> float: return clampf(0.35 + absf(x - 0.5) * 1.3, 0.0, 1.0))
	s.dirt(Palette.FOG_CELLAR, 0.55, 0.3, 43, 0.5, func(x: float, y: float) -> float: return clampf(1.15 - y * 2.2 - absf(x - 0.47) * 0.9, 0.0, 1.0))
	for i in 9:  # wet boot prints
		var o := Vector2(1.2 + (0.13 if i % 2 else -0.08) + i * 0.02, 0.5 + i * 0.3)
		s.disc(o.x, o.y, 0.045, Palette.FOG_CELLAR, 0.5, 0.35)
		s.disc(o.x + 0.01, o.y + 0.1, 0.055, Palette.FOG_CELLAR, 0.5, 0.35)
		s.disc(o.x + 0.01, o.y + 0.15, 0.045, Palette.FOG_CELLAR, 0.5, 0.35)
	s.grain(0.06)
	return s

func _ceiling() -> Sheet:
	var s := _s(2.6, 4.5, 64.0, 6558)
	s.base([Palette.SILICATE_DARK, Palette.WHITEWASH_DARK, Palette.SILICATE_DARK], 0.5)
	s.dirt(Palette.SOOT, 0.5, 0.4, 41, 0.45, func(x: float, y: float) -> float: return clampf(1.0 - Vector2(x - 0.7, (y - 0.5) * 1.7).length() * 1.4, 0.0, 1.0))
	s.peel([Palette.CONCRETE, Palette.CONCRETE_DARK], 0.8, 0.4, 12, 0.0, 9.0, func(x: float, _y: float) -> float: return absf(x - 0.5) * 0.2)
	s.grain(0.05)
	return s

func _door_leaf() -> Sheet:  # the whole entrance door, 1.3 x 2.05 m, two leaves; the pane is a hole in the mesh
	var s := _s(1.3, 2.05, 128.0, 6559)
	s.base([Palette.OXIDE_RED.lerp(Palette.WOOD_DARK, 0.5), Palette.OXIDE_RED.lerp(Palette.WOOD, 0.35), Palette.OXIDE_RED.lerp(Palette.WOOD_DARK, 0.3)], 0.35)
	var gr := s.noise(0.3, 4, Vector2(0.05, 1.4))
	for i in s.p.size():
		if gr[i] > 0.58:
			s.mix(i % s.w, i / s.w, Palette.WOOD_DARK, 0.4)
	for lx: float in [0.0, 0.8]:  # wide leaf and narrow leaf
		var lw := 0.79 if lx == 0.0 else 0.5
		var px := lx + 0.12
		var pw := lw - 0.24
		s.lip(px, 1.1, pw, 0.5, Palette.VARNISH_LIGHT, Palette.FOG_CELLAR, 0.85, false)
		s.lip(px + 0.025, 1.125, pw - 0.05, 0.45, Palette.VARNISH_LIGHT, Palette.FOG_CELLAR, 0.6)
		if lx > 0.0:
			s.lip(px, 0.2, pw, 0.72, Palette.VARNISH_LIGHT, Palette.FOG_CELLAR, 0.85, false)
			s.lip(px + 0.025, 0.225, pw - 0.05, 0.67, Palette.VARNISH_LIGHT, Palette.FOG_CELLAR, 0.6)
	s.peel([Palette.WOOD, Palette.VARNISH], 0.84, 0.2, 12, 0.0, 9.0,
		func(x: float, y: float) -> float: return maxf(0.0, y - 0.45) * 0.4 + maxf(0.0, 0.12 - absf(x - 0.6)) * 1.3)
	# Tin kick plate, dented and scuffed by boots
	s.rect(0.02, 1.7, 0.76, 0.32, Palette.FENCE_GREY)
	s.rect(0.82, 1.7, 0.46, 0.32, Palette.FENCE_GREY)
	s.dirt(Palette.RUST, 0.7, 0.12, 13, 0.42, func(_x: float, y: float) -> float: return clampf((y - 0.8) * 5.0, 0.0, 0.85))
	s.scratches(0.05, 1.72, 1.2, 0.28, 60, Palette.ALUMINIUM, 0.5, 0.08)
	for x: float in [0.05, 0.4, 0.74, 0.85, 1.24]:
		s.bolt(x, 1.73, 0.009, 0.12)
	# Gap between the leaves
	s.rect(0.79, 0.0, 0.016, 2.05, Palette.NEAR_BLACK)
	# Handle side: paint polished off by hands, a long steel pull, a rim lock
	for i in 170:
		var o := Vector2(0.7 + s.rng.randfn(0.0, 0.05), 1.03 + s.rng.randfn(0.0, 0.14))
		s.line(o, o + Vector2(s.rng.randf_range(-0.04, 0.04), 0.03), 0.0, Palette.VARNISH_LIGHT if i % 3 else Palette.STRAW, 0.55)
	s.rect(0.675, 0.88, 0.05, 0.3, Palette.FOG_CELLAR, 0.8)
	s.rect(0.665, 0.87, 0.034, 0.3, Palette.FENCE_GREY)
	s.rect(0.67, 0.88, 0.012, 0.28, Palette.ALUMINIUM_LIGHT, 0.8)
	s.rect(0.63, 1.24, 0.14, 0.1, Palette.STEEL_DARK)
	s.lip(0.63, 1.24, 0.14, 0.1, Palette.ALUMINIUM, Palette.NEAR_BLACK, 0.6)
	s.disc(0.7, 1.29, 0.018, Palette.BRASS_DARK)
	s.rect(0.697, 1.288, 0.008, 0.025, Palette.NEAR_BLACK)
	# Number of the stair, stencilled
	s.write("2", 0.98, 0.42, 0.13, 0.2, 0.0, 0.017, Palette.WALLPAPER_LIGHT, 0.75, 0.003, 0.5, 0.2)
	s.dirt(Palette.FOG_CELLAR, 0.6, 0.2, 44, 0.45, func(_x: float, y: float) -> float: return clampf((y - 0.55) * 1.7, 0.0, 0.8))
	s.edge_wear(Palette.WOOD_DARK, 0.7, 0.03, 51)
	s.grain(0.06)
	return s

func _pane() -> Sheet:  # frosted glass with the yard's cold light behind it, 0.34 x 0.44
	var s := _s(0.34, 0.44, 160.0, 6560)
	var cold := Palette.DAYLIGHT_COLD
	s.base([cold.lerp(Palette.NIGHT_SKY, 0.45), cold.lerp(Palette.NIGHT_SKY, 0.25), cold.lerp(Palette.NIGHT_SKY, 0.35)], 0.12)
	s.dirt(Palette.TEXT_PAPER, 0.5, 0.06, 11, 0.4, func(x: float, y: float) -> float: return clampf(0.35 + maxf(absf(x - 0.5), y - 0.45) * 1.2, 0.0, 1.0))
	s.dirt(Palette.NIGHT_SKY, 0.6, 0.12, 12, 0.5, func(x: float, y: float) -> float: return clampf(1.2 - Vector2(x - 0.45, y - 0.4).length() * 2.0, 0.0, 0.95))
	s.crack(0.33, 0.08, 0.35, 2.4, Palette.NIGHT_SKY, 0.9)
	s.grain(0.04)
	return s

func _mail() -> Sheet:  # fronts of the 2 x 4 mailboxes, 0.88 x 0.56
	var s := _s(0.88, 0.56, 224.0, 6561)
	var blue := Palette.GUARD_OLD_CAP_TOP
	s.base([blue.lerp(Palette.GUARD_OLD_COAT, 0.5), blue, blue.lerp(Palette.PAINT_GREEN_FADED, 0.35)], 0.16)
	for r in 2:
		for c in 4:
			var o := Vector2(c * 0.22, r * 0.28)
			var tone: Color = [Palette.GUARD_OLD_COAT, Palette.PAINT_GREEN_FADED, Palette.CONCRETE, Palette.GUARD_OLD_CAP_TOP][s.rng.randi() % 4]
			s.rect(o.x, o.y, 0.22, 0.28, tone, 0.3)  # each repainted by its own tenant
			s.lip(o.x + 0.002, o.y + 0.002, 0.216, 0.276, Palette.ALUMINIUM_LIGHT, Palette.NEAR_BLACK, 0.8)
			s.lip(o.x + 0.012, o.y + 0.012, 0.196, 0.256, Palette.ALUMINIUM_LIGHT, Palette.NEAR_BLACK, 0.45, false)
			# Slot with a lip
			s.rect(o.x + 0.035, o.y + 0.04, 0.15, 0.024, Palette.NEAR_BLACK)
			s.rect(o.x + 0.03, o.y + 0.03, 0.16, 0.01, Palette.ALUMINIUM, 0.75)
			s.rect(o.x + 0.035, o.y + 0.064, 0.15, 0.006, Palette.NEAR_BLACK, 0.5)
			# Flat number, brushed on
			s.write(str(r * 4 + c + 1), o.x + 0.09, o.y + 0.1, 0.04, 0.065, 0.0, 0.0065, Palette.TEXT_PAPER, 0.85, 0.0015, 0.35, 0.1)
			# Peep holes: is there a letter?
			for k in 3:
				s.disc(o.x + 0.07 + k * 0.04, o.y + 0.2, 0.0085, Palette.NEAR_BLACK)
			# Lock with the paint scratched off around it
			s.scratches(o.x + 0.14, o.y + 0.2, 0.05, 0.05, 12, Palette.ALUMINIUM, 0.6, 0.035)
			s.disc(o.x + 0.175, o.y + 0.235, 0.012, Palette.BRASS_DARK)
			s.disc(o.x + 0.175, o.y + 0.235, 0.004, Palette.NEAR_BLACK)
			s.run(o.x + 0.02 + s.rng.randf() * 0.17, o.y + 0.07, s.rng.randf_range(0.05, 0.18), 0.012, Palette.RUST, 0.7)
	# Someone burnt letters in box 6 once
	s.dirt(Palette.FOG_CELLAR, 0.85, 0.06, 41, 0.45, func(x: float, y: float) -> float: return clampf(1.15 - Vector2((x - 0.375) * 3.2, (y - 0.5) * 2.4).length(), 0.0, 1.0))
	s.peel([Palette.RUST, Palette.RUST_BRIGHT], 0.87, 0.09, 42, 0.0, 9.0,
		func(x: float, y: float) -> float: return maxf(0.0, y - 0.55) * 0.45 + maxf(0.0, absf(x - 0.5) - 0.38) * 1.0)
	s.edge_wear(Palette.RUST, 0.8, 0.014, 51)
	s.dirt(Palette.FOG_CELLAR, 0.4, 0.15, 43, 0.45, func(_x: float, y: float) -> float: return 0.4 + y * 0.45)
	s.grain(0.06)
	return s

static func _tin(s: Sheet, a: Color, b: Color) -> Sheet:
	s.base([a, b, a.lerp(b, 0.5)], 0.12)
	s.peel([Palette.RUST, Palette.RUST_BRIGHT], 0.9, 0.11, 12, 0.0, 9.0,
		func(x: float, y: float) -> float: return maxf(0.0, 0.2 - minf(minf(x, 1.0 - x), minf(y, 1.0 - y))) * 1.2 + maxf(0.0, y - 0.7) * 0.5)
	for i in 5:
		s.run(s.rng.randf() * s.w / s.ppm, 0.0, s.rng.randf_range(0.1, 0.4), 0.014, Palette.RUST, 0.6)
	s.dirt(Palette.FOG_CELLAR, 0.45, 0.12, 13, 0.45, func(_x: float, y: float) -> float: return 0.2 + y * 0.7)
	s.edge_wear(Palette.RUST, 0.8, 0.012, 51)
	s.scratches(0.0, 0.0, s.w / s.ppm, s.h / s.ppm, 14, Palette.ALUMINIUM, 0.4)
	s.grain(0.06)
	return s

func _mail_side() -> Sheet:
	return _tin(_s(0.3, 0.56, 160.0, 6562), Palette.GUARD_OLD_CAP_TOP, Palette.GUARD_OLD_COAT)

func _mail_in() -> Sheet:
	var s := _s(0.22, 0.28, 160.0, 6563)
	s.base([Palette.NEAR_BLACK, Palette.SOOT], 0.05)
	s.rect(0.05, 0.12, 0.1, 0.16, Palette.PAPER, 0.8)
	s.rect(0.07, 0.15, 0.11, 0.13, Palette.WHITEWASH_DARK, 0.9)
	s.grain(0.1)
	return s

func _board() -> Sheet:  # notice board 0.7 x 0.5: the tenants' list and what else got pinned over the years
	var s := _s(0.7, 0.5, 256.0, 6564)
	s.base([Palette.WOOD, Palette.VARNISH, Palette.WOOD], 0.09)
	s.dirt(Palette.WOOD_DARK, 0.6, 0.1, 11, 0.45, func(_x: float, y: float) -> float: return 0.55 + y * 0.35)
	for i in 40:  # old pin holes
		s.disc(s.rng.randf() * 0.7, s.rng.randf() * 0.5, 0.003, Palette.NEAR_BLACK)
	_sheet_on(s, Vector2(0.04, 0.04), Vector2(0.33, 0.42), 0.012, Palette.PAPER)
	s.write("СПИСОК", 0.085, 0.066, 0.024, 0.036, 0.0115, 0.0035, Palette.PANEL_DARK, 0.95, 0.0006, 0.2)
	s.write("ЖИЛЬЦОВ", 0.085, 0.112, 0.021, 0.032, 0.0105, 0.0032, Palette.PANEL_DARK, 0.95, 0.0006, 0.2)
	for r in 13:  # typed: number, surname, initials
		var y := 0.165 + r * 0.0215
		var x := 0.06
		s.rect(x, y, 0.012, 0.009, Palette.PANEL_DARK, 0.9)
		x += 0.026
		for part: float in [s.rng.randf_range(0.07, 0.14), 0.016, 0.016]:
			var e := x + part
			while x < e:
				if s.rng.randf() < 0.85:
					s.rect(x, y + s.rng.randf_range(0.0, 0.003), 0.0065, 0.009, Palette.PANEL_DARK, s.rng.randf_range(0.65, 0.95))
				x += 0.0085
			x += 0.011
		s.write(str(s.rng.randi_range(1, 5)), 0.325, y - 0.001, 0.008, 0.011, 0.0, 0.0018, Palette.PANEL_DARK, 0.8)
		if r == 4 or r == 9:  # moved out, or worse
			s.line(Vector2(0.055, y + 0.006), Vector2(0.31, y + 0.002), 0.0025, Palette.EYE_VEIN, 0.9, 0.002)
	_sheet_on(s, Vector2(0.42, 0.05), Vector2(0.22, 0.17), -0.035, Palette.WHITEWASH_LIGHT)
	s.write("ВОДЫ", 0.445, 0.075, 0.025, 0.04, 0.013, 0.004, Palette.EYE_VEIN, 0.95, 0.001)
	s.write("НЕТ", 0.455, 0.135, 0.034, 0.05, 0.016, 0.005, Palette.EYE_VEIN, 0.95, 0.001)
	_sheet_on(s, Vector2(0.44, 0.27), Vector2(0.18, 0.18), 0.05, Palette.WALLPAPER_LIGHT)
	for r in 5:
		var x := 0.465
		while x < 0.59:
			s.rect(x, 0.3 + r * 0.02 + (x - 0.46) * 0.05, s.rng.randf_range(0.008, 0.025), 0.007, Palette.GUARD_TRACKSUIT, 0.8)
			x += 0.03
	for i in 6:  # tear-off phone strips, two gone
		s.rect(0.456 + i * 0.027, 0.405 + i * 0.0014, 0.003 if i != 2 and i != 3 else 0.026, 0.046, Palette.WOOD_DARK, 0.9)
	s.dirt(Palette.VARNISH, 0.35, 0.1, 43, 0.56, func(_x: float, y: float) -> float: return 0.6 + y * 0.35)
	s.edge_wear(Palette.FOG_CELLAR, 0.6, 0.02, 51)
	s.grain(0.05)
	return s

# A pinned sheet: shadow under it, sun-yellowed towards one corner, a fold, a torn corner, rusty pins.
static func _sheet_on(s: Sheet, o: Vector2, size: Vector2, skew: float, col: Color) -> void:
	var n := s.noise(0.05, int(o.x * 1000.0))
	for y in range(int(o.y * s.ppm) - 6, int((o.y + size.y) * s.ppm) + 8):
		for x in range(int(o.x * s.ppm) - 6, int((o.x + size.x) * s.ppm) + 8):
			var q := Vector2(x, y) / s.ppm - o
			q = Vector2(q.x + q.y * skew, q.y - q.x * skew)
			var v := n[clampi(y, 0, s.h - 1) * s.w + clampi(x, 0, s.w - 1)]
			var rag := (v - 0.5) * 0.012
			var torn := q.x + (size.y - q.y) < 0.045 + rag * 3.0
			if q.x > rag and q.y > rag and q.x < size.x + rag and q.y < size.y + rag and not torn:
				var c := col.lerp(Palette.STRAW, clampf(v - 0.42, 0.0, 0.3) * 1.6)
				if absf(q.y - size.y * 0.5) < 0.0022:
					c = c.lerp(Palette.WOOD, 0.5)
				s.mix(x, y, c, 1.0)
			elif q.x > 0.006 and q.y > 0.006 and q.x < size.x + 0.01 and q.y < size.y + 0.012:
				s.mix(x, y, Palette.NEAR_BLACK, 0.6)
	for px: float in [0.015, size.x - 0.015]:
		s.disc(o.x + px, o.y + 0.014 + px * skew, 0.005, Palette.RUST)
		s.run(o.x + px, o.y + 0.018 + px * skew, 0.03, 0.005, Palette.RUST_BRIGHT, 0.6)

func _board_frame() -> Sheet:
	var s := _s(0.7, 0.04, 200.0, 6565)
	s.base([Palette.WOOD_DARK, Palette.VARNISH, Palette.WOOD], 0.04)
	s.edge_wear(Palette.VARNISH_LIGHT, 0.7, 0.01, 51)
	s.grain(0.1)
	return s

func _cab_in() -> Sheet:  # back of the open fuse cabinet, 0.5 x 0.7
	var s := _s(0.5, 0.7, 224.0, 6566)
	s.base([Palette.SOOT, Palette.STEEL_DARK, Palette.SOOT], 0.12)
	s.rect(0.05, 0.05, 0.4, 0.6, Palette.WOOD, 0.95)  # mounting board
	s.dirt(Palette.WOOD_DARK, 0.7, 0.1, 11, 0.42, func(_x: float, _y: float) -> float: return 0.85)
	s.lip(0.05, 0.05, 0.4, 0.6, Palette.VARNISH_LIGHT, Palette.NEAR_BLACK, 0.7)
	# Wires: from the meter down to the plugs, one burnt
	for i in 4:
		var x := 0.12 + i * 0.085
		var c: Color = [Palette.BRICK, Palette.WHITEWASH_DARK, Palette.CABLE_BLACK, Palette.WALLPAPER][i]
		s.line(Vector2(0.17 + i * 0.045, 0.34), Vector2(x, 0.44), 0.007, c, 1.0, 0.003, 0.1)
		s.line(Vector2(x, 0.54), Vector2(x + 0.02, 0.69), 0.007, c, 1.0, 0.004, 0.1)
	for i in 4:  # porcelain screw fuses
		var x := 0.12 + i * 0.085
		s.rect(x - 0.034, 0.43, 0.068, 0.115, Palette.WHITEWASH_LIGHT)
		s.lip(x - 0.034, 0.43, 0.068, 0.115, Palette.TEXT_PAPER, Palette.SOOT, 0.8)
		s.disc(x, 0.485, 0.03, Palette.SOOT)
		s.disc(x, 0.483, 0.025, Palette.TEXT_PAPER if i != 2 else Palette.SOOT)
		s.disc(x, 0.483, 0.01, Palette.BRASS_DARK)
	s.dirt(Palette.NEAR_BLACK, 0.8, 0.06, 41, 0.5, func(x: float, y: float) -> float: return clampf(1.15 - Vector2(x - 0.58, y - 0.62).length() * 5.0, 0.0, 1.0))
	s.write("5 6 7 8", 0.095, 0.572, 0.018, 0.03, 0.026, 0.0035, Palette.TEXT_PAPER, 0.8)
	s.grain(0.06)
	return s

func _cab_door() -> Sheet:  # outside of the cabinet door
	var s := _tin(_s(0.5, 0.7, 192.0, 6567), Palette.PAINT_GREEN_FADED, Palette.TILE_GREEN_GREY)
	s.lip(0.03, 0.03, 0.44, 0.64, Palette.WHITEWASH_LIGHT, Palette.FOG_CELLAR, 0.6)
	# Hazard triangle with a bolt in it
	for y in 34:
		for x in range(-y, y + 1):
			var edge := y - absi(x) < 5 or y > 29
			s.mix(48 + x / 2 + 4, 26 + y, Palette.WARNING_BLACK if edge else Palette.SAFETY_YELLOW_FADED, 0.92 if s.rng.randf() > 0.07 else 0.2)
	s.line(Vector2(0.285, 0.2), Vector2(0.262, 0.245), 0.005, Palette.WARNING_BLACK, 1.0)
	s.line(Vector2(0.262, 0.245), Vector2(0.285, 0.245), 0.005, Palette.WARNING_BLACK, 1.0)
	s.line(Vector2(0.285, 0.245), Vector2(0.265, 0.292), 0.005, Palette.WARNING_BLACK, 1.0)
	s.write("ЩИТ 2", 0.12, 0.37, 0.042, 0.065, 0.022, 0.007, Palette.TEXT_PAPER, 0.8, 0.001, 0.5, 0.2)
	s.disc(0.06, 0.4, 0.02, Palette.STEEL_DARK)
	s.scratches(0.03, 0.34, 0.09, 0.12, 25, Palette.ALUMINIUM, 0.6, 0.05)
	return s

func _cab_side() -> Sheet:
	return _tin(_s(0.18, 0.7, 160.0, 6568), Palette.PAINT_GREEN_FADED, Palette.FENCE_GREY)

func _meter() -> Sheet:  # electricity meter 0.22 x 0.27, black bakelite with a glass window
	var s := _s(0.22, 0.27, 256.0, 6569)
	s.base([Palette.FELT_BLACK, Palette.STEEL_DARK, Palette.FELT_BLACK], 0.05)
	s.lip(0.0, 0.0, 0.22, 0.27, Palette.FENCE_GREY, Palette.NEAR_BLACK, 0.8)
	s.disc(0.11, 0.108, 0.097, Palette.FENCE_GREY)
	s.disc(0.11, 0.108, 0.087, Palette.WHITEWASH_LIGHT)
	s.rect(0.045, 0.062, 0.13, 0.042, Palette.NEAR_BLACK)
	s.write("07314", 0.053, 0.069, 0.014, 0.028, 0.0095, 0.0032, Palette.TEXT_PAPER, 1.0)
	s.rect(0.147, 0.062, 0.028, 0.042, Palette.EYE_VEIN, 0.6)
	s.rect(0.04, 0.128, 0.14, 0.014, Palette.ALUMINIUM_LIGHT)  # the turning disc
	s.rect(0.09, 0.128, 0.02, 0.014, Palette.WARNING_RED)
	for i in 3:
		s.rect(0.065, 0.158 + i * 0.011, 0.09 - i * 0.02, 0.004, Palette.PANEL_DARK, 0.8)
	s.rect(0.02, 0.218, 0.18, 0.04, Palette.STEEL_DARK)
	s.lip(0.02, 0.218, 0.18, 0.04, Palette.FENCE_GREY, Palette.NEAR_BLACK, 0.8)
	s.disc(0.11, 0.238, 0.009, Palette.LEAD_GREY)  # lead seal
	s.dirt(Palette.WALLPAPER_DARK, 0.4, 0.05, 41, 0.5, func(_x: float, y: float) -> float: return 0.5 + y * 0.35)
	s.line(Vector2(0.06, 0.05), Vector2(0.03, 0.09), 0.004, Palette.TEXT_PAPER, 0.7)
	s.grain(0.05)
	return s

func _keyboard() -> Sheet:  # the plank with hooks, 0.42 x 0.3; four hooks are empty
	var s := _s(0.42, 0.3, 256.0, 6570)
	s.base([Palette.VARNISH, Palette.WOOD, Palette.VARNISH_LIGHT], 0.12)
	var gr := s.noise(0.2, 4, Vector2(1.6, 0.05))
	for i in s.p.size():
		if gr[i] > 0.56:
			s.mix(i % s.w, i / s.w, Palette.WOOD_DARK, 0.5)
	s.write("КЛЮЧИ", 0.125, 0.022, 0.024, 0.036, 0.012, 0.004, Palette.TEXT_PAPER, 0.8, 0.0008, 0.4, 0.1)
	for i in 4:
		var x := 0.055 + i * 0.104
		# Ghost of the key that hung here for thirty years
		if i != 1:
			s.disc(x, 0.13, 0.017, Palette.VARNISH_LIGHT, 0.8, 0.2)
			s.rect(x - 0.005, 0.14, 0.01, 0.09, Palette.VARNISH_LIGHT, 0.7)
			s.rect(x - 0.005, 0.2, 0.022, 0.024, Palette.VARNISH_LIGHT, 0.7)
		s.disc(x, 0.093, 0.009, Palette.RUST)
		s.line(Vector2(x, 0.092), Vector2(x, 0.114), 0.004, Palette.ALUMINIUM, 1.0)
		s.line(Vector2(x, 0.114), Vector2(x + 0.009, 0.108), 0.004, Palette.ALUMINIUM, 1.0)
		s.run(x, 0.1, 0.07, 0.007, Palette.RUST, 0.5)
	for q: Vector2 in [Vector2(0.018, 0.02), Vector2(0.402, 0.28)]:
		s.bolt(q.x, q.y, 0.007, 0.03)
	s.crack(0.0, 0.235, 0.2, 0.0, Palette.FOG_CELLAR)
	s.dirt(Palette.FOG_CELLAR, 0.5, 0.08, 41, 0.5, func(_x: float, y: float) -> float: return 0.55 + y * 0.3)
	s.edge_wear(Palette.FOG_CELLAR, 0.8, 0.012, 51)
	s.grain(0.08)
	return s

func _key() -> Sheet:  # one old lever-lock key, 0.07 x 0.17, cut out by alpha
	var s := _s(0.07, 0.17, 256.0, 6571)
	s.clear_alpha()
	var put := func(x: float, y: float, c: Color) -> void:
		if x >= 0 and y >= 0 and x < s.w and y < s.h:
			s.p[int(y) * s.w + int(x)] = c
	for y in s.h:
		for x in s.w:
			var q := Vector2(x + 0.5, y + 0.5) / s.ppm
			var bow := q.distance_to(Vector2(0.03, 0.028))
			var hit := (bow < 0.027 and bow > 0.0135) or (absf(q.x - 0.03) < 0.0062 and q.y > 0.05 and q.y < 0.163)
			hit = hit or (absf(q.x - 0.03) < 0.0105 and absf(q.y - 0.06) < 0.005)
			hit = hit or (q.x > 0.03 and q.x < 0.062 and q.y > 0.118 and q.y < 0.155 and not (absf(q.y - 0.137) < 0.005 and q.x > 0.046))
			if hit:
				var c := Palette.BRASS_DARK if s.rng.randf() > 0.2 else Palette.GUARD_BRASS
				put.call(x, y, c)
	for y in range(1, s.h):  # lit upper-left rim, dark lower-right rim
		for x in range(1, s.w - 1):
			var i := y * s.w + x
			if s.p[i].a > 0.5:
				if s.p[i - 1].a < 0.5 or s.p[i - s.w].a < 0.5:
					s.p[i] = Palette.FLASHLIGHT
				elif s.p[i + 1].a < 0.5:
					s.p[i] = Palette.RUST
	return s

func _tag() -> Sheet:  # cardboard tag, 0.075 x 0.1
	var s := _s(0.075, 0.1, 256.0, 6572)
	s.base([Palette.PAPER, Palette.WALLPAPER_LIGHT, Palette.PAPER], 0.03)
	s.disc(0.037, 0.013, 0.006, Palette.NEAR_BLACK)
	s.write("1", 0.022, 0.03, 0.035, 0.05, 0.0, 0.006, Palette.EYE_VEIN, 0.95, 0.001)
	s.edge_wear(Palette.VARNISH, 0.7, 0.008, 51)
	s.grain(0.08)
	return s

func _cellar() -> Sheet:  # plank cellar door, 0.85 x 1.9
	var s := _s(0.85, 1.9, 128.0, 6573)
	s.base([Palette.WOOD_DARK, Palette.WOOD, Palette.WOOD_DARK], 0.25)
	var x := 0.0
	var k := 0
	while x < 0.85:  # planks of different widths and ages
		var pw := s.rng.randf_range(0.11, 0.17)
		s.rect(x, 0.0, pw, 1.9, [Palette.WOOD, Palette.WOOD_DARK, Palette.VARNISH, Palette.WOOD][k % 4], 0.5)
		s.rect(x, 0.0, 0.012, 1.9, Palette.NEAR_BLACK)
		s.rect(x + 0.012, 0.0, 0.008, 1.9, Palette.VARNISH_LIGHT, 0.45)
		x += pw
		k += 1
	var gr := s.noise(0.2, 4, Vector2(0.06, 1.8))
	for i in s.p.size():
		if gr[i] > 0.57:
			s.mix(i % s.w, i / s.w, Palette.FOG_CELLAR, 0.45)
	for y: float in [0.22, 1.5]:  # strap hinges
		s.rect(0.0, y + 0.075, 0.68, 0.02, Palette.NEAR_BLACK, 0.7)
		s.rect(0.0, y, 0.66, 0.075, Palette.STEEL_DARK.lerp(Palette.FENCE_GREY, 0.3))
		s.lip(0.0, y, 0.66, 0.075, Palette.ALUMINIUM, Palette.NEAR_BLACK, 0.6)
		for i in 4:
			s.bolt(0.06 + i * 0.18, y + 0.036, 0.012, 0.2)
	s.rect(0.6, 0.86, 0.24, 0.05, Palette.STEEL_DARK)  # hasp
	s.lip(0.6, 0.86, 0.24, 0.05, Palette.ALUMINIUM, Palette.NEAR_BLACK, 0.7)
	for i in 90:
		var o := Vector2(0.72 + s.rng.randfn(0.0, 0.06), 0.97 + s.rng.randfn(0.0, 0.1))
		s.line(o, o + Vector2(0.0, 0.04), 0.0, Palette.VARNISH_LIGHT, 0.5)
	s.dirt(Palette.FOG_CELLAR, 0.65, 0.2, 44, 0.45, func(_x: float, y: float) -> float: return clampf((y - 0.45) * 1.6, 0.0, 0.8))
	s.edge_wear(Palette.FOG_CELLAR, 0.7, 0.03, 51)
	s.grain(0.07)
	return s

func _padlock() -> Sheet:  # 0.12 x 0.17, cut out by alpha
	var s := _s(0.12, 0.17, 192.0, 6574)
	s.clear_alpha()
	for y in s.h:
		for x in s.w:
			var q := Vector2(x + 0.5, y + 0.5) / s.ppm
			var d := q.distance_to(Vector2(0.06, 0.05))
			var shackle := (d > 0.026 and d < 0.041 and q.y < 0.052) or (absf(absf(q.x - 0.06) - 0.0335) < 0.0075 and q.y >= 0.05 and q.y < 0.08)
			var body := q.y > 0.075 and q.y < 0.165 and absf(q.x - 0.06) < 0.054
			if body:
				s.p[y * s.w + x] = Palette.FENCE_GREY if s.rng.randf() > 0.25 else Palette.LEAD_GREY
			elif shackle:
				s.p[y * s.w + x] = Palette.ALUMINIUM if q.x < 0.05 else Palette.FENCE_GREY
	s.lip(0.006, 0.075, 0.108, 0.09, Palette.ALUMINIUM_LIGHT, Palette.STEEL_DARK, 0.8)
	s.disc(0.06, 0.115, 0.011, Palette.NEAR_BLACK)
	s.rect(0.056, 0.115, 0.01, 0.03, Palette.NEAR_BLACK)
	s.dirt(Palette.RUST, 0.8, 0.03, 41, 0.52, func(_x: float, y: float) -> float: return 0.6 + y * 0.3)
	return s

func _beam_spot() -> Sheet:  # what a cheap torch throws: a hot spot off to one side, a dark ring, a dim ragged fringe
	var s := _s(1.0, 1.0, 96.0, 6580)
	for y in s.h:
		for x in s.w:
			var q := Vector2(x + 0.5, y + 0.5) / s.w - Vector2(0.5, 0.5)
			var d := q.length() * 2.0
			var hot := (q - Vector2(-0.05, 0.035)).length() * 2.0
			var v := 0.62 if d < 0.66 else 0.3
			if hot < 0.36:
				v = 1.0
			elif hot < 0.5:
				v = 0.82
			elif d > 0.56 and d < 0.63:
				v = 0.48
			if d > 0.97 + 0.02 * sin(q.angle() * 7.0):
				v = 0.0
			s.p[y * s.w + x] = Palette.NEAR_BLACK.lerp(Palette.GUARD_LENS, v) if v > 0.0 else Color(Palette.NEAR_BLACK * 0.0, 1.0)
	return s

func _stove() -> Sheet:  # what shows in the gap of the cellar door: the stove burning low somewhere down there
	var s := _s(0.86, 1.9, 48.0, 6579)
	s.base([Palette.COPPER_DARK, Palette.FIRE, Palette.SODIUM_LAMP, Palette.FIRE], 0.3)
	s.dirt(Palette.BRICK, 0.8, 0.25, 11, 0.5, func(_x: float, y: float) -> float: return clampf(1.05 - y * 1.6, 0.0, 1.0))
	s.dirt(Palette.TORCH_BULB, 0.6, 0.2, 12, 0.45, func(_x: float, y: float) -> float: return clampf(1.1 - absf(y - 0.62) * 3.0, 0.0, 1.0))
	s.grain(0.05)
	return s

func _steel() -> Sheet:
	return _tin(_s(0.6, 0.3, 128.0, 6575), Palette.STEEL_DARK, Palette.LEAD_GREY)

func _step_front() -> Sheet:  # the painted cheek of the stair flight and the risers
	var s := _s(1.2, 1.0, 96.0, 6576)
	s.base([Palette.CONCRETE_DARK, Palette.CONCRETE, Palette.SILICATE_DARK], 0.25)
	s.peel([Palette.LAMPERIA_GREEN, Palette.OIL_GREEN_DARK], 0.6, 0.3, 12, 0.0, 9.0, func(_x: float, _y: float) -> float: return 0.0)
	s.dirt(Palette.FOG_CELLAR, 0.55, 0.2, 13, 0.42, func(_x: float, y: float) -> float: return 0.35 + y * 0.5)
	s.grain(0.07)
	return s

func _step_top() -> Sheet:
	var s := _s(0.28, 1.1, 96.0, 6577)
	s.base([Palette.CONCRETE, Palette.CONCRETE_DARK, Palette.CONCRETE], 0.2)
	s.dirt(Palette.CONCRETE_LIGHT, 0.5, 0.2, 11, 0.45, func(_x: float, y: float) -> float: return 1.0 - absf(y - 0.45) * 1.4)
	s.dirt(Palette.FOG_CELLAR, 0.6, 0.15, 12, 0.45, func(_x: float, y: float) -> float: return absf(y - 0.5) * 1.8)
	s.grain(0.07)
	return s

func _rag() -> Sheet:  # the wet rag that serves as a doormat, 0.8 x 0.5
	var s := _s(0.8, 0.5, 96.0, 6578)
	s.base([Palette.BUM_TROUSERS, Palette.BUM_PATCH_A, Palette.WOOD_DARK], 0.14)
	for y in s.h:
		for x in s.w:
			if (x + y) % 3 == 0:
				s.mix(x, y, Palette.FOG_CELLAR, 0.35)
	var n := s.noise(0.1, 9)
	for y in s.h:
		for x in s.w:
			var d := minf(minf(x, s.w - 1 - x), minf(y, s.h - 1 - y))
			if d < n[y * s.w + x] * 9.0 - 2.0:
				s.p[y * s.w + x].a = 0.0
	s.grain(0.08)
	return s
