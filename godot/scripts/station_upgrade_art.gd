# Painter of what level 2 brings to the stove and the stripping bench (#1050): the brick stove (stove.png) and the hand-cranked
# wire stripper (stripper.png). Same brush and rules as bench_art.gd. Baked by tools/bake_station_upgrades.gd to materials/stations/.
extends RefCounted

const Bench := preload("res://scripts/bench_art.gd")
const Strip := preload("res://scripts/strip_bench_art.gd")
const Sheet := Bench.Sheet

const DIR := "res://materials/stations/"
const NAMES := ["stove", "stripper"]
const SIZE := {"stove": Vector2i(512, 512), "stripper": Vector2i(256, 256)}

# stove.png, 330 pixels to a metre of brick
const FRONT := Rect2i(0, 0, 240, 332)
const SIDE := Rect2i(242, 0, 222, 332)
const TOP := Rect2i(0, 334, 240, 160)
const FLUE := Rect2i(242, 334, 170, 176)
const IRON := Rect2i(414, 334, 98, 80)
const BRICKS := Rect2i(414, 416, 98, 96)

# stripper.png
const CAST := Rect2i(0, 0, 128, 100)
const STEEL := Rect2i(130, 0, 126, 60)
const ROLLER := Rect2i(130, 62, 126, 40)
const WOOD := Rect2i(130, 104, 60, 40)
const SHEATH := Rect2i(0, 102, 128, 20)
const COPPER := Rect2i(0, 124, 128, 14)
const GEAR := Rect2i(192, 104, 64, 64)
const THREAD := Rect2i(0, 140, 128, 20)

const INKS := {
	"stove": [Palette.NEAR_BLACK, Palette.FOG_CELLAR, Palette.SOOT, Palette.MUD, Palette.BRICK_SOOT, Palette.BRICK_DARK, Palette.BRICK, Palette.BRICK_LIGHT, Palette.OXIDE_RED, Palette.MORTAR_DARK, Palette.MORTAR_GREY,
		Palette.CONCRETE_DARK, Palette.CONCRETE, Palette.DIRT, Palette.WALLPAPER_DARK, Palette.LEAD_GREY, Palette.STEEL_DARK, Palette.RUST, Palette.RUST_BRIGHT, Palette.WHITEWASH_DARK],
	"stripper": [Palette.NEAR_BLACK, Palette.SOOT, Palette.STEEL_DARK, Palette.LEAD_GREY, Palette.CONCRETE_DARK, Palette.CONCRETE, Palette.ALUMINIUM, Palette.RUST, Palette.RUST_BRIGHT, Palette.OIL_GREEN_DARK, Palette.LOCO_GREEN,
		Palette.PAINT_GREEN_FADED, Palette.WOOD_DARK, Palette.WOOD, Palette.VARNISH, Palette.COPPER_DARK, Palette.CABLE_BLACK, Palette.FELT_GREY, Palette.WHITEWASH_DARK],
}

static func paint(n: String) -> Image:
	var me: RefCounted = (load("res://scripts/station_upgrade_art.gd") as GDScript).new()
	var size: Vector2i = SIZE[n]
	var out := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	out.fill(Palette.SOOT)
	for q: Array in me.call("_" + n):
		out.blit_rect((q[1] as Sheet).image(), Rect2i(Vector2i.ZERO, (q[0] as Rect2i).size), (q[0] as Rect2i).position)
	return Bench.few_colours(out, INKS[n])

static func _s(r: Rect2i, ppm: float, own: int) -> Sheet:
	return Bench._s(r, ppm, 10800 + own)

static func _m(r: Rect2i, ppm: float, tones: Array, rust: float, own: int, chips := 0.0) -> Sheet:
	var s := _s(r, ppm, own)
	Bench.metal(s, tones, rust, Palette.RUST, chips)
	return s

# ---- the brick stove ----

func _stove() -> Array:
	var tin := _m(FLUE, 330.0, [Palette.LEAD_GREY, Palette.CONCRETE_DARK, Palette.CONCRETE, Palette.LEAD_GREY], 0.45, 4)
	tin.rect(0.10, 0, 0.006, 0.54, Palette.SOOT, 0.8)  # the folded seam up its back
	tin.rect(0.106, 0, 0.004, 0.54, Palette.CONCRETE, 0.5)
	for y: float in [0.17, 0.36]:
		tin.rect(0, y, 0.52, 0.005, Palette.SOOT, 0.8)
		for k in 7:
			tin.run(tin.rng.randf() * 0.5, y, tin.rng.randf_range(0.04, 0.12), 0.012, Palette.RUST, 0.8)
	Strip._soil(tin, Palette.SOOT, 0.85, 0.08, 9, 0.2, func(_u: float, v: float) -> float: return 0.25 + 0.6 * v)
	return [[FRONT, _bricks(FRONT, 1, true)], [SIDE, _bricks(SIDE, 2, false)], [TOP, _plate()], [FLUE, tin], [IRON, _m(IRON, 330.0, [Palette.STEEL_DARK, Palette.LEAD_GREY, Palette.STEEL_DARK], 0.65, 5)], [BRICKS, _bricks(BRICKS, 6, true)]]

# Second-hand brick laid in clay by a man who is no mason: courses that wander, wide joints pressed out, some bricks from another
# wall still in their whitewash. Soot fans up over the fire door, heat cracks run from its corners, ash and damp at the foot.
func _bricks(r: Rect2i, own: int, door: bool) -> Sheet:
	var s := _s(r, 330.0, own)
	var h := 0.077
	var wide := Bench._w(s)
	var high := Bench._h(s)
	var fine := s.noise(0.012, 5)
	for y in s.h:
		for x in s.w:
			var xm := x / s.ppm
			var ym := y / s.ppm + 0.005 * sin(xm * 9.0 + own) + 0.004 * sin(xm * 23.0 + y * 0.01)
			var row := int(ym / h)
			var at := xm + (0.115 if row % 2 else 0.0) + 0.018 * sin(row * 2.7 + own)
			var brick := int(at / 0.23)
			var u := fposmod(at, 0.23)
			var v := fposmod(ym, h)
			var rag := (fine[y * s.w + x] - 0.5) * 0.012
			var k := absf(fposmod(sin(brick * 127.1 + row * 311.7 + own * 17.0) * 43758.5, 1.0))
			var c := Palette.BRICK if k < 0.34 else (Palette.BRICK_DARK if k < 0.62 else (Palette.OXIDE_RED if k < 0.76 else (Palette.BRICK_SOOT if k < 0.9 else Palette.BRICK_LIGHT)))
			if u < 0.013 + rag or v < 0.013 + rag:
				c = Palette.NEAR_BLACK if v < 0.006 or u < 0.006 else (Palette.MUD if fine[y * s.w + x] > 0.45 or door else Palette.DIRT)
			elif v < 0.019 + rag:
				c = c.lerp(Palette.BRICK_LIGHT, 0.4)
			elif v > h - 0.006 + rag:
				c = c.lerp(Palette.SOOT, 0.6)
			elif k > 0.93 and fine[y * s.w + x] > 0.4:
				c = Palette.WHITEWASH_DARK  # from another wall
			if door:  # the fire light falls straight on it: years of smoke, or it would glow
				c = c.lerp(Palette.FOG_CELLAR, 0.5)
			s.p[y * s.w + x] = c.lerp(Palette.SOOT, clampf(s.rng.randf_range(-0.1, 0.22) + (0.5 - fine[y * s.w + x]) * 0.7, 0.0, 1.0))
	for k in 16:  # corners knocked off
		var o := Vector2(s.rng.randf() * wide, s.rng.randf() * high)
		s.disc(o.x, o.y, s.rng.randf_range(0.005, 0.014), Palette.BRICK_SOOT, 0.8, 0.5)
		s.disc(o.x + 0.003, o.y + 0.004, 0.005, Palette.BRICK_LIGHT, 0.7, 0.5)
	if door:
		Strip._soil(s, Palette.FOG_CELLAR, 0.9, 0.05, 6, 0.16, func(u: float, v: float) -> float: return clampf(1.1 - absf(u - 0.5) * (1.2 + v * 2.4) - maxf(0.0, v - 0.35) * 2.4, 0.0, 1.0), Vector2(1.3, 1.0))
		for c: Array in [[0.24, 0.39, 0.42, -2.0], [0.49, 0.40, 0.35, -0.9], [0.25, 0.8, 0.2, 1.9]]:
			s.crack(c[0], c[1], c[2], c[3], Palette.NEAR_BLACK, 0.95)
	else:
		Strip._soil(s, Palette.FOG_CELLAR, 0.85, 0.12, 6, 0.24, func(_u: float, v: float) -> float: return 0.75 - 0.7 * v)
		s.crack(wide * 0.6, 0.0, 0.6, 1.5, Palette.NEAR_BLACK, 0.95)
	Strip._soil(s, Palette.MUD, 0.85, 0.08, 7, 0.16, func(_u: float, v: float) -> float: return v * v * 0.85)
	Strip._soil(s, Palette.CONCRETE_DARK, 0.45, 0.05, 8, 0.4, func(_u: float, v: float) -> float: return 0.75 * v)
	s.grain(0.06)
	return s

func _plate() -> Sheet:  # the hob: a slab of cast iron with rings, red-brown where it was hot, a boiled-over tide
	var s := _s(TOP, 330.0, 3)
	Bench.metal(s, [Palette.STEEL_DARK, Palette.SOOT, Palette.LEAD_GREY, Palette.STEEL_DARK], 0.5)
	for q: Array in [[0.10, Palette.NEAR_BLACK], [0.094, Palette.LEAD_GREY], [0.145, Palette.NEAR_BLACK], [0.139, Palette.LEAD_GREY]]:
		for k in 300:
			s.disc(0.42 + cos(TAU * k / 300.0) * float(q[0]), 0.24 + sin(TAU * k / 300.0) * float(q[0]), 0.0018, q[1], 0.75)
	Strip._soil(s, Palette.RUST_BRIGHT, 0.6, 0.03, 6, 0.34, func(u: float, v: float) -> float: return 0.9 - Vector2((u - 0.4) * 1.5, v - 0.5).length() * 1.6)
	Strip._soil(s, Palette.CONCRETE_DARK, 0.6, 0.04, 7, 0.36, func(u: float, _v: float) -> float: return 0.8 - u * 0.7)
	s.edge_wear(Palette.LEAD_GREY, 0.7, 0.006, 8)
	return s

# ---- the stripper ----

func _stripper() -> Array:
	# faded green, light enough to stand out from the bench (#1050): bare at the edges, greasy low down, not mottled all over
	var cast := _s(CAST, 900.0, 21)
	Strip._tone(cast, [Palette.PAINT_GREEN_FADED, Palette.LOCO_GREEN, Palette.PAINT_GREEN_FADED, Palette.PAINT_GREEN_FADED], 0.05)
	Strip._soil(cast, Palette.RUST, 0.85, 0.012, 42, 0.40, func(u: float, v: float) -> float: return 0.1 + 0.9 * maxf(absf(u - 0.5), absf(v - 0.5)))
	Strip._soil(cast, Palette.SOOT, 0.7, 0.03, 9, 0.30, func(_u: float, v: float) -> float: return 0.2 + 0.5 * v)
	cast.scratches(0, 0, 0.14, 0.11, 45, Palette.CONCRETE, 0.55, 0.012)
	cast.edge_wear(Palette.CONCRETE, 0.7, 0.004, 45)
	cast.grain(0.05)
	var roller := _s(ROLLER, 900.0, 23)
	for y in roller.h:
		for x in roller.w:
			roller.p[y * roller.w + x] = [Palette.NEAR_BLACK, Palette.LEAD_GREY, Palette.CONCRETE, Palette.CONCRETE_DARK][int(x + y * 0.4) % 4]
	Strip._soil(roller, Palette.RUST, 0.8, 0.015, 2, 0.3, func(_u: float, v: float) -> float: return 0.3 + 0.8 * absf(v - 0.5))
	Strip._soil(roller, Palette.SOOT, 0.7, 0.01, 3, 0.34, func(_u: float, _v: float) -> float: return 0.5)
	var wood := _s(WOOD, 900.0, 24)
	Strip._wood(wood, [Palette.WOOD_DARK, Palette.WOOD, Palette.VARNISH], 2)
	Strip._soil(wood, Palette.SOOT, 0.7, 0.015, 3, 0.26, func(_u: float, _v: float) -> float: return 0.6)
	var sheath := _s(SHEATH, 900.0, 25)
	Strip._tone(sheath, [Palette.CABLE_BLACK, Palette.NEAR_BLACK, Palette.FELT_GREY, Palette.CABLE_BLACK], 0.02)
	sheath.scratches(0, 0, 0.14, 0.02, 40, Palette.CONCRETE_DARK, 0.7, 0.02)
	var copper := _s(COPPER, 900.0, 26)
	for y in copper.h:
		for x in copper.w:
			copper.p[y * copper.w + x] = [Palette.COPPER_DARK, Palette.RUST_BRIGHT, Palette.COPPER_DARK, Palette.RUST][int(x * 0.5 + y) % 4]
	var gear := _m(GEAR, 900.0, [Palette.LEAD_GREY, Palette.CONCRETE_DARK, Palette.LEAD_GREY], 0.55, 27)
	for k in 24:
		var a := TAU * k / 24.0
		gear.line(Vector2(0.0355, 0.0355) + Vector2.from_angle(a) * 0.029, Vector2(0.0355, 0.0355) + Vector2.from_angle(a) * 0.036, 0.0012, Palette.NEAR_BLACK, 0.95)
	for k in 5:
		var q := Vector2(0.0355, 0.0355) + Vector2.from_angle(TAU * k / 5.0) * 0.017
		gear.disc(q.x, q.y, 0.0055, Palette.NEAR_BLACK)
	gear.disc(0.0355, 0.0355, 0.004, Palette.CONCRETE)
	var thread := _s(THREAD, 900.0, 28)
	for y in thread.h:
		for x in thread.w:
			thread.p[y * thread.w + x] = [Palette.SOOT, Palette.CONCRETE_DARK, Palette.CONCRETE][y % 3]
	Strip._soil(thread, Palette.RUST, 0.7, 0.012, 2, 0.32, func(_u: float, _v: float) -> float: return 0.5)
	return [[CAST, cast], [STEEL, _m(STEEL, 900.0, [Palette.LEAD_GREY, Palette.CONCRETE_DARK, Palette.CONCRETE], 0.45, 22)], [ROLLER, roller], [WOOD, wood], [SHEATH, sheath], [COPPER, copper], [GEAR, gear], [THREAD, thread]]
