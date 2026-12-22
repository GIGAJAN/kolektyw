# What the owner writes on the travel map (#680): a ring, a cross or a question mark for every place of the data, and its name.
# Drawn on the baked sheet (wall_map_art.gd) whenever the map is looked at, because it changes with the hour and the vehicle.
# A mark is {id, name, at: Vector2 (metres on the sheet), state}; states: "here" (you are here), "open" (you can go now),
# "shut" (not now: the hour or your vehicle), "soon" (not in the game yet).
extends RefCounted

const Art := preload("res://scripts/wall_map_art.gd")
const Pen := preload("res://scripts/scrapyard_scale_art.gd")

const PITCH := 8.8                 # pixels of the sheet from letter to letter
const LETTER := Vector2(6.5, 10.0)
const LINE := 15.0
const RING := 12.0                 # half the room a mark takes
const HERE_WORDS := "TU JESTEM"

# Names on one or two lines, broken where the lines come out most even.
static func lines_of(m: Dictionary) -> PackedStringArray:
	var t := String(m["name"]).to_upper()
	var best := PackedStringArray([t])
	if t.length() > 11:
		var words := t.split(" ")
		for i in range(1, words.size()):
			var two := PackedStringArray([" ".join(words.slice(0, i)), " ".join(words.slice(i))])
			if _wide(two) < _wide(best):
				best = two
	if m["state"] == "here":
		best.append(HERE_WORDS)
	return best

static func _wide(l: PackedStringArray) -> int:
	return Array(l).map(func(s: String) -> int: return s.length()).max()

# Where each name goes (pixels of the sheet): next to its mark, clear of other names, marks, the strings and the old notes.
static func layout(marks: Array) -> Dictionary:
	var px := Art.PPM
	var bounds := Rect2(Art.FIELD.position * px, Art.FIELD.size * px).grow(-3.0)
	var taken: Array[Rect2] = []
	for n: Array in Art.NOTES:
		taken.append(Rect2(Art.at(Vector2(n[1], n[2])) * px, Vector2(String(n[0]).length() * 7.5, 10.0)))
	for m: Dictionary in marks:
		taken.append(Rect2((m["at"] as Vector2) * px, Vector2.ZERO).grow(RING))
	var strings := strings_of(marks, true)  # also those that hang only at some hours, so a name never changes its place
	var out := {}
	for m: Dictionary in marks:
		var l := lines_of(m)
		var size := Vector2(_wide(l) * PITCH, l.size() * LINE - 3.0)
		var c: Vector2 = (m["at"] as Vector2) * px
		var best := Rect2()
		var least := INF
		var rank := 0.0
		for d: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1)]:
			for gap: float in [3.0, 9.0]:
				var mid := c + d * (size * 0.5 + Vector2.ONE * (RING + gap if absf(d.x) + absf(d.y) < 2.0 else gap + 4.0))
				var r := Rect2(mid - size * 0.5, size)
				var bad := rank + (r.get_area() - r.intersection(bounds).get_area()) * 20.0
				for o in taken:
					bad += r.grow(3.0).intersection(o).get_area() * 6.0
				for s: Array in strings:
					bad += 60.0 if _crosses(r, s[0] * px, s[1] * px) else 0.0
				rank += 3.0
				if bad < least:
					least = bad
					best = r
		taken.append(best)
		out[m["id"]] = best
	return out

# A string runs from where you are to every place you can go to now.
static func strings_of(marks: Array, ever := false) -> Array:
	var here := marks.filter(func(m: Dictionary) -> bool: return m["state"] == "here")
	if here.is_empty():
		return []
	return marks.filter(func(m: Dictionary) -> bool: return m["state"] == "open" or (ever and m["state"] == "shut")).map(func(m: Dictionary) -> Array: return [here[0]["at"], m["at"]])

static func _crosses(r: Rect2, a: Vector2, b: Vector2) -> bool:
	for i in 41:
		if r.has_point(a.lerp(b, i / 40.0)):
			return true
	return false

static func write(sheet: Image, marks: Array, places: Dictionary) -> Image:
	var img := sheet.duplicate() as Image
	var pen := Palette.GUARD_ARMBAND.lerp(Palette.NEAR_BLACK, 0.45)
	var pencil := Palette.SOOT
	var red := Palette.EYE_VEIN
	for m: Dictionary in marks:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(m["id"])
		var c: Vector2 = (m["at"] as Vector2) * Art.PPM
		var r: Rect2 = places[m["id"]]
		var soon: bool = m["state"] == "soon"
		_rub(img, r.grow(3.0), rng)
		match m["state"]:
			"here":
				for k in 3:
					_ring(img, c, 10.5 + k * 1.1, red, rng, true)
			"open": _ring(img, c, 10.0, pen, rng, true)
			"shut":
				_ring(img, c, 10.0, pen, rng, false)
			"soon":
				_rub(img, Rect2(c, Vector2.ZERO).grow(9.0), rng)
				_ring(img, c, 10.0, pencil, rng, false)
				Pen.hand(img, "?", c - Vector2(3.5, 6.5), PITCH, Vector2(7.0, 12.0), pencil, 0.95, rng)
		var l := lines_of(m)
		for i in l.size():
			var tail: bool = m["state"] == "here" and i == l.size() - 1
			var x := r.position.x + (r.size.x - l[i].length() * PITCH) * (0.0 if r.position.x > c.x else (1.0 if r.end.x < c.x else 0.5))
			Pen.hand(img, l[i], Vector2(x + 1.0, r.position.y + 1.0 + i * LINE), PITCH, LETTER, red if tail else (pencil if soon else pen), 0.9 if soon else 0.97, rng, not soon)
			if m["state"] == "shut":
				var y := r.position.y + 7.0 + i * LINE
				Pen._pen(img, Vector2(x - 3.0, y + rng.randf_range(-1.0, 2.0)), Vector2(x + l[i].length() * PITCH + 2.0, y + rng.randf_range(-3.0, 1.0)), red, 0.9, rng, false)
	img.generate_mipmaps()
	return img

# The print rubbed pale with a hard eraser, so that the pen can be read on it.
static func _rub(img: Image, r: Rect2, rng: RandomNumberGenerator) -> void:
	var bare := Palette.PAPER.lerp(Palette.WHITEWASH_LIGHT, 0.35)
	for y in range(int(r.position.y), int(r.end.y)):
		var from := int(r.position.x) + rng.randi_range(-3, 2)
		var to := int(r.end.x) + rng.randi_range(-2, 3)
		for x in range(from, to):
			if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height():
				continue
			var c := img.get_pixel(x, y)
			if c.a > 0.5:
				var a := c.a
				c = c.lerp(bare, rng.randf_range(0.6, 0.78))
				c.a = a
				img.set_pixel(x, y, c)

# A loop drawn in one go: not round, and its ends miss each other.
static func _ring(img: Image, c: Vector2, radius: float, col: Color, rng: RandomNumberGenerator, wide: bool) -> void:
	var turn := rng.randf() * TAU
	var squeeze := Vector2(rng.randf_range(0.95, 1.15), rng.randf_range(0.82, 1.0))
	var last := Vector2.INF
	for i in 31:
		var a := turn + i / 27.0 * TAU
		var q := c + Vector2(cos(a), sin(a)) * squeeze * (radius + i * 0.07 + rng.randf_range(-0.25, 0.25))
		if last != Vector2.INF:
			Pen._pen(img, last, q, col, 0.95, rng, wide)
		last = q
