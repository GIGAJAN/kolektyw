# Painter of what the neighbours leave and what stands outside the cellar windows (#683): legs, the man who looks in, the notes, the
# chalk on the door, the light under it. Same brush as the title stairwell (title_stairwell_art.gd, class Sheet): one whole
# picture per thing, colours only from Palette, lettering as strokes. Baked once by tools/bake_heat_signs.gd to materials/heat/.
extends RefCounted

const Title := preload("res://scripts/title_stairwell_art.gd")
const Pen := preload("res://scripts/scrapyard_scale_art.gd")

const DIR := "res://materials/heat/"
const NAMES := ["slippers", "boots", "watcher", "smell", "see", "slip", "chalk", "spill"]
const WIN := Vector2(1.0, 0.45)   # one window from edge to edge, metres; the ground outside is at GROUND
const PPM := 160.0
const GROUND := 0.415
# Letters nobody needed before, on the same 4 x 6 grid as title_stairwell_art.gd.
const MORE := {"Ч": [[0, 0, 0, 2.4, 1, 3.2, 4, 3.2], [4, 0, 4, 6]], "У": [[0, 0, 2.1, 3.4], [4, 0, 1.2, 6, 0.2, 6]]}

static func paint(n: String) -> Image:
	var me: RefCounted = (load("res://scripts/heat_signs_art.gd") as GDScript).new()
	return (me.call("_" + n) as Title.Sheet).image()

static func _clear(wm: float, hm: float, ppm: float, rnd_seed: int) -> Title.Sheet:
	var s := Title.Sheet.new(wm, hm, ppm, rnd_seed)
	s.clear_alpha()
	return s

# A solid shape with a ragged edge, in 3 tones of cloth: dark to light from `lit` = the side the light comes from (-1 left, 1 right).
static func _shape(s: Title.Sheet, pts: Array, tones: Array, lit := 1.0, rag := 0.004) -> void:
	var poly := PackedVector2Array(pts)
	var box := Rect2(poly[0], Vector2.ZERO)
	for q in poly:
		box = box.expand(q)
	var folds := s.noise(0.05, int(box.position.x * 1000.0) % 97, Vector2(0.5, 2.6))
	for y in range(maxi(0, int(box.position.y * s.ppm)), mini(s.h, int(box.end.y * s.ppm) + 1)):
		for x in range(maxi(0, int(box.position.x * s.ppm)), mini(s.w, int(box.end.x * s.ppm) + 1)):
			var q := Vector2(x + 0.5, y + 0.5) / s.ppm + Vector2(s.rng.randf_range(-rag, rag), 0.0)
			if not Geometry2D.is_point_in_polygon(q, poly):
				continue
			var side := (q.x - box.get_center().x) / maxf(0.001, box.size.x) * lit   # -0.5 .. 0.5
			var v := side * 1.1 + (folds[y * s.w + x] - 0.5) * 2.2 + 0.32
			s.p[y * s.w + x] = Color(tones[clampi(int(v * tones.size()), 0, tones.size() - 1)], 1.0)

const DARK := [Palette.NEAR_BLACK, Palette.COAL, Palette.GUARD_BELT]

func _slippers() -> Title.Sheet:  # the woman from upstairs: hem of a house-coat, thick stockings slipped down, felt slippers
	var s := _clear(WIN.x, WIN.y, PPM, 6831)
	var sock := [Palette.GUARD_BELT, Palette.CINDER, Palette.DOG_COAT]
	for x: float in [0.40, 0.545]:
		_shape(s, [Vector2(x, 0.05), Vector2(x + 0.092, 0.05), Vector2(x + 0.082, 0.20), Vector2(x + 0.066, 0.33), Vector2(x + 0.07, 0.385), Vector2(x + 0.008, 0.385), Vector2(x + 0.012, 0.32), Vector2(x - 0.002, 0.19)], sock, 1.0)
		for y: float in [0.315, 0.335, 0.352]:  # the stocking lies in rings round the ankle
			s.line(Vector2(x + 0.004, y), Vector2(x + 0.074, y + 0.006), 0.0, Palette.NEAR_BLACK, 0.8, 0.001)
		_shape(s, [Vector2(x - 0.012, 0.365), Vector2(x + 0.076, 0.362), Vector2(x + 0.122, 0.392), Vector2(x + 0.128, GROUND), Vector2(x - 0.016, GROUND)], [Palette.NEAR_BLACK, Palette.GUARD_COLLAR_FUR, Palette.BUM_SCARF], 1.0)
		s.line(Vector2(x - 0.014, 0.411), Vector2(x + 0.126, 0.411), 0.0, Palette.NEAR_BLACK, 0.9)
	_shape(s, [Vector2(0.335, 0.0), Vector2(0.71, 0.0), Vector2(0.725, 0.112), Vector2(0.66, 0.124), Vector2(0.55, 0.115), Vector2(0.44, 0.127), Vector2(0.325, 0.112)], [Palette.NEAR_BLACK, Palette.BUM_PATCH_B, Palette.BUM_BEANIE_A], 1.0)
	for i in 26:  # small washed-out flowers
		s.disc(s.rng.randf_range(0.35, 0.70), s.rng.randf_range(0.005, 0.10), 0.0045, Palette.WALLPAPER_DARK, 0.7, 0.4)
	s.line(Vector2(0.33, 0.106), Vector2(0.72, 0.106), 0.0, Palette.NEAR_BLACK, 0.8, 0.003)
	_ground(s)
	return s

func _boots() -> Title.Sheet:  # the caretaker: long coat, trousers in tall tarpaulin boots, feet apart
	var s := _clear(WIN.x, WIN.y, PPM, 6832)
	var leather := [Palette.NEAR_BLACK, Palette.GUARD_BOOTS, Palette.CINDER]
	for q: Array in [[0.345, -1.0], [0.555, 1.0]]:
		var x: float = q[0]
		var toe: float = q[1]
		_shape(s, [Vector2(x + 0.004, 0.0), Vector2(x + 0.128, 0.0), Vector2(x + 0.122, 0.12), Vector2(x + 0.006, 0.12)], DARK, 1.0)
		_shape(s, [Vector2(x - 0.004, 0.10), Vector2(x + 0.134, 0.106), Vector2(x + 0.122, 0.27), Vector2(x + 0.12, 0.36), Vector2(x + 0.012, 0.36), Vector2(x + 0.008, 0.26)], leather, 1.0)
		var a := x + (0.125 if toe > 0.0 else 0.008)
		_shape(s, [Vector2(x + 0.012, 0.33), Vector2(x + 0.12, 0.33), Vector2(a + toe * 0.055, 0.372), Vector2(a + toe * 0.075, GROUND), Vector2(x + (0.004 if toe > 0.0 else 0.13), GROUND)], leather, 1.0)
		for y: float in [0.285, 0.302, 0.325]:  # creases over the ankle
			s.line(Vector2(x + 0.016, y), Vector2(x + 0.116, y + s.rng.randf_range(-0.01, 0.012)), 0.0, Palette.NEAR_BLACK, 0.9, 0.002)
		s.line(Vector2(x + 0.098, 0.13), Vector2(x + 0.094, 0.26), 0.0, Palette.SILICATE_DARK, 0.7, 0.002, 0.0, 0.3)
		s.line(Vector2(minf(a, x) - 0.03, 0.409), Vector2(x + 0.15, 0.409), 0.0, Palette.MUD, 0.9)
	_shape(s, [Vector2(0.27, 0.0), Vector2(0.77, 0.0), Vector2(0.785, 0.075), Vector2(0.64, 0.088), Vector2(0.505, 0.07), Vector2(0.40, 0.09), Vector2(0.26, 0.078)], DARK, 1.0)
	_ground(s)
	return s

func _watcher() -> Title.Sheet:  # a man bent down to the glass, the torch in his fist (its glare is the shader's); it lights him from the right
	var s := _clear(WIN.x, WIN.y, PPM, 6833)
	var coat := [Palette.NEAR_BLACK, Palette.NEAR_BLACK, Palette.COAL, Palette.GUARD_COAT_DARK]
	var rim := Palette.GUARD_OLD_CAP_CROWN
	_shape(s, [Vector2(0.03, 0.45), Vector2(0.06, 0.25), Vector2(0.14, 0.10), Vector2(0.24, 0.045), Vector2(0.60, 0.045), Vector2(0.71, 0.12), Vector2(0.76, 0.24), Vector2(0.80, 0.45)], coat, 1.0)
	for q: Array in [[Vector2(0.605, 0.052), Vector2(0.71, 0.13)], [Vector2(0.71, 0.13), Vector2(0.757, 0.25)], [Vector2(0.24, 0.05), Vector2(0.15, 0.10)]]:
		s.line(q[0], q[1], 0.0022, rim, 0.85, 0.002, 0.3, 0.12)
	# The near knee, a lit edge on its top
	_shape(s, [Vector2(0.05, 0.42), Vector2(0.075, 0.275), Vector2(0.15, 0.235), Vector2(0.24, 0.27), Vector2(0.27, 0.42)], [Palette.NEAR_BLACK, Palette.COAL, Palette.STEEL_DARK], 1.0)
	s.line(Vector2(0.09, 0.262), Vector2(0.235, 0.268), 0.002, Palette.CONCRETE_DARK, 0.7, 0.003, 0.3, 0.2)
	# Fur collar, the face, big and close, the flat cap down to the brows; the window frame hides the top 5 cm
	_shape(s, [Vector2(0.27, 0.405), Vector2(0.30, 0.265), Vector2(0.59, 0.265), Vector2(0.61, 0.39), Vector2(0.52, 0.46), Vector2(0.36, 0.46)], [Palette.GUARD_COLLAR_FUR, Palette.GUARD_FUR_DARK, Palette.GUARD_FUR], 1.0, 0.012)
	_shape(s, [Vector2(0.345, 0.155), Vector2(0.55, 0.155), Vector2(0.565, 0.265), Vector2(0.545, 0.345), Vector2(0.495, 0.4), Vector2(0.42, 0.4), Vector2(0.365, 0.345), Vector2(0.34, 0.255)], [Palette.EYE_CREASE, Palette.GUARD_SKIN_DRIED_SHADE, Palette.GUARD_SKIN_DRIED, Palette.GUARD_SKIN_DRIED], 1.0, 0.002)
	s.rect(0.345, 0.195, 0.21, 0.052, Palette.NEAR_BLACK, 0.96)       # no eyes: the peak keeps them in the dark
	for x: float in [0.40, 0.505]:
		s.disc(x, 0.251, 0.02, Palette.NEAR_BLACK, 0.95, 0.3)
	_shape(s, [Vector2(0.445, 0.225), Vector2(0.475, 0.225), Vector2(0.497, 0.307), Vector2(0.44, 0.311)], [Palette.GUARD_SKIN_DRIED_SHADE, Palette.GUARD_SKIN_YOUNG_SHADE], 1.0, 0.0)
	s.line(Vector2(0.438, 0.312), Vector2(0.49, 0.31), 0.003, Palette.NEAR_BLACK, 0.8)
	s.line(Vector2(0.408, 0.347), Vector2(0.515, 0.342), 0.004, Palette.NEAR_BLACK, 0.95, 0.002)
	for i in 150:
		s.mix(int(s.rng.randf_range(0.37, 0.54) * PPM), int(s.rng.randf_range(0.32, 0.395) * PPM), Palette.GUARD_STUBBLE, 0.55)
	_shape(s, [Vector2(0.29, 0.115), Vector2(0.34, 0.06), Vector2(0.56, 0.057), Vector2(0.61, 0.11), Vector2(0.60, 0.16), Vector2(0.30, 0.163)], [Palette.GUARD_BOOTS, Palette.CINDER, Palette.CINDER], 1.0, 0.002)
	_shape(s, [Vector2(0.315, 0.157), Vector2(0.585, 0.153), Vector2(0.56, 0.203), Vector2(0.45, 0.215), Vector2(0.34, 0.205)], [Palette.NEAR_BLACK, Palette.GUARD_BOOTS], 1.0, 0.0)
	s.line(Vector2(0.32, 0.157), Vector2(0.585, 0.153), 0.0, Palette.CONCRETE_DARK, 0.8, 0.0, 0.0, 0.1)
	# The fist with the torch
	_shape(s, [Vector2(0.70, 0.19), Vector2(0.86, 0.28), Vector2(0.88, 0.45), Vector2(0.70, 0.45), Vector2(0.65, 0.36)], coat, 1.0)
	_shape(s, [Vector2(0.63, 0.24), Vector2(0.71, 0.22), Vector2(0.755, 0.26), Vector2(0.75, 0.33), Vector2(0.66, 0.35), Vector2(0.62, 0.30)], [Palette.EYE_CREASE, Palette.GUARD_SKIN_DRIED_SHADE, Palette.GUARD_SKIN_DRIED], -1.0, 0.002)
	_ground(s)
	return s

# Dead grass and dirt splashed up on the lower edge of the pane.
func _ground(s: Title.Sheet) -> void:
	var n := s.noise(0.06, 71)
	for x in s.w:
		var top := int((GROUND + (n[x] - 0.5) * 0.05) * s.ppm)
		if s.rng.randf() < 0.22:
			top -= s.rng.randi_range(2, 7)
		for y in range(top, s.h):
			s.p[y * s.w + x] = Color(Palette.GRASS_DARK if s.rng.randf() < 0.3 else (Palette.MUD if s.rng.randf() < 0.6 else Palette.COAL), 1.0)

# ---- paper ----

static func _write(s: Title.Sheet, text: String, at: Vector2, cw: float, ch: float, gap: float, r: float, c: Color) -> void:
	for i in text.length():
		var g: Array = MORE.get(text[i], Pen.glyph(text[i]))
		var o := at + Vector2(i * (cw + gap), s.rng.randf_range(-0.05, 0.05) * ch)
		var lean := s.rng.randf_range(-0.03, 0.12) * cw
		for p: Array in g:
			for k in range(0, p.size() - 2, 2):
				for twice in 2:
					s.line(o + Vector2(p[k] / 4.0 * cw + (3.0 - p[k + 1]) * lean * 0.3, p[k + 1] / 6.0 * ch), o + Vector2(p[k + 2] / 4.0 * cw + (3.0 - p[k + 3]) * lean * 0.3, p[k + 3] / 6.0 * ch), r, c, 0.9, r * 0.6, 0.2, 0.05)

static func _squared(s: Title.Sheet, wm: float, hm: float) -> void:  # torn out of a school notebook
	s.base([Palette.PAPER, Palette.PAPER.lerp(Palette.TEXT_PAPER, 0.4), Palette.WALLPAPER_LIGHT.lerp(Palette.TEXT_PAPER, 0.45)], 0.09)
	var x := 0.004
	while x < wm:
		s.line(Vector2(x, 0.0), Vector2(x, hm), 0.0, Palette.BLUEPRINT, 0.28)
		x += 0.0115
	var y := 0.006
	while y < hm:
		s.line(Vector2(0.0, y), Vector2(wm, y), 0.0, Palette.BLUEPRINT, 0.28)
		y += 0.0115

static func _torn(s: Title.Sheet, off: int, deep := 0.007) -> void:
	var n := s.noise(0.03, off)
	for y in s.h:
		for x in s.w:
			var d := minf(minf(x, s.w - 1 - x) * 1.0, minf(y, s.h - 1 - y) * 1.0) / s.ppm
			if d < deep * (n[y * s.w + x] - 0.25) * 2.0:
				s.p[y * s.w + x].a = 0.0

static func _folds(s: Title.Sheet, wm: float, hm: float) -> void:
	s.line(Vector2(wm * 0.49, 0.0), Vector2(wm * 0.51, hm), 0.0, Palette.DIRT, 0.7, 0.0008)
	s.line(Vector2(wm * 0.49 + 0.0014, 0.0), Vector2(wm * 0.51 + 0.0014, hm), 0.0, Palette.TEXT_PAPER, 0.7, 0.0008)
	s.line(Vector2(0.0, hm * 0.53), Vector2(wm, hm * 0.51), 0.0, Palette.DIRT, 0.6, 0.0008)

func _smell() -> Title.Sheet:  # „What stinks here?", blue ballpoint, pressed hard
	var s := Title.Sheet.new(0.23, 0.165, 760.0, 6834)
	_squared(s, 0.23, 0.165)
	var ink := Palette.GUARD_ARMBAND.lerp(Palette.NEAR_BLACK, 0.25)
	_write(s, "ЧЕМ", Vector2(0.022, 0.024), 0.03, 0.045, 0.012, 0.0024, ink)
	_write(s, "ВОНЯЕТ?", Vector2(0.018, 0.088), 0.0195, 0.042, 0.0085, 0.0024, ink)
	s.line(Vector2(0.02, 0.143), Vector2(0.2, 0.139), 0.0018, ink, 0.9, 0.0012)
	_folds(s, 0.23, 0.165)
	s.dirt(Palette.DIRT, 0.55, 0.05, 41, 0.62, func(x: float, y: float) -> float: return 0.45 + 0.5 * maxf(absf(x - 0.5), absf(y - 0.5)))
	_torn(s, 51)
	s.grain(0.05)
	return s

func _see() -> Title.Sheet:  # „I see everything", thick red pencil on wrapping paper
	var s := Title.Sheet.new(0.21, 0.165, 760.0, 6835)
	s.base([Palette.WALLPAPER, Palette.WALLPAPER_LIGHT, Palette.PAPER], 0.05)
	_write(s, "ВИЖУ", Vector2(0.022, 0.02), 0.032, 0.052, 0.012, 0.0036, Palette.EYE_VEIN)
	_write(s, "ВСЁ", Vector2(0.04, 0.094), 0.034, 0.05, 0.012, 0.0036, Palette.EYE_VEIN)
	_folds(s, 0.21, 0.165)
	s.dirt(Palette.CINDER, 0.6, 0.05, 41, 0.6, func(x: float, y: float) -> float: return 0.45 + 0.5 * maxf(absf(x - 0.5), absf(y - 0.5)))
	_torn(s, 52, 0.012)
	s.grain(0.05)
	return s

func _slip() -> Title.Sheet:  # the scrap stuck between the bars and the glass: an exclamation mark says enough from across the room
	var s := Title.Sheet.new(0.17, 0.125, 380.0, 6836)
	_squared(s, 0.17, 0.125)
	for x: float in [0.05, 0.082, 0.114]:
		_write(s, "!", Vector2(x - 0.01, 0.026), 0.022, 0.07, 0.0, 0.0052, Palette.EYE_VEIN)
	_folds(s, 0.17, 0.125)
	s.dirt(Palette.DIRT, 0.6, 0.04, 41, 0.6, func(_x: float, y: float) -> float: return 0.3 + 0.6 * y)
	_torn(s, 53, 0.01)
	return s

# ---- the yard door ----

func _chalk() -> Title.Sheet:  # the caretaker marked the door: a cross in a ring and four strokes for four nights
	var s := _clear(0.5, 0.42, 300.0, 6837)
	var strokes: Array = []
	var last := Vector2.ZERO
	for i in 30:  # the ring is one hurried stroke that does not close
		var a := -1.2 + i / 29.0 * TAU * 0.96
		var q := Vector2(0.17 + cos(a) * (0.118 + i * 0.0006), 0.17 + sin(a) * 0.125)
		if i > 0:
			strokes.append([last, q])
		last = q
	strokes += [[Vector2(0.09, 0.075), Vector2(0.255, 0.275)], [Vector2(0.262, 0.08), Vector2(0.08, 0.262)]]
	for i in 4:
		strokes.append([Vector2(0.345 + i * 0.03, 0.12 + i * 0.004), Vector2(0.335 + i * 0.031, 0.235 - i * 0.003)])
	for q: Array in strokes:
		var a: Vector2 = q[0]
		var b: Vector2 = q[1]
		var n := maxi(2, int(a.distance_to(b) * s.ppm * 1.4))
		for i in n + 1:
			var c := a.lerp(b, float(i) / n) * s.ppm
			for j in 7:  # crumbs of chalk: dense in the middle, none in the gaps of the wood
				var o := Vector2i(c + Vector2(s.rng.randfn(0.0, 1.15), s.rng.randfn(0.0, 1.15)))
				if o.x >= 0 and o.y >= 0 and o.x < s.w and o.y < s.h and fposmod(o.x, 41.0) > 1.5:
					s.p[o.y * s.w + o.x] = Color(Palette.WHITEWASH_LIGHT if s.rng.randf() < 0.8 else Palette.CONCRETE_LIGHT, 1.0)
	for i in 240:  # dust that fell under it
		var o := Vector2i(int(s.rng.randf_range(0.05, 0.45) * s.ppm), int((0.28 + absf(s.rng.randfn(0.0, 0.05))) * s.ppm))
		if o.y < s.h:
			s.p[o.y * s.w + o.x] = Color(Palette.WHITEWASH_DARK, 1.0)
	return s

func _spill() -> Title.Sheet:  # torchlight through the gap under the door, cut by two feet; the top edge is the door
	var s := _clear(0.86, 0.34, 100.0, 6838)
	var bayer := [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
	for y in s.h:
		for x in s.w:
			var q := Vector2(x + 0.5, y + 0.5) / s.ppm
			var v := 1.0 - q.y / 0.30 - maxf(0.0, absf(q.x - 0.45) - 0.28) * 3.5
			for foot: float in [0.31, 0.55]:  # the shadows widen away from the door
				if absf(q.x - foot - (foot - 0.43) * q.y * 0.9) < 0.05 + q.y * 0.12:
					v -= 0.9
			var k := floorf(clampf(v, 0.0, 1.0) * 3.0 + (bayer[(y % 4) * 4 + x % 4] + 0.5) / 16.0) / 3.0
			s.p[y * s.w + x] = Color(Palette.FLASHLIGHT, clampf(k, 0.0, 1.0) * 0.85)
	return s
