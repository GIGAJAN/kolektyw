# Painter of the torch and anvil (#1050): the anvil on its elm block with bottles, torch, hammer, hood and grinder (anvil.png), the
# scrap that is worked on it (scrap.png), the corner behind (wall.png). Same brush and rules as bench_art.gd. Baked by
# tools/bake_scrap.gd to materials/scrap/. Rects are pixels on the sheet; scrap_model.gd lays shapes on them.
extends RefCounted

const Bench := preload("res://scripts/bench_art.gd")
const Strip := preload("res://scripts/strip_bench_art.gd")
const Sheet := Bench.Sheet

const DIR := "res://materials/scrap/"
const NAMES := ["anvil", "scrap", "wall"]
const SIZE := {"anvil": Vector2i(512, 512), "scrap": Vector2i(512, 512), "wall": Vector2i(512, 274)}

# anvil.png
const BODY := Rect2i(0, 0, 512, 110)      # once round the anvil, from under the face to the foot
const FACE := Rect2i(0, 112, 300, 90)     # the face from above, heel on the left
const HORN := Rect2i(302, 112, 208, 90)
const STUMP := Rect2i(0, 204, 512, 130)
const RINGS := Rect2i(0, 336, 150, 150)
const OXYGEN := Rect2i(152, 336, 120, 138)
const GAS := Rect2i(274, 336, 120, 138)
const MOTOR := Rect2i(152, 476, 110, 36)    # the bench grinder: once round its motor, x round
const STONE := Rect2i(264, 476, 36, 36)     # the face of a grinding wheel
const GRIT := Rect2i(302, 476, 92, 36)      # its running rim
const STEEL := Rect2i(396, 336, 116, 60)
const BRASS := Rect2i(396, 398, 60, 40)
const HANDLE := Rect2i(458, 398, 54, 40)
const HOSE_RED := Rect2i(396, 440, 116, 12)
const HOSE_BLUE := Rect2i(396, 454, 116, 12)
const HOOD := Rect2i(396, 468, 116, 44)
const BAND := Rect2i(0, 488, 150, 12)
const CHAIN := Rect2i(0, 502, 150, 10)

# scrap.png
const PIPE := Rect2i(0, 0, 256, 48)
const IRON := Rect2i(0, 50, 256, 150)     # cast iron under old radiator paint
const RIM := Rect2i(0, 202, 200, 200)
const RIM_SIDE := Rect2i(0, 404, 200, 36)
const RAIL := Rect2i(258, 0, 254, 132)    # x round the profile starting at the running face, y along
const RAIL_END := Rect2i(258, 134, 90, 90)
const CAN_TOP := Rect2i(350, 134, 90, 90)
const DARK := Rect2i(442, 134, 70, 90)
const CAN := Rect2i(258, 226, 254, 130)
const PLATE := Rect2i(202, 358, 110, 90)
const SACK := Rect2i(314, 358, 198, 100)
const RUST := Rect2i(0, 442, 200, 70)
const STEEL_B := Rect2i(202, 450, 110, 60)
const CAT := Rect2i(314, 460, 198, 52)      # half a converter's shell from outside: x along it, y from seam to seam round its belly
const CAT_IN := Rect2i(202, 204, 54, 48)
const CORE := Rect2i(202, 254, 54, 50)      # broken along its channels
const CORE_END := Rect2i(202, 306, 54, 50)  # and across them: the honeycomb

const INKS := {
	"anvil": [Palette.NEAR_BLACK, Palette.SOOT, Palette.MUD, Palette.STEEL_DARK, Palette.LEAD_GREY, Palette.CONCRETE_DARK, Palette.CONCRETE, Palette.ALUMINIUM, Palette.RUST, Palette.RUST_BRIGHT,
		Palette.WOOD_DARK, Palette.WOOD, Palette.VARNISH, Palette.WALLPAPER_DARK, Palette.STRAW, Palette.ROBINIA_BARK, Palette.GUARD_OLD_COAT, Palette.GUARD_OLD_CAP_TOP, Palette.OXIDE_RED, Palette.BRICK_DARK,
		Palette.GUARD_BRASS, Palette.CABLE_BLACK, Palette.WHITEWASH_DARK, Palette.GUARD_RIBBON],
	"scrap": [Palette.NEAR_BLACK, Palette.SOOT, Palette.MUD, Palette.STEEL_DARK, Palette.LEAD_GREY, Palette.CONCRETE_DARK, Palette.CONCRETE, Palette.ALUMINIUM, Palette.RUST, Palette.RUST_BRIGHT,
		Palette.BRICK_DARK, Palette.WOOD_DARK, Palette.WALLPAPER_DARK, Palette.WALLPAPER, Palette.WHITEWASH_DARK, Palette.PAINT_GREEN_FADED, Palette.GUARD_GREEN, Palette.DIRT, Palette.SILICATE, Palette.WHITEWASH_LIGHT,
		Palette.GUARD_OLD_CAP_CROWN, Palette.CINDER],
	"wall": [Palette.NEAR_BLACK, Palette.FOG_CELLAR, Palette.SOOT, Palette.BRICK_SOOT, Palette.BRICK_DARK, Palette.OXIDE_RED, Palette.MORTAR_DARK, Palette.CONCRETE_DARK, Palette.WHITEWASH_DARK, Palette.SILICATE_DARK,
		Palette.RUST, Palette.WOOD_DARK, Palette.CINDER, Palette.MUD],
}

static func paint(n: String) -> Image:
	var me: RefCounted = (load("res://scripts/scrap_art.gd") as GDScript).new()
	var size: Vector2i = SIZE[n]
	var out := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	out.fill(Palette.SOOT)
	for q: Array in me.call("_" + n):
		out.blit_rect((q[1] as Sheet).image(), Rect2i(Vector2i.ZERO, (q[0] as Rect2i).size), (q[0] as Rect2i).position)
	return Bench.few_colours(out, INKS[n])

static func _s(r: Rect2i, ppm: float, own: int) -> Sheet:
	return Bench._s(r, ppm, 10700 + own)

static func _m(r: Rect2i, ppm: float, tones: Array, rust: float, own: int, chips := 0.0) -> Sheet:
	var s := _s(r, ppm, own)
	Bench.metal(s, tones, rust, Palette.RUST, chips)
	return s

const BLACK_IRON := [Palette.STEEL_DARK, Palette.SOOT, Palette.LEAD_GREY, Palette.STEEL_DARK]

# ---- the anvil ----

func _anvil() -> Array:
	return [[BODY, _body()], [FACE, _face()], [HORN, _horn()], [STUMP, _stump()], [RINGS, _rings()],
		[OXYGEN, _bottle([Palette.GUARD_OLD_COAT, Palette.GUARD_OLD_CAP_TOP, Palette.GUARD_OLD_COAT], "КИСЛОРОД", 5)], [GAS, _bottle([Palette.OXIDE_RED, Palette.BRICK_DARK, Palette.OXIDE_RED, Palette.BRICK_DARK], "ПРОПАН", 6)],
		[STEEL, _m(STEEL, 500.0, [Palette.STEEL_DARK, Palette.LEAD_GREY, Palette.CONCRETE_DARK], 0.6, 7)], [BRASS, _brass()], [HANDLE, _handle()], [HOSE_RED, _hose(Palette.BRICK_DARK, 9)], [HOSE_BLUE, _hose(Palette.GUARD_OLD_COAT, 10)],
		[MOTOR, _motor()], [STONE, _stone()], [GRIT, _grit()], [HOOD, _hood()], [BAND, _m(BAND, 300.0, [Palette.STEEL_DARK, Palette.LEAD_GREY, Palette.RUST], 0.7, 12)], [CHAIN, _m(CHAIN, 500.0, [Palette.RUST, Palette.LEAD_GREY, Palette.STEEL_DARK], 0.7, 13)]]

func _body() -> Sheet:  # forged black iron: hammer marks, rust deepest in the waist where nobody touches it, the makers' weight mark
	var s := _s(BODY, 500.0, 1)
	Strip._tone(s, BLACK_IRON, 0.05, Vector2(1.5, 1.0))
	for k in 260:
		var o := Vector2(s.rng.randf() * 1.02, s.rng.randf() * 0.22)
		s.disc(o.x, o.y, s.rng.randf_range(0.003, 0.009), [Palette.LEAD_GREY, Palette.NEAR_BLACK, Palette.RUST][k % 3], 0.22, 0.4)
	Strip._soil(s, Palette.RUST, 0.8, 0.03, 2, 0.3, func(_u: float, v: float) -> float: return 0.3 + 0.55 * v)
	Strip._soil(s, Palette.RUST_BRIGHT, 0.6, 0.012, 3, 0.4, func(_u: float, v: float) -> float: return 0.25 + 0.45 * v)
	for k in 16:
		s.run(s.rng.randf() * 1.0, 0.03 + s.rng.randf() * 0.05, s.rng.randf_range(0.03, 0.09), 0.007, Palette.RUST_BRIGHT, 0.5)
	s.rect(0.0, 0.0, 1.02, 0.007, Palette.CONCRETE, 0.55)  # the face's edge, rubbed bright, chipped
	for k in 22:
		s.disc(s.rng.randf() * 1.02, 0.002, s.rng.randf_range(0.003, 0.009), Palette.NEAR_BLACK if k % 2 else Palette.STEEL_DARK, 0.9, 0.4)
	for x: float in [0.60, 0.1]:
		Bench._word(s, "83 КГ", x, 0.075, 0.013, 0.024, Palette.NEAR_BLACK, 0.0016, 0.8)
		Bench._word(s, "83 КГ", x + 0.002, 0.077, 0.013, 0.024, Palette.CONCRETE_DARK, 0.0, 0.8)
	s.scratches(0, 0, 1.02, 0.05, 90, Palette.CONCRETE, 0.45, 0.03)
	Strip._soil(s, Palette.SOOT, 0.7, 0.05, 5, 0.3, func(_u: float, v: float) -> float: return 0.2 + 0.5 * absf(v - 0.45))
	s.grain(0.07)
	return s

func _face() -> Sheet:  # polished by fifty years of blows in the middle, brown at the ends; the square hole and the round one
	var s := _s(FACE, 750.0, 2)
	Strip._tone(s, [Palette.LEAD_GREY, Palette.CONCRETE_DARK, Palette.CONCRETE, Palette.CONCRETE_DARK], 0.06, Vector2(3.0, 1.0))
	s.wash(Palette.ALUMINIUM, 0.55, func(u: float, v: float) -> float: return 1.0 - Vector2((u - 0.56) * 2.4, (v - 0.5) * 2.0).length())
	Strip._soil(s, Palette.RUST, 0.85, 0.03, 2, 0.28, func(u: float, v: float) -> float: return 0.05 + 1.1 * maxf(absf(u - 0.56), absf(v - 0.5) * 0.9))
	Strip._soil(s, Palette.STEEL_DARK, 0.7, 0.02, 3, 0.32, func(u: float, v: float) -> float: return 0.2 + 0.8 * maxf(absf(u - 0.56), absf(v - 0.5)))
	for k in 60:  # dents, each with a light lip
		var o := Vector2(clampf(0.22 + s.rng.randfn(0.0, 0.08), 0.01, 0.39), 0.02 + s.rng.randf() * 0.08)
		var r := s.rng.randf_range(0.001, 0.0042)
		s.disc(o.x, o.y, r, Palette.LEAD_GREY, 0.7, 0.3)
		s.disc(o.x + r * 0.5, o.y + r * 0.6, r * 0.5, Palette.ALUMINIUM, 0.7)
	s.scratches(0.02, 0.0, 0.38, 0.12, 110, Palette.ALUMINIUM, 0.6, 0.03)
	s.scratches(0.02, 0.0, 0.38, 0.12, 60, Palette.STEEL_DARK, 0.7, 0.03)
	for q: Array in [[0.052, 0.047, 0.0125], [0.052, 0.077, 0.0]]:
		if float(q[2]) > 0.0:  # the hardy hole
			s.rect(q[0] - 0.014, q[1] - 0.014, 0.028, 0.028, Palette.RUST, 0.8)
			s.rect(q[0] - 0.0115, q[1] - 0.0115, 0.023, 0.023, Palette.NEAR_BLACK)
			s.lip(q[0] - 0.0125, q[1] - 0.0125, 0.025, 0.025, Palette.NEAR_BLACK, Palette.ALUMINIUM, 0.8)
		else:
			s.disc(q[0] + 0.02, q[1] + 0.012, 0.0075, Palette.RUST, 0.8, 0.2)
			s.disc(q[0] + 0.02, q[1] + 0.012, 0.0055, Palette.NEAR_BLACK)
	for q: Array in [[0.29, 0.0, 0.016], [0.318, 0.004, 0.009], [0.13, 0.12, 0.012], [0.0, 0.06, 0.008]]:  # bites out of the edge
		s.disc(q[0], q[1], q[2], Palette.STEEL_DARK, 1.0, 0.35)
		s.disc(q[0] + 0.002, q[1] + 0.003, float(q[2]) * 0.6, Palette.RUST, 0.9, 0.4)
	for k in 30:  # beads and burns of the torch
		var o := Vector2(0.06 + s.rng.randf() * 0.3, s.rng.randf() * 0.12)
		s.disc(o.x, o.y, 0.0022, Palette.NEAR_BLACK, 0.9, 0.4)
	s.edge_wear(Palette.ALUMINIUM, 0.6, 0.004, 5)
	s.grain(0.06)
	return s

func _horn() -> Sheet:  # x round it (its back in the middle), y from the block to the tip
	var s := _s(HORN, 500.0, 3)
	Strip._tone(s, BLACK_IRON, 0.05)
	s.wash(Palette.CONCRETE, 0.8, func(u: float, v: float) -> float: return 1.25 - absf(u - 0.5) * 4.2 - absf(v - 0.6) * 0.5)
	Strip._soil(s, Palette.RUST, 0.8, 0.025, 2, 0.3, func(u: float, _v: float) -> float: return 0.1 + 1.3 * absf(u - 0.5))
	s.scratches(0.1, 0, 0.2, 0.18, 60, Palette.ALUMINIUM, 0.5, 0.03)
	s.scratches(0, 0, 0.41, 0.18, 50, Palette.NEAR_BLACK, 0.5, 0.02)
	s.grain(0.07)
	return s

func _stump() -> Sheet:  # elm, barked long ago but for a few plates; axe bites, cracks, black where the band sits, wet at the foot
	var s := _s(STUMP, 415.0, 4)
	var big := s.noise(0.03, 1, Vector2(1.0, 7.0))
	var fine := s.noise(0.008, 2, Vector2(1.0, 14.0), 2)
	for i in s.p.size():
		var v := big[i] * 0.6 + fine[i] * 0.55 + s.rng.randf_range(-0.05, 0.05)
		s.p[i] = [Palette.MUD, Palette.WOOD_DARK, Palette.WOOD, Palette.WALLPAPER_DARK, Palette.WOOD][clampi(int((v - 0.25) / 0.6 * 5.0), 0, 4)]
	s.peel([Palette.ROBINIA_BARK, Palette.MUD], 0.72, 0.08, 6, 0.05, 0.32, func(_u: float, v: float) -> float: return 0.12 - 0.3 * absf(v - 0.6))
	for k in 46:  # the axe was tried on it: short slanting cuts, pale inside
		var o := Vector2(s.rng.randf() * 1.23, 0.015 + pow(s.rng.randf(), 1.6) * 0.2)
		var d := Vector2.from_angle(s.rng.randfn(0.35, 0.3)) * s.rng.randf_range(0.015, 0.05)
		s.line(o, o + d, 0.0022, Palette.NEAR_BLACK, 0.9, 0.0008, 0.3)
		s.line(o + Vector2(0.001, 0.0045), o + d + Vector2(0, 0.0045), 0.0014, Palette.STRAW, 0.85, 0.0008, 0.4, 0.15)
	for k in 15:  # splits that run down
		var x := s.rng.randf() * 1.23
		s.line(Vector2(x, 0.0), Vector2(x + s.rng.randf_range(-0.02, 0.02), s.rng.randf_range(0.08, 0.3)), 0.0016, Palette.NEAR_BLACK, 0.95, 0.002, 0.5)
	s.rect(0.0, 0.05, 1.23, 0.008, Palette.NEAR_BLACK, 0.7)
	for k in 9:
		s.run(s.rng.randf() * 1.23, 0.085, s.rng.randf_range(0.03, 0.12), 0.012, Palette.RUST, 0.7)
	Strip._soil(s, Palette.SOOT, 0.75, 0.05, 7, 0.26, func(_u: float, v: float) -> float: return 0.65 - 0.5 * v)
	Strip._soil(s, Palette.MUD, 0.9, 0.05, 8, 0.2, func(_u: float, v: float) -> float: return v * v * 1.05)
	s.grain(0.07)
	return s

func _rings() -> Sheet:  # its top: growth rings off centre, radial splits, axe cuts, scale and burns round the anvil's foot
	var s := _s(RINGS, 370.0, 14)
	Strip._tone(s, [Palette.WOOD, Palette.WALLPAPER_DARK, Palette.WOOD_DARK, Palette.WOOD], 0.05)
	var n := s.noise(0.05, 2)
	for y in s.h:
		for x in s.w:
			var d := Vector2(x / s.ppm - 0.18, y / s.ppm - 0.225).length() + (n[y * s.w + x] - 0.5) * 0.02
			if int(d * 150.0) % 2 == 0:
				s.mix(x, y, Palette.WOOD_DARK, 0.45)
	for k in 9:
		var a := k * 0.7 + s.rng.randf() * 0.4
		s.line(Vector2(0.18, 0.225) + Vector2.from_angle(a) * 0.03, Vector2(0.18, 0.225) + Vector2.from_angle(a + 0.1) * s.rng.randf_range(0.12, 0.23), 0.0022, Palette.NEAR_BLACK, 0.95, 0.002, 0.5)
	for k in 34:
		var o := Vector2.from_angle(s.rng.randf() * TAU) * s.rng.randf_range(0.12, 0.19) + Vector2(0.2, 0.2)
		var d := Vector2.from_angle(s.rng.randf() * TAU) * 0.035
		s.line(o, o + d, 0.0018, Palette.NEAR_BLACK, 0.85, 0.0005, 0.2)
		s.line(o + Vector2(0.003, 0.003), o + d + Vector2(0.003, 0.003), 0.0, Palette.STRAW, 0.9)
	Strip._soil(s, Palette.SOOT, 0.8, 0.04, 6, 0.2, func(u: float, v: float) -> float: return 0.95 - Vector2(u - 0.5, v - 0.5).length() * 1.2)
	Strip._soil(s, Palette.RUST, 0.7, 0.02, 7, 0.32, func(u: float, v: float) -> float: return 0.9 - Vector2(u - 0.5, v - 0.5).length() * 1.4)
	s.grain(0.07)
	return s

# Once round, shoulder at the top. The paint is still there (#1050: blotches all over read as camouflage); what is wrong with it has a
# reason: rust runs DOWN from the collar, bare bands where the bottle was rolled on its side and where the chain rubs, mud at the foot.
func _bottle(tones: Array, word: String, own: int) -> Sheet:
	var s := _s(OXYGEN, 188.0, own)
	Strip._tone(s, tones, 0.25, Vector2(1.0, 3.0))
	Strip._soil(s, Palette.SOOT, 0.7, 0.10, 7, 0.27, func(_u: float, v: float) -> float: return 0.55 + 0.2 * v)
	Bench._word(s, word, 0.10, 0.165, 0.036 if word.length() > 6 else 0.046, 0.062, Palette.WHITEWASH_DARK, 0.0042, 0.8)
	for q: Array in [[0.315, 0.020, 0.85], [0.525, 0.030, 1.0], [0.60, 0.012, 0.7]]:  # rolled over stones: bands scuffed to the steel, dark at their edges
		for k in int(float(q[1]) * 2600.0):
			var x := s.rng.randf() * 0.62
			var y := float(q[0]) + s.rng.randfn(0.0, float(q[1]) * 0.55)
			var c: Color = [Palette.LEAD_GREY, Palette.CONCRETE_DARK, Palette.LEAD_GREY, Palette.RUST, Palette.CONCRETE][k % 5]
			s.line(Vector2(x, y), Vector2(x + s.rng.randf_range(0.03, 0.16), y + s.rng.randfn(0.0, 0.002)), 0.0, c, 0.85 * float(q[2]), 0.001, 0.0, 0.25)
	for k in 70:  # knocks: short bare nicks, most of them on the shoulder
		var o := Vector2(s.rng.randf() * 0.62, 0.03 + 0.6 * pow(s.rng.randf(), 1.8))
		s.line(o, o + Vector2(s.rng.randf_range(-0.012, 0.012), s.rng.randf_range(0.004, 0.016)), 0.0, Palette.CONCRETE_DARK, 0.75)
	s.rect(0.0, 0.0, 0.7, 0.028, Palette.RUST, 0.9)  # the collar's ring, where water stands
	s.rect(0.0, 0.028, 0.7, 0.006, Palette.SOOT, 0.7)
	for k in 44:  # and from there it runs down, a few long ones, many short
		var far := 0.44 if k % 6 == 0 else 0.0
		s.run(s.rng.randf() * 0.63, 0.02, s.rng.randf_range(0.05, 0.19) + far * s.rng.randf_range(0.6, 1.0), 0.030 if far > 0.0 else 0.018, Palette.RUST, 0.95)
		if k % 2 == 0:
			s.run(s.rng.randf() * 0.63, 0.02, s.rng.randf_range(0.04, 0.22), 0.010, Palette.RUST_BRIGHT, 0.7)
	for k in 9:
		s.run(s.rng.randf() * 0.63, 0.53, s.rng.randf_range(0.05, 0.15), 0.012, Palette.RUST, 0.7)
	Strip._soil(s, Palette.MUD, 0.9, 0.05, 8, 0.2, func(_u: float, v: float) -> float: return pow(v, 5.0) * 1.15)
	s.grain(0.05)
	return s

func _motor() -> Sheet:  # grey-blue hammer paint, vents at both ends, a tin plate nobody can read, black with oil and grinding dust below
	var s := _s(MOTOR, 340.0, 16)
	Strip._tone(s, [Palette.GUARD_OLD_CAP_TOP, Palette.GUARD_OLD_COAT, Palette.GUARD_OLD_CAP_TOP], 0.05)
	for k in 26:
		var x := 0.006 + k * 0.0125
		for q: Vector2 in [Vector2(0.010, 0.026), Vector2(0.080, 0.096)]:
			s.line(Vector2(x, q.x), Vector2(x, q.y), 0.0, Palette.NEAR_BLACK, 0.9)
	s.rect(0.0, 0.034, 0.33, 0.003, Palette.SOOT, 0.7)
	s.rect(0.0, 0.071, 0.33, 0.003, Palette.SOOT, 0.7)
	for x: float in [0.05, 0.21]:
		s.rect(x, 0.043, 0.044, 0.022, Palette.CONCRETE, 0.9)
		s.rect(x + 0.006, 0.048, 0.03, 0.003, Palette.SOOT, 0.7)
		s.rect(x + 0.006, 0.056, 0.02, 0.003, Palette.SOOT, 0.7)
	Strip._soil(s, Palette.RUST, 0.8, 0.02, 4, 0.36, func(_u: float, v: float) -> float: return 0.3 + 1.1 * absf(v - 0.5))
	Strip._soil(s, Palette.SOOT, 0.7, 0.03, 5, 0.34, func(_u: float, _v: float) -> float: return 0.5)
	s.grain(0.05)
	return s

func _stone() -> Sheet:  # a grinding wheel from the side: grey grit, the rest of a paper label, a big washer and its nut
	var s := _s(STONE, 230.0, 17)
	Strip._tone(s, [Palette.CONCRETE_DARK, Palette.CONCRETE, Palette.LEAD_GREY, Palette.CONCRETE_DARK], 0.02)
	var mid := Vector2(0.078, 0.078)
	for y in s.h:
		for x in s.w:
			var d := (Vector2(x + 0.5, y + 0.5) / s.ppm - mid)
			var r := d.length()
			var c := s.p[y * s.w + x]
			if r > 0.066:
				c = Palette.LEAD_GREY if s.rng.randf() < 0.75 else Palette.RUST
			elif r > 0.030 and r < 0.046 and fposmod(d.angle(), TAU) > 1.1:
				c = Palette.WALLPAPER_DARK if s.rng.randf() < 0.8 else Palette.OXIDE_RED
			elif r < 0.028:
				c = Palette.STEEL_DARK if r > 0.023 else Palette.RUST
				if r < 0.011:
					c = Palette.CONCRETE_DARK if r > 0.004 else Palette.NEAR_BLACK
			s.p[y * s.w + x] = c
	return s

func _grit() -> Sheet:
	var s := _s(GRIT, 230.0, 18)
	Strip._tone(s, [Palette.LEAD_GREY, Palette.CONCRETE_DARK, Palette.CONCRETE, Palette.CONCRETE_DARK], 0.012)
	for k in 9:  # grooves worn by screwdrivers and knives
		var y := s.rng.randf_range(0.03, 0.12)
		s.line(Vector2(0, y), Vector2(0.4, y), 0.0, Palette.LEAD_GREY, 0.6, 0.001, 0.0, 0.2)
	Strip._soil(s, Palette.RUST, 0.6, 0.03, 4, 0.4, func(_u: float, _v: float) -> float: return 0.5)
	s.grain(0.08)
	return s

func _brass() -> Sheet:
	var s := _m(BRASS, 600.0, [Palette.WALLPAPER_DARK, Palette.GUARD_BRASS, Palette.STRAW], 0.0, 8)
	Strip._soil(s, Palette.SOOT, 0.8, 0.02, 3, 0.3, func(u: float, _v: float) -> float: return 0.75 - 0.6 * u)
	return s

func _handle() -> Sheet:
	var s := _s(HANDLE, 300.0, 15)
	Strip._wood(s, [Palette.WOOD_DARK, Palette.WOOD, Palette.VARNISH, Palette.WALLPAPER_DARK], 2)
	Strip._soil(s, Palette.SOOT, 0.7, 0.03, 3, 0.26, func(u: float, _v: float) -> float: return 0.8 - absf(u - 0.7))
	s.scratches(0, 0, 0.18, 0.13, 20, Palette.NEAR_BLACK, 0.7, 0.03)
	return s

func _hose(tone: Color, own: int) -> Sheet:  # rubber gone hard: cracks across it, grey dust in them, a wrap of tape
	var s := _s(HOSE_RED, 200.0, own)
	Strip._tone(s, [Palette.CABLE_BLACK, tone, tone, Palette.SOOT], 0.05)
	for k in 34:
		var x := s.rng.randf() * 0.58
		s.line(Vector2(x, 0), Vector2(x + 0.006, 0.06), 0.0, Palette.NEAR_BLACK if k % 5 else Palette.WHITEWASH_DARK, 0.6, 0.002, 0.0, 0.3)
	s.rect(0.24, 0.0, 0.05, 0.06, Palette.CABLE_BLACK, 0.9)
	Strip._soil(s, Palette.MUD, 0.7, 0.03, 2, 0.3, func(_u: float, _v: float) -> float: return 0.55)
	return s

func _hood() -> Sheet:  # roof tin bent over the edge of a bench: seams, rivets, soot inside and out
	var s := _s(HOOD, 180.0, 11)
	Strip._tone(s, [Palette.LEAD_GREY, Palette.CONCRETE_DARK, Palette.CONCRETE, Palette.LEAD_GREY], 0.12, Vector2(1.0, 2.0))
	for x: float in [0.16, 0.33, 0.5]:
		s.rect(x, 0, 0.007, 0.25, Palette.SOOT, 0.7)
		s.rect(x + 0.007, 0, 0.006, 0.25, Palette.CONCRETE, 0.5)
		for y: float in [0.03, 0.1, 0.17, 0.22]:
			s.bolt(x + 0.018, y, 0.004, 0.05)
	Strip._soil(s, Palette.RUST, 0.85, 0.06, 6, 0.26, func(_u: float, v: float) -> float: return 0.25 + 0.5 * v)
	Strip._soil(s, Palette.SOOT, 0.85, 0.08, 7, 0.24, func(u: float, v: float) -> float: return 0.4 + 0.4 * v - 0.2 * u)
	s.edge_wear(Palette.CONCRETE, 0.6, 0.012, 8)
	s.grain(0.07)
	return s

# ---- the scrap ----

func _scrap() -> Array:
	return [[PIPE, _pipe()], [IRON, _iron()], [RIM, _rim()], [RIM_SIDE, _m(RIM_SIDE, 300.0, [Palette.CONCRETE_DARK, Palette.CONCRETE, Palette.LEAD_GREY], 0.8, 24, 0.2)], [RAIL, _rail()], [RAIL_END, _cut_end()], [CAN_TOP, _can_top()],
		[DARK, _dark()], [CAN, _can()], [PLATE, _plate()], [SACK, _sack()], [RUST, _m(RUST, 500.0, [Palette.RUST, Palette.BRICK_DARK, Palette.RUST_BRIGHT, Palette.MUD], 0.6, 33)], [STEEL_B, _m(STEEL_B, 500.0, [Palette.STEEL_DARK, Palette.LEAD_GREY, Palette.CONCRETE_DARK], 0.5, 34)],
		[CAT, _cat()], [CAT_IN, _cat_in()], [CORE, _core(false)], [CORE_END, _core(true)]]

func _pipe() -> Sheet:  # water pipe: white lead paint in patches, lime where it leaked, rust in scales
	var s := _s(PIPE, 700.0, 20)
	Strip._tone(s, [Palette.RUST, Palette.BRICK_DARK, Palette.RUST_BRIGHT, Palette.RUST], 0.03, Vector2(2.5, 1.0))
	var n := s.noise(0.05, 4, Vector2(2.0, 1.0))
	for i in s.p.size():
		if n[i] > 0.56:
			s.p[i] = Palette.WHITEWASH_DARK if n[i] > 0.6 else Palette.CONCRETE_DARK
	Strip._soil(s, Palette.MUD, 0.8, 0.015, 5, 0.28, func(_u: float, _v: float) -> float: return 0.55)
	for k in 5:
		s.disc(0.04 + k * 0.07, 0.03, 0.006, Palette.WHITEWASH_LIGHT, 0.5, 0.5)
	s.scratches(0, 0, 0.36, 0.07, 60, Palette.CONCRETE, 0.45, 0.03)
	s.grain(0.08)
	return s

func _iron() -> Sheet:  # radiator: many coats of cream paint, flaked to brown iron, a black tide where dust baked on
	var s := _s(IRON, 700.0, 21)
	Strip._tone(s, [Palette.WALLPAPER_DARK, Palette.WHITEWASH_DARK, Palette.WALLPAPER, Palette.CONCRETE_DARK], 0.08)
	s.peel([Palette.RUST, Palette.BRICK_DARK], 0.68, 0.06, 3, 0.0, 0.22, func(_u: float, v: float) -> float: return 0.24 * absf(v - 0.4) * 2.0)
	s.peel([Palette.RUST, Palette.BRICK_DARK], 0.80, 0.016, 4, 0.0, 0.22, func(_u: float, _v: float) -> float: return 0.1)
	for k in 16:
		s.run(s.rng.randf() * 0.36, s.rng.randf() * 0.1, s.rng.randf_range(0.04, 0.12), 0.008, Palette.RUST, 0.8)
	Strip._soil(s, Palette.SOOT, 0.75, 0.03, 5, 0.27, func(_u: float, v: float) -> float: return 0.35 + 0.35 * v)
	s.grain(0.07)
	return s

func _rim() -> Sheet:  # a truck wheel from above: hub hole, five nut holes with rust tears, hand holes, grey paint left in the lee
	var s := _s(RIM, 760.0, 22)
	Bench.metal(s, [Palette.LEAD_GREY, Palette.CONCRETE_DARK, Palette.CONCRETE, Palette.CONCRETE_DARK], 0.6, Palette.RUST, 0.3)
	var o := Vector2(0.1315, 0.1315)
	for q: Array in [[0.124, Palette.CONCRETE], [0.115, Palette.NEAR_BLACK], [0.088, Palette.SOOT], [0.052, Palette.NEAR_BLACK], [0.050, Palette.CONCRETE]]:
		for k in 420:
			var a := TAU * k / 420.0
			if s.rng.randf() < 0.75:
				s.disc(o.x + cos(a) * float(q[0]), o.y + sin(a) * float(q[0]), 0.0011, q[1], 0.75)
	for k in 5:
		var a := TAU * k / 5.0 + 0.3
		var c := o + Vector2.from_angle(a) * 0.037
		s.disc(c.x, c.y, 0.0085, Palette.RUST_BRIGHT, 0.8, 0.35)
		s.disc(c.x, c.y, 0.0055, Palette.NEAR_BLACK)
		var h := o + Vector2.from_angle(a + 0.63) * 0.071
		for w in 9:
			var q := o + Vector2.from_angle(a + 0.63 + (w - 4) * 0.045) * 0.071
			s.disc(q.x, q.y, 0.009, Palette.NEAR_BLACK)
		s.disc(h.x, h.y - 0.0095, 0.002, Palette.CONCRETE, 0.8)
	s.disc(o.x, o.y, 0.021, Palette.RUST, 1.0, 0.15)
	s.disc(o.x, o.y, 0.0185, Palette.NEAR_BLACK)
	Strip._soil(s, Palette.MUD, 0.85, 0.03, 6, 0.28, func(u: float, v: float) -> float: return 0.75 - absf(Vector2(u - 0.5, v - 0.5).length() - 0.4) * 2.0)
	Strip._soil(s, Palette.RUST_BRIGHT, 0.6, 0.012, 7, 0.38, func(_u: float, _v: float) -> float: return 0.5)
	return s

func _rail() -> Sheet:  # the running face shines, its shoulders are blue-black, all the rest is brown scale; the rolling mark on the web
	var s := _s(RAIL, 740.0, 23)
	Strip._tone(s, [Palette.RUST, Palette.BRICK_DARK, Palette.MUD, Palette.RUST], 0.04, Vector2(1.0, 3.0))
	s.scratches(0, 0, 0.34, 0.18, 120, Palette.RUST_BRIGHT, 0.6, 0.02)
	Strip._soil(s, Palette.MUD, 0.8, 0.03, 2, 0.26, func(_u: float, _v: float) -> float: return 0.55)
	s.rect(0.0, 0.0, 0.052, 0.18, Palette.STEEL_DARK, 0.9)
	s.rect(0.007, 0.0, 0.037, 0.18, Palette.CONCRETE_DARK, 0.95)
	s.rect(0.013, 0.0, 0.024, 0.18, Palette.CONCRETE, 0.85)
	for k in 90:
		var x := 0.009 + s.rng.randf() * 0.032
		s.line(Vector2(x, s.rng.randf() * 0.18), Vector2(x + 0.001, s.rng.randf() * 0.18), 0.0, Palette.ALUMINIUM if k % 2 else Palette.LEAD_GREY, 0.5, 0.0, 0.0, 0.3)
	Strip._soil(s, Palette.RUST, 0.7, 0.012, 3, 0.42, func(_u: float, _v: float) -> float: return 0.55)
	s.grain(0.07)
	return s

func _cut_end() -> Sheet:  # cut with a torch: drag lines, blue at the edge
	var s := _s(RAIL_END, 740.0, 25)
	Strip._tone(s, [Palette.LEAD_GREY, Palette.STEEL_DARK, Palette.CONCRETE_DARK], 0.03)
	for k in 40:
		var x := s.rng.randf() * 0.12
		s.line(Vector2(x, 0), Vector2(x + 0.012, 0.12), 0.0, Palette.NEAR_BLACK if k % 2 else Palette.RUST, 0.6, 0.0006)
	Strip._soil(s, Palette.RUST, 0.7, 0.02, 2, 0.32, func(_u: float, v: float) -> float: return 0.35 + 0.3 * v)
	return s

func _can() -> Sheet:  # once round, lid's edge at the top: dull aluminium, dents, a farm's number in red, milk stone, mud
	var s := _s(CAN, 500.0, 26)
	Strip._tone(s, [Palette.CONCRETE_DARK, Palette.CONCRETE, Palette.SILICATE, Palette.CONCRETE], 0.08, Vector2(1.0, 2.0))
	for y: float in [0.05, 0.105, 0.112]:
		s.rect(0.0, y, 0.51, 0.003, Palette.SOOT, 0.6)
		s.rect(0.0, y + 0.003, 0.51, 0.0025, Palette.ALUMINIUM, 0.7)
	for k in 14:  # dents: a dark hollow, a light lip under it
		var o := Vector2(s.rng.randf() * 0.5, 0.12 + s.rng.randf() * 0.11)
		var r := s.rng.randf_range(0.005, 0.016)
		s.disc(o.x, o.y, r, Palette.LEAD_GREY, 0.55, 0.3)
		s.disc(o.x + r * 0.3, o.y + r * 0.75, r * 0.45, Palette.ALUMINIUM, 0.8, 0.3)
	Bench._word(s, "МТС 2", 0.05, 0.145, 0.021, 0.04, Palette.BRICK_DARK, 0.003, 0.85)
	Bench._word(s, "МТС 2", 0.31, 0.145, 0.021, 0.04, Palette.BRICK_DARK, 0.003, 0.85)
	s.scratches(0, 0.05, 0.5, 0.2, 130, Palette.ALUMINIUM, 0.6, 0.03)
	s.scratches(0, 0.05, 0.5, 0.2, 70, Palette.SOOT, 0.6, 0.03)
	Strip._soil(s, Palette.WHITEWASH_LIGHT, 0.45, 0.02, 4, 0.36, func(_u: float, v: float) -> float: return 0.8 - v * 0.8)
	Strip._soil(s, Palette.DIRT, 0.8, 0.03, 5, 0.26, func(_u: float, v: float) -> float: return v * 0.8)
	Strip._soil(s, Palette.SOOT, 0.7, 0.04, 6, 0.34, func(_u: float, _v: float) -> float: return 0.5)
	s.grain(0.07)
	return s

func _can_top() -> Sheet:
	var s := _s(CAN_TOP, 700.0, 27)
	Bench.metal(s, [Palette.CONCRETE_DARK, Palette.CONCRETE, Palette.SILICATE], 0.1)
	for q: float in [0.058, 0.045, 0.016]:
		for k in 220:
			s.disc(0.064 + cos(TAU * k / 220.0) * q, 0.064 + sin(TAU * k / 220.0) * q, 0.001, Palette.SOOT, 0.7)
	Strip._soil(s, Palette.DIRT, 0.8, 0.03, 5, 0.26, func(_u: float, _v: float) -> float: return 0.55)
	return s

func _dark() -> Sheet:
	var s := _s(DARK, 700.0, 28)
	Strip._tone(s, [Palette.NEAR_BLACK, Palette.SOOT, Palette.NEAR_BLACK, Palette.MUD], 0.02)
	return s

func _plate() -> Sheet:  # a battery plate: lead grid, grey paste fallen out of half its windows, white sulphate
	var s := _s(PLATE, 640.0, 29)
	Strip._tone(s, [Palette.LEAD_GREY, Palette.CONCRETE_DARK, Palette.SOOT], 0.03)
	var n := s.noise(0.03, 3)
	for y in s.h:
		for x in s.w:
			var bar := x % 11 < 2 or y % 17 < 2 or x < 4 or y < 4 or x > s.w - 5 or y > s.h - 5
			var v := n[y * s.w + x]
			s.p[y * s.w + x] = (Palette.LEAD_GREY if v > 0.45 else Palette.CONCRETE_DARK) if bar else (Palette.NEAR_BLACK if v > 0.56 else (Palette.CINDER if v > 0.42 else Palette.CONCRETE_DARK))
	Strip._soil(s, Palette.WHITEWASH_DARK, 0.7, 0.02, 4, 0.42, func(u: float, v: float) -> float: return 0.35 + 0.35 * maxf(absf(u - 0.5), absf(v - 0.5)))
	Strip._soil(s, Palette.RUST, 0.5, 0.012, 5, 0.42, func(_u: float, _v: float) -> float: return 0.5)
	s.grain(0.07)
	return s

func _sack() -> Sheet:
	var s := _s(SACK, 420.0, 30)
	Strip._tone(s, [Palette.WALLPAPER_DARK, Palette.DIRT, Palette.WALLPAPER_DARK, Palette.WOOD_DARK], 0.06)
	for i in s.p.size():
		if (i % s.w) % 3 == 0 or (i / s.w) % 3 == 0:
			s.p[i] = s.p[i].lerp(Palette.MUD, 0.4)
	Bench._word(s, "КОРМ", 0.12, 0.09, 0.028, 0.05, Palette.GUARD_OLD_CAP_CROWN, 0.004, 0.7)
	Strip._soil(s, Palette.MUD, 0.85, 0.05, 4, 0.24, func(_u: float, v: float) -> float: return 0.25 + 0.6 * v)
	Strip._soil(s, Palette.RUST, 0.7, 0.03, 5, 0.33, func(_u: float, v: float) -> float: return 0.8 - 0.6 * v)
	return s

# ---- the converter ----

func _cat() -> Sheet:  # stainless that lived under a car: brown from the heat in the middle, blue and straw along the welded seams, rust and road salt at the ends
	var s := _s(CAT, 580.0, 50)
	Strip._tone(s, [Palette.LEAD_GREY, Palette.CONCRETE_DARK, Palette.CONCRETE, Palette.LEAD_GREY], 0.03, Vector2(2.5, 1.0))
	Strip._soil(s, Palette.RUST, 0.85, 0.03, 3, 0.26, func(u: float, _v: float) -> float: return 0.25 + 1.2 * absf(u - 0.5), Vector2(1.6, 1.0))
	Strip._soil(s, Palette.BRICK_DARK, 0.7, 0.04, 4, 0.34, func(u: float, v: float) -> float: return 0.75 - 1.4 * absf(u - 0.45) - 0.4 * absf(v - 0.5))
	for x: float in [0.075, 0.13, 0.215, 0.27]:  # ribs pressed into the tin: a light edge, a dark one
		s.rect(x, 0.0, 0.0035, 0.1, Palette.CONCRETE, 0.7)
		s.rect(x + 0.0035, 0.0, 0.0035, 0.1, Palette.SOOT, 0.75)
	var h := Bench._h(s)
	var rag := s.noise(0.012, 9, Vector2(3.0, 1.0))
	for y in s.h:
		for x in s.w:
			var d := minf(y / s.ppm, h - y / s.ppm) + (rag[y * s.w + x] - 0.5) * 0.009
			if d < 0.004:
				s.p[y * s.w + x] = Palette.CONCRETE_DARK if rag[y * s.w + (x * 3) % s.w] > 0.45 else Palette.STEEL_DARK  # the bead
			elif d < 0.011:
				s.p[y * s.w + x] = Palette.GUARD_OLD_CAP_CROWN if s.rng.randf() < 0.85 else Palette.SOOT
			elif d < 0.016:
				s.p[y * s.w + x] = s.p[y * s.w + x].lerp(Palette.WALLPAPER_DARK, 0.75)
	for k in 26:  # stones thrown up by the wheels
		s.disc(s.rng.randf() * 0.34, s.rng.randf() * h, s.rng.randf_range(0.001, 0.003), [Palette.SOOT, Palette.CONCRETE, Palette.RUST_BRIGHT][k % 3], 0.8, 0.3)
	Strip._soil(s, Palette.MUD, 0.85, 0.02, 6, 0.36, func(_u: float, v: float) -> float: return 0.8 - 1.3 * absf(v - 0.5))
	s.scratches(0, 0, 0.34, h, 40, Palette.CONCRETE, 0.55, 0.02)
	s.grain(0.06)
	return s

func _cat_in() -> Sheet:  # scorched, with grey dust of the core and shreds of the mat it sat in
	var s := _s(CAT_IN, 300.0, 51)
	Strip._tone(s, [Palette.CINDER, Palette.RUST, Palette.LEAD_GREY, Palette.RUST], 0.03)
	Strip._soil(s, Palette.SILICATE, 0.8, 0.02, 3, 0.32, func(_u: float, _v: float) -> float: return 0.55)
	Strip._soil(s, Palette.SOOT, 0.7, 0.03, 4, 0.38, func(_u: float, _v: float) -> float: return 0.5)
	return s

func _core(end: bool) -> Sheet:
	var s := _s(CORE, 1000.0, 52 + int(end))
	Strip._tone(s, [Palette.CONCRETE, Palette.SILICATE, Palette.CONCRETE, Palette.CONCRETE_DARK], 0.012)
	var bent := s.noise(0.02, 3)
	for y in s.h:
		for x in s.w:
			var k := y * s.w + x
			var wave := int(bent[k] * 2.5)
			if end:
				if (x + wave) % 3 != 0 and (y + wave) % 3 != 0:
					s.p[k] = Palette.NEAR_BLACK if bent[k] > 0.42 else Palette.CINDER
			elif (y + wave) % 4 == 0:
				s.p[k] = Palette.SOOT
			elif (y + wave) % 4 == 1 and s.rng.randf() < 0.4:
				s.p[k] = Palette.SILICATE
	Strip._soil(s, Palette.SOOT, 0.75, 0.012, 5, 0.34, func(_u: float, _v: float) -> float: return 0.5)
	Strip._soil(s, Palette.WALLPAPER_DARK, 0.55, 0.014, 6, 0.38, func(_u: float, _v: float) -> float: return 0.5)
	return s

# ---- the corner behind ----

func _wall() -> Array:  # 3.0 x 1.6 m of old brick, laid by no one careful; whitewash long gone, soot over the anvil, damp at the foot
	var s := Sheet.new(3.0, 1.6, 170.7, 10760)
	var h := 0.083
	for y in s.h:
		var row := int(y / s.ppm / h)
		var wave := 0.006 * sin(row * 5.0)
		for x in s.w:
			var xm := x / s.ppm + (0.125 if row % 2 else 0.0) + 0.02 * sin(row * 2.3)
			var u := fposmod(xm, 0.25)
			var v := fposmod(y / s.ppm + wave * sin(x / s.ppm * 2.0), h)
			var brick := int(xm / 0.25)
			var k := absf(fposmod(sin(brick * 127.1 + row * 311.7) * 43758.5, 1.0))
			var c := Palette.BRICK_SOOT if k < 0.4 else (Palette.BRICK_DARK if k < 0.7 else (Palette.OXIDE_RED if k < 0.8 else (Palette.SOOT if k < 0.95 else Palette.WOOD_DARK)))
			s.p[y * s.w + x] = Palette.MORTAR_DARK if u < 0.013 or v < 0.013 else c.lerp(Palette.SOOT, s.rng.randf() * 0.25)
			if k > 0.985 and u > 0.013 and v > 0.013:
				s.p[y * s.w + x] = Palette.NEAR_BLACK  # one fell out
	var n := s.noise(0.3, 3)
	for y in s.h:
		for x in s.w:
			var q := n[y * s.w + x] + 0.25 * (1.0 - float(y) / s.h)
			if q > 0.8 and s.rng.randf() < 0.85:
				s.mix(x, y, Palette.WHITEWASH_DARK if q > 0.86 else Palette.CONCRETE_DARK, 0.6)
	Strip._soil(s, Palette.FOG_CELLAR, 0.85, 0.3, 4, 0.16, func(u: float, v: float) -> float: return 1.0 - Vector2((u - 0.5) * 1.7, (v - 0.35) * 0.9).length() * 1.2)
	Strip._soil(s, Palette.MUD, 0.85, 0.2, 5, 0.2, func(_u: float, v: float) -> float: return v * v * 0.9)
	for k in 7:
		s.run(s.rng.randf() * 3.0, s.rng.randf() * 0.3, s.rng.randf_range(0.3, 0.9), 0.04, Palette.SOOT, 0.6)
	s.crack(0.8, 0.0, 1.2, 1.4, Palette.NEAR_BLACK, 0.9)
	s.grain(0.08)
	return [[Rect2i(Vector2i.ZERO, SIZE["wall"]), s]]
