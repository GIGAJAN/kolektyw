# Painter of the manhole (#1128). manhole.png: lid, iron ring and concrete collar from above as ONE picture (picture right = +x, down = +z,
# the middle of PLATE = the middle of the lid), the lid's underside, its rim and a fresh break. shaft.png: the first metre of the shaft
# wall, once round. Baked by tools/bake_manhole.gd to materials/manhole/; bag_sack_art.gd paints the bag's lid with lid_on() too.
extends RefCounted

const Bench := preload("res://scripts/bench_art.gd")
const Strip := preload("res://scripts/strip_bench_art.gd")
const GameData := preload("res://scripts/game_data.gd")
const Sheet := Bench.Sheet

const DIR := "res://materials/manhole/"
const NAMES := ["manhole", "shaft"]
const SIZE := {"manhole": Vector2i(512, 512), "shaft": Vector2i(384, 256)}
const PPM := 410.0

const PLATE := Rect2i(0, 0, 400, 400)
const UNDER := Rect2i(402, 0, 110, 110)
const BREAK := Rect2i(402, 112, 110, 24)
const EDGE := Rect2i(0, 402, 512, 18)    # once round the lid's rim

const WALL := Rect2i(0, 0, 384, 232)     # shaft.png: x once round, y down from the frame to "deep"
const IRON := Rect2i(0, 234, 384, 22)    # rungs and the ledge the lid sat on

const PICKS := [Vector2(0.222, 0.0), Vector2(-0.222, 0.0)]  # the two pick holes, from the lid's middle

const INKS := {
	"manhole": [Palette.NEAR_BLACK, Palette.SOOT, Palette.MUD, Palette.STEEL_DARK, Palette.CINDER, Palette.LEAD_GREY, Palette.CONCRETE_DARK, Palette.CONCRETE, Palette.ALUMINIUM, Palette.RUST, Palette.RUST_BRIGHT,
		Palette.DIRT, Palette.ASPHALT, Palette.SILICATE_DARK, Palette.CONCRETE_LIGHT, Palette.MOSS, Palette.WOOD_DARK],
	"shaft": [Palette.NEAR_BLACK, Palette.SOOT, Palette.MUD, Palette.STEEL_DARK, Palette.CONCRETE_DARK, Palette.CONCRETE, Palette.SILICATE_DARK, Palette.BRICK_SOOT, Palette.BRICK_DARK, Palette.BRICK, Palette.MORTAR_DARK,
		Palette.MORTAR_GREY, Palette.MOSS, Palette.RUST, Palette.RUST_BRIGHT, Palette.WHITEWASH_DARK, Palette.CINDER, Palette.DIRT, Palette.WOOD_DARK],
}

static func paint(n: String) -> Image:
	var me: RefCounted = (load("res://scripts/manhole_paint.gd") as GDScript).new()
	var size: Vector2i = SIZE[n]
	var out := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	out.fill(Palette.SOOT)
	for q: Array in me.call("_" + n):
		out.blit_rect((q[1] as Sheet).image(), Rect2i(Vector2i.ZERO, (q[0] as Rect2i).size), (q[0] as Rect2i).position)
	return Bench.few_colours(out, INKS[n])

static func _s(r: Rect2i, ppm: float, own: int) -> Sheet:
	return Bench._s(r, ppm, 11280 + own)

func _manhole() -> Array:
	return [[PLATE, _plate()], [UNDER, _under()], [BREAK, _break()], [EDGE, _edge()]]

func _shaft() -> Array:
	return [[WALL, _wall()], [IRON, _iron()]]

# ---- the lid ----

# What stands proud on the lid, as a mask: rim, the plate with the letters' frame, rings and squares laid out from the middle.
static func _raised(s: Sheet, o: Vector2, r: float) -> PackedByteArray:
	var up := PackedByteArray()
	up.resize(s.w * s.h)
	for y in s.h:
		for x in s.w:
			var q := (Vector2(x + 0.5, y + 0.5) / s.ppm - o)
			var d := q.length()
			var on := d > r - 0.026 and d <= r
			if d < 0.262:
				if absf(q.y) < 0.062 and absf(q.x) < 0.196:  # the word's own field: a frame round it
					on = absf(q.y) > 0.053 or absf(q.x) > 0.187
				elif d > 0.247:
					on = true  # an inner rib running round
				else:
					var g := q / 0.054
					var f := Vector2(absf(g.x - roundf(g.x)), absf(g.y - roundf(g.y)))
					on = maxf(f.x, f.y) < 0.32 and d < 0.238 and absf(q.y) > 0.074
				for p: Vector2 in PICKS:
					if q.distance_to(p) < 0.03:
						on = false
			up[y * s.w + x] = 1 if on else 0
	# The letters were cast with it: КАНАЛ over the squares' gap, the year under them
	var pen := Sheet.new((s.w + 0.01) / s.ppm, (s.h + 0.01) / s.ppm, s.ppm, 5)
	pen.p.fill(Color.BLACK)
	pen.write("КАНАЛ", o.x - 0.163, o.y - 0.037, 0.05, 0.074, 0.02, 0.0082, Color.WHITE, 1.0, 0.0, 0.0)
	for i in up.size():
		if pen.p[i].r > 0.5:
			up[i] = 1
	pen.p.fill(Color.BLACK)
	pen.rect(o.x - 0.079, o.y + 0.128, 0.158, 0.068, Color(1, 0, 0))
	pen.write("1974", o.x - 0.062, o.y + 0.139, 0.024, 0.046, 0.0125, 0.0055, Color.WHITE, 1.0, 0.0, 0.0)
	for i in up.size():
		if pen.p[i].r > 0.5:
			up[i] = 1 if pen.p[i].g > 0.5 else 0
	return up

# The lid seen from above on any sheet: `o` its middle in metres, `r` its radius. Nothing outside the radius is touched.
static func lid_on(s: Sheet, o: Vector2, r: float) -> void:
	var up := _raised(s, o, r)
	var tone := s.noise(0.09, 11)
	var fine := s.noise(0.026, 12)
	var rust := s.noise(0.11, 13)
	var grit := s.noise(0.05, 14)
	var high := func(x: int, y: int) -> bool:
		return x >= 0 and y >= 0 and x < s.w and y < s.h and up[y * s.w + x] == 1
	for y in s.h:
		for x in s.w:
			var i := y * s.w + x
			var q := Vector2(x + 0.5, y + 0.5) / s.ppm - o
			var d := q.length()
			if d > r:
				continue
			# One wheel track goes over it, a little off the middle: there the tops are polished, on the far side they rust
			var track := clampf(1.0 - absf(q.rotated(0.5).x + 0.05) / 0.17, 0.0, 1.0)
			if up[i] == 1:
				var v := tone[i] * 0.7 + fine[i] * 0.35 + track * 0.42
				var c := Palette.STEEL_DARK
				if v > 0.98:
					c = Palette.CONCRETE
				elif v > 0.82:
					c = Palette.SILICATE_DARK
				elif v > 0.62:
					c = Palette.CONCRETE_DARK
				elif v > 0.48:
					c = Palette.LEAD_GREY
				if rust[i] - track * 0.3 + smoothstep(0.2, 0.31, d) * 0.06 > 0.56:
					c = (Palette.RUST if fine[i] > 0.52 else Palette.WOOD_DARK) if fine[i] < 0.86 else Palette.RUST_BRIGHT
				if not high.call(x - 1, y) or not high.call(x, y - 1):  # the lit edge, rubbed bright
					c = c.lerp(Palette.CONCRETE_LIGHT, 0.25 + 0.45 * track)
				elif not high.call(x + 1, y) or not high.call(x, y + 1):
					c = c.lerp(Palette.NEAR_BLACK, 0.4)
				s.p[i] = c
			else:
				var c := Palette.WOOD_DARK if fine[i] > 0.55 else Palette.SOOT
				if rust[i] > 0.6:
					c = Palette.RUST if fine[i] > 0.5 else Palette.WOOD_DARK
				if grit[i] + d * 0.45 > 0.61:  # packed road grit: most of it out by the rim, where the wheels push it
					c = Palette.DIRT if fine[i] > 0.5 else Palette.MUD
					if fine[i] > 0.68:
						c = Palette.CONCRETE_DARK
				if high.call(x - 1, y) or high.call(x, y - 1) or high.call(x - 1, y - 1):
					c = Palette.NEAR_BLACK  # the shadow under what stands proud
				s.p[i] = c
	for k in 2:  # pick holes: black slots, their lips bright where the hook bites
		var p: Vector2 = o + PICKS[k]
		s.disc(p.x, p.y, 0.021, Palette.CONCRETE_DARK, 1.0, 0.15)
		s.disc(p.x + (0.006 if k == 0 else -0.006), p.y - 0.006, 0.016, Palette.CONCRETE, 0.8, 0.4)
		s.disc(p.x, p.y, 0.0155, Palette.NEAR_BLACK)
	# A bite out of the rim where a crowbar once slipped, and the long scars it left
	var bite := o + Vector2.from_angle(2.2) * (r - 0.004)
	s.disc(bite.x, bite.y, 0.013, Palette.RUST_BRIGHT, 0.9, 0.4)
	s.disc(bite.x + 0.003, bite.y, 0.008, Palette.NEAR_BLACK, 1.0, 0.3)
	for k in 7:
		var a := o + Vector2(s.rng.randf_range(-0.19, 0.12), s.rng.randf_range(-0.19, 0.17))
		var b := a + Vector2.from_angle(2.07 + s.rng.randf_range(-0.3, 0.3)) * s.rng.randf_range(0.03, 0.09)
		s.line(a, b, 0.0006, Palette.CONCRETE if k % 3 else Palette.ALUMINIUM, 0.7, 0.0008, 0.3, 0.25)

# ---- the ring and the collar ----

func _plate() -> Sheet:
	var cfg: Dictionary = GameData.load_data("manhole")["MANHOLE"]
	var s := _s(PLATE, PPM, 1)
	var o := Vector2.ONE * (PLATE.size.x * 0.5 / PPM)
	var fr_in := float(cfg["frame"]["in"])
	var fr_out := float(cfg["frame"]["out"])
	var tone := s.noise(0.11, 1)
	var fine := s.noise(0.026, 2)
	var rust := s.noise(0.085, 3)
	var wet := s.noise(0.16, 4)
	for y in s.h:
		for x in s.w:
			var i := y * s.w + x
			var q := Vector2(x + 0.5, y + 0.5) / PPM - o
			var d := q.length()
			var c: Color
			if d > fr_out:  # concrete poured by hand once: aggregate showing, black with dirt towards the asphalt and against the iron
				var v := tone[i] * 0.75 + fine[i] * 0.4
				c = Palette.CINDER if v < 0.46 else (Palette.CONCRETE_DARK if v < 0.8 else Palette.SILICATE_DARK)
				if fine[i] > 0.74:
					c = Palette.CONCRETE if fine[i] > 0.88 else Palette.SILICATE_DARK
				elif fine[i] < 0.31:
					c = Palette.CINDER
				if wet[i] + smoothstep(0.425, 0.485, d) * 0.5 > 0.66:
					c = Palette.ASPHALT if fine[i] > 0.45 else Palette.CINDER
				if rust[i] + (1.0 - smoothstep(fr_out, fr_out + 0.05, d)) * 0.42 > 0.83:  # rust washed out of the ring
					c = Palette.RUST if fine[i] > 0.5 else Palette.WOOD_DARK
				if d < fr_out + 0.006 + 0.012 * tone[i]:
					c = Palette.SOOT if fine[i] < 0.55 else Palette.MUD
			elif d > fr_in:  # the iron ring: worn bright on its inner lip, rust outside
				var v := tone[i] * 0.6 + fine[i] * 0.4 + (0.24 if d < fr_in + 0.012 else 0.0)
				c = Palette.STEEL_DARK if v < 0.46 else (Palette.LEAD_GREY if v < 0.56 else (Palette.CONCRETE_DARK if v < 0.72 else Palette.SILICATE_DARK))
				# Water stands on one side of it (the ground falls that way): rust there, bare iron on the other
				if rust[i] + smoothstep(fr_in + 0.01, fr_out, d) * 0.08 + 0.13 * cos(q.angle() - 2.5) > 0.64:
					c = (Palette.RUST if fine[i] > 0.5 else Palette.WOOD_DARK) if fine[i] < 0.86 else Palette.RUST_BRIGHT
				if d > fr_out - 0.004:
					c = c.lerp(Palette.NEAR_BLACK, 0.5)
			else:  # the gap round the lid: packed dirt, a thread of moss
				c = Palette.NEAR_BLACK if fine[i] < 0.62 else (Palette.MOSS if rust[i] > 0.52 else Palette.MUD)
			s.p[i] = c
	# Cracks across the concrete, not evenly spread; one took a corner off and it was filled with tar
	for q: Array in [[0.55, 0.05], [1.9, -0.09], [3.05, 0.12], [4.4, -0.04], [5.55, 0.1]]:
		var a := o + Vector2.from_angle(q[0]) * (fr_out + 0.002)
		var b := o + Vector2.from_angle(float(q[0]) + float(q[1])) * 0.487
		s.line(a, a.lerp(b, 0.5) + Vector2(0.006, -0.005), 0.0017, Palette.NEAR_BLACK, 0.95, 0.0015, 0.4)
		s.line(a.lerp(b, 0.5) + Vector2(0.006, -0.005), b, 0.0013, Palette.NEAR_BLACK, 0.95, 0.0015, 0.4, 0.1)
	for k in 9:
		var a := o + Vector2.from_angle(3.1 + k * 0.045) * s.rng.randf_range(0.425, 0.475)
		s.disc(a.x, a.y, s.rng.randf_range(0.012, 0.022), Palette.SOOT, 1.0, 0.25)
	for a: float in [0.9, 2.75, 4.95]:  # three lugs of the ring, cast with it
		var c := o + Vector2.from_angle(a) * (fr_out - 0.031)
		s.disc(c.x, c.y, 0.0125, Palette.NEAR_BLACK, 0.9)
		s.disc(c.x - 0.001, c.y - 0.0015, 0.0105, Palette.LEAD_GREY)
		s.disc(c.x - 0.003, c.y - 0.004, 0.004, Palette.CONCRETE, 0.9, 0.3)
	lid_on(s, o, float(cfg["lid"]["r"]))
	return s

func _under() -> Sheet:  # nobody ever painted it: brown scale, a cross of ribs, white lime where the damp dried
	var s := _s(UNDER, 175.0, 2)
	Strip._tone(s, [Palette.RUST, Palette.MUD, Palette.SOOT, Palette.RUST], 0.07)
	var m := UNDER.size.x * 0.5 / 175.0
	for k in 4:
		var d := Vector2.from_angle(PI * 0.25 * k + 0.1)
		var side := d.orthogonal() * 0.013
		s.line(Vector2(m, m) - d * 0.3 + side, Vector2(m, m) + d * 0.3 + side, 0.004, Palette.NEAR_BLACK, 0.9)
		s.line(Vector2(m, m) - d * 0.3, Vector2(m, m) + d * 0.3, 0.011, Palette.RUST, 1.0, 0.0, 0.2)
		s.line(Vector2(m, m) - d * 0.3 - side * 0.7, Vector2(m, m) + d * 0.3 - side * 0.7, 0.002, Palette.RUST_BRIGHT, 0.8, 0.0, 0.2, 0.2)
	Strip._soil(s, Palette.CONCRETE, 0.7, 0.05, 3, 0.36, func(u: float, v: float) -> float: return 0.75 - Vector2(u - 0.6, v - 0.4).length())
	return s

func _break() -> Sheet:  # cast iron broken across: grey and grainy, darker skin top and bottom, one old rusty flaw in it
	var s := _s(BREAK, 350.0, 3)
	Strip._tone(s, [Palette.LEAD_GREY, Palette.CONCRETE_DARK, Palette.CONCRETE, Palette.CONCRETE_DARK], 0.012)
	s.disc(0.21, 0.03, 0.02, Palette.RUST, 0.95, 0.5)
	s.rect(0, 0, 0.32, 0.007, Palette.STEEL_DARK, 0.95)
	s.rect(0, 0.063, 0.32, 0.007, Palette.SOOT, 0.95)
	s.grain(0.1)
	return s

func _edge() -> Sheet:  # the rim: rubbed at the top, rust in runs below, sand baked on
	var s := _s(EDGE, 262.0, 4)
	Strip._tone(s, [Palette.STEEL_DARK, Palette.RUST, Palette.SOOT, Palette.LEAD_GREY], 0.06)
	s.rect(0, 0, 2.0, 0.008, Palette.CONCRETE_DARK, 0.8)
	Strip._soil(s, Palette.RUST_BRIGHT, 0.8, 0.03, 2, 0.3, func(_u: float, v: float) -> float: return 0.35 + 0.25 * v)
	Strip._soil(s, Palette.MUD, 0.9, 0.05, 3, 0.3, func(_u: float, v: float) -> float: return 0.15 + 0.5 * v)
	return s

# ---- the shaft ----

func _wall() -> Sheet:  # a cast concrete ring on top, sooty brick under it, damp; one long green-black leak
	var cfg: Dictionary = GameData.load_data("manhole")["MANHOLE"]["shaft"]
	var s := _s(WALL, WALL.size.y / float(cfg["deep"]), 5)
	var wide := s.w / s.ppm
	var tone := s.noise(0.14, 1)
	var fine := s.noise(0.02, 2)
	var damp := s.noise(0.18, 3, Vector2(1.0, 2.4))
	var brick := Vector2(wide / 8.0, 0.0775)
	for y in s.h:
		for x in s.w:
			var i := y * s.w + x
			var q := Vector2(x + 0.5, y + 0.5) / s.ppm
			var c: Color
			if q.y < 0.235 + 0.008 * tone[i]:
				var v := tone[i] * 0.7 + fine[i] * 0.4
				c = Palette.CONCRETE_DARK if v < 0.52 else (Palette.SILICATE_DARK if v < 0.64 else Palette.CONCRETE)
				if absf(q.y - 0.115 - 0.004 * sin(q.x * 9.0)) < 0.004:
					c = Palette.SOOT  # where the shuttering met
			else:
				var row := floori((q.y - 0.24) / brick.y)
				var g := Vector2(q.x / brick.x + 0.5 * (row % 2), (q.y - 0.24) / brick.y)
				var f := Vector2(g.x - floorf(g.x), g.y - floorf(g.y))
				var one := hash(Vector2i(posmod(floori(g.x), 8), row)) % 100
				c = Palette.BRICK_DARK if one < 45 else (Palette.BRICK_SOOT if one < 78 else Palette.BRICK)
				if fine[i] > 0.62:
					c = Palette.BRICK_SOOT
				if f.x < 0.055 or f.y < 0.15:
					c = Palette.MORTAR_GREY if fine[i] > 0.45 else Palette.MORTAR_DARK
				if one > 92 and f.x > 0.1 and f.y > 0.2:
					c = Palette.SOOT  # a brick fell out
			if damp[i] + q.y * 0.12 > 0.58:
				c = c.lerp(Palette.SOOT, 0.55)
			if damp[i] > 0.66 and fine[i] > 0.5:
				c = Palette.MOSS
			s.p[i] = c
	for q: Array in [[0.3, 0.02, 0.7, 0.03], [0.96, 0.0, 0.95, 0.05], [1.45, 0.05, 0.5, 0.025]]:
		s.run(float(q[0]) * wide / 1.78, q[1], q[2], q[3], Palette.SOOT, 0.85)
	s.run(1.0 * wide / 1.78, 0.03, 0.6, 0.015, Palette.MOSS, 0.8)
	for k in 14:  # rust washed down from the ledge, lime below the concrete
		s.run(s.rng.randf() * wide, 0.0, s.rng.randf_range(0.04, 0.2), 0.012, Palette.RUST, 0.85)
		s.run(s.rng.randf() * wide, 0.235, s.rng.randf_range(0.03, 0.14), 0.01, Palette.WHITEWASH_DARK, 0.5)
	return s

func _iron() -> Sheet:
	var s := _s(IRON, 214.0, 6)
	Strip._tone(s, [Palette.RUST, Palette.MUD, Palette.WOOD_DARK, Palette.STEEL_DARK, Palette.RUST], 0.05)
	Strip._soil(s, Palette.RUST_BRIGHT, 0.7, 0.03, 2, 0.4, func(_u: float, _v: float) -> float: return 0.33)
	s.grain(0.1)
	return s
