# Painter of the electronics bench (#1050): the plywood top, the brown board, the panel meter, the five tins and everything else on it.
# Same brush as the title stairwell (class Sheet); each picture is snapped to at most 24 palette colours at the end. Baked by
# tools/bake_bench.gd to materials/bench/. Rects are pixels on the sheet; dismantle_model.gd lays shapes on them.
extends RefCounted

const Sheet := preload("res://scripts/title_stairwell_art.gd").Sheet
const Pen := preload("res://scripts/scrapyard_scale_art.gd")
const Strip := preload("res://scripts/strip_bench_art.gd")

const DIR := "res://materials/bench/"
const NAMES := ["top", "board", "dial", "tins", "things"]
const SIZE := {"top": Vector2i(512, 308), "board": Vector2i(512, 512), "dial": Vector2i(248, 340), "tins": Vector2i(512, 512), "things": Vector2i(512, 512)}

# board.png: the face is 1 pixel to a millimetre, so a place on it is a place in dismantle_minigame.gd.
const FACE := Rect2i(0, 0, 440, 290)
const EDGE := Rect2i(442, 0, 70, 12)
const SCREW := Rect2i(442, 14, 32, 32)
const SCREW_SIDE := Rect2i(442, 48, 66, 12)
const HOLE := Rect2i(478, 14, 32, 32)
const STRIPPED := Rect2i(442, 62, 32, 32)
const LEG := Rect2i(478, 62, 32, 32)
const PAD := Rect2i(442, 96, 68, 24)
const CAN_TOP := Rect2i(442, 122, 34, 34)
const CERAMIC_TOP := Rect2i(478, 122, 34, 34)
const CHIP_A := Rect2i(0, 292, 110, 70)
const CHIP_B := Rect2i(112, 292, 110, 70)
const CHIP_DEAD := Rect2i(224, 292, 110, 70)
const CHIP_SIDE := Rect2i(336, 292, 110, 14)
const CAN := Rect2i(0, 364, 100, 60)
const CAN_B := Rect2i(102, 364, 100, 60)
const RESISTOR := [Rect2i(204, 364, 70, 22), Rect2i(204, 388, 70, 22), Rect2i(204, 412, 70, 22)]
const BLOCK := Rect2i(276, 364, 90, 26)
const COIL := Rect2i(276, 392, 60, 32)
const FILM := Rect2i(368, 364, 50, 40)

# dial.png: 2 pixels to a millimetre. The coloured arc is painted when the bench opens: its width follows the bench level.
const METER := Rect2i(0, 0, 248, 168)
const GLASS := Rect2i(0, 170, 248, 168)

# tins.png
const WALLS := [Rect2i(0, 0, 300, 28), Rect2i(0, 30, 300, 32), Rect2i(0, 64, 300, 22), Rect2i(0, 88, 300, 34), Rect2i(0, 124, 300, 36)]
const FLOORS := [Rect2i(0, 162, 108, 90), Rect2i(110, 162, 108, 90), Rect2i(220, 162, 96, 96), Rect2i(318, 162, 108, 90), Rect2i(0, 260, 96, 96)]
const TAPES := [Rect2i(98, 260, 138, 50), Rect2i(238, 260, 138, 50), Rect2i(98, 312, 138, 50), Rect2i(238, 312, 138, 50), Rect2i(98, 364, 138, 50)]
const FISH_LID := Rect2i(302, 0, 120, 100)
const WORDS := [["ZŁOTO", "PINY"], ["PALLAD", "KONDENS."], ["SREBRO", "STYKI"], ["ALUM.", "RADIATORY"], ["ŚMIECI", "PLASTIK"]]

# things.png
const TIN := Rect2i(0, 0, 128, 96)
const BAKELITE := Rect2i(130, 0, 96, 64)
const VENEER := Rect2i(228, 0, 140, 96)
const STEEL := Rect2i(370, 0, 142, 96)
const ENAMEL := Rect2i(0, 98, 128, 80)
const ARMY := Rect2i(130, 98, 96, 80)
const WINDING := Rect2i(228, 98, 96, 64)
const CONE := Rect2i(326, 98, 64, 64)
const TUBE := Rect2i(392, 98, 120, 64)
const BRASS := Rect2i(0, 180, 96, 48)
const WOODEN := Rect2i(98, 180, 120, 40)
const DRIVER := Rect2i(220, 180, 120, 40)
const CORD := Rect2i(342, 164, 170, 14)
const BARREL := Rect2i(342, 180, 112, 30)
const PLASTIC := Rect2i(456, 180, 56, 48)
const RAG := Rect2i(0, 230, 180, 140)
const TV := Rect2i(182, 230, 130, 90)
const RADIO := Rect2i(314, 230, 140, 66)
const DISC := Rect2i(182, 322, 48, 48)
const CONTACT := Rect2i(232, 322, 48, 40)
const SINK := Rect2i(282, 322, 64, 40)
const DOME := Rect2i(348, 300, 64, 64)
const LID := Rect2i(414, 300, 64, 64)
const SOLDER := Rect2i(480, 230, 32, 134)
const BIT := Rect2i(0, 372, 64, 32)
const LENS := Rect2i(66, 372, 96, 96)  # with alpha: the loupe's glass is only its scratches and one smear

const SMOKE := Rect2i(164, 372, 48, 48)

const INKS := {
	"top": [Palette.NEAR_BLACK, Palette.FOG_CELLAR, Palette.SOOT, Palette.MUD, Palette.WOOD_DARK, Palette.FLOORBOARDS, Palette.WOOD, Palette.VARNISH, Palette.VARNISH_LIGHT,
		Palette.DIRT, Palette.WALLPAPER_DARK, Palette.STRAW, Palette.WALLPAPER, Palette.RUST, Palette.LEAD_GREY, Palette.CONCRETE, Palette.CONCRETE_DARK, Palette.CINDER, Palette.GUARD_ARMBAND],
	"board": [Palette.NEAR_BLACK, Palette.CABLE_BLACK, Palette.SOOT, Palette.FELT_GREY, Palette.MUD, Palette.RUST, Palette.VARNISH, Palette.VARNISH_LIGHT, Palette.WALLPAPER_DARK,
		Palette.STRAW, Palette.WALLPAPER, Palette.PAPER, Palette.RUST_BRIGHT, Palette.LEAD_GREY, Palette.CONCRETE_DARK, Palette.CONCRETE, Palette.ALUMINIUM, Palette.WHITEWASH_DARK,
		Palette.SILICATE_LIGHT, Palette.GUARD_OLD_CAP_TOP, Palette.GUARD_RIBBON, Palette.WOOD_DARK, Palette.BRICK_DARK, Palette.GUARD_BRASS],
	"dial": [Palette.NEAR_BLACK, Palette.SOOT, Palette.WOOD_DARK, Palette.VARNISH, Palette.WALLPAPER_DARK, Palette.WALLPAPER, Palette.WALLPAPER_LIGHT, Palette.PAPER,
		Palette.WHITEWASH_LIGHT, Palette.WHITEWASH_DARK, Palette.CONCRETE, Palette.BLUEPRINT],
	"tins": [Palette.NEAR_BLACK, Palette.SOOT, Palette.MUD, Palette.RUST, Palette.RUST_BRIGHT, Palette.LEAD_GREY, Palette.CONCRETE_DARK, Palette.CONCRETE, Palette.ALUMINIUM,
		Palette.GUARD_OLD_CAP_CROWN, Palette.BLUEPRINT, Palette.OXIDE_RED, Palette.BRICK_DARK, Palette.GUARD_BRASS, Palette.WALLPAPER_DARK, Palette.WALLPAPER, Palette.WALLPAPER_LIGHT, Palette.PAPER,
		Palette.PAINT_GREEN_FADED, Palette.OIL_GREEN_DARK, Palette.WHITEWASH_DARK, Palette.GUARD_ARMBAND, Palette.WOOD_DARK, Palette.TEXT_PAPER],
	"things": [Palette.NEAR_BLACK, Palette.CABLE_BLACK, Palette.SOOT, Palette.MUD, Palette.WOOD_DARK, Palette.WOOD, Palette.VARNISH, Palette.VARNISH_LIGHT, Palette.RUST, Palette.RUST_BRIGHT,
		Palette.LEAD_GREY, Palette.CONCRETE_DARK, Palette.CONCRETE, Palette.ALUMINIUM, Palette.PAPER, Palette.WALLPAPER, Palette.WALLPAPER_DARK, Palette.GUARD_GREEN, Palette.PAINT_GREEN_FADED,
		Palette.COPPER_DARK, Palette.GUARD_BRASS, Palette.GUARD_RIBBON, Palette.GLASS_DIRTY, Palette.WHITEWASH_DARK],
}

static func paint(n: String) -> Image:
	var me: RefCounted = (load("res://scripts/bench_art.gd") as GDScript).new()
	var size: Vector2i = SIZE[n]
	var out := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	out.fill(Palette.SOOT)
	for q: Array in me.call("_" + n):
		var img: Image = (q[1] as Sheet).image()
		out.blit_rect(img, Rect2i(Vector2i.ZERO, (q[0] as Rect2i).size), (q[0] as Rect2i).position)
	return few_colours(out, INKS[n])

# Snaps every pixel to the nearest of a few palette colours; alpha is on or off.
static func few_colours(img: Image, inks: Array) -> Image:
	var seen := {}
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			var solid := c.a > 0.5
			c.a = 1.0
			if not seen.has(c):
				var best := INF
				for p: Color in inks:
					var d := (c.r - p.r) * (c.r - p.r) * 0.8 + (c.g - p.g) * (c.g - p.g) * 1.2 + (c.b - p.b) * (c.b - p.b)
					if d < best:
						best = d
						seen[c] = p
			img.set_pixel(x, y, Color(seen[c], 1.0 if solid else 0.0))
	return img

static func _s(r: Rect2i, ppm: float, rnd_seed: int) -> Sheet:
	return Sheet.new((r.size.x + 0.01) / ppm, (r.size.y + 0.01) / ppm, ppm, rnd_seed)

static func _w(s: Sheet) -> float:
	return s.w / s.ppm

static func _h(s: Sheet) -> float:
	return s.h / s.ppm

# Bare or painted sheet metal: tones, then rust from the edges in, chips down to `under`, scratches.
static func metal(s: Sheet, tones: Array, rust: float, under := Palette.RUST, chips := 0.0) -> void:
	Strip._tone(s, tones, 0.03, Vector2(1.6, 1.0))
	if chips > 0.0:
		s.peel([under, Palette.LEAD_GREY], 1.0 - chips * 0.8, 0.017, 41, 0.0, _h(s), func(u: float, v: float) -> float: return 0.3 * maxf(absf(u - 0.5), absf(v - 0.5)))
	Strip._soil(s, Palette.RUST, 0.85, 0.012, 42, 0.5 - rust * 0.4, func(u: float, v: float) -> float: return 0.25 + 0.6 * maxf(absf(u - 0.5), v * 0.7), Vector2(1.4, 1.0))
	Strip._soil(s, Palette.RUST_BRIGHT, 0.7, 0.006, 43, 0.6 - rust * 0.4, func(_u: float, v: float) -> float: return 0.3 + 0.3 * v, Vector2.ONE)
	Strip._soil(s, Palette.SOOT, 0.6, 0.02, 44, 0.34, func(_u: float, v: float) -> float: return 0.25 + 0.4 * v)
	s.scratches(0.0, 0.0, _w(s), _h(s), int(s.w * s.h / 220.0), Palette.CONCRETE, 0.45, 0.012)
	s.edge_wear(Palette.RUST, 0.7, 0.004, 45)
	s.grain(0.07)

static func _word(s: Sheet, text: String, x: float, y: float, cw: float, ch: float, c: Color, rm := 0.0004, al := 0.95) -> void:
	for ch1: String in text:
		if ch1 == "Ł":
			Pen.letters(s, "L", x, y, cw, ch, 0.0, rm, c, al, 0.0003, 0.2)
			s.line(Vector2(x - cw * 0.2, y + ch * 0.62), Vector2(x + cw * 0.6, y + ch * 0.3), rm, c, al, 0.0002, 0.1)
		else:
			Pen.letters(s, ch1, x, y + s.rng.randf_range(-0.04, 0.04) * ch, cw * s.rng.randf_range(0.9, 1.05), ch, 0.0, rm, c, al, 0.0003, 0.2)
		x += cw * 1.36

# ---- the top ----

func _top() -> Array:  # 1.3 x 0.78 m of plywood off a crate; picture bottom = the edge at you
	var ppm := 394.0
	var s := Sheet.new(1.3, 0.782, ppm, 10501)
	Strip._wood(s, [Palette.WOOD_DARK, Palette.WOOD, Palette.WALLPAPER_DARK, Palette.VARNISH, Palette.WOOD], 10)
	for k in 26:  # the wild grain of peeled ply: long lens-shaped rings
		var o := Vector2(s.rng.randf() * 1.3, s.rng.randf() * 0.78)
		var long := s.rng.randf_range(0.04, 0.16)
		for j in 3:
			for q in 60:
				var a := TAU * q / 60.0
				var at := o + Vector2(cos(a) * long * (1.0 - j * 0.27), sin(a) * long * 0.16 * (1.0 - j * 0.27))
				if s.rng.randf() < 0.75:
					s.mix(int(at.x * ppm), int(at.y * ppm), Palette.FLOORBOARDS, 0.55)
	# Two sheets that do not quite meet, screwed down, one screw gone; the top veneer broke away along the front and at one corner
	s.line(Vector2(0.905, 0.0), Vector2(0.898, 0.79), 0.0022, Palette.NEAR_BLACK, 0.95, 0.0008, 0.5)
	s.line(Vector2(0.909, 0.0), Vector2(0.902, 0.79), 0.0, Palette.STRAW, 0.6, 0.001, 0.0, 0.5)
	for q: Vector2 in [Vector2(0.88, 0.05), Vector2(0.885, 0.38), Vector2(0.93, 0.21), Vector2(0.925, 0.6), Vector2(0.04, 0.05), Vector2(1.25, 0.4)]:
		s.bolt(q.x, q.y, 0.0045, 0.012)
	s.disc(0.885, 0.7, 0.005, Palette.NEAR_BLACK)
	s.peel([Palette.STRAW, Palette.WALLPAPER_DARK], 0.9, 0.05, 6, 0.0, 0.79, func(u: float, v: float) -> float: return clampf((v - 0.86) * 4.0, 0.0, 0.5) + clampf(0.4 - Vector2(u * 1.6, v).distance_to(Vector2(1.6, 0.0)) * 1.4, 0.0, 0.5))
	# Soot, flux and hands where the work is; black at the back
	Strip._soil(s, Palette.SOOT, 0.75, 0.10, 20, 0.2, func(u: float, v: float) -> float: return 0.75 - absf(u - 0.42) * 0.9 - absf(v - 0.55) * 0.7)
	Strip._soil(s, Palette.FOG_CELLAR, 0.8, 0.14, 21, 0.22, func(u: float, v: float) -> float: return 0.38 + 0.4 * (1.0 - v) + 0.2 * absf(u - 0.5))
	Strip._soil(s, Palette.MUD, 0.7, 0.03, 22, 0.32, func(_u: float, _v: float) -> float: return 0.55)
	# Rings of hot tins and mugs, some doubled, none whole
	for r: Array in [[0.23, 0.60, 0.044, 0.9], [0.252, 0.612, 0.042, 0.6], [1.06, 0.57, 0.05, 0.95], [0.78, 0.66, 0.036, 0.7], [0.45, 0.17, 0.046, 0.7], [1.17, 0.2, 0.04, 0.8]]:
		var gap := s.rng.randf() * TAU
		for k in 220:
			var a := TAU * k / 220.0
			if absf(angle_difference(a, gap)) < 0.5 or s.rng.randf() < 0.2:
				continue
			var q := Vector2(r[0], r[1]) + Vector2.from_angle(a) * (float(r[2]) + s.rng.randf_range(-0.0015, 0.0015))
			s.disc(q.x, q.y, 0.0022, Palette.NEAR_BLACK, 0.45 * float(r[3]), 0.5)
	# The iron was put down here: char along a line, brown round it
	for b: Array in [[0.97, 0.44, 0.07, 0.5], [0.99, 0.425, 0.05, 0.9], [0.16, 0.36, 0.08, -0.4], [0.62, 0.69, 0.06, 0.15], [0.35, 0.73, 0.05, -0.9]]:
		var a := Vector2(b[0], b[1])
		var e: Vector2 = a + Vector2.from_angle(b[3]) * float(b[2])
		s.line(a, e, 0.010, Palette.RUST, 0.06, 0.001, 0.7)
		s.line(a, e, 0.006, Palette.SOOT, 0.2, 0.001, 0.7)
		s.line(a.lerp(e, 0.1), e, 0.0026, Palette.NEAR_BLACK, 0.7, 0.0012, 0.5, 0.2)
	# Solder that dropped and set: grey beads with a light side and a burnt rim
	for k in 60:
		var q := Vector2(clampf(0.62 + s.rng.randfn(0.0, 0.28), 0.02, 1.27), clampf(0.44 + s.rng.randfn(0.0, 0.17), 0.05, 0.76))
		var r := s.rng.randf_range(0.0014, 0.0042)
		s.disc(q.x, q.y, r * 1.5, Palette.FOG_CELLAR, 0.6, 0.4)
		s.disc(q.x, q.y, r, Palette.LEAD_GREY, 1.0, 0.2)
		s.disc(q.x - r * 0.3, q.y - r * 0.3, r * 0.5, Palette.CONCRETE, 1.0)
	# Knife cuts, scratches, a blue-pencil sum somebody did on the wood
	s.scratches(0.1, 0.2, 1.1, 0.55, 150, Palette.STRAW, 0.45, 0.07)
	s.scratches(0.1, 0.2, 1.1, 0.55, 130, Palette.NEAR_BLACK, 0.7, 0.05)
	_word(s, "47+12=59", 0.055, 0.21, 0.013, 0.021, Palette.GUARD_ARMBAND, 0.001, 0.8)
	s.line(Vector2(0.055, 0.243), Vector2(0.19, 0.238), 0.001, Palette.GUARD_ARMBAND, 0.7, 0.001)
	s.grain(0.07)
	return [[Rect2i(Vector2i.ZERO, SIZE["top"]), s]]

# ---- the board ----

const CHIP_SLOTS := [Rect2(60, 50, 90, 56), Rect2(190, 46, 70, 70), Rect2(300, 60, 100, 50), Rect2(70, 170, 100, 60), Rect2(200, 175, 60, 60), Rect2(290, 170, 110, 70)]
const SCREW_SLOTS := [Vector2(20, 20), Vector2(220, 16), Vector2(420, 20), Vector2(20, 270), Vector2(220, 274), Vector2(420, 270), Vector2(20, 145), Vector2(420, 145)]

func _board() -> Array:
	return [[FACE, _face()], [EDGE, _edge()], [SCREW, _screw(false)], [STRIPPED, _screw(true)], [HOLE, _hole()], [SCREW_SIDE, _plain([Palette.LEAD_GREY, Palette.CONCRETE_DARK, Palette.CONCRETE], 0.5, SCREW_SIDE, 6)],
		[LEG, _plain([Palette.CONCRETE_DARK, Palette.CONCRETE, Palette.ALUMINIUM], 0.15, LEG, 7)], [PAD, _plain([Palette.LEAD_GREY, Palette.CONCRETE_DARK, Palette.CONCRETE, Palette.GUARD_BRASS], 0.2, PAD, 8)],
		[CAN_TOP, _can_top()], [CERAMIC_TOP, _plain([Palette.SILICATE_LIGHT, Palette.WHITEWASH_DARK, Palette.WALLPAPER], 0.1, CERAMIC_TOP, 9)], [CHIP_A, _chip("К174РЕ", 11, false)], [CHIP_B, _chip("ТБА 120", 12, false)],
		[CHIP_DEAD, _chip("К174", 13, true)], [CHIP_SIDE, _chip_side()], [CAN, _can([Palette.LEAD_GREY, Palette.GUARD_OLD_CAP_TOP, Palette.CONCRETE_DARK], 14)], [CAN_B, _can([Palette.CONCRETE_DARK, Palette.CONCRETE, Palette.ALUMINIUM], 15)],
		[RESISTOR[0], _resistor([Palette.GUARD_RIBBON, Palette.NEAR_BLACK, Palette.WALLPAPER], 16)], [RESISTOR[1], _resistor([Palette.VARNISH, Palette.RUST, Palette.GUARD_BRASS], 17)],
		[RESISTOR[2], _resistor([Palette.NEAR_BLACK, Palette.GUARD_OLD_CAP_TOP, Palette.CONCRETE], 18)], [BLOCK, _block()], [COIL, _coil()], [FILM, _film()]]

static func _plain(tones: Array, rust: float, r: Rect2i, off: int) -> Sheet:
	var s := _s(r, 1000.0, 10520 + off)
	metal(s, tones, rust)
	return s

func _face() -> Sheet:
	var s := _s(FACE, 1000.0, 10510)
	var mm := 0.001
	# Getinax: paper soaked in resin, yellow-brown, the fibre showing, darker where it was warm for twenty years
	Strip._tone(s, [Palette.WALLPAPER_DARK, Palette.WALLPAPER_DARK, Palette.STRAW, Palette.WALLPAPER_DARK], 0.09, Vector2(1.5, 1.0))
	s.scratches(0, 0, 0.44, 0.29, 900, Palette.STRAW, 0.35, 0.012)
	Strip._soil(s, Palette.VARNISH, 0.7, 0.05, 2, 0.2, func(u: float, v: float) -> float: return 0.35 + 0.5 * maxf(absf(u - 0.5), absf(v - 0.5)))
	# Tracks: poured fat curves of the old hand-drawn boards, tinned here, bare and brown there
	var n := s.noise(0.03, 3)
	var track := func(pts: Array, half: float) -> void:
		for i in pts.size() - 1:
			var a: Vector2 = pts[i] * mm
			var b: Vector2 = pts[i + 1] * mm
			s.line(a + Vector2(0.0008, 0.0012), b + Vector2(0.0008, 0.0012), (half + 0.7) * mm, Palette.MUD, 0.5, 0.0, 0.1)
		for i in pts.size() - 1:
			var a: Vector2 = pts[i] * mm
			var b: Vector2 = pts[i + 1] * mm
			var steps := int(a.distance_to(b) * 1500.0) + 1
			for k in steps + 1:
				var q := a.lerp(b, float(k) / steps)
				var v := n[clampi(int(q.y * s.ppm), 0, s.h - 1) * s.w + clampi(int(q.x * s.ppm), 0, s.w - 1)]
				var c := Palette.RUST if v > 0.55 else (Palette.WOOD_DARK if v > 0.44 else (Palette.CONCRETE_DARK if v > 0.34 else Palette.RUST_BRIGHT))
				s.disc(q.x, q.y, half * mm, c, 1.0, 0.12)
				if s.rng.randf() < 0.35:
					s.disc(q.x - half * 0.3 * mm, q.y - half * 0.4 * mm, 0.0006, Palette.VARNISH_LIGHT if v > 0.44 else Palette.CONCRETE, 0.7)
	for i in CHIP_SLOTS.size():
		var r: Rect2 = CHIP_SLOTS[i]
		for k in 6:
			var x := r.position.x + 9.0 + k * (r.size.x - 18.0) / 5.0
			var up := i >= 3
			# towards the middle of the board, stepping aside on the way
			var y0 := r.position.y - 1.0 if up else r.end.y + 1.0
			var y1 := y0 + (-9.0 - k * 3.2 if up else 7.0 + k * 3.2)
			var x1 := x + (float((k * 37 + i * 53) % 61) - 30.0)
			track.call([Vector2(x, y0), Vector2(x, y1), Vector2(x1, y1 + (-4.0 if up else 4.0))], 1.3)
			var y2 := r.end.y + 1.0 if up else r.position.y - 1.0
			if k % 2 == i % 2:
				track.call([Vector2(x, y2), Vector2(x, y2 + (8.0 + k * 2.0 if up else -8.0 - k * 2.0)), Vector2(x + 14.0 - k * 6.0, y2 + (15.0 + k * 2.0 if up else -15.0 - k * 2.0))], 1.5)
	track.call([Vector2(8, 36), Vector2(8, 120), Vector2(34, 134), Vector2(130, 134), Vector2(150, 142), Vector2(262, 142), Vector2(280, 130), Vector2(405, 130), Vector2(432, 116), Vector2(432, 40)], 3.0)
	track.call([Vector2(8, 170), Vector2(8, 252), Vector2(40, 256), Vector2(180, 256), Vector2(196, 246), Vector2(270, 246), Vector2(284, 254), Vector2(392, 254), Vector2(432, 240), Vector2(432, 172)], 3.4)
	track.call([Vector2(40, 8), Vector2(196, 8), Vector2(206, 34), Vector2(276, 34), Vector2(284, 8), Vector2(396, 8)], 2.4)
	track.call([Vector2(166, 24), Vector2(166, 128), Vector2(176, 150), Vector2(182, 236)], 2.0)
	track.call([Vector2(280, 44), Vector2(280, 112), Vector2(272, 160), Vector2(276, 232)], 2.0)
	# Pads in every place a chip can sit: where none does today, somebody was here before you
	for r: Rect2 in CHIP_SLOTS:
		s.rect((r.position.x + 5) * mm, (r.position.y + 7) * mm, (r.size.x - 10) * mm, (r.size.y - 14) * mm, Palette.VARNISH, 0.35)
		s.lip((r.position.x + 3) * mm, (r.position.y + 6) * mm, (r.size.x - 6) * mm, (r.size.y - 12) * mm, Palette.PAPER, Palette.PAPER, 0.35)
		for k in 6:
			for y: float in [r.position.y + 1.0, r.end.y - 1.0]:
				var x := (r.position.x + 9.0 + k * (r.size.x - 18.0) / 5.0) * mm
				s.disc(x, y * mm, 0.0042, Palette.MUD, 0.6)
				s.disc(x, y * mm, 0.0036, [Palette.CONCRETE_DARK, Palette.CONCRETE, Palette.LEAD_GREY][s.rng.randi() % 3], 1.0, 0.25)
				s.disc(x - 0.001, y * mm - 0.001, 0.0011, Palette.ALUMINIUM, 0.8)
				s.disc(x, y * mm, 0.0011, Palette.NEAR_BLACK)
	for k in 90:  # solder points along the tracks
		var q := Vector2(s.rng.randf_range(0.03, 0.41), [0.134, 0.142, 0.13, 0.256, 0.246, 0.035, 0.12, 0.155][s.rng.randi() % 8] + s.rng.randf_range(-0.004, 0.004))
		s.disc(q.x, q.y, 0.0026, [Palette.CONCRETE_DARK, Palette.CONCRETE][k % 2], 1.0, 0.3)
		s.disc(q.x, q.y, 0.0009, Palette.SOOT)
	# White print worn off by thumbs
	for t: Array in [["C14", 158, 40], ["R7", 268, 122], ["VT3", 38, 158], ["C2", 402, 38], ["R21", 246, 262], ["T1", 352, 146], ["R9", 104, 118], ["C8", 186, 160]]:
		_word(s, t[0], t[1] * mm, t[2] * mm, 0.0042, 0.0062, Palette.PAPER, 0.0, 0.6)
	# A burnt patch: brown halo, black core where the resin bubbled and let go
	for b: Array in [[338.0, 146.0, 34.0, 15.0], [120.0, 262.0, 15.0, 9.0], [262.0, 60.0, 9.0, 13.0]]:
		var o := Vector2(b[0], b[1])
		var fine := s.noise(0.008, 9)
		for y in range(maxi(0, int(o.y - b[3] * 1.6)), mini(s.h, int(o.y + b[3] * 1.6))):
			for x in range(int(o.x - b[2] * 1.6), int(o.x + b[2] * 1.6)):
				var d := Vector2((x - o.x) / b[2], (y - o.y) / b[3]).length() + (fine[y * s.w + x] - 0.5) * 1.1
				if d < 0.55:
					s.mix(x, y, Palette.NEAR_BLACK if fine[y * s.w + x] > 0.42 else Palette.CABLE_BLACK, 0.95)
				elif d < 0.9:
					s.mix(x, y, Palette.SOOT, 0.75)
				elif d < 1.35:
					s.mix(x, y, Palette.RUST, 0.5 if (x + y) % 2 else 0.75)
	# Flux: amber puddles with a dark rim round the joints that were gone over again
	for k in 15:
		var r: Rect2 = CHIP_SLOTS[s.rng.randi() % 6]
		var o := Vector2(r.position.x + s.rng.randf() * r.size.x, r.position.y if s.rng.randf() < 0.5 else r.end.y) * mm
		var q := s.rng.randf_range(0.004, 0.011)
		s.disc(o.x, o.y, q, Palette.RUST, 0.55, 0.12)
		s.disc(o.x, o.y, q * 0.84, Palette.VARNISH, 0.6, 0.2)
		s.disc(o.x - q * 0.3, o.y - q * 0.3, q * 0.25, Palette.STRAW, 0.8)
	# Dust: grey, thick round the screws and in the corners, wiped where fingers went
	Strip._soil(s, Palette.WHITEWASH_DARK, 0.55, 0.02, 30, 0.36, func(u: float, v: float) -> float: return 0.18 + 0.75 * maxf(absf(u - 0.5), absf(v - 0.5)), Vector2(1.6, 1.0))
	Strip._soil(s, Palette.MUD, 0.65, 0.05, 31, 0.36, func(u: float, v: float) -> float: return 0.40 + 0.25 * absf(u - 0.5) + 0.1 * v)
	for q: Vector2 in SCREW_SLOTS:
		s.disc(q.x * mm, q.y * mm, 0.013, Palette.RUST, 0.45, 0.35)
		s.disc(q.x * mm, q.y * mm, 0.0112, Palette.MUD, 0.8, 0.2)
		s.disc(q.x * mm, q.y * mm, 0.0035, Palette.NEAR_BLACK)
	s.crack(0.44, 0.205, 0.05, 2.7, Palette.NEAR_BLACK, 0.95)
	s.crack(0.0, 0.10, 0.04, 0.2, Palette.NEAR_BLACK, 0.95)
	s.edge_wear(Palette.STRAW, 0.8, 0.003, 33)
	s.edge_wear(Palette.MUD, 0.7, 0.006, 34)
	s.grain(0.06)
	return s

func _edge() -> Sheet:
	var s := _s(EDGE, 1000.0, 10530)
	Strip._wood(s, [Palette.RUST, Palette.VARNISH, Palette.WALLPAPER_DARK, Palette.STRAW], 3)
	return s

func _screw(gone: bool) -> Sheet:  # the head from above; the slot chewed by the wrong driver, or no slot left at all
	var s := Sheet.new(0.02001, 0.02001, 1600.0, 10531 + int(gone))
	Strip._tone(s, [Palette.LEAD_GREY, Palette.CONCRETE_DARK, Palette.CONCRETE], 0.004)
	Strip._soil(s, Palette.RUST, 0.9, 0.004, 2, 0.25 if gone else 0.36, func(u: float, v: float) -> float: return 0.2 + 0.9 * Vector2(u - 0.5, v - 0.5).length())
	var r := 0.01
	if gone:
		s.disc(r, r, 0.0055, Palette.RUST_BRIGHT, 0.9, 0.4)
		s.disc(r, r, 0.004, Palette.CONCRETE, 0.9, 0.5)
		for k in 9:
			s.line(Vector2(r, r), Vector2(r, r) + Vector2.from_angle(k * 0.7) * 0.006, 0.0, Palette.NEAR_BLACK, 0.8, 0.0004, 0.0, 0.3)
	else:
		s.line(Vector2(0.002, r), Vector2(0.018, r + 0.0003), 0.0015, Palette.NEAR_BLACK, 1.0, 0.0002, 0.15)
		for q: Vector2 in [Vector2(0.004, 0.0088), Vector2(0.0155, 0.0114), Vector2(0.0143, 0.0085)]:  # bites out of its lips
			s.disc(q.x, q.y, 0.0014, Palette.NEAR_BLACK, 0.95, 0.3)
			s.disc(q.x + 0.0012, q.y - 0.001, 0.0008, Palette.ALUMINIUM)
	s.grain(0.08)
	return s

func _hole() -> Sheet:
	var s := Sheet.new(0.02001, 0.02001, 1600.0, 10533)
	Strip._tone(s, [Palette.NEAR_BLACK, Palette.CABLE_BLACK, Palette.SOOT], 0.004)
	for k in 60:
		var a := s.rng.randf() * TAU
		s.disc(0.01 + cos(a) * 0.0088, 0.01 + sin(a) * 0.0088, 0.0011, [Palette.RUST, Palette.LEAD_GREY, Palette.CONCRETE_DARK][k % 3], 0.9)
	return s

func _chip(text: String, off: int, dead: bool) -> Sheet:
	var s := _s(CHIP_A, 1000.0, 10540 + off)
	Strip._tone(s, [Palette.NEAR_BLACK, Palette.CABLE_BLACK, Palette.CABLE_BLACK, Palette.SOOT], 0.012)
	s.lip(0.0, 0.0, 0.11, 0.07, Palette.CONCRETE_DARK, Palette.NEAR_BLACK, 0.7)
	s.rect(0.0, 0.0345, 0.11, 0.0015, Palette.FELT_GREY, 0.5)
	s.disc(0.009, 0.035, 0.005, Palette.NEAR_BLACK, 1.0, 0.1)  # the notch at pin 1
	s.disc(0.008, 0.034, 0.002, Palette.CONCRETE_DARK, 0.8)
	_word(s, text, 0.022, 0.016, 0.0072, 0.0125, Palette.WHITEWASH_DARK, 0.0006, 0.75)
	_word(s, "8907", 0.024, 0.044, 0.0048, 0.0078, Palette.WHITEWASH_DARK, 0.0, 0.6)
	s.disc(0.087, 0.049, 0.0058, Palette.WHITEWASH_DARK, 0.5, 0.1)
	s.disc(0.087, 0.049, 0.0046, Palette.CABLE_BLACK, 1.0)
	s.line(Vector2(0.0835, 0.049), Vector2(0.0905, 0.049), 0.0005, Palette.WHITEWASH_DARK, 0.6)
	Strip._soil(s, Palette.CONCRETE_DARK, 0.7, 0.012, 5, 0.33, func(u: float, v: float) -> float: return 0.3 + 0.5 * maxf(absf(u - 0.5), absf(v - 0.5)))
	Strip._soil(s, Palette.WHITEWASH_DARK, 0.4, 0.006, 6, 0.38, func(u: float, _v: float) -> float: return 0.3 + 0.4 * u)
	s.scratches(0, 0, 0.11, 0.07, 26, Palette.CONCRETE_DARK, 0.8, 0.02)
	if dead:  # split across, its middle blown out, grey ash round the hole
		var n := s.noise(0.01, 9)
		for y in s.h:
			for x in s.w:
				var d := Vector2((x - 58) / 30.0, (y - 33) / 20.0).length() + (n[y * s.w + x] - 0.5) * 1.2
				if d < 0.45:
					s.mix(x, y, [Palette.RUST, Palette.NEAR_BLACK, Palette.BRICK_DARK][(x * 7 + y * 3) % 3], 1.0)
				elif d < 0.75:
					s.mix(x, y, Palette.NEAR_BLACK, 1.0)
				elif d < 1.15:
					s.mix(x, y, Palette.CONCRETE_DARK if (x + y) % 3 else Palette.WHITEWASH_DARK, 0.6)
		s.crack(0.03, 0.0, 0.075, 1.2, Palette.CONCRETE_DARK, 0.9)
		s.crack(0.075, 0.03, 0.045, 0.4, Palette.CONCRETE_DARK, 0.9)
	s.grain(0.06)
	return s

func _chip_side() -> Sheet:
	var s := _s(CHIP_SIDE, 1000.0, 10550)
	Strip._tone(s, [Palette.NEAR_BLACK, Palette.CABLE_BLACK, Palette.SOOT], 0.008)
	s.rect(0.0, 0.006, 0.11, 0.0012, Palette.CONCRETE_DARK, 0.7)
	Strip._soil(s, Palette.CONCRETE_DARK, 0.6, 0.008, 2, 0.35, func(_u: float, v: float) -> float: return 0.3 + 0.4 * v)
	return s

func _can(tones: Array, off: int) -> Sheet:  # electrolytic capacitor: its sleeve printed once, faded, one side pale from the window
	var s := _s(CAN, 1000.0, 10555 + off)
	Strip._tone(s, tones, 0.02, Vector2(1.0, 2.5))
	s.rect(0.0, 0.004, 0.1, 0.002, Palette.NEAR_BLACK, 0.7)
	s.rect(0.0, 0.0065, 0.1, 0.001, Palette.ALUMINIUM, 0.5)
	s.rect(0.066, 0.008, 0.013, 0.052, Palette.WHITEWASH_DARK, 0.65)
	for y in 5:
		s.rect(0.0695, 0.014 + y * 0.009, 0.006, 0.0016, Palette.NEAR_BLACK, 0.8)
	_word(s, "100", 0.012, 0.018, 0.006, 0.011, Palette.WHITEWASH_DARK, 0.0006, 0.7)
	_word(s, "16V", 0.012, 0.034, 0.005, 0.009, Palette.WHITEWASH_DARK, 0.0, 0.7)
	for k in 5:
		s.run(s.rng.randf() * 0.1, 0.004, s.rng.randf_range(0.02, 0.05), 0.004, Palette.RUST, 0.6)
	Strip._soil(s, Palette.MUD, 0.75, 0.014, 4, 0.3, func(_u: float, v: float) -> float: return 0.2 + 0.55 * v)
	Strip._soil(s, Palette.WHITEWASH_DARK, 0.5, 0.01, 5, 0.34, func(_u: float, v: float) -> float: return 0.65 - 0.6 * v)
	s.grain(0.08)
	return s

func _can_top() -> Sheet:
	var s := _s(CAN_TOP, 1000.0, 10560)
	metal(s, [Palette.CONCRETE_DARK, Palette.CONCRETE, Palette.ALUMINIUM], 0.2)
	s.line(Vector2(0.006, 0.017), Vector2(0.028, 0.0175), 0.0006, Palette.NEAR_BLACK, 0.9)
	s.line(Vector2(0.017, 0.006), Vector2(0.0165, 0.028), 0.0006, Palette.NEAR_BLACK, 0.9)
	Strip._soil(s, Palette.WHITEWASH_DARK, 0.8, 0.008, 7, 0.3, func(_u: float, _v: float) -> float: return 0.6)
	s.disc(0.021, 0.013, 0.004, Palette.RUST, 0.8, 0.4)
	return s

func _resistor(bands: Array, off: int) -> Sheet:  # once round (height) along the body
	var s := _s(RESISTOR[0], 1000.0, 10565 + off)
	Strip._tone(s, [Palette.WALLPAPER_DARK, Palette.WALLPAPER, Palette.WHITEWASH_DARK, Palette.WALLPAPER], 0.012)
	for i in 3:
		s.rect(0.014 + i * 0.013, 0.0, 0.0065, 0.022, bands[i], 0.8)
	s.rect(0.056, 0.0, 0.004, 0.022, Palette.GUARD_BRASS, 0.8)
	Strip._soil(s, Palette.MUD, 0.75, 0.008, 2, 0.3, func(u: float, _v: float) -> float: return 0.4 + 0.5 * absf(u - 0.5))
	Strip._soil(s, Palette.SOOT, 0.6, 0.005, 3, 0.36, func(_u: float, _v: float) -> float: return 0.5)
	s.grain(0.09)
	return s

func _block() -> Sheet:  # white ceramic power resistor, scorched in the middle
	var s := _s(BLOCK, 1000.0, 10590)
	Strip._tone(s, [Palette.WHITEWASH_DARK, Palette.SILICATE_LIGHT, Palette.PAPER], 0.02)
	_word(s, "5W10", 0.02, 0.008, 0.0066, 0.0105, Palette.SOOT, 0.0005, 0.85)
	Strip._soil(s, Palette.RUST, 0.6, 0.014, 2, 0.25, func(u: float, _v: float) -> float: return 0.8 - absf(u - 0.6) * 1.6)
	Strip._soil(s, Palette.MUD, 0.7, 0.01, 3, 0.32, func(u: float, v: float) -> float: return 0.3 + 0.5 * maxf(absf(u - 0.5), v * 0.6))
	s.edge_wear(Palette.SOOT, 0.7, 0.002, 4)
	s.grain(0.07)
	return s

func _coil() -> Sheet:
	var s := _s(COIL, 1000.0, 10591)
	for y in s.h:
		for x in s.w:
			s.p[y * s.w + x] = [Palette.RUST, Palette.RUST_BRIGHT, Palette.BRICK_DARK][(y + s.rng.randi() % 2) % 3] if y % 3 else Palette.MUD
	Strip._soil(s, Palette.MUD, 0.8, 0.012, 2, 0.3, func(_u: float, _v: float) -> float: return 0.5)
	return s

func _film() -> Sheet:  # a dipped capacitor: dull oxblood, chipped
	var s := _s(FILM, 1000.0, 10592)
	Strip._tone(s, [Palette.BRICK_DARK, Palette.GUARD_RIBBON, Palette.BRICK_DARK, Palette.RUST], 0.014)
	_word(s, "0.47", 0.008, 0.012, 0.0058, 0.0095, Palette.WALLPAPER, 0.0, 0.7)
	s.edge_wear(Palette.MUD, 0.8, 0.003, 3)
	Strip._soil(s, Palette.WHITEWASH_DARK, 0.5, 0.01, 4, 0.33, func(_u: float, v: float) -> float: return 0.6 - 0.5 * v)
	s.grain(0.07)
	return s

# ---- the meter ----

const HUB := Vector2(0.062, 0.072)  # where the needle turns, metres on the face
const ARC := 0.05
const SWING := 1.25
const GOOD := [-0.0098, 0.0098]    # the good stretch is painted this much inside and outside of ARC, the other two a little narrower
static var GREENS := [Palette.GOOD_GREEN.lerp(Palette.LAMPERIA_GREEN, 0.6), Palette.OIL_GREEN_LIGHT, Palette.LAMPERIA_GREEN]

func _dial() -> Array:
	return [[METER, _meter()], [GLASS, _glass()]]

func _meter() -> Sheet:
	var s := _s(METER, 2000.0, 10600)
	Strip._tone(s, [Palette.WALLPAPER_DARK, Palette.WALLPAPER, Palette.WHITEWASH_DARK, Palette.WALLPAPER], 0.05)
	# The old printed scale (volts, once), and over it the new one, by hand, in ink
	for i in 51:
		var a := lerpf(-SWING, SWING, i / 50.0)
		var d := Vector2(sin(a), -cos(a))
		var long := 0.0045 if i % 5 == 0 else 0.0022
		s.line(HUB + d * 0.0415, HUB + d * (0.0415 - long), 0.0004 if i % 5 == 0 else 0.0, Palette.WOOD_DARK, 0.8)
	for i in 6:
		var a := lerpf(-SWING, SWING, i / 5.0)
		var q := HUB + Vector2(sin(a), -cos(a)) * 0.033
		_word(s, str(i * 5), q.x - (0.0024 if i < 2 else 0.0046), q.y - 0.002, 0.0032, 0.005, Palette.WOOD_DARK, 0.0, 0.6)
	_word(s, "V", HUB.x - 0.004, HUB.y - 0.021, 0.006, 0.0085, Palette.WOOD_DARK, 0.0005, 0.55)
	s.line(Vector2(0.055, 0.0575), Vector2(0.071, 0.0505), 0.0007, Palette.BLUEPRINT, 0.95, 0.0006)  # struck out
	# Yellowed from the edges, a tide mark of damp, foxing
	Strip._soil(s, Palette.WALLPAPER_DARK, 0.6, 0.02, 3, 0.26, func(u: float, v: float) -> float: return 0.2 + 0.8 * maxf(absf(u - 0.5), absf(v - 0.5)))
	Strip._soil(s, Palette.VARNISH, 0.5, 0.012, 4, 0.36, func(u: float, v: float) -> float: return 0.1 + 0.7 * v * (1.0 - u))
	for k in 26:
		s.disc(s.rng.randf() * 0.124, s.rng.randf() * 0.084, s.rng.randf_range(0.0004, 0.0013), Palette.VARNISH, 0.5, 0.3)
	s.edge_wear(Palette.SOOT, 0.8, 0.003, 5)
	s.grain(0.05)
	return s

func _glass() -> Sheet:  # only what is on the glass: scratches, a chipped corner with its cracks, a smear
	var s := _s(GLASS, 2000.0, 10601)
	s.clear_alpha()
	var mark := func(a: Vector2, b: Vector2, c: Color, skip: float) -> void:
		var n := int(a.distance_to(b) * 2600.0)
		for i in n + 1:
			var q := (a.lerp(b, float(i) / n) + Vector2(s.rng.randf_range(-0.0002, 0.0002), 0)) * s.ppm
			if s.rng.randf() >= skip and q.x >= 0 and q.y >= 0 and q.x < s.w and q.y < s.h:
				s.p[int(q.y) * s.w + int(q.x)] = c
	for i in 34:
		var o := Vector2(s.rng.randf() * 0.124, s.rng.randf() * 0.084)
		mark.call(o, o + Vector2.from_angle(s.rng.randfn(0.5, 0.35)) * s.rng.randf_range(0.006, 0.034), [Palette.CONCRETE, Palette.WHITEWASH_DARK][i % 2], 0.35)
	var hit := Vector2(0.112, 0.012)
	var at := [hit, hit, hit]
	for k in 3:
		var a: float = [2.6, 1.9, 3.3][k]
		for j in 7:
			a += s.rng.randf_range(-0.25, 0.25)
			var to: Vector2 = at[k] + Vector2.from_angle(a) * 0.007
			mark.call(at[k], to, Palette.WHITEWASH_LIGHT, 0.05)
			at[k] = to
	for i in 40:
		mark.call(Vector2(0.004 + s.rng.randf() * 0.03, 0.07 + s.rng.randf() * 0.013), Vector2(0.004 + s.rng.randf() * 0.03, 0.07 + s.rng.randf() * 0.013), Palette.WALLPAPER_DARK, 0.86)
	return s

# The coloured arc by hand on the baked face: cold, good, burnt. The good stretch starts and ends exactly on `zone`; only its
# inner and outer rim is ragged. It is read at a glance from the corner of the eye (#1050), so the green is thick oil paint, wider
# than the rest and ringed in ink, the red full too, and only the cold end is thin pencil. Called when the bench opens.
static func scale(face: Image, zone: Array) -> Image:
	var out := face.get_region(METER)
	out.convert(Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 10602
	var n := FastNoiseLite.new()
	n.seed = 5
	n.frequency = 0.11
	var ink := 0.0008
	for y in out.get_height():
		for x in out.get_width():
			var d := Vector2(x + 0.5, y + 0.5) / 2000.0 - HUB
			var v := (atan2(d.x, -d.y) + SWING) / (2.0 * SWING)
			var r := d.length() - ARC
			var rough := n.get_noise_2d(x, y)
			var good := v >= float(zone[0]) and v <= float(zone[1])
			var hot := v > float(zone[1])
			var wide := 0.0 if good else (0.0016 if hot else 0.0036)
			var rag := absf(rough) * 0.0024
			var lo := float(GOOD[0]) + wide + rag
			var hi := float(GOOD[1]) - wide - rag
			if v < 0.0 or v > 1.0 or r < lo - ink or r > hi + ink:
				continue
			var chip := n.get_noise_2d(x * 2.3 + 400.0, y * 2.3)
			var c := Palette.WOOD_DARK
			if not good and not hot:
				if chip > 0.3 or (int(d.length() * 1400.0) + int(v * 60.0)) % 3 != 1:
					continue  # the cold stretch is only pencil hatching
			elif r < lo or r > hi:
				if not good:
					continue
				c = Palette.NEAR_BLACK
			elif chip > 0.47:
				continue  # paint gone, the paper shows
			elif good:
				c = GREENS[2] if rough > 0.24 else (GREENS[1] if chip < -0.3 else GREENS[0])
			else:
				c = Palette.GUARD_RIBBON if rough > 0.24 else Palette.EYE_VEIN
			out.set_pixel(x, y, c if rng.randf() > 0.04 else c.lerp(Palette.SOOT, 0.4))
	for v: float in [zone[0], zone[1]]:  # an ink stroke at each end of the good stretch
		var a := lerpf(-SWING, SWING, v)
		var side := Vector2(cos(a), sin(a)) * 0.0004 * (-1.0 if v == float(zone[0]) else 1.0)
		for i in 66:
			for w: float in [0.0, 1.0, 2.0]:
				var q := (HUB + Vector2(sin(a), -cos(a)) * lerpf(ARC + float(GOOD[0]), ARC + float(GOOD[1]) + 0.001, i / 65.0) + side * w) * 2000.0
				if Rect2i(Vector2i.ZERO, out.get_size()).has_point(Vector2i(q)):
					out.set_pixelv(Vector2i(q), Palette.NEAR_BLACK)
	return out

# ---- the five tins ----

func _tins() -> Array:
	var out := []
	for i in 5:
		out.append([WALLS[i], _wall(i)])
		out.append([FLOORS[i], _floor(i)])
		out.append([TAPES[i], _tape(i)])
	out.append([FISH_LID, _fish_lid()])
	return out

func _wall(i: int) -> Sheet:  # x once round, y from the inside bottom over the rim to the outside bottom; the outside is the lower half
	var s := _s(WALLS[i], 900.0, 10620 + i)
	var w := _w(s)
	var h := _h(s)
	var inside := h * 0.46
	var paints := [[Palette.BLUEPRINT, Palette.GUARD_OLD_CAP_CROWN], [Palette.OXIDE_RED, Palette.BRICK_DARK], [Palette.WALLPAPER, Palette.WALLPAPER_DARK], [Palette.PAINT_GREEN_FADED, Palette.OIL_GREEN_DARK], [Palette.CONCRETE_DARK, Palette.CONCRETE]]
	metal(s, [Palette.LEAD_GREY, Palette.CONCRETE_DARK, Palette.CONCRETE], 0.35)
	if i < 4:  # printed tin outside, with the bare metal coming through
		var n := s.noise(0.02, 3)
		for y in range(int(inside * s.ppm) + 2, s.h):
			for x in s.w:
				if n[y * s.w + x] + (0.12 if y > s.h - 5 else 0.0) < 0.62:
					s.mix(x, y, paints[i][0] if n[y * s.w + x] > 0.4 else paints[i][1], 0.92)
	match i:
		1:  # the tea tin's border
			for k in 30:
				s.disc(k * w / 30.0 + 0.004, h * 0.76, 0.0021, Palette.GUARD_BRASS, 0.8, 0.3)
			s.rect(0, h * 0.6, w, 0.0012, Palette.GUARD_BRASS, 0.7)
			s.rect(0, h * 0.9, w, 0.0012, Palette.GUARD_BRASS, 0.7)
		3:
			_word(s, "АВТОЛ  САМ 8  АВТОЛ  САМ 8", 0.01, h * 0.6, 0.008, 0.009, Palette.WALLPAPER_LIGHT, 0.0007, 0.75)
		4:
			for q: float in [0.58, 0.7, 0.82]:
				s.rect(0, h * q, w, 0.0013, Palette.SOOT, 0.8)
				s.rect(0, h * q + 0.0013, w, 0.0011, Palette.ALUMINIUM, 0.6)
	s.rect(0, inside, w, 0.0024, Palette.ALUMINIUM, 0.75)  # the rim, bright where it rubs
	for k in 12:
		s.run(s.rng.randf() * w, inside + 0.002, s.rng.randf_range(0.006, 0.016), 0.004, Palette.RUST, 0.85)
	Strip._soil(s, Palette.RUST, 0.85, 0.01, 6, 0.32, func(_u: float, v: float) -> float: return 0.35 + 0.4 * absf(v - 0.5))
	Strip._soil(s, Palette.SOOT, 0.7, 0.012, 7, 0.32, func(_u: float, v: float) -> float: return 0.75 - v * 0.9)
	return s

func _floor(i: int) -> Sheet:
	var s := _s(FLOORS[i], 1000.0, 10630 + i)
	metal(s, [Palette.LEAD_GREY, Palette.CONCRETE_DARK, Palette.CONCRETE, Palette.LEAD_GREY], 0.45)
	if i == 2 or i == 4:
		for q: float in [0.038, 0.030, 0.012]:
			for k in 160:
				var a := TAU * k / 160.0
				s.disc(0.048 + cos(a) * q, 0.048 + sin(a) * q, 0.0008, Palette.SOOT if k % 5 else Palette.ALUMINIUM, 0.7)
	else:
		s.lip(0.012, 0.012, 0.084, 0.066, Palette.CONCRETE, Palette.SOOT, 0.6)
	Strip._soil(s, Palette.MUD, 0.85, 0.02, 8, 0.2, func(u: float, v: float) -> float: return 0.35 + 0.8 * maxf(absf(u - 0.5), absf(v - 0.5)))
	for k in 24:  # what is left of the last ones sorted
		var o := Vector2(s.rng.randf_range(0.01, 0.09), s.rng.randf_range(0.01, 0.08))
		s.line(o, o + Vector2.from_angle(s.rng.randf() * TAU) * 0.004, 0.0004, [Palette.GUARD_BRASS, Palette.WALLPAPER, Palette.ALUMINIUM, Palette.CONCRETE, Palette.SOOT][i], 0.8)
	return s

func _fish_lid() -> Sheet:  # peeled back: a fish nobody ever caught, in two colours of old print
	var s := _s(FISH_LID, 1100.0, 10640)
	metal(s, [Palette.BLUEPRINT, Palette.GUARD_OLD_CAP_CROWN, Palette.BLUEPRINT], 0.3, Palette.RUST, 0.2)
	for y in range(28, 66):
		for x in range(16, 104):
			var u := (x - 52) / 36.0
			var v := (y - 47) / 15.0
			var body := u * u + v * v * (1.0 + 0.5 * u) < 1.0
			var tail := x > 82 and absf(y - 47) < (x - 80) * 0.75
			if body or tail:
				s.mix(x, y, Palette.WALLPAPER_LIGHT if v < 0.1 else Palette.WALLPAPER, 0.8)
				if (x + (y % 6)) % 6 == 0 and x > 34:
					s.mix(x, y, Palette.GUARD_OLD_CAP_CROWN, 0.7)
	s.disc(0.026, 0.04, 0.0022, Palette.NEAR_BLACK)
	_word(s, "КИЛЬКА", 0.02, 0.066, 0.0075, 0.012, Palette.WALLPAPER_LIGHT, 0.0008, 0.8)
	Strip._soil(s, Palette.RUST, 0.85, 0.012, 9, 0.33, func(u: float, v: float) -> float: return 0.3 + 0.5 * maxf(absf(u - 0.5), absf(v - 0.5)))
	s.scratches(0, 0, 0.109, 0.09, 40, Palette.ALUMINIUM, 0.6, 0.02)
	return s

func _tape(i: int) -> Sheet:  # sticking plaster, a strip of wrapping paper: torn, each another colour, the words by hand with one pen
	var s := _s(TAPES[i], 1250.0, 10650 + i)
	var tones: Array = [[Palette.WALLPAPER, Palette.WALLPAPER, Palette.WALLPAPER_LIGHT], [Palette.WHITEWASH_DARK, Palette.CONCRETE, Palette.WHITEWASH_DARK], [Palette.WHITEWASH_DARK, Palette.WALLPAPER_LIGHT, Palette.WALLPAPER],
		[Palette.WALLPAPER_DARK, Palette.WALLPAPER, Palette.WALLPAPER], [Palette.CONCRETE, Palette.WHITEWASH_DARK, Palette.WALLPAPER]][i]
	Strip._tone(s, tones, 0.02)
	Strip._soil(s, Palette.WOOD_DARK, 0.7, 0.02, 2, 0.34, func(u: float, v: float) -> float: return 0.15 + 0.7 * maxf(absf(u - 0.5), absf(v - 0.5)))
	for q in 3:
		s.disc(s.rng.randf_range(0.01, 0.1), s.rng.randf_range(0.004, 0.036), 0.005, Palette.WOOD_DARK, 0.25, 0.4)  # thumbs
	var ink: Color = Palette.NEAR_BLACK if i != 2 else Palette.GUARD_ARMBAND
	var top: String = WORDS[i][0]
	var low: String = WORDS[i][1]
	_word(s, top, 0.055 - top.length() * 0.0066, 0.0066, 0.0097, 0.0138, ink, 0.0011)
	_word(s, low, 0.055 - low.length() * 0.0047, 0.0255, 0.0069, 0.0098, ink, 0.0009)
	s.grain(0.04)
	var n := s.noise(0.008, 9)
	for y in s.h:  # torn ends, a nibbled long edge
		for x in s.w:
			var d := minf(minf(x, s.w - 1 - x) * 0.8, minf(y, s.h - 1 - y) * 2.2)
			if d < n[y * s.w + x] * 6.0 - 0.6:
				s.p[y * s.w + x].a = 0.0
	return s

# ---- the rest ----

func _things() -> Array:
	return [[TIN, _paint_tin()], [BAKELITE, _bakelite()], [VENEER, _veneer()], [STEEL, _m(STEEL, [Palette.LEAD_GREY, Palette.CONCRETE_DARK, Palette.CONCRETE], 0.6, 4)],
		[ENAMEL, _m(ENAMEL, [Palette.WHITEWASH_DARK, Palette.CONCRETE, Palette.PAPER, Palette.WHITEWASH_DARK], 0.45, 5, 0.22)], [ARMY, _m(ARMY, [Palette.GUARD_GREEN, Palette.PAINT_GREEN_FADED, Palette.GUARD_GREEN], 0.4, 6, 0.2)],
		[WINDING, _winding()], [CONE, _cone()], [TUBE, _tube_glass()], [BRASS, _m(BRASS, [Palette.WALLPAPER_DARK, Palette.GUARD_BRASS, Palette.WALLPAPER], 0.25, 9)], [WOODEN, _wooden()], [DRIVER, _driver()],
		[CORD, _cord()], [BARREL, _barrel()], [PLASTIC, _plastic()], [RAG, _rag()], [TV, _tv()], [RADIO, _radio()], [DISC, _disc()], [CONTACT, _contact()], [SINK, _sink()], [DOME, _round(DOME, [Palette.CABLE_BLACK, Palette.SOOT, Palette.CABLE_BLACK], 0.5, 20)],
		[LID, _round(LID, [Palette.LEAD_GREY, Palette.CONCRETE_DARK, Palette.CONCRETE], 0.5, 21)], [SOLDER, _solder()], [BIT, _m(BIT, [Palette.COPPER_DARK, Palette.RUST_BRIGHT, Palette.WOOD_DARK, Palette.SOOT], 0.3, 23)], [LENS, _lens()], [SMOKE, _smoke()]]

func _m(r: Rect2i, tones: Array, rust: float, off: int, chips := 0.0) -> Sheet:
	var s := _s(r, 1000.0, 10660 + off)
	metal(s, tones, rust, Palette.RUST, chips)
	return s

func _paint_tin() -> Sheet:  # a biscuit tin painted over with what there was
	var s := _s(TIN, 1000.0, 10660)
	metal(s, [Palette.GUARD_GREEN, Palette.PAINT_GREEN_FADED, Palette.GUARD_GREEN, Palette.GUARD_GREEN], 0.5, Palette.RUST, 0.27)
	s.lip(0.004, 0.004, 0.12, 0.088, Palette.PAINT_GREEN_FADED, Palette.NEAR_BLACK, 0.5)
	return s

func _bakelite() -> Sheet:
	var s := _s(BAKELITE, 1000.0, 10662)
	Strip._tone(s, [Palette.NEAR_BLACK, Palette.CABLE_BLACK, Palette.SOOT], 0.02)
	s.scratches(0, 0, 0.1, 0.064, 50, Palette.CONCRETE_DARK, 0.6, 0.012)
	Strip._soil(s, Palette.WOOD_DARK, 0.6, 0.02, 3, 0.33, func(_u: float, _v: float) -> float: return 0.5)
	s.edge_wear(Palette.CONCRETE_DARK, 0.7, 0.002, 4)
	s.grain(0.07)
	return s

func _veneer() -> Sheet:
	var s := _s(VENEER, 1000.0, 10663)
	Strip._wood(s, [Palette.MUD, Palette.WOOD_DARK, Palette.WOOD, Palette.WOOD_DARK, Palette.VARNISH], 2)
	s.peel([Palette.WALLPAPER_DARK, Palette.WOOD], 0.92, 0.02, 5, 0.0, 0.1, func(u: float, v: float) -> float: return 0.35 * maxf(absf(u - 0.5), absf(v - 0.5)))
	Strip._soil(s, Palette.SOOT, 0.7, 0.025, 6, 0.3, func(_u: float, v: float) -> float: return 0.35 + 0.35 * v)
	s.scratches(0, 0, 0.14, 0.096, 45, Palette.VARNISH, 0.6, 0.025)
	s.edge_wear(Palette.WALLPAPER_DARK, 0.7, 0.004, 7)
	s.grain(0.06)
	return s

func _winding() -> Sheet:
	var s := _s(WINDING, 1000.0, 10664)
	var n := s.noise(0.015, 1)
	for y in s.h:
		for x in s.w:
			var v := n[y * s.w + x]
			s.p[y * s.w + x] = (Palette.COPPER_DARK if v > 0.56 else (Palette.RUST_BRIGHT if v > 0.42 else Palette.RUST)) if (y + int(x / 40.0)) % 3 else Palette.MUD
	Strip._soil(s, Palette.SOOT, 0.75, 0.016, 2, 0.3, func(_u: float, v: float) -> float: return 0.35 + 0.35 * v)
	s.rect(0.0, 0.026, 0.096, 0.009, Palette.WALLPAPER_DARK, 0.7)  # a turn of oiled paper
	s.grain(0.08)
	return s

func _cone() -> Sheet:
	var s := _s(CONE, 1000.0, 10665)
	Strip._tone(s, [Palette.WOOD_DARK, Palette.SOOT, Palette.WALLPAPER_DARK, Palette.WOOD_DARK], 0.012)
	for q: float in [0.029, 0.026, 0.02, 0.0125]:
		for k in 150:
			var a := TAU * k / 150.0
			s.disc(0.032 + cos(a) * q, 0.032 + sin(a) * q, 0.0006, Palette.NEAR_BLACK, 0.7)
	s.disc(0.032, 0.032, 0.01, Palette.SOOT, 1.0, 0.1)
	s.disc(0.029, 0.029, 0.003, Palette.CONCRETE_DARK, 0.7, 0.4)
	s.crack(0.04, 0.02, 0.028, 0.9, Palette.NEAR_BLACK, 1.0)  # torn paper
	s.crack(0.014, 0.036, 0.02, 1.9, Palette.NEAR_BLACK, 1.0)
	Strip._soil(s, Palette.WHITEWASH_DARK, 0.45, 0.012, 3, 0.36, func(_u: float, _v: float) -> float: return 0.5)
	return s

func _tube_glass() -> Sheet:
	var s := _s(TUBE, 1000.0, 10666)
	Strip._tone(s, [Palette.CABLE_BLACK, Palette.GLASS_DIRTY, Palette.CABLE_BLACK, Palette.LEAD_GREY], 0.03)
	Strip._soil(s, Palette.WALLPAPER_DARK, 0.6, 0.02, 2, 0.32, func(_u: float, v: float) -> float: return 0.6 - 0.3 * v)
	Strip._soil(s, Palette.CONCRETE, 0.4, 0.01, 3, 0.37, func(_u: float, v: float) -> float: return 0.6 - 0.5 * v)
	s.grain(0.07)
	return s

func _wooden() -> Sheet:  # x = from the hot end to the cord; charred, greasy, split
	var s := _s(WOODEN, 1000.0, 10667)
	Strip._wood(s, [Palette.WOOD_DARK, Palette.WOOD, Palette.VARNISH, Palette.WALLPAPER_DARK], 2)
	Strip._soil(s, Palette.NEAR_BLACK, 0.9, 0.012, 3, 0.15, func(u: float, _v: float) -> float: return 0.95 - u * 3.2)
	Strip._soil(s, Palette.SOOT, 0.7, 0.02, 4, 0.26, func(u: float, _v: float) -> float: return 0.75 - absf(u - 0.5))
	s.line(Vector2(0.03, 0.021), Vector2(0.118, 0.024), 0.0006, Palette.NEAR_BLACK, 0.95, 0.0008)
	s.rect(0.09, 0.0, 0.012, 0.04, Palette.CABLE_BLACK, 0.92)  # tape
	s.grain(0.07)
	return s

func _driver() -> Sheet:  # once-red plastic, ribbed, gone brown, chewed at the butt
	var s := _s(DRIVER, 1000.0, 10668)
	Strip._tone(s, [Palette.RUST, Palette.GUARD_RIBBON, Palette.GUARD_RIBBON, Palette.RUST], 0.02, Vector2(2.0, 1.0))
	for y in range(0, 40, 7):
		s.rect(0.012, y / 1000.0, 0.094, 0.0018, Palette.MUD, 0.85)
		s.rect(0.012, y / 1000.0 + 0.002, 0.094, 0.001, Palette.VARNISH_LIGHT, 0.4)
	Strip._soil(s, Palette.SOOT, 0.8, 0.014, 3, 0.26, func(u: float, _v: float) -> float: return 0.5 + 0.3 * absf(u - 0.5))
	Strip._soil(s, Palette.WALLPAPER_DARK, 0.7, 0.008, 4, 0.3, func(u: float, _v: float) -> float: return 0.1 + 0.7 * u)
	s.scratches(0, 0, 0.12, 0.04, 30, Palette.CONCRETE, 0.4, 0.01)
	s.grain(0.07)
	return s

func _cord() -> Sheet:  # cloth braid, frayed, one turn of tape
	var s := _s(CORD, 1000.0, 10669)
	for y in s.h:
		for x in s.w:
			s.p[y * s.w + x] = [Palette.CABLE_BLACK, Palette.SOOT, Palette.WOOD_DARK, Palette.WALLPAPER_DARK][int((x + y) / 2) % 4 if (x - y) % 5 else 1]
	s.rect(0.06, 0, 0.02, 0.014, Palette.GUARD_RIBBON, 0.6)
	Strip._soil(s, Palette.SOOT, 0.7, 0.015, 2, 0.3, func(_u: float, _v: float) -> float: return 0.55)
	return s

func _barrel() -> Sheet:  # x = from the bit to the handle: straw, then blue-black from heat, rust where it meets the wood
	var s := _s(BARREL, 1000.0, 10670)
	metal(s, [Palette.LEAD_GREY, Palette.GLASS_DIRTY, Palette.CONCRETE_DARK, Palette.WALLPAPER_DARK], 0.45)
	Strip._soil(s, Palette.NEAR_BLACK, 0.8, 0.01, 7, 0.2, func(u: float, _v: float) -> float: return 0.9 - u * 1.8)
	for x: float in [0.02, 0.05, 0.08]:
		s.rect(x, 0, 0.0018, 0.03, Palette.NEAR_BLACK, 0.8)
	return s

func _plastic() -> Sheet:
	var s := _s(PLASTIC, 1000.0, 10671)
	Strip._tone(s, [Palette.SOOT, Palette.WOOD_DARK, Palette.CONCRETE_DARK, Palette.WOOD_DARK], 0.015)
	s.scratches(0, 0, 0.056, 0.048, 22, Palette.CONCRETE, 0.5, 0.01)
	s.edge_wear(Palette.WALLPAPER_DARK, 0.7, 0.003, 2)
	Strip._soil(s, Palette.MUD, 0.8, 0.012, 3, 0.3, func(_u: float, _v: float) -> float: return 0.5)
	return s

func _rag() -> Sheet:  # a piece of a striped shirt, black with oil where it is used
	var s := _s(RAG, 1000.0, 10672)
	Strip._tone(s, [Palette.WALLPAPER_DARK, Palette.WALLPAPER, Palette.WHITEWASH_DARK, Palette.WALLPAPER], 0.05)
	for k in 12:
		s.rect(k * 0.0155 + 0.003, 0, 0.0042, 0.14, Palette.GLASS_DIRTY, 0.55)
	for i in s.p.size():
		if (i % s.w + i / s.w) % 2 == 0:
			s.p[i] = s.p[i].lerp(Palette.WOOD_DARK, 0.16)
	Strip._soil(s, Palette.SOOT, 0.85, 0.03, 3, 0.2, func(u: float, v: float) -> float: return 0.95 - Vector2(u - 0.55, v - 0.45).length() * 1.3)
	Strip._soil(s, Palette.NEAR_BLACK, 0.8, 0.02, 4, 0.33, func(u: float, v: float) -> float: return 0.8 - Vector2(u - 0.6, v - 0.4).length() * 1.4)
	Strip._soil(s, Palette.RUST, 0.6, 0.02, 5, 0.36, func(u: float, _v: float) -> float: return 0.7 - u * 0.6)
	s.grain(0.07)
	return s

func _tv() -> Sheet:  # the front of a small set: a grey screen, a cloth grille, two holes for knobs
	var s := _s(TV, 1000.0, 10673)
	Strip._wood(s, [Palette.MUD, Palette.WOOD_DARK, Palette.VARNISH, Palette.WOOD], 2)
	var n := s.noise(0.02, 3)
	for y in range(9, 76):
		for x in range(8, 92):
			var d := pow(absf(x - 50) / 41.0, 5.0) + pow(absf(y - 42) / 33.0, 5.0)
			if d < 1.0:
				s.mix(x, y, Palette.GLASS_DIRTY if (x + y * 2) * 0.004 + n[y * s.w + x] * 0.12 + s.rng.randf() * 0.12 < 0.62 else Palette.CABLE_BLACK, 1.0)
				if absf(x - y * 0.5 - 14) < 4 and y < 50:
					s.mix(x, y, Palette.LEAD_GREY, 0.7)
			elif d < 1.5:
				s.mix(x, y, Palette.WALLPAPER_DARK if (x + y) % 3 else Palette.WALLPAPER, 0.9)
	for y in range(12, 78, 4):
		s.rect(0.099, y / 1000.0, 0.024, 0.0018, Palette.NEAR_BLACK, 0.8)
	Strip._soil(s, Palette.SOOT, 0.75, 0.02, 5, 0.3, func(_u: float, v: float) -> float: return 0.35 + 0.35 * v)
	s.scratches(0, 0, 0.13, 0.09, 30, Palette.VARNISH_LIGHT, 0.6, 0.02)
	s.edge_wear(Palette.WALLPAPER_DARK, 0.7, 0.003, 6)
	return s

func _radio() -> Sheet:  # cloth over the speaker, a station scale nobody can read any more
	var s := _s(RADIO, 1000.0, 10674)
	Strip._wood(s, [Palette.MUD, Palette.WOOD_DARK, Palette.WOOD, Palette.VARNISH], 2)
	for y in range(8, 58):
		for x in range(8, 78):
			s.p[y * s.w + x] = [Palette.WALLPAPER_DARK, Palette.WOOD, Palette.WALLPAPER][(x % 3 + y % 2 * 2) % 3]
	s.disc(0.05, 0.04, 0.009, Palette.NEAR_BLACK, 0.9, 0.5)  # a hole poked in it
	s.rect(0.086, 0.01, 0.046, 0.018, Palette.WALLPAPER, 0.95)
	for k in 12:
		s.rect(0.089 + k * 0.0034, 0.014, 0.0008, 0.006 if k % 3 else 0.01, Palette.WOOD_DARK, 0.8)
	s.rect(0.108, 0.011, 0.001, 0.016, Palette.GUARD_RIBBON)
	Strip._soil(s, Palette.SOOT, 0.75, 0.018, 5, 0.3, func(_u: float, v: float) -> float: return 0.35 + 0.35 * v)
	s.scratches(0, 0, 0.14, 0.066, 25, Palette.VARNISH_LIGHT, 0.6, 0.02)
	s.edge_wear(Palette.WALLPAPER_DARK, 0.7, 0.003, 6)
	return s

func _disc() -> Sheet:
	var s := _s(DISC, 1000.0, 10675)
	Strip._tone(s, [Palette.WHITEWASH_DARK, Palette.CONCRETE, Palette.ALUMINIUM, Palette.CONCRETE], 0.012)
	s.rect(0.0, 0.034, 0.048, 0.006, Palette.GUARD_RIBBON, 0.9)
	_word(s, "КМ5", 0.01, 0.013, 0.0068, 0.0095, Palette.GUARD_RIBBON, 0.0006, 0.9)
	_word(s, "1М0", 0.011, 0.025, 0.0055, 0.0075, Palette.SOOT, 0.0, 0.8)
	Strip._soil(s, Palette.WOOD_DARK, 0.6, 0.012, 2, 0.28, func(u: float, v: float) -> float: return 0.2 + 0.9 * Vector2(u - 0.5, v - 0.5).length())
	s.edge_wear(Palette.WOOD_DARK, 0.7, 0.003, 3)
	return s

func _contact() -> Sheet:
	var s := _s(CONTACT, 1000.0, 10676)
	Strip._tone(s, [Palette.CONCRETE, Palette.ALUMINIUM, Palette.CONCRETE, Palette.CONCRETE_DARK], 0.01)
	Strip._soil(s, Palette.CABLE_BLACK, 0.7, 0.01, 2, 0.3, func(u: float, v: float) -> float: return 0.3 + 0.6 * maxf(absf(u - 0.5), absf(v - 0.5)))  # tarnish
	s.scratches(0, 0, 0.048, 0.04, 26, Palette.PAPER, 0.6, 0.012)
	s.edge_wear(Palette.SOOT, 0.7, 0.002, 4)
	return s

func _sink() -> Sheet:
	var s := _s(SINK, 1000.0, 10677)
	metal(s, [Palette.PAINT_GREEN_FADED, Palette.CONCRETE, Palette.ALUMINIUM, Palette.CONCRETE], 0.0)
	Strip._soil(s, Palette.WHITEWASH_DARK, 0.7, 0.01, 7, 0.3, func(_u: float, _v: float) -> float: return 0.5)
	return s

func _round(r: Rect2i, tones: Array, rust: float, off: int) -> Sheet:
	var s := _s(r, 1000.0, 10660 + off)
	metal(s, tones, rust)
	for q: float in [0.028, 0.021]:
		for k in 170:
			var a := TAU * k / 170.0
			s.disc(0.032 + cos(a) * q, 0.032 + sin(a) * q, 0.0008, Palette.NEAR_BLACK if q > 0.025 else Palette.CONCRETE_DARK, 0.7)
	return s

func _solder() -> Sheet:  # wire on a reel: turns along the picture
	var s := _s(SOLDER, 1000.0, 10682)
	for y in s.h:
		for x in s.w:
			s.p[y * s.w + x] = [Palette.CONCRETE_DARK, Palette.CONCRETE, Palette.LEAD_GREY, Palette.SOOT][(x + int(y / 30.0)) % 4]
	Strip._soil(s, Palette.SOOT, 0.6, 0.02, 2, 0.35, func(_u: float, _v: float) -> float: return 0.5)
	return s

func _lens() -> Sheet:
	var s := _s(LENS, 1000.0, 10683)
	s.clear_alpha()
	for k in 170:
		var a := TAU * k / 170.0
		for q: float in [0.0465, 0.045]:
			s.p[int((0.048 + sin(a) * q) * s.ppm) * s.w + int((0.048 + cos(a) * q) * s.ppm)] = Palette.CONCRETE
	for k in 16:
		var o := Vector2(0.048, 0.048) + Vector2.from_angle(s.rng.randf() * TAU) * sqrt(s.rng.randf()) * 0.04
		var d := Vector2.from_angle(s.rng.randfn(0.7, 0.3)) * 0.0007
		for j in s.rng.randi_range(5, 18):
			o += d
			if o.distance_to(Vector2(0.048, 0.048)) < 0.044 and s.rng.randf() < 0.7:
				s.p[int(o.y * s.ppm) * s.w + int(o.x * s.ppm)] = Palette.LEAD_GREY if k % 3 else Palette.CONCRETE_DARK
	for q: Vector2 in [Vector2(-0.010, 0.0052), Vector2(0.003, 0.0016)]:  # two slanting glints: from the door it says "glass"
		for y in s.h:
			for x in s.w:
				var m := (Vector2(x + 0.5, y + 0.5) / s.ppm) - Vector2(0.048, 0.048)
				if m.length() < 0.042 and absf((m.x + m.y) * 0.7071 - q.x) < q.y * 0.5 and s.rng.randf() < 0.9:
					s.p[y * s.w + x] = Palette.GLASS_DIRTY
	for k in 60:  # the pale crescent of the lamp in it
		var a := lerpf(-2.6, -1.7, k / 60.0)
		for q: float in [0.036, 0.037, 0.038]:
			if s.rng.randf() < 0.55:
				s.p[int((0.048 + sin(a) * q) * s.ppm) * s.w + int((0.048 + cos(a) * q) * s.ppm)] = Palette.CONCRETE
	return s

func _smoke() -> Sheet:  # one ragged puff
	var s := _s(SMOKE, 1000.0, 10684)
	s.clear_alpha()
	var n := s.noise(0.012, 1)
	for y in s.h:
		for x in s.w:
			var d := Vector2(x - 23.5, y - 23.5).length() / 24.0 + (n[y * s.w + x] - 0.5) * 1.5
			if d < 0.62 and ((x + y) % 2 == 0 or d < 0.36):
				s.p[y * s.w + x] = Palette.CONCRETE_DARK if n[y * s.w + x] > 0.5 else Palette.CONCRETE
	return s
