# Painter of the mailboxes of the title stairwell (#674): their fronts, the paper strips and plasters stuck on them, the double
# page of squared paper you write the address on, and the leaflets under them. Same hand and helpers as title_stairwell_art.gd
# (Sheet: metres in, hard pixels out); baked by tools/bake_title_stairwell.gd. Words are not painted here, they are ink
# (world_ink.gd); only the numbers of the flats, a rubber stamp and what bored people scratched into the paint.
extends RefCounted

const Base := preload("res://scripts/title_stairwell_art.gd")
const Sheet := Base.Sheet
const DIR := Base.DIR
const NAMES := ["mail", "mail_hole", "mail_door_in", "mail_labels", "mail_slip", "mail_marks", "mail_junk"]

const BOX := Vector2(0.22, 0.25)          # one box; there are 4 x 2
# Places on a box, in metres from its top left.
const STRIP := Rect2(0.008, 0.06, 0.205, 0.058)
const PLASTER := Rect2(0.006, 0.194, 0.21, 0.045)
# The sheet of labels: three strips of paper, four plasters.
const LABELS := {
	"strip0": Rect2(0.0, 0.0, 0.205, 0.058), "strip1": Rect2(0.0, 0.06, 0.205, 0.058), "strip2": Rect2(0.0, 0.12, 0.205, 0.058),
	"own": Rect2(0.0, 0.18, 0.21, 0.045), "start": Rect2(0.0, 0.228, 0.21, 0.045), "join": Rect2(0.0, 0.276, 0.13, 0.045),
}
const LABEL_SHEET := Vector2(0.212, 0.324)
const SLIP := Vector2(0.462, 0.285)       # the double page
# Where words stand on it, in metres from its top left.
const HEAD := Rect2(0.014, 0.01, 0.434, 0.026)
const LINE := Rect2(0.014, 0.04, 0.434, 0.052)
const SAYS := Rect2(0.014, 0.103, 0.434, 0.174)
const MARKS := Vector2(0.44, 0.11)        # the red stroke on top, the stamp under it
const STROKE := Rect2(0.0, 0.0, 0.44, 0.04)
const STAMP := Rect2(0.0, 0.04, 0.24, 0.07)

static func paint(name: String) -> Image:
	return (load("res://scripts/title_mail_art.gd").new().call("_" + name) as Sheet).image()

func _mail() -> Sheet:  # fronts of the 2 x 4 boxes, one sheet, so the damp and the rust run over all of them
	var s := Base._s(BOX.x * 4.0, BOX.y * 2.0, 512.0, 6741)
	var blue := Palette.GUARD_OLD_CAP_TOP
	s.base([blue.lerp(Palette.GUARD_OLD_COAT, 0.5), blue, blue.lerp(Palette.PAINT_GREEN_FADED, 0.35)], 0.16)
	var brush := s.noise(0.3, 5, Vector2(0.08, 1.5))  # brushed on, downwards
	for i in s.p.size():
		if brush[i] > 0.6:
			s.p[i] = s.p[i].lerp(Palette.PAINT_GREEN_FADED, 0.25)
	var tones := [Palette.PAINT_GREEN_FADED, Palette.GUARD_OLD_COAT, Palette.CONCRETE, Palette.GUARD_OLD_CAP_TOP, Palette.GUARD_OLD_COAT, Palette.CONCRETE, Palette.PAINT_GREEN_FADED, Palette.GUARD_OLD_COAT]
	for i in 8:
		var o := Vector2(i % 4, i / 4) * BOX
		s.rect(o.x, o.y, BOX.x, BOX.y, tones[i], 0.34)  # each repainted by its own tenant
	# The paint lets go along the foot of the block and at its ends, before anything is screwed or stuck on
	s.peel([Palette.RUST, Palette.RUST_BRIGHT], 0.93, 0.075, 42, 0.0, 9.0,
		func(x: float, y: float) -> float: return maxf(0.0, y - 0.62) * 0.75 + maxf(0.0, absf(x - 0.5) - 0.36) * 1.3)
	var chip := s.noise(0.02, 33, Vector2.ONE, 2)
	for i in 8:
		_front(s, Vector2(i % 4, i / 4) * BOX, i, chip)
	# Somebody burnt letters in number 5: soot out of the slot, blistered paint round it
	var fire := Vector2(0.11, BOX.y + 0.035)
	s.dirt(Palette.RUST, 0.8, 0.02, 40, 0.5, func(x: float, y: float) -> float:
		return clampf(1.15 - (Vector2(x * BOX.x * 4.0, y * BOX.y * 2.0) - fire - Vector2(0, 0.05)).length() * 8.0, 0.0, 1.0))
	s.dirt(Palette.NEAR_BLACK, 0.88, 0.045, 41, 0.42, func(x: float, y: float) -> float:
		var q := (Vector2(x * BOX.x * 4.0, y * BOX.y * 2.0) - fire) * Vector2(1.0, 0.65 if y * BOX.y * 2.0 < fire.y else 1.5)
		return clampf(1.25 - q.length() * 7.5, 0.0, 1.0))
	s.edge_wear(Palette.RUST, 0.85, 0.012, 51)
	s.dirt(Palette.FOG_CELLAR, 0.32, 0.12, 43, 0.5, func(_x: float, y: float) -> float: return 0.35 + y * 0.45)
	s.grain(0.05)
	return s

func _front(s: Sheet, o: Vector2, i: int, chip: PackedFloat32Array) -> void:
	s.lip(o.x + 0.002, o.y + 0.002, BOX.x - 0.004, BOX.y - 0.004, Palette.ALUMINIUM_LIGHT, Palette.NEAR_BLACK, 0.75)
	s.lip(o.x + 0.009, o.y + 0.009, BOX.x - 0.018, BOX.y - 0.018, Palette.ALUMINIUM, Palette.NEAR_BLACK, 0.4, false)
	# Two hinges on the left, rust running from both
	for y: float in [0.042, 0.182]:
		s.run(o.x + 0.007, o.y + y + 0.02, s.rng.randf_range(0.03, 0.06), 0.012, Palette.RUST, 0.85)
		s.run(o.x + 0.011, o.y + y + 0.02, s.rng.randf_range(0.02, 0.04), 0.006, Palette.RUST_BRIGHT, 0.7)
		s.rect(o.x + 0.002, o.y + y, 0.009, 0.026, Palette.STEEL_DARK)
		s.lip(o.x + 0.002, o.y + y, 0.009, 0.026, Palette.ALUMINIUM, Palette.NEAR_BLACK, 0.7)
	# The slot; its lip was levered up on some, for a letter that got stuck
	var bent := [0.0, 0.003, 0.0, 0.0, -0.004, 0.0, 0.003, 0.0][i] as float
	for x in int(0.15 * s.ppm):
		var t := x / (0.15 * s.ppm)
		var y := o.y + 0.019 - bent * sin(t * PI) * 1.4
		s.rect(o.x + 0.035 + x / s.ppm, y + 0.008, 1.01 / s.ppm, 0.022 + bent * 0.6, Palette.NEAR_BLACK)
		s.rect(o.x + 0.035 + x / s.ppm, y, 1.01 / s.ppm, 0.006, Palette.ALUMINIUM_LIGHT if chip[int(o.y * s.ppm) * s.w + int(o.x * s.ppm) + x] < 0.62 else Palette.RUST, 0.85)
		s.rect(o.x + 0.035 + x / s.ppm, y + 0.006, 1.01 / s.ppm, 0.002, Palette.STEEL_DARK)
	s.rect(o.x + 0.035, o.y + 0.049, 0.15, 0.003, Palette.ALUMINIUM, 0.5)
	# Where names were stuck, one over another: clean paint with a brown rim of glue, scraps that would not come off
	var g := Rect2(o + STRIP.position, STRIP.size).grow(-0.006)
	s.rect(g.position.x, g.position.y, g.size.x, g.size.y, Palette.PAINT_GREEN_FADED, 0.3)
	for q in 90:
		var e := s.rng.randf() * 2.0
		var at := g.position + (Vector2(e, float(q % 2)) if e < 1.0 else Vector2(float(q % 2), e - 1.0)) * g.size
		s.disc(at.x, at.y, s.rng.randf_range(0.001, 0.0035), Palette.WALLPAPER, 0.55, 0.5)
	for q in s.rng.randi_range(2, 4):
		var at := g.position + Vector2(s.rng.randf(), s.rng.randf()) * g.size * 0.85
		for k in 5:
			s.rect(at.x + s.rng.randf_range(0.0, 0.012), at.y + k * 0.002, s.rng.randf_range(0.006, 0.026), 0.0021, Palette.PAPER)
	# The number of the flat, each by another hand
	s.write(str(i + 1), o.x + 0.03, o.y + 0.13, 0.03 + i % 3 * 0.003, 0.05, 0.0, 0.0052, Palette.TEXT_PAPER if i != 5 else Palette.EYE_VEIN, 0.95, 0.0012, 0.3, 0.08, 0.12)
	for k in 3:  # is there a letter?
		s.disc(o.x + 0.09 + k * 0.024, o.y + 0.158, 0.0066, Palette.STEEL_DARK)
		s.disc(o.x + 0.0905 + k * 0.024, o.y + 0.1588, 0.0054, Palette.NEAR_BLACK)
	# The lock, the paint gone round it from keys in the dark
	s.scratches(o.x + 0.165, o.y + 0.135, 0.035, 0.05, [5, 22, 9, 14, 3, 7, 26, 12][i], Palette.ALUMINIUM_LIGHT, 0.6, 0.022)
	s.disc(o.x + 0.19, o.y + 0.158, 0.011, Palette.NEAR_BLACK, 0.7)
	s.disc(o.x + 0.189, o.y + 0.157, 0.0095, Palette.GUARD_BRASS)
	s.disc(o.x + 0.189, o.y + 0.157, 0.0068, Palette.BRASS_DARK, 0.7, 0.3)
	s.rect(o.x + 0.1878, o.y + 0.151, 0.0026, 0.012, Palette.NEAR_BLACK)
	if i in [1, 6]:  # prised open once with a screwdriver
		s.line(o + Vector2(0.206, 0.14), o + Vector2(0.212, 0.178), 0.0035, Palette.NEAR_BLACK, 0.85, 0.001)
		s.scratches(o.x + 0.195, o.y + 0.14, 0.015, 0.04, 9, Palette.ALUMINIUM_LIGHT, 0.8, 0.02)
	var nail: String = ["", "ЮРА", "ТОЛЯ", "", "", "", "ДМБ", ""][i]
	if nail != "":
		s.write(nail, o.x + 0.034, o.y + 0.203, 0.019, 0.024, 0.009, 0.0009, Palette.ALUMINIUM_LIGHT, 0.85, 0.0014, 0.2, 0.08)

func _mail_hole() -> Sheet:  # the inside of a box: tin that never saw a brush, dust and paper crumbs at the bottom
	var s := Base._s(BOX.x, BOX.y, 256.0, 6742)
	s.base([Palette.STEEL_DARK, Palette.LEAD_GREY, Palette.STEEL_DARK, Palette.LEAD_GREY.lerp(Palette.RUST, 0.4)], 0.05)
	s.dirt(Palette.RUST, 0.8, 0.05, 11, 0.55, func(_x: float, y: float) -> float: return 0.45 + y * 0.5)
	s.wash(Palette.NEAR_BLACK, 0.75, func(x: float, y: float) -> float: return maxf(absf(x - 0.5) * 1.6 - 0.2, 0.75 - y * 1.6))
	for i in 5:
		s.run(s.rng.randf() * BOX.x, 0.0, s.rng.randf_range(0.05, 0.16), 0.008, Palette.RUST, 0.5)
	for i in 26:
		s.disc(s.rng.randf() * BOX.x, BOX.y - s.rng.randf() * 0.016, 0.0035, Palette.WALLPAPER, 0.7, 0.4)
	s.grain(0.08)
	return s

func _mail_door_in() -> Sheet:  # the back of the door that hangs open: stiffening rim, bolt of the lock, a tally of somebody's
	var s := Base._s(BOX.x, BOX.y, 320.0, 6743)
	s.base([Palette.LEAD_GREY, Palette.GUARD_OLD_CAP_TOP, Palette.LEAD_GREY], 0.09)
	s.lip(0.012, 0.012, 0.196, 0.226, Palette.NEAR_BLACK, Palette.ALUMINIUM, 0.7)
	s.rect(0.035, 0.028, 0.15, 0.02, Palette.NEAR_BLACK)
	s.disc(0.031, 0.157, 0.012, Palette.BRASS_DARK)
	s.rect(0.0, 0.153, 0.03, 0.008, Palette.ALUMINIUM)
	for i in 9:
		var x := 0.07 + i * 0.011
		s.line(Vector2(x, 0.09), Vector2(x + 0.002, 0.115), 0.0009, Palette.TEXT_PAPER, 0.7, 0.0012, 0.2, 0.1)
	s.line(Vector2(0.066, 0.112), Vector2(0.118, 0.094), 0.0009, Palette.TEXT_PAPER, 0.7, 0.001, 0.2, 0.1)
	s.dirt(Palette.RUST, 0.85, 0.05, 11, 0.58, func(_x: float, y: float) -> float: return 0.4 + y * 0.55)
	s.edge_wear(Palette.RUST, 0.85, 0.01, 51)
	s.grain(0.06)
	return s

func _mail_labels() -> Sheet:
	var s := Base._s(LABEL_SHEET.x, LABEL_SHEET.y, 512.0, 6744)
	s.clear_alpha()
	var papers := [Palette.TEXT_PAPER, Palette.TEXT_PAPER.lerp(Palette.PAPER, 0.55), Palette.WHITEWASH_LIGHT.lerp(Palette.TEXT_PAPER, 0.4)]
	for i in 3:
		_torn(s, LABELS["strip%d" % i], papers[i], i)
	for id: String in ["own", "start", "join"]:
		_plaster(s, LABELS[id])
	s.grain(0.03)
	return s

static func _put(s: Sheet, x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < s.w and y < s.h:
		s.p[y * s.w + x] = Color(c, 1.0)

static func _torn(s: Sheet, r: Rect2, col: Color, i: int) -> void:  # a strip of paper, torn along a ruler, stuck with office glue
	var a := r.position * s.ppm
	var b := r.end * s.ppm
	var n := s.noise(0.012, 20 + i, Vector2.ONE, 2)
	var big := s.noise(0.05, 30 + i)
	for y in range(int(a.y), int(b.y)):
		for x in range(int(a.x), int(b.x)):
			var k := n[y * s.w + x]
			var d := minf(minf(x - a.x, b.x - 1 - x) - k * 5.0, minf(y - a.y, b.y - 1 - y) - k * 2.6)
			if d < 0.0:
				continue
			var c := col.lerp(Palette.PAPER, clampf(0.7 - d / 12.0, 0.0, 0.7) * (0.5 + k))
			if big[y * s.w + x] > 0.6:  # glue that soaked through
				c = c.lerp(Palette.WALLPAPER_LIGHT, 0.3)
			_put(s, x, y, c.lerp(Palette.WALLPAPER_DARK, 0.5) if d < 1.2 else c)
	var o := r.position
	s.line(o + Vector2(r.size.x * (0.62 + 0.1 * i), 0.003), o + Vector2(r.size.x * (0.6 + 0.11 * i), r.size.y - 0.004), 0.0, Palette.WALLPAPER, 0.7, 0.0008, 0.0, 0.1)
	s.disc(o.x + r.size.x * [0.93, 0.05, 0.9][i], o.y + r.size.y * [0.8, 0.75, 0.2][i], 0.009, Palette.VARNISH, 0.35, 0.3)

static func _plaster(s: Sheet, r: Rect2) -> void:  # cloth plaster torn off by hand, dirty where fingers pressed it down
	var a := r.position * s.ppm
	var b := r.end * s.ppm
	for y in range(int(a.y), int(b.y)):
		var l := a.x + s.rng.randf_range(0.0, 4.0)
		var e := b.x - s.rng.randf_range(0.0, 4.0)
		for x in range(int(l), int(e)):
			var c := Palette.EYE_SCLERA if (x + y) % 2 == 0 else Palette.EYE_SCLERA.lerp(Palette.PAPER, 0.5)
			var d := minf(minf(x - l, e - x), minf(y - a.y, b.y - 1 - y))
			if d < 3.0 and s.rng.randf() < 0.7:
				c = c.lerp(Palette.VARNISH, 0.55)
			_put(s, x, y, c)
	for i in 4:
		s.disc(r.position.x + s.rng.randf_range(0.05, 0.95) * r.size.x, r.position.y + s.rng.randf_range(0.1, 0.9) * r.size.y, s.rng.randf_range(0.005, 0.011), Palette.WALLPAPER, 0.35, 0.3)
	s.line(r.position + Vector2(r.size.x * 0.8, 0.0), r.position + Vector2(r.size.x * 0.83, r.size.y - 0.002), 0.0, Palette.WALLPAPER, 0.8, 0.001, 0.0)

func _mail_slip() -> Sheet:  # the middle double page of an exercise book, folded, carried in a pocket
	var s := Base._s(SLIP.x, SLIP.y, 512.0, 6745)
	var col := Palette.WHITEWASH_LIGHT.lerp(Palette.TEXT_PAPER, 0.5).lerp(Palette.PAPER, 0.22)
	s.base([col, col.lerp(Palette.TEXT_PAPER, 0.5), col], 0.12)
	for y in s.h:
		for x in s.w:
			if fposmod(x / s.ppm, 0.0098) < 0.002 or fposmod(y / s.ppm + 0.003, 0.0098) < 0.002:
				s.mix(x, y, Palette.GUARD_OLD_CAP_TOP, 0.2)
	for x: float in [0.026, 0.437]:  # the red margins of both pages
		s.line(Vector2(x, 0.0), Vector2(x, SLIP.y), 0.0, Palette.EYE_VEIN, 0.4, 0.0, 0.0, 0.05)
	# Folds: the spine with its staple holes, one across
	s.line(Vector2(0.231, 0.0), Vector2(0.2325, SLIP.y), 0.0, Palette.WALLPAPER, 0.75, 0.0008, 0.0)
	s.line(Vector2(0.2335, 0.0), Vector2(0.235, SLIP.y), 0.0, Palette.COAX_CREAM, 0.7, 0.0008, 0.0)
	for y: float in [0.006, 0.028, 0.255, 0.277]:
		s.disc(0.2315, y, 0.0022, Palette.RUST, 0.8)
	s.line(Vector2(0.0, 0.151), Vector2(SLIP.x, 0.1485), 0.0, Palette.WALLPAPER, 0.7, 0.0008, 0.0)
	s.line(Vector2(0.0, 0.153), Vector2(SLIP.x, 0.1505), 0.0, Palette.COAX_CREAM, 0.7, 0.0008, 0.0)
	# The line to write on; above it other addresses were rubbed out, the paper is grey and thin there
	s.dirt(Palette.LEAD_GREY, 0.16, 0.035, 12, 0.52, func(x: float, y: float) -> float: return 0.95 - absf(y - 0.235) * 5.0 - absf(x - 0.4) * 0.5)
	s.line(Vector2(0.016, 0.0945), Vector2(0.443, 0.0965), 0.0011, Palette.PANEL_DARK, 0.85, 0.0007, 0.3, 0.06)
	s.line(Vector2(0.2, 0.0985), Vector2(0.438, 0.0975), 0.0007, Palette.PANEL_DARK, 0.6, 0.0007, 0.3, 0.2)
	for i in 160:  # a glass stood here
		var a := TAU * i / 160.0
		if sin(a * 2.0 + 1.9) > -0.6:
			s.disc(0.392 + cos(a) * 0.036, 0.222 + sin(a) * 0.035, 0.0013, Palette.VARNISH_LIGHT, 0.32, 0.6)
	for q: Array in [[0.012, 0.2, 0.012], [0.45, 0.12, 0.013], [0.1, 0.276, 0.011]]:
		s.disc(q[0], q[1], q[2], Palette.VARNISH, 0.25, 0.3)
	# Torn out in a hurry: ragged rim, yellow from the edges, one corner gone
	var n := s.noise(0.02, 31, Vector2.ONE, 3)
	for y in s.h:
		for x in s.w:
			var i := y * s.w + x
			var d := minf(minf(x, s.w - 1 - x), minf(y, s.h - 1 - y)) - (n[i] - 0.3) * 6.0
			var corner := (s.w - x) + (s.h - y) - 22 - n[i] * 10.0
			if minf(d, corner) < 0.0:
				s.p[i].a = 0.0
			elif minf(d, corner) < 1.6:
				s.mix(x, y, Palette.WALLPAPER_DARK, 0.5)
			elif d < 9.0:
				s.mix(x, y, Palette.PAPER, 0.5 - d * 0.05)
	s.grain(0.035)
	return s

func _mail_marks() -> Sheet:  # red pencil through a wrong address; a rubber stamp for a full house
	var s := Base._s(MARKS.x, MARKS.y, 512.0, 6746)
	s.p.fill(Color(Palette.EYE_VEIN, 0.0))
	var ink := func(a: Vector2, b: Vector2, r: float, dry: float) -> void:
		var steps := int(a.distance_to(b) * s.ppm * 2.0)
		var off := 0.0
		for i in steps:
			off = clampf(off + s.rng.randf_range(-0.0005, 0.0005), -0.0022, 0.0022)
			var q := a.lerp(b, float(i) / steps) + Vector2(0.0, off)
			for y in range(int((q.y - r) * s.ppm), int((q.y + r) * s.ppm) + 1):
				if s.rng.randf() > dry:
					_put(s, int(q.x * s.ppm), y, Palette.EYE_VEIN)
	ink.call(Vector2(0.006, 0.027), Vector2(0.43, 0.012), 0.0014, 0.12)
	ink.call(Vector2(0.43, 0.012), Vector2(0.05, 0.03), 0.0011, 0.3)
	var f := STAMP.grow(-0.006)
	ink.call(f.position, Vector2(f.end.x, f.position.y), 0.0014, 0.2)
	ink.call(Vector2(f.position.x, f.end.y), f.end, 0.0014, 0.2)
	for x: float in [f.position.x, f.end.x - 0.004]:
		for y in range(int(f.position.y * s.ppm), int(f.end.y * s.ppm)):
			for w in 2:
				if s.rng.randf() > 0.2:
					_put(s, int(x * s.ppm) + w, y, Palette.EYE_VEIN)
	# Letters of the stamp: written on a sheet of their own, then only the ink is taken over
	var t := Base._s(MARKS.x, MARKS.y, 512.0, 6747)
	t.p.fill(Palette.TEXT_PAPER)
	t.write("МЕСТ НЕТ", 0.022, 0.0575, 0.0165, 0.034, 0.0115, 0.0026, Palette.EYE_VEIN, 1.0)
	for i in t.p.size():
		if t.p[i].is_equal_approx(Palette.EYE_VEIN):
			s.p[i] = Palette.EYE_VEIN
	var n := s.noise(0.012, 9)  # the pad was dry in places
	for y in range(int(STAMP.position.y * s.ppm), s.h):
		for x in s.w:
			if n[y * s.w + x] > 0.78:
				s.p[y * s.w + x].a = 0.0
	return s

func _mail_junk() -> Sheet:  # four leaflets nobody wanted, side by side: walked on
	var s := Base._s(0.6, 0.2, 256.0, 6748)
	var cols := [Palette.PAPER, Palette.WHITEWASH_LIGHT, Palette.WALLPAPER_LIGHT, Palette.TEXT_PAPER]
	for i in 4:
		s.rect(i * 0.15, 0.0, 0.15, 0.2, cols[i])
		var ink: Color = [Palette.EYE_VEIN, Palette.PANEL_DARK, Palette.GUARD_ARMBAND, Palette.PANEL_DARK][i]
		s.write(["ЛОМ", "ОКНА", "РЕМОНТ", "ПРОДАЮ"][i], i * 0.15 + 0.013, 0.016, 0.015, 0.032, 0.0065, 0.0024, ink, 0.95, 0.0006, 0.2)
		for j in 9:
			s.line(Vector2(i * 0.15 + 0.014, 0.068 + j * 0.0125), Vector2(i * 0.15 + s.rng.randf_range(0.09, 0.136), 0.068 + j * 0.0125), 0.001, Palette.PANEL_DARK, 0.6, 0.0005, 0.3, 0.35)
		s.line(Vector2(i * 0.15, 0.1 + 0.01 * i), Vector2(i * 0.15 + 0.15, 0.11), 0.0, Palette.WALLPAPER_DARK, 0.8, 0.001)
	s.dirt(Palette.FLOOR_DARK, 0.7, 0.05, 11, 0.55, func(_x: float, _y: float) -> float: return 0.6)
	s.dirt(Palette.DIRT, 0.6, 0.02, 12, 0.62, func(_x: float, _y: float) -> float: return 0.7)
	s.grain(0.06)
	return s
