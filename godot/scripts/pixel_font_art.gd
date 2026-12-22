# Inks the letters of pixel_font_glyphs.gd into the two sheets of the typewriter font (#670). Slow, so it is baked once by
# tools/bake_pixel_font.gd. White with a brightness = how much ink the ribbon left; the game gives the colour. Alpha is 0 or 1.
# Every fault belongs to one type bar, as on a real machine: a letter sits too high, strikes harder on one side or has a
# chipped edge, and does so each time it is typed.
extends RefCounted

const Font_ := preload("res://scripts/pixel_font.gd")
const Glyphs := preload("res://scripts/pixel_font_glyphs.gd")
const SEED := 670
const W := 8
const H := Font_.ASCENT + Font_.DESCENT
# Type bars that sit off the line (+ = low); in the heading every bar is also up to a pixel off
const BENT_BODY := {"K": 1, "z": 1, "R": 1, "4": 1, "7": 1, "Ж": 1, "Я": 1, "д": -1, "к": 1}
const HEAVY := 1.0
const WORN := 0.8
const DRY := 0.62

static func paint(s: int) -> Image:
	var cell: Vector2i = Font_.CELL * s
	var block := Font_.rows() * cell.y
	var img := Image.create_empty(Font_.COLUMNS * cell.x, block * 2, false, Image.FORMAT_LA8)
	var art := parse()
	for i in Font_.ORDER.length():
		var ch := Font_.ORDER[i]
		if ch == " ":
			continue
		var g := letter(ch, art)
		if g.is_empty():
			push_error("pixel_font_glyphs.gd has no letter %s" % ch)
			continue
		var rng := RandomNumberGenerator.new()
		rng.seed = SEED * 7919 + ch.unicode_at(0)
		var shift := int(BENT_BODY.get(ch, 0)) if s == 1 else rng.randi_range(-1, 1) + int(BENT_BODY.get(ch, 0))
		if s > 1:
			g = _chip(_double(g), rng)
		var ink := _press(g, rng, s)
		var at := Vector2i(i % Font_.COLUMNS, i / Font_.COLUMNS) * cell + Vector2i(s, s)
		_stamp(img, g, ink, at, shift, s, block)
	return img

# Letter -> 17 rows of 8 (1 = ink), row 13 is the first one under the baseline.
# A Windows checkout can give the source CRLF endings (#711), so the "\r" goes before any splitting.
static func parse(source: String = Glyphs.ART) -> Dictionary:
	var out := {}
	for part in source.replace("\r", "").strip_edges().split("\n\n"):
		var lines := part.split("\n")
		var head := lines[0].split(" ")
		for n in range(1, head.size()):
			var g := _empty(W, H)
			for y in range(1, lines.size()):
				_row(g, lines[y].substr((n - 1) * (W + 1), W), Font_.ASCENT - int(head[0]) + y - 1)
			out[head[n]] = g
	return out

static func letter(ch: String, art: Dictionary) -> Array:
	var c: String = Glyphs.SAME.get(ch, ch)
	if not Glyphs.MARKED.has(c):
		return art.get(c, [])
	var from: String = Glyphs.MARKED[c][0]
	var mark: String = Glyphs.MARKED[c][1]
	var g: Array = (art[from] as Array).duplicate(true)
	var rows: Array = Glyphs.MARKS[mark]
	var top := 0
	while not (g[top] as PackedByteArray).has(1):
		top += 1
	for y in rows.size():
		_row(g, rows[y], Font_.ASCENT + y if mark.begins_with("ogonek") else top - 1 - rows.size() + y)
	return g

static func _empty(w: int, h: int) -> Array:
	var g := []
	for y in h:
		var r := PackedByteArray()
		r.resize(w)
		g.append(r)
	return g

static func _row(g: Array, art: String, y: int) -> void:
	for x in W:
		if art[x] == "#":
			g[y][x] = 1

static func _on(g: Array, x: int, y: int) -> bool:
	return y >= 0 and y < g.size() and x >= 0 and x < g[0].size() and g[y][x] == 1

# Twice as big with the stairs of slanted strokes cut in half (Scale2x), so the heading has its own finer shape.
static func _double(g: Array) -> Array:
	var out := _empty(W * 2, H * 2)
	for y in H:
		for x in W:
			var a := _on(g, x, y - 1)
			var b := _on(g, x + 1, y)
			var c := _on(g, x - 1, y)
			var d := _on(g, x, y + 1)
			var p := _on(g, x, y)
			out[y * 2][x * 2] = int(a if c == a and c != d and a != b else p)
			out[y * 2][x * 2 + 1] = int(b if a == b and a != c and b != d else p)
			out[y * 2 + 1][x * 2] = int(c if d == c and d != b and c != a else p)
			out[y * 2 + 1][x * 2 + 1] = int(d if b == d and b != a and d != c else p)
	return out

# Metal chipped off the edges and ink squeezed out over them, a pixel at a time and never through a stroke.
static func _chip(g: Array, rng: RandomNumberGenerator) -> Array:
	var out := g.duplicate(true)
	for y in g.size():
		# Accents and tails are left whole: a chipped one turns ż into ź
		var mark := y < (Font_.ASCENT - 9) * 2 or y >= Font_.ASCENT * 2
		for x in (g[0] as PackedByteArray).size():
			var near := 0
			for d: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
				near += int(_on(g, x + d.x, y + d.y))
			var r := rng.randf()
			if mark:
				continue
			if _on(g, x, y):
				if (near == 2 and r < 0.2) or (near == 3 and r < 0.05):
					out[y][x] = 0
			elif (near == 1 and r < 0.045) or (near >= 2 and r < 0.25):
				out[y][x] = 1
	return out

# How much ink: each bar strikes harder on one side, and the ribbon has bald patches.
static func _press(g: Array, rng: RandomNumberGenerator, s: int) -> Array:
	var side := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.1, 0.35)
	var n := FastNoiseLite.new()
	n.seed = rng.randi() % 100000
	n.frequency = 0.22 / s
	var out := []
	for y in g.size():
		var r := PackedFloat32Array()
		for x in (g[0] as PackedByteArray).size():
			var p := Vector2(x / float(W * s) - 0.5, y / float(H * s) - 0.5) * 2.0
			var v := n.get_noise_2d(x, y) + p.dot(side) + rng.randf_range(-0.12, 0.12)
			r.append(HEAVY if v > -0.24 else (WORN if v > -0.56 else DRY))
		out.append(r)
	return out

static func _stamp(img: Image, g: Array, ink: Array, at: Vector2i, shift: int, s: int, block: int) -> void:
	for y in g.size():
		for x in (g[0] as PackedByteArray).size():
			if not _on(g, x, y):
				continue
			var p := at + Vector2i(x, y + shift)
			img.set_pixelv(p, Color(ink[y][x], ink[y][x], ink[y][x], 1.0))
			for dy in range(-s, s + 1):
				for dx in range(-s, s + 1):
					if s == 1 or absi(dx) + absi(dy) < 4:
						img.set_pixelv(p + Vector2i(dx, dy + block), Color.WHITE)
