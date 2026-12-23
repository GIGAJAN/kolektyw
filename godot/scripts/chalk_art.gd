# Painter of everything written in chalk (#953, #954): the hand-drawn alphabet (chalk.png, two of each letter so that no two
# neighbours are the same) and the black patch on the cellar wall (board.png with half-wiped older chalk; board_pits.png = only
# the pits of the same patch, laid over fresh chalk, because chalk skips them; board_rub.png = the patch with pinholes, laid over
# chalk that a sleeve has wiped); wall.png + wall_pits.png = the brick wall you wait at (#954). Same brush as the title stairwell
# (class Sheet), colours only from Palette, at most 24 of them. Baked by tools/bake_chalk.gd; writing at play time: chalk_hand.gd.
extends RefCounted

const Title := preload("res://scripts/title_stairwell_art.gd")
const Pen := preload("res://scripts/scrapyard_scale_art.gd")
const Sheet := Title.Sheet

const DIR := "res://materials/chalk/"
const NAMES := ["chalk", "board", "board_pits", "board_rub", "wall", "wall_pits"]
const COLOURS := [Palette.NEAR_BLACK, Palette.GUARD_BOOTS, Palette.FELT_BLACK, Palette.TAR, Palette.SOOT, Palette.FELT_GREY, Palette.CONCRETE_DARK,
	Palette.SILICATE_DARK, Palette.FENCE_GREY, Palette.WHITEWASH_DARK, Palette.PLASTER, Palette.WHITEWASH_LIGHT, Palette.TEXT_PAPER, Palette.PLASTER_GROOVE]
const BRICKS := [Palette.NEAR_BLACK, Palette.GUARD_BOOTS, Palette.MUD, Palette.SOOT, Palette.WOOD_DARK, Palette.MORTAR_DARK, Palette.CONCRETE_DARK, Palette.BRICK_SOOT, Palette.BRICK_DARK, Palette.BRICK_RED]

# ---- the alphabet sheet ----
const SHEET := 512
const CELL := Vector2i(32, 50)
const COLUMNS := 16
const UNIT := 4.75                       # pixels of one step of a letter's drawing: 4 wide, 6 high
const FOOT := Vector2(6.2, 12.5)         # where a letter's top left corner lies in its cell
const TWICE := "ABCDEFGHIJKLMNOPQRSTUVWXYZĄĆĘŁŃÓŚŹŻ0123456789"  # two drawings each
const ONCE := ".,:-?!/()'_+=\"БГДЖЗИЙЛПУФЦЧШЩЪЫЬЭЮЯЁ"
const YES := "\u2713"
const NO := "\u2717"
const SCRIBBLE := "\ufffd"               # a letter he does not know
const MARKS := [YES, YES, YES, NO, NO, NO, SCRIBBLE]
# Cyrillic that looks like a letter we have, and letters the other painters never needed.
const SAME := {"А": "A", "В": "B", "Е": "E", "К": "K", "М": "M", "Н": "H", "О": "O", "Р": "P", "С": "C", "Т": "T", "Х": "X", "–": "-", "—": "-", "’": "'", "„": "\"", "”": "\""}
const MORE := {
	"З": [[0, 1, 1, 0, 3, 0, 4, 1, 4, 2, 2.6, 2.9, 4, 3.8, 4, 5, 3, 6, 1, 6, 0, 5]], "Й": [[0, 0, 0, 6, 4, 0, 4, 6], [1, -1.6, 2, -1, 3, -1.8]],
	"У": [[0, 0, 2, 3.4], [4, 0, 1.4, 6, 0.2, 6]], "Ф": [[2, 0, 2, 6], [1, 1, 3, 1, 4, 2, 4, 3, 3, 4, 1, 4, 0, 3, 0, 2, 1, 1]], "Ш": [[0, 0, 0, 6, 4, 6, 4, 0], [2, 0, 2, 6]],
	"Ъ": [[0, 0, 1, 0, 1, 6, 3, 6, 4, 5, 4, 3.8, 3, 3, 1, 3]], "Э": [[0, 1, 1, 0, 3, 0, 4, 1.2, 4, 4.8, 3, 6, 1, 6, 0, 5], [1.4, 3, 4, 3]],
	"'": [[2, -0.4, 1.8, 1.2]], "\"": [[1.2, -0.4, 1, 1.2], [2.8, -0.4, 2.6, 1.2]], "_": [[0, 6.2, 4, 6]],
	"Z": [[0, 0, 4, 0, 0, 6, 4, 6]], "W": [[0, 0, 1, 6, 2, 1.6, 3, 6, 4, 0]],
	YES: [[0, 3, 1.3, 5.8, 4.4, -0.8]], NO: [[0.2, 0.4, 4, 5.6], [4.2, 0, 0, 6]], SCRIBBLE: [[0, 4.4, 1, 1, 1.6, 5, 2.4, 1, 3, 5, 4, 1.4]],
}

static func glyph(ch: String) -> Array:
	return MORE.get(ch, Pen.glyph(ch))

# Which cells hold this letter.
static func cells(ch: String) -> Array:
	var c := ch.to_upper()
	c = SAME.get(c, c)
	var i := TWICE.find(c)
	if i >= 0:
		return [i * 2, i * 2 + 1]
	i = ONCE.find(c)
	if i >= 0:
		return [TWICE.length() * 2 + i]
	var out := []
	for k in MARKS.size():
		if MARKS[k] == c:
			out.append(TWICE.length() * 2 + ONCE.length() + k)
	return out if not out.is_empty() else cells(SCRIBBLE)

static func cell_rect(i: int) -> Rect2i:
	return Rect2i(Vector2i(i % COLUMNS, i / COLUMNS) * CELL, CELL)

static func paint(n: String) -> Image:
	var me: RefCounted = (load("res://scripts/chalk_art.gd") as GDScript).new()
	return _few_colours(me.call("_" + n), BRICKS if n.begins_with("wall") else COLOURS)

static func _few_colours(img: Image, colours: Array) -> Image:
	var seen := {}
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			var solid := c.a > 0.5
			c.a = 1.0
			if not seen.has(c):
				var best := INF
				for p: Color in colours:
					var d := (c.r - p.r) * (c.r - p.r) * 0.8 + (c.g - p.g) * (c.g - p.g) * 1.2 + (c.b - p.b) * (c.b - p.b)
					if d < best:
						best = d
						seen[c] = p
			img.set_pixel(x, y, Color(seen[c], 1.0 if solid else 0.0))
	return img

# A corner drawn by a hand: cut a little, never sharp. Points in steps of the letter.
static func _round(p: Array) -> PackedVector2Array:
	var q := PackedVector2Array()
	for i in range(0, p.size(), 2):
		q.append(Vector2(p[i], p[i + 1]))
	var out := PackedVector2Array([q[0]])
	for i in range(1, q.size() - 1):
		for to: Vector2 in [q[i - 1], q[i + 1]]:
			out.append(q[i].move_toward(to, minf(0.42, q[i].distance_to(to) * 0.4)))
	out.append(q[-1])
	return out

# One pull of a worn stick of chalk over something rough: wide and broken up, packed hard where the hand pressed, crumbs beside it.
static func stroke(img: Image, line: PackedVector2Array, wide: float, rng: RandomNumberGenerator, tooth: FastNoiseLite, press := 1.0) -> void:
	var size := img.get_size()
	var long := 0.0
	for i in line.size() - 1:
		long += line[i].distance_to(line[i + 1])
	var gone := 0.0
	var sway := rng.randf() * TAU
	for i in line.size() - 1:
		var a := line[i]
		var b := line[i + 1]
		var n := maxi(1, int(a.distance_to(b) * 2.0))
		for k in n:
			var t := (gone + a.distance_to(b) * k / n) / maxf(1.0, long)
			var c := a.lerp(b, float(k) / n)
			var hard := press * (0.86 + 0.2 * sin(sway + t * 5.0) - 0.22 * t)   # it starts pressed and ends light
			var r := wide * 0.5 * (0.92 + 0.22 * sin(sway * 2.0 + t * 7.0))
			for y in range(int(c.y - r) - 1, int(c.y + r) + 2):
				for x in range(int(c.x - r) - 1, int(c.x + r) + 2):
					if x < 0 or y < 0 or x >= size.x or y >= size.y:
						continue
					var d := Vector2(x + 0.5, y + 0.5).distance_to(c) / r
					var v := tooth.get_noise_2d(x, y) * 0.75 + 0.5
					if d > 1.0 or v > hard * (1.28 - d * 0.62):
						continue
					img.set_pixel(x, y, Palette.TEXT_PAPER if v < hard * 0.36 else (Palette.WHITEWASH_LIGHT if v < hard * 0.66 else Palette.PLASTER))
			if rng.randf() < 0.05:  # a crumb
				var o := Vector2i(c + Vector2.from_angle(rng.randf() * TAU) * (r + rng.randf_range(0.6, 2.4)))
				if Rect2i(Vector2i.ZERO, size).grow(-1).has_point(o):
					img.set_pixelv(o, Palette.WHITEWASH_DARK)
		gone += a.distance_to(b)

static func tooth(rnd_seed: int) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = rnd_seed
	n.frequency = 0.42
	n.fractal_octaves = 2
	return n

func _chalk() -> Image:
	var out := Image.create(SHEET, SHEET, false, Image.FORMAT_RGBA8)
	out.fill(Color(Palette.PLASTER, 0.0))
	var all: Array[String] = []
	for ch in TWICE:
		all.append(ch)
		all.append(ch)
	for ch in ONCE:
		all.append(ch)
	all.append_array(MARKS)
	var rng := RandomNumberGenerator.new()
	for i in all.size():
		rng.seed = 95300 + i * 7
		var img := Image.create(CELL.x, CELL.y, false, Image.FORMAT_RGBA8)
		img.fill(Color(Palette.PLASTER, 0.0))
		var mark := i >= all.size() - MARKS.size()
		var lean := rng.randf_range(-0.05, 0.13)
		var turn := deg_to_rad(rng.randf_range(-4.5, 4.5))
		var grow := Vector2(rng.randf_range(0.86, 1.0), rng.randf_range(0.93, 1.02)) * UNIT
		if mark:
			grow.x *= 0.9
		var o := FOOT
		for p: Array in glyph(all[i]):
			var line := _round(p)
			for k in line.size():
				var v := line[k] + Vector2(rng.randf_range(-0.14, 0.14), rng.randf_range(-0.14, 0.14))
				line[k] = o + ((v - Vector2(2, 3)) * grow + Vector2((3.0 - v.y) * lean * UNIT, 0)).rotated(turn) + Vector2(2, 3) * UNIT
			if line.size() == 2 and line[0].distance_to(line[1]) < 3.0:
				line[1] = line[0] + Vector2(1.5, 2.0)   # a dot is a dab
			var dot := line.size() == 2 and line[0].distance_to(line[1]) < 4.0
			stroke(img, line, 6.6 if dot else (5.6 if mark else 4.9), rng, tooth(953 + i), 1.08)
		out.blit_rect(img, Rect2i(Vector2i.ZERO, CELL), cell_rect(i).position)
	return out

# ---- the patch on the cellar wall ----
const BOARD := Vector2i(480, 320)
const BOARD_PPM := 300.0

func _board() -> Image:
	return _patch("")

func _board_pits() -> Image:
	return _patch("pits")

func _board_rub() -> Image:
	return _patch("rub")

# Left-over black paint put straight on the wall with a wide brush for a children's lesson long ago: dull, chalk dust rubbed in in
# arcs, never washed. What is not paint is a hole: the wall itself shows there.
func _patch(only: String) -> Image:
	var s := Sheet.new(BOARD.x / BOARD_PPM, BOARD.y / BOARD_PPM, BOARD_PPM, 9531)
	s.base([Palette.FELT_BLACK, Palette.TAR, Palette.TAR, Palette.SOOT], 0.16)
	s.dirt(Palette.GUARD_BOOTS, 0.9, 0.02, 61, 0.6, func(_x: float, _y: float) -> float: return 0.95, Vector2(7.0, 1.0))  # the brush went sideways
	var img := s.image()
	img.convert(Image.FORMAT_RGBA8)
	# What stood here before: tallies, a sum, a name, all wiped with a sleeve
	var rng := RandomNumberGenerator.new()
	rng.seed = 9532
	var old := Image.create(BOARD.x, BOARD.y, false, Image.FORMAT_RGBA8)
	old.fill(Color(Palette.PLASTER, 0.0))
	var ink := func(text: String, x: float, y: float, k: float) -> void:
		for ch in text:
			for p: Array in glyph(ch):
				var line := _round(p)
				for j in line.size():
					line[j] = Vector2(x, y) + line[j] * k
				stroke(old, line, 4.0, rng, tooth(77), 0.8)
			x += 5.6 * k
	ink.call("МЕДЬ 14", 34.0, 40.0, 5.0)
	ink.call("6+8=14", 206.0, 224.0, 5.0)
	ink.call("ЮРА", 70.0, 220.0, 5.4)
	for t in 9:
		stroke(old, PackedVector2Array([Vector2(340 + t * 11, 112 + rng.randf() * 5), Vector2(337 + t * 11 + rng.randf() * 4, 138 + rng.randf() * 6)]), 3.6, rng, tooth(78), 0.8)
	stroke(old, PackedVector2Array([Vector2(332, 136), Vector2(394, 116)]), 3.6, rng, tooth(79), 0.8)
	var dust := s.noise(0.03, 71, Vector2(5.0, 1.0))
	var wide := s.noise(0.3, 72)
	var fine := s.noise(0.006, 73, Vector2.ONE, 2)
	var pit := s.noise(0.008, 74, Vector2.ONE, 2)
	var edge := s.noise(0.05, 75)
	var long := s.noise(0.07, 76, Vector2(7.0, 1.0), 2)
	var ends := PackedVector2Array()   # where each row of the brush began and stopped
	for y in BOARD.y:
		var pull := Vector2(sin(floorf(y / 46.0) * 2.4), cos(floorf(y / 46.0 + 0.4) * 3.7)) * 7.0
		var hairs := Vector2(edge[y * BOARD.x + 9], edge[y * BOARD.x + 300]) * 9.0   # the brush is 15 cm wide, its hairs clump
		ends.append(pull + hairs + Vector2(rng.randf_range(4, 6), rng.randf_range(5, 8)))
	for y in BOARD.y:
		for x in BOARD.x:
			var i := y * BOARD.x + x
			# Arcs of a rubbing sleeve round an elbow below the board
			var arc := Vector2(x - 150, y - 420).length() if x < 270 else Vector2(x - 400, y - 440).length()
			var rub := (wide[i] - 0.5) * 1.1 + (dust[i] - 0.5) * 0.9 + sin(arc * 0.13 + wide[i] * 5.0) * 0.1   # over 0 = the sleeve left dust
			var was := old.get_pixel(x, y).a > 0.5
			if was and rub < 0.36 and fine[i] > 0.24:
				img.set_pixel(x, y, Palette.WHITEWASH_DARK if rub < -0.12 else (Palette.FENCE_GREY if rub < 0.12 else Palette.SILICATE_DARK))
			elif rub > 0.27 or (rub > 0.16 and fine[i] > 0.56):
				img.set_pixel(x, y, Palette.CONCRETE_DARK if rub > 0.36 and fine[i] > 0.5 else Palette.FELT_GREY)
			var hole := pit[i] > 0.735
			if hole:
				img.set_pixel(x, y, Palette.NEAR_BLACK if pit[i] > 0.78 else Palette.GUARD_BOOTS)
			# The edge: brush ends left and right, a run or two at the bottom, chips where a chair back hit it
			var j := (long[i] - 0.5) * 30.0
			var d := minf(minf(x - ends[y].x, BOARD.x - 1 - x - ends[y].y), minf(y - 7.0 - j * 0.4, BOARD.y - 15 - y - j * 0.5))
			var chip := edge[i] * 0.9 + fine[i] * 0.1 - clampf(d * 0.012, 0.0, 0.2)
			for hit: Vector3 in [Vector3(438, 268, 46), Vector3(16, 60, 34), Vector3(250, 312, 40)]:   # a chair back, a nail pulled out, the television
				chip += maxf(0.0, 1.0 - Vector2(x - hit.x, y - hit.y).length() / hit.z) * 0.4
			if d < 0.0 or chip > 0.76:
				img.set_pixel(x, y, Color(Palette.TAR, 0.0))
			elif (only == "pits" and not hole) or (only == "rub" and not hole and fine[i] + dust[i] * 0.35 > 0.86):
				img.set_pixel(x, y, Color(Palette.TAR, 0.0))
	return img

# ---- the brick wall you wait at (#954) ----
const WALL := Vector2i(960, 540)     # more than the small picture ever is; the middle 640 x 360 is what most screens see
const BRICK := Vector2(62.0, 21.0)   # a brick with its joint

func _wall() -> Image:
	return _bricks(false)

func _wall_pits() -> Image:
	return _bricks(true)

# Raw brick behind the garages at night: laid by somebody in a hurry, sooty from the top, damp from the ground, one weak lamp from
# the left. Every brick has its own tone; dirt, damp and light go over the whole wall. The joints are where chalk does not reach.
func _bricks(only_pits: bool) -> Image:
	var s := Sheet.new(WALL.x / 100.0, WALL.y / 100.0, 100.0, 9541)
	var rng := RandomNumberGenerator.new()
	var fine := s.noise(0.035, 81, Vector2.ONE, 2)
	var mid := s.noise(0.16, 82)
	var wide := s.noise(1.7, 83)
	var bend := s.noise(0.9, 84, Vector2.ONE, 2)
	var run := s.noise(0.12, 85, Vector2(1.0, 9.0))
	var tones := [Palette.BRICK_SOOT, Palette.BRICK_SOOT, Palette.BRICK_DARK, Palette.BRICK_SOOT, Palette.SOOT, Palette.BRICK_SOOT, Palette.MUD]
	var bayer := [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
	var down := [Palette.SOOT, Palette.MUD, Palette.GUARD_BOOTS, Palette.NEAR_BLACK]   # what a tone sinks into as the light goes
	var out := Image.create(WALL.x, WALL.y, false, Image.FORMAT_RGBA8)
	for y in WALL.y:
		for x in WALL.x:
			var i := y * WALL.x + x
			var yy := y + (bend[i] - 0.5) * 9.0
			var row := int(floorf(yy / BRICK.y))
			rng.seed = 9541 + row * 7919
			var xx := x + (BRICK.x * 0.5 if posmod(row, 2) else 0.0) + rng.randf_range(-7.0, 7.0)
			var col := int(floorf(xx / BRICK.x))
			rng.seed = 9541 + row * 7919 + col * 104729
			var tone: Color = tones[rng.randi() % tones.size()]
			var gap := Vector2(rng.randf_range(2.0, 3.4), rng.randf_range(2.0, 3.2))
			var inside := Vector2(fposmod(xx, BRICK.x) - gap.x, fposmod(yy, BRICK.y) - gap.y)
			var bite := (fine[i] - 0.5) * 5.0 + (mid[i] - 0.5) * 4.0      # broken arrises
			var lost := rng.randf() < 0.03 and (absf(x - 480.0) > 300.0 or absf(y - 270.0) > 150.0)                                # a brick knocked out
			var joint := minf(inside.x, inside.y) < bite * 0.5 or minf(BRICK.x - gap.x - inside.x, BRICK.y - gap.y - inside.y) < bite * 0.28
			var c := tone
			if lost and not joint:
				c = Palette.NEAR_BLACK if inside.y < 12.0 + bite else Palette.SOOT
			elif joint:
				c = Palette.MORTAR_DARK if mid[i] + fine[i] * 0.4 > 0.62 else (Palette.SOOT if mid[i] > 0.36 else Palette.GUARD_BOOTS)
			else:
				if mid[i] * 0.6 + fine[i] * 0.55 > 0.68:
					c = Palette.BRICK_DARK if tone == Palette.BRICK_SOOT else Palette.BRICK_SOOT
				elif mid[i] * 0.5 + fine[i] * 0.6 < 0.42:
					c = Palette.SOOT
				if inside.y < 1.6 and fine[i] > 0.42:       # the upper arris catches the lamp
					c = Palette.BRICK_RED if tone == Palette.BRICK_DARK else Palette.BRICK_DARK
			# White salts where the damp stands, rain and soot running from the top
			var v := float(y) / WALL.y
			if wide[i] * 0.6 + v * 0.75 > 0.93 and mid[i] + fine[i] * 0.5 > 0.84:
				c = Palette.MORTAR_DARK if fine[i] < 0.6 else Palette.CONCRETE_DARK
			# The lamp: a hard-pixelled pool left of the middle, nothing smooth
			var far := Vector2((x - 420.0) / 430.0, (y - 235.0) / 265.0).length() + (wide[i] - 0.5) * 0.5 + clampf(run[i] - 0.52, 0.0, 1.0) * 1.3 * (1.0 - v)
			var dark := (far - 0.42) * 3.2 + (float(bayer[(y % 4) * 4 + x % 4]) + 0.5) / 16.0
			if dark > 1.0:
				c = _sink(c, int(dark), down)
			var pit := (joint and fine[i] > 0.36) or lost or fine[i] < 0.2
			out.set_pixel(x, y, Color(c, 1.0 if pit or not only_pits else 0.0))
	return out

static func _sink(c: Color, steps: int, down: Array) -> Color:
	var l := c.get_luminance()
	var at := 0 if l > 0.16 else (1 if l > 0.13 else 2)
	if l < Palette.NEAR_BLACK.get_luminance() + 0.005:
		return c
	if steps == 1 and l > 0.2:
		return Palette.BRICK_SOOT if c.r > c.b * 1.3 else Palette.MORTAR_DARK
	return down[mini(at + steps - 1, down.size() - 1)]
