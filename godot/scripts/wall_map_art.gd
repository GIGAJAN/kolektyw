# Painter of the travel map on the cellar wall (#680): a worn 1980s district sheet, invented from edge to edge (no real names,
# no state symbols). Same rules and brush as the title stairwell (title_stairwell_art.gd, class Sheet): one whole picture per
# thing, colours only from Palette, lettering as strokes. Baked by tools/bake_wall_map.gd to materials/wall_map/.
# What the owner wrote on it (names, rings, question marks) depends on the data and the hour: wall_map_marks.gd draws it later.
extends RefCounted

const Title := preload("res://scripts/title_stairwell_art.gd")
const Pen := preload("res://scripts/scrapyard_scale_art.gd")   # its letters and its ballpoint

const DIR := "res://materials/wall_map/"
const NAMES := ["sheet", "mould", "tape", "pencil"]
const PPM := 420.0
const SIZE := Vector2(1.2, 0.86)                       # the whole sheet, metres
const FIELD := Rect2(0.05, 0.055, 1.1, 0.7)            # the drawn country inside the frame; pins 0..100 are parts of it
const NAILS := [Vector2(0.026, 0.03), Vector2(1.03, 0.027), Vector2(0.03, 0.835), Vector2(1.172, 0.62)]
const HOME := Vector2(36, 68)                          # where he lives, 0..100 of the field: the pin of "plots" in data/travel_places.json (test/map_test.gd)
# Notes the owner scribbled long ago: text, where (0..100 of the field). Names keep clear of them.
const NOTES := [["PSY!", 13.5, 36.0], ["MOST ZERWANY", 51.5, 60.5], ["NIE WCHODZIĆ", 78.5, 42.5], ["KABEL?", 58.0, 84.0]]

const RIVER := [[-3, 50], [6, 55], [14, 52], [23, 47], [32, 51], [41, 57], [51, 55], [60, 58], [70, 54], [79, 50], [90, 52], [103, 45]]
const RAIL := [[-3, 45], [12, 42], [28, 38], [42, 40], [56, 43], [66, 42.5], [76, 37], [88, 36], [103, 40]]
const ROADS := [
	[[-3, 74], [6, 78], [14, 81], [27, 76], [42, 72], [58, 74], [72, 72], [84, 71], [103, 76]],                       # the main road
	[[42, 72], [43, 62], [41, 52], [44, 38], [47, 27], [44, 14], [47, -3]],                                       # over the bridge, north
	[[47, 27], [36, 30], [24, 33], [16, 31], [-3, 34]], [[44, 38], [56, 36], [66, 33], [74, 28], [84, 27]],          # farm; depot and hill
	[[12, 81], [13, 90], [18, 103]], [[27, 76], [28, 67]], [[84, 71], [86, 60], [95, 55]], [[72, 72], [70, 86], [76, 103]]]

static func paint(n: String) -> Image:
	return ((load("res://scripts/wall_map_art.gd") as GDScript).new().call("_" + n) as Title.Sheet).image()

# 0..100 of the data -> metres on the sheet from its top left corner.
static func at(p: Vector2) -> Vector2:
	return FIELD.position + p * 0.01 * FIELD.size

static func _curve(pts: Array) -> PackedVector2Array:  # a smooth line through the points, in metres
	var out := PackedVector2Array()
	for i in pts.size() - 1:
		var q := [pts[maxi(0, i - 1)], pts[i], pts[i + 1], pts[mini(pts.size() - 1, i + 2)]].map(func(a: Array) -> Vector2: return at(Vector2(a[0], a[1])))
		for k in 24:
			out.append((q[1] as Vector2).cubic_interpolate(q[2], q[0], q[3], k / 24.0))
	out.append(at(Vector2(pts[-1][0], pts[-1][1])))
	return out

static func _stroke(s: Title.Sheet, pts: PackedVector2Array, r: float, c: Color, al: float, wob := 0.0, rag := 0.0) -> void:
	for i in pts.size() - 1:
		s.line(pts[i], pts[i + 1], r, c, al, wob, rag)

# Only inside the frame: roads and rivers run off the edge of the country, not over the margin.
static func _margin(s: Title.Sheet, paper: PackedColorArray) -> void:
	for y in s.h:
		for x in s.w:
			if not FIELD.has_point(Vector2(x + 0.5, y + 0.5) / s.ppm):
				s.p[y * s.w + x] = paper[y * s.w + x]

func _sheet() -> Title.Sheet:
	var s := Title.Sheet.new(SIZE.x, SIZE.y, PPM, 680)
	var pale := Palette.PAPER.lerp(Palette.WALLPAPER, 0.5)
	s.base([pale.lerp(Palette.WALLPAPER, 0.22), pale, pale.lerp(Palette.WHITEWASH_DARK, 0.2)], 0.5)
	var paper := s.p.duplicate()
	_country(s)
	_margin(s, paper)
	_frame(s)
	_notes(s)
	_years(s)
	_damage(s)
	return s

func _country(s: Title.Sheet) -> void:
	var land := s.noise(0.34, 11, Vector2.ONE, 3)
	var wood := s.noise(0.16, 12, Vector2.ONE, 3)
	var hill := at(Vector2(87, 23))
	var level := func(x: int, y: int) -> int:
		var m := Vector2(x, y) / s.ppm
		return int(land[y * s.w + x] * 13.0 + maxf(0.0, 1.0 - m.distance_to(hill) / 0.17) * 6.0)
	var river := _curve(RIVER)
	# Forest: printed green, darker where it ends, dotted with tree signs
	var green := Palette.MOSS_LIGHT.lerp(Palette.LICHEN, 0.45)
	var woods := [[8, 12, 0.13], [30, 10, 0.09], [68, 9, 0.12], [93, 10, 0.15], [50, 92, 0.13], [33, 94, 0.08], [90, 90, 0.13], [58, 14, 0.06], [4, 64, 0.06]]
	var in_wood := func(x: int, y: int) -> bool:
		var m := Vector2(x, y) / s.ppm
		var k := 0.0
		for f: Array in woods:
			k = maxf(k, 1.0 - m.distance_to(at(Vector2(f[0], f[1]))) / float(f[2]))
		return k + (wood[y * s.w + x] - 0.5) * 1.1 > 0.22 and k > 0.0
	for y in range(1, s.h):
		for x in range(1, s.w):
			var here: bool = in_wood.call(x, y)
			if here:
				s.mix(x, y, green, 0.55)
			if here != in_wood.call(x - 1, y) or here != in_wood.call(x, y - 1):
				s.mix(x, y, Palette.MOSS, 0.8)
			# Height lines, every fifth one thick
			var l: int = level.call(x, y)
			var d := maxi(absi(l - int(level.call(x - 1, y))), absi(l - int(level.call(x, y - 1))))
			if d > 0:
				s.mix(x, y, Palette.RUST_BRIGHT, 0.62 if l % 5 == 0 else 0.34)
	for i in 420:
		var q := Vector2(s.rng.randf() * SIZE.x, s.rng.randf() * SIZE.y)
		if in_wood.call(clampi(int(q.x * PPM), 0, s.w - 1), clampi(int(q.y * PPM), 0, s.h - 1)):
			for o: Vector2 in [Vector2(0, -1), Vector2(-1, 0), Vector2(1, 0), Vector2(0, 1)]:
				s.mix(int(q.x * PPM + o.x), int(q.y * PPM + o.y), Palette.MOSS, 0.75)
	# Farmland: fine furrows round the kolkhoz
	for f: Array in [[4, 20, 0.12, 0.09, 0.5], [24, 18, 0.13, 0.08, -0.4], [8, 40, 0.1, 0.05, 0.2], [58, 62, 0.13, 0.06, 0.3], [18, 58, 0.1, 0.07, -0.2]]:
		var o := at(Vector2(f[0], f[1]))
		var dir := Vector2.from_angle(f[4])
		for k in int(f[3] / 0.008):
			var a := o + dir.orthogonal() * k * 0.008
			s.line(a, a + dir * float(f[2]) * s.rng.randf_range(0.85, 1.0), 0.0, Palette.WALLPAPER_DARK, 0.4, 0.0, 0.0, 0.2)
	# The river with its bank line, and the marsh it leaves
	_stroke(s, river, 0.0115, Palette.GUARD_OLD_COAT, 0.5)
	_stroke(s, river, 0.0085, Palette.EYE_IRIS_LIGHT.lerp(Palette.GUARD_OLD_CAP_TOP, 0.55), 0.9)
	for i in 60:
		var q := at(Vector2(70 + s.rng.randfn(0.0, 6.0), 61 + s.rng.randfn(0.0, 1.9)))
		s.line(q, q + Vector2(s.rng.randf_range(0.01, 0.024), 0), 0.0, Palette.GUARD_OLD_CAP_CROWN, 0.7)
	# Squares of a kilometre
	for k in range(1, 10):
		var x := FIELD.position.x + k * 0.11
		s.line(Vector2(x, FIELD.position.y), Vector2(x, FIELD.end.y), 0.0, Palette.GUARD_OLD_COAT, 0.35)
	for k in range(1, 7):
		var y := FIELD.position.y + k * 0.11
		s.line(Vector2(FIELD.position.x, y), Vector2(FIELD.end.x, y), 0.0, Palette.GUARD_OLD_COAT, 0.35)
	var ink := Palette.SOOT
	for i in ROADS.size():
		var r := _curve(ROADS[i])
		_stroke(s, r, 0.0052 if i < 2 else 0.0033, ink, 0.75)
		_stroke(s, r, 0.003 if i < 2 else 0.0012, Palette.BRICK_LIGHT if i < 2 else Palette.PAPER, 0.95)
	# The railway: a black line with ticks, and the fan of sidings at the depot
	for off: float in [0.0, 0.011, -0.011, 0.021]:
		var r := _curve(RAIL if off == 0.0 else [[58, 43.1], [63, 43], [68, 41.8], [73, 39], [78, 36.8]])
		for i in r.size() - 1:
			var side := (r[i + 1] - r[i]).normalized().orthogonal()
			var bend := off * sin(PI * float(i) / (r.size() - 1)) if off != 0.0 else 0.0
			s.line(r[i] + side * bend, r[i + 1] + side * off * sin(PI * float(i + 1) / (r.size() - 1)), 0.0024 if off == 0.0 else 0.0, ink, 0.95)
			if off == 0.0 and i % 7 == 0:
				s.line(r[i] - side * 0.0065, r[i] + side * 0.0065, 0.0012, ink, 0.9)
	_houses(s, ink)
	# Heights in brown figures
	for q: Array in [["212", 90, 15], ["148", 32, 24], ["131", 60, 67], ["156", 12, 71], ["174", 70, 17], ["139", 90, 82]]:
		var m := at(Vector2(q[1], q[2]))
		s.disc(m.x - 0.009, m.y + 0.007, 0.0026, ink, 0.8)
		Pen.letters(s, q[0], m.x, m.y, 0.0085, 0.014, 0.004, 0.0, Palette.RUST, 0.85, 0.0, 0.0)

func _houses(s: Title.Sheet, ink: Color) -> void:
	var block := func(m: Vector2, half: Vector2, ang: float, c: Color) -> void:
		var d := Vector2.from_angle(ang)
		for k in int(half.y * 2.0 * PPM) + 1:
			var o := m + d.orthogonal() * (k / PPM - half.y)
			s.line(o - d * half.x, o + d * half.x, 0.0, c, 0.92)
	# The town in the east: crooked blocks with streets between them
	for j in 6:
		for i in 8:
			var q := at(Vector2(74 + i * 2.5 + (j % 2) * 0.8, 62.5 + j * 3.3))
			if s.rng.randf() < 0.8 and absf(j - 2.6) > 0.5:
				block.call(q, Vector2(s.rng.randf_range(0.005, 0.0105), s.rng.randf_range(0.004, 0.0075)), 0.16 + s.rng.randf_range(-0.05, 0.05), ink.lerp(Palette.BRICK_DARK, 0.45))
	# Slab estate: the same long house nine times
	for i in 9:
		block.call(at(Vector2(50.5 + (i % 3) * 3.1, 14.5 + (i / 3) * 4.4)), Vector2(0.0125, 0.0032), 0.35, ink)
	# The kolkhoz: three long sheds; the depot: two halls and small sheds; the old boiler house
	for i in 3:
		block.call(at(Vector2(12.0 + i * 2.6, 24.5 + i * 0.6)), Vector2(0.0036, 0.0145), 0.12, ink)
	for q: Array in [[62, 37.6, 0.018, 0.006], [70, 34.8, 0.014, 0.008], [80, 32.2, 0.012, 0.005], [73.5, 31, 0.005, 0.005], [30, 68.5, 0.009, 0.007], [30.5, 63.6, 0.004, 0.004]]:
		block.call(at(Vector2(q[0], q[1])), Vector2(q[2], q[3]), -0.12, ink)
	_allotments(s, ink)
	# A few houses strung along the road in the south-west (he lived in a cellar there once): any village
	for q: Array in [[9.5, 86.0, 0.0065, 0.0045], [15.2, 85.0, 0.005, 0.0036], [15.8, 90.5, 0.008, 0.004], [10.6, 92.5, 0.0048, 0.0036], [20.5, 88.0, 0.0052, 0.0032]]:
		block.call(at(Vector2(q[0], q[1])), Vector2(q[2], q[3]), 0.1, ink)
	# The radar on its hill: a ring with a dot; graves; a mast
	var h := at(Vector2(89, 20))
	for i in 60:
		s.disc(h.x + cos(i * TAU / 60.0) * 0.008, h.y + sin(i * TAU / 60.0) * 0.008, 0.0012, ink, 0.9)
	for i in 7:
		var g := at(Vector2(33 + (i % 4) * 1.4, 83 + (i / 4) * 2.4))
		s.line(g, g + Vector2(0, 0.011), 0.0, ink, 0.85)
		s.line(g + Vector2(-0.003, 0.003), g + Vector2(0.004, 0.003), 0.0, ink, 0.85)

# The allotments where he lives (#1049): a fenced strip of narrow plots with a hut on each, the pin stands in the middle of it.
func _allotments(s: Title.Sheet, ink: Color) -> void:
	var c := at(HOME)
	var along := Vector2.from_angle(-0.1)
	var down := along.orthogonal()
	var half := Vector2(0.056, 0.037)
	var plot := half.x * 2.0 / 7.0
	for i in 7:
		var x := -half.x + (i + 0.5) * plot
		for row: float in [-1.0, 1.0]:
			var mid := c + along * x + down * row * half.y * 0.58
			for y in range(-int(half.y * 0.42 * PPM), int(half.y * 0.42 * PPM) + 1):  # what grows there, printed green
				var o := mid + down * (y / PPM)
				s.line(o - along * plot * 0.42, o + along * plot * 0.42, 0.0, Palette.MOSS_LIGHT, 0.5 if (i + int(row)) % 3 else 0.28)
			var hut := mid + down * row * s.rng.randf_range(0.004, 0.011) + along * plot * 0.12 * (-1.0 if i % 2 else 1.0)
			if i != 5 or row < 0.0:  # one is gone
				for k in range(-1, 2 + i % 2):
					s.line(hut + down * (k / PPM) - along * 0.0036, hut + down * (k / PPM) + along * 0.0036, 0.0, ink, 0.92)
		if i > 0:
			for row: float in [-1.0, 1.0]:
				s.line(c + along * (x - plot * 0.5) + down * row * half.y * 0.16, c + along * (x - plot * 0.5) + down * row * half.y, 0.0, ink, 0.4)
	for e: Array in [[-1, -1, 1, -1], [1, -1, 1, 1], [1, 1, -1, 1], [-1, 1, -1, -1]]:  # the wire round it: a dashed line
		var a: Vector2 = c + along * half.x * e[0] + down * half.y * e[1]
		var b: Vector2 = c + along * half.x * e[2] + down * half.y * e[3]
		for k in 12:
			if k % 4 != 3:
				s.line(a.lerp(b, k / 12.0), a.lerp(b, (k + 1) / 12.0), 0.0, ink, 0.85)

func _frame(s: Title.Sheet) -> void:
	var ink := Palette.SOOT
	var f := FIELD
	for g: Array in [[0.0, 0.0016], [0.012, 0.0]]:
		var r := f.grow(g[0])
		for e: Array in [[r.position, Vector2(r.end.x, r.position.y)], [Vector2(r.position.x, r.end.y), r.end], [r.position, Vector2(r.position.x, r.end.y)], [Vector2(r.end.x, r.position.y), r.end]]:
			s.line(e[0], e[1], g[1], ink, 0.9, 0.0, 0.0)
	for k in 20:  # the black and white degree band
		if k % 2 == 0:
			s.rect(f.position.x + k * 0.055, f.position.y - 0.0095, 0.055, 0.006, ink, 0.85)
			s.rect(f.position.x + k * 0.055, f.end.y + 0.004, 0.055, 0.006, ink, 0.85)
	for k in range(1, 10):  # numbers of the squares
		for y: float in [f.position.y - 0.031, f.end.y + 0.0165]:
			Pen.letters(s, str(41 + k), f.position.x + k * 0.11 - 0.008, y, 0.007, 0.012, 0.004, 0.0, ink, 0.8, 0.0, 0.0)
	for k in range(1, 7):
		for x: float in [f.position.x - 0.037, f.end.x + 0.018]:
			Pen.letters(s, str(97 - k), x, f.position.y + k * 0.11 - 0.006, 0.007, 0.012, 0.004, 0.0, ink, 0.8, 0.0, 0.0)
	Pen.letters(s, "КАРТА МЕСТНОСТИ", 0.065, 0.797, 0.0165, 0.027, 0.0085, 0.0022, ink, 0.92, 0.0, 0.05)
	Pen.letters(s, "ЛИСТ 14-Б", 0.47, 0.802, 0.009, 0.016, 0.005, 0.0012, ink, 0.85, 0.0, 0.05)
	Pen.letters(s, "1:50000", 0.66, 0.797, 0.009, 0.016, 0.005, 0.0012, ink, 0.85, 0.0, 0.05)
	for k in 6:  # the scale bar
		s.rect(0.62 + k * 0.03, 0.823, 0.03, 0.0055, ink if k % 2 == 0 else Palette.WALLPAPER_DARK, 0.85)
	# The stamp, slapped on askew and long since void
	var red := Palette.EYE_VEIN
	var o := Vector2(0.925, 0.796)
	Pen.letters(s, "СЕКРЕТНО", o.x, o.y, 0.0125, 0.02, 0.0065, 0.0019, red, 0.72, 0.0012, 0.5, 0.12)

func _notes(s: Title.Sheet) -> void:
	var pencil := Palette.GUARD_ZIP.lerp(Palette.SOOT, 0.55)
	for n: Array in NOTES:
		var m := at(Vector2(n[1], n[2]))
		Pen.letters(s, n[0], m.x, m.y, 0.0115, 0.019, 0.0062, 0.0011, pencil, 0.85, 0.0012, 0.35, 0.06)
	# The bridge that is not there any more, and a way round it that did not work out either
	var b := at(Vector2(42.3, 57))
	for d: Vector2 in [Vector2(0.017, 0.014), Vector2(0.016, -0.015)]:
		s.line(b - d, b + d, 0.0016, Palette.EYE_VEIN, 0.9, 0.0012)
	var way := _curve([[28, 70], [33, 62], [36, 50], [40, 44], [52, 47], [62, 46]])
	for i in way.size() - 1:
		if i % 6 < 4:
			s.line(way[i], way[i + 1], 0.0008, pencil, 0.8, 0.0008)
	for i in 5:  # sums in the margin, a tally of trips
		s.line(Vector2(0.835 + i * 0.008, 0.797), Vector2(0.837 + i * 0.008, 0.823), 0.0008, pencil, 0.8, 0.0008)
	s.line(Vector2(0.828, 0.817), Vector2(0.876, 0.803), 0.0008, pencil, 0.8, 0.0008)

func _years(s: Title.Sheet) -> void:
	# Folds: the print is rubbed off along them, dirt sits in the crease
	var worn := s.noise(0.05, 31)
	var bands: Array = [[true, 0.25], [true, 0.5], [true, 0.75], [false, 0.5]]
	for y in s.h:
		for x in s.w:
			for f: Array in bands:
				var d := absf((float(x) / s.w if f[0] else float(y) / s.h) - float(f[1])) * (s.w if f[0] else s.h)
				if d < 7.0 and worn[y * s.w + x] > 0.4 + d * 0.035:
					s.mix(x, y, Palette.WHITEWASH_LIGHT.lerp(Palette.PAPER, 0.4), 0.6)
				if d < 1.0:
					s.mix(x, y, Palette.WALLPAPER_DARK, 0.75 if worn[y * s.w + x] > 0.42 else 0.4)
	# Water ran in from the top left once and dried: a brown line with a ragged shore, paler inside
	var shore := s.noise(0.22, 32, Vector2.ONE, 5)
	var wet := func(x: int, y: int) -> float:
		var m := Vector2(x, y) / s.ppm
		var a := 1.0 - Vector2(m.x / 0.5, m.y / 0.26).length()
		var b := 1.0 - Vector2((m.x - 1.2) / 0.36, (m.y - 0.62) / 0.3).length()
		return maxf(a, b) + (shore[y * s.w + x] - 0.5) * 1.15
	for y in range(1, s.h):
		for x in range(1, s.w):
			var v: float = wet.call(x, y)
			if v > 0.0:
				s.mix(x, y, Palette.WALLPAPER, 0.3 if v > 0.05 else 0.62)
				if v < 0.02:
					s.mix(x, y, Palette.WOOD, 0.62)
	# Mould comes through from the wall: black-green colonies, thick at the lower left edge, lone spots further in
	var rot := s.noise(0.075, 41, Vector2.ONE, 5)
	var fine := s.noise(0.012, 42, Vector2.ONE, 2)
	var home := at(HOME)
	for y in s.h:
		for x in s.w:
			var m := Vector2(x, y) / s.ppm
			var k := maxf(1.0 - Vector2(m.x / 0.34, (0.86 - m.y) / 0.34).length(), 0.72 - Vector2((1.2 - m.x) / 0.2, m.y / 0.22).length())
			k = maxf(k, 0.22 - m.x * 3.0)
			k -= maxf(0.0, 1.0 - m.distance_to(home) / 0.15) * 0.8   # he keeps wiping the spot where he lives
			var v := k * 0.62 + (rot[y * s.w + x] - 0.5) * 0.95 + (fine[y * s.w + x] - 0.5) * 0.55
			if v > 0.42:
				s.mix(x, y, Palette.FELT_BLACK, 0.85)
			elif v > 0.31:
				s.mix(x, y, Palette.GUARD_GREEN_DARK, 0.7)
			elif v > 0.24:
				s.mix(x, y, Palette.MOSS, 0.35)
	# Fingers: the way to the depot is worn dark from being pointed at
	var thumb := s.noise(0.05, 43)
	for y in s.h:
		for x in s.w:
			var d := (Vector2(x, y) / s.ppm).distance_to(at(Vector2(70, 40)))
			if thumb[y * s.w + x] + 0.35 - d * 3.2 > 0.62:
				s.mix(x, y, Palette.WOOD, 0.2)
	for n: Vector2 in NAILS:
		s.disc(n.x, n.y, 0.011, Palette.RUST, 0.7, 0.45)
		s.run(n.x, n.y, s.rng.randf_range(0.05, 0.11), 0.008, Palette.RUST_BRIGHT, 0.65)
	s.edge_wear(Palette.WALLPAPER_DARK, 0.55, 0.012, 51)
	s.grain(0.04)

func _damage(s: Title.Sheet) -> void:
	var tear := s.noise(0.06, 61, Vector2.ONE, 5)
	var edge := s.noise(0.03, 62, Vector2.ONE, 4)
	var gone := PackedFloat32Array()  # < 0 = no paper there
	gone.resize(s.w * s.h)
	for y in s.h:
		for x in s.w:
			var m := Vector2(x, y) / s.ppm
			var n := tear[y * s.w + x] - 0.5
			var v := minf(minf(m.x, SIZE.x - m.x), minf(m.y, SIZE.y - m.y)) - 0.002 - maxf(0.0, edge[y * s.w + x] - 0.56) * 0.06
			v = minf(v, ((SIZE.x - m.x) * 1.05 + m.y * 1.25) - 0.135 + n * 0.07)                        # the torn off corner, top right
			v = minf(v, Vector2((m.x - 0.62) * 2.2, SIZE.y - m.y).length() - 0.02 + n * 0.05)             # a bite out of the bottom edge
			for q: Vector2 in [Vector2(0.3, 0.43), Vector2(0.6, 0.43), Vector2(0.9, 0.43)]:             # worn through where folds cross
				v = minf(v, m.distance_to(q) - 0.0055 + n * 0.02)
			gone[y * s.w + x] = v
	for i in gone.size():
		if gone[i] < 0.0:
			s.p[i].a = 0.0
		elif gone[i] < 0.0045:  # the torn fibre is paler than the print
			s.mix(i % s.w, i / s.w, Palette.WHITEWASH_LIGHT, 0.7)

# Damp on the wall round the sheet: 1.7 x 1.3 m, see-through where the wall is dry.
func _mould() -> Title.Sheet:
	var s := Title.Sheet.new(1.7, 1.3, 150.0, 681)
	s.clear_alpha()
	var big := s.noise(0.3, 1, Vector2.ONE, 5)
	var fine := s.noise(0.02, 2, Vector2.ONE, 2)
	for y in s.h:
		for x in s.w:
			var m := Vector2(x, y) / s.ppm - Vector2(0.85, 0.65)
			var out := Vector2(maxf(0.0, absf(m.x) - 0.52), maxf(0.0, absf(m.y) - 0.36)).length()
			var low := clampf(0.5 + m.y * 0.7 - m.x * 0.55, 0.0, 1.0)  # worst at the lower left, like on the paper
			var v := (big[y * s.w + x] - 0.5) * 1.3 + (fine[y * s.w + x] - 0.5) * 0.4 + 0.2 + low * 0.32 - out * 2.6
			if v > 0.34:
				s.p[y * s.w + x] = (Palette.SOOT if v > 0.5 else Palette.GUARD_GREEN_DARK.lerp(Palette.MORTAR_DARK, 0.4))
	return s

func _tape() -> Title.Sheet:  # cloth sticking plaster gone brown, 0.16 x 0.04
	var s := Title.Sheet.new(0.16, 0.04, 420.0, 682)
	s.base([Palette.WOOL, Palette.STRAW, Palette.WALLPAPER], 0.03)
	for x in s.w:
		for y in s.h:
			if (x + y) % 2 == 0:
				s.mix(x, y, Palette.WOOD, 0.14)
	s.dirt(Palette.WOOD_DARK, 0.6, 0.03, 31, 0.5, func(_x: float, y: float) -> float: return 0.4 + absf(y - 0.5) * 0.9)
	s.line(Vector2(0.05, 0.0), Vector2(0.058, 0.04), 0.0, Palette.WOOD_DARK, 0.7)
	s.line(Vector2(0.112, 0.0), Vector2(0.104, 0.04), 0.0, Palette.WOOL_DARK, 0.7)
	for y in s.h:  # torn off with teeth
		for end in 2:
			for x in s.rng.randi_range(0, 4):
				s.p[y * s.w + (x if end == 0 else s.w - 1 - x)].a = 0.0
	s.grain(0.06)
	return s

func _pencil() -> Title.Sheet:  # a chewed stub, wound round once: 0.15 long, 0.03 round
	var s := Title.Sheet.new(0.15, 0.03, 420.0, 683)
	s.base([Palette.EYE_VEIN, Palette.OXIDE_RED, Palette.EYE_VEIN], 0.02)
	s.scratches(0.0, 0.0, 0.05, 0.03, 26, Palette.VARNISH_LIGHT, 0.8, 0.012)   # teeth
	s.rect(0.122, 0.0, 0.02, 0.03, Palette.VARNISH_LIGHT)                       # sharpened with a knife
	s.rect(0.142, 0.0, 0.01, 0.03, Palette.SOOT)
	s.dirt(Palette.WOOD_DARK, 0.6, 0.02, 31, 0.55, func(_x: float, _y: float) -> float: return 0.7)
	s.grain(0.08)
	return s
