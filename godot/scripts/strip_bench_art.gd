# Painter of the cable-stripping bench (#684): every surface is one whole picture, worn by its own story, never a tile.
# Same brushes as the title stairwell (its Sheet class). Slow, so baked once: tools/bake_strip_bench.gd writes
# materials/strip/<name>.png. Colours only from Palette. Sizes are metres.
extends RefCounted

const Sheet := preload("res://scripts/title_stairwell_art.gd").Sheet
const DIR := "res://materials/strip/"
# Sheath of each cable: main tone, shade, worn tone, colour of the marking stripe the knife follows (pale on dark cables, dark on pale ones).
const SHEATH := {
	"power_cable_copper": [Palette.CABLE_BLACK, Palette.NEAR_BLACK, Palette.FELT_GREY, Palette.SAFETY_YELLOW_FADED],
	"power_cable_aluminium": [Palette.CABLE_BLACK, Palette.NEAR_BLACK, Palette.FELT_GREY, Palette.CONCRETE],
	"extension_cord": [Palette.RUST_BRIGHT, Palette.OXIDE_RED, Palette.CORD_ORANGE, Palette.CABLE_BLACK],
	"telephone_cable": [Palette.PHONE_GREY, Palette.CONCRETE_DARK, Palette.CONCRETE, Palette.BRICK_DARK],
	"coax_cable": [Palette.WALLPAPER_LIGHT, Palette.WALLPAPER_DARK, Palette.PAPER, Palette.SOOT],
	"lead_sheathed_cable": [Palette.LEAD_GREY, Palette.STEEL_DARK, Palette.CONCRETE, Palette.PAPER],
	"motor_winding": [Palette.VARNISH, Palette.RUST, Palette.VARNISH_LIGHT, Palette.PAPER],
}
const OTHER := ["bench", "board", "board_side", "core_copper", "core_aluminium", "scuff", "blade", "handle", "can", "can_in", "stone", "steel", "tin"]
# Where things sit across the sheath picture (share of its height): the stripe, then the sheath below it, then the cut face.
const V_STRIPE := Vector2(0.46, 0.62)
const V_LOW := Vector2(0.62, 0.9)
const V_CUT := Vector2(0.92, 1.0)
const V_GOUGE := Vector2(0.62, 1.0)  # of the core picture: the sliced, torn metal; above it the clean strands
const LONG := 0.72  # metres of cable on the sheath and core pictures

static func names() -> Array:
	var out := OTHER.duplicate()
	for id: String in SHEATH:
		out.append("sheath_" + id)
	return out

static func paint(name: String) -> Image:
	var me: RefCounted = (load("res://scripts/strip_bench_art.gd") as GDScript).new()
	if name.begins_with("sheath_"):
		return (me.call("_sheath", SHEATH[name.trim_prefix("sheath_")]) as Sheet).image()
	return (me.call("_" + name) as Sheet).image()

# Dirt that thickens gradually (dithered steps, hard pixels), so nothing gets the hard-edged blotches of camouflage.
static func _soil(s: Sheet, c: Color, a: float, size_m: float, off: int, thr: float, weight: Callable, squash := Vector2(2.5, 1.0)) -> void:
	var n := s.noise(size_m, off, squash)
	s.wash(c, a, func(u: float, v: float) -> float:
		var q := n[mini(int(v * s.h), s.h - 1) * s.w + mini(int(u * s.w + 0.01), s.w - 1)]
		return (q + float(weight.call(u, v)) - 1.0 - thr + 0.22) * 2.2)

# The bare tone of a thing: `cols` run into each other in fine steps.
static func _tone(s: Sheet, cols: Array, size_m: float, squash := Vector2(3.0, 1.0)) -> void:
	var n := s.noise(size_m, 1, squash, 5)
	for i in s.p.size():
		var v := clampf((n[i] - 0.25) / 0.5, 0.0, 0.999) * (cols.size() - 1)
		s.p[i] = (cols[int(v)] as Color).lerp(cols[int(v) + 1], floorf(fposmod(v, 1.0) * 4.0 + s.rng.randf_range(0.0, 0.8)) / 4.0)

# Wood in long fibres along the picture's x. `cols` dark to light.
static func _wood(s: Sheet, cols: Array, off: int) -> void:
	var big := s.noise(0.05, off, Vector2(9.0, 1.0))
	var fine := s.noise(0.006, off + 1, Vector2(26.0, 1.0), 2)
	for i in s.p.size():
		var v := big[i] * 0.65 + fine[i] * 0.5 + s.rng.randf_range(-0.05, 0.05)
		s.p[i] = cols[clampi(int((v - 0.2) / 0.62 * cols.size()), 0, cols.size() - 1)]
		if fine[i] < 0.27:
			s.p[i] = s.p[i].lerp(Palette.FOG_CELLAR, 0.45)

func _bench() -> Sheet:  # the whole bench top, 1.5 x 0.95 m; picture bottom = the edge at the player
	var s := Sheet.new(1.5, 0.95, 620.0, 6841)
	_wood(s, [Palette.MUD, Palette.WOOD_DARK, Palette.WOOD_DARK, Palette.FLOORBOARDS, Palette.WOOD], 10)
	var y := 0.0
	for wide: float in [0.17, 0.21, 0.15, 0.2, 0.22]:  # five planks, each its own tone, with a gap full of filth
		s.rect(0.0, y, 1.5, wide, [Palette.MUD, Palette.RUST, Palette.WOOD, Palette.FOG_CELLAR][s.rng.randi() % 4], s.rng.randf_range(0.08, 0.26))
		y += wide
		s.line(Vector2(0.0, y), Vector2(1.5, y + s.rng.randf_range(-0.006, 0.006)), 0.0028, Palette.NEAR_BLACK, 0.95, 0.0008, 0.5)
		s.line(Vector2(0.0, y + 0.005), Vector2(1.5, y + 0.005), 0.0, Palette.VARNISH, 0.45, 0.001, 0.0, 0.5)
		for x: float in [0.05, 0.62, 1.42]:
			s.bolt(x + s.rng.randf_range(-0.02, 0.02), y - wide * 0.5, 0.0045, 0.02)
	# Oil soaked in where the work is, blacker to the back and the corners where nobody wipes
	_soil(s, Palette.FOG_CELLAR, 0.7, 0.16, 20, 0.22, func(u: float, v: float) -> float: return 0.42 + 0.35 * absf(u - 0.5) + 0.3 * (1.0 - v))
	_soil(s, Palette.SOOT, 0.55, 0.05, 21, 0.25, func(u: float, v: float) -> float: return 0.62 - absf(u - 0.45) * 0.5 - absf(v - 0.6) * 0.4)
	for r: Array in [[1.13, 0.3, 0.052], [0.33, 0.22, 0.046], [1.2, 0.36, 0.05]]:  # rings of a hot tin
		for k in 130:
			if s.rng.randf() < 0.8:
				var q := Vector2.from_angle(TAU * k / 130.0) * float(r[2])
				s.disc(r[0] + q.x, r[1] + q.y, 0.0028, Palette.NEAR_BLACK, 0.5, 0.5)
	s.scratches(0.2, 0.4, 1.1, 0.5, 110, Palette.VARNISH_LIGHT, 0.4, 0.08)
	s.scratches(0.2, 0.4, 1.1, 0.5, 70, Palette.NEAR_BLACK, 0.6, 0.06)
	s.grain(0.07)
	return s

func _board() -> Sheet:  # the scarred cutting board, 0.62 x 0.25 m, one plank; the cable lies across its middle
	var s := Sheet.new(0.62, 0.25, 1350.0, 6842)
	_wood(s, [Palette.WOOD_DARK, Palette.WOOD, Palette.DIRT, Palette.WOOD, Palette.VARNISH], 30)
	_soil(s, Palette.WOOD_DARK, 0.6, 0.05, 31, 0.28, func(u: float, v: float) -> float: return 0.4 + 0.75 * maxf(absf(u - 0.5), absf(v - 0.5)))
	_soil(s, Palette.SOOT, 0.6, 0.03, 32, 0.3, func(_u: float, v: float) -> float: return 0.72 - absf(v - 0.52) * 1.5)  # black rubbed off sheaths
	# Knife scars where cables get cut: across the grain, thick in the middle, each dark with one torn pale lip
	for i in 150:
		var x := clampf(0.31 + s.rng.randfn(0.0, 0.13), 0.02, 0.6)
		var y := clampf(0.13 + s.rng.randfn(0.0, 0.045), 0.02, 0.23)
		var d := Vector2.from_angle(PI * 0.5 + s.rng.randfn(0.0, 0.22)) * s.rng.randf_range(0.012, 0.065)
		s.line(Vector2(x, y) - d * 0.5, Vector2(x, y) + d * 0.5, 0.0, Palette.FOG_CELLAR, s.rng.randf_range(0.5, 0.95), 0.0002, 0.0, 0.06)
		s.line(Vector2(x + 0.0009, y) - d * 0.45, Vector2(x + 0.0009, y) + d * 0.4, 0.0, Palette.PAPER, 0.4, 0.0002, 0.0, 0.3)
	# The soldering iron was put down here, more than once
	for b: Array in [[0.5, 0.2, 0.05, 0.25], [0.515, 0.188, 0.036, 0.4], [0.1, 0.045, 0.045, -0.5], [0.4, 0.035, 0.03, 0.1]]:
		var a := Vector2(b[0], b[1])
		var e: Vector2 = a + Vector2.from_angle(b[3]) * float(b[2])
		s.line(a, e, 0.009, Palette.RUST, 0.05, 0.001, 0.7)  # scorched round it, charred along the middle
		s.line(a, e, 0.0055, Palette.SOOT, 0.14, 0.001, 0.7)
		s.line(a.lerp(e, 0.15), e, 0.002, Palette.NEAR_BLACK, 0.5, 0.0012, 0.6, 0.3)
	for c: Array in [[0.0, 0.07, 0.13, 0.03], [0.62, 0.17, 0.1, 3.2], [0.0, 0.2, 0.05, -0.05]]:  # split ends
		s.crack(c[0], c[1], c[2], c[3], Palette.NEAR_BLACK, 0.9)
	s.edge_wear(Palette.WOOD_DARK, 0.75, 0.012, 33)
	s.edge_wear(Palette.VARNISH_LIGHT, 0.6, 0.004, 34)
	s.grain(0.06)
	return s

func _board_side() -> Sheet:
	var s := Sheet.new(0.62, 0.025, 1350.0, 6843)
	_wood(s, [Palette.MUD, Palette.WOOD_DARK, Palette.WOOD, Palette.VARNISH], 40)
	s.edge_wear(Palette.VARNISH_LIGHT, 0.6, 0.004, 41)
	s.scratches(0.0, 0.0, 0.62, 0.02, 40, Palette.NEAR_BLACK, 0.7, 0.015)
	return s

func _sheath(c: Array) -> Sheet:  # once round (height) by LONG metres of cable
	var s := Sheet.new(LONG, 0.13, 1100.0, 6850 + int((c[0] as Color).h * 97.0))
	_tone(s, [c[1], c[0], c[0], (c[0] as Color).lerp(c[2], 0.35)], 0.03)
	var y0 := V_STRIPE.x * 0.13
	var y1 := V_STRIPE.y * 0.13
	# The marking stripe printed along the cable, rubbed through where it was dragged: it is where the sheath should be opened
	var n := s.noise(0.02, 3, Vector2(2.5, 1.0))
	var strong := 1.0 if (c[3] as Color).v > (c[0] as Color).v else 1.5  # dark ink on a pale sheath needs more of it
	for y in range(int(y0 * s.ppm), int(y1 * s.ppm) + 1):
		for x in s.w:
			var edge := minf(y - y0 * s.ppm, y1 * s.ppm - y)
			var v := n[y * s.w + x]
			if edge < 1.0 and v < 0.55:
				continue
			s.mix(x, y, c[3], (0.62 if v > 0.42 else (0.46 if v > 0.33 else 0.26)) * strong)
	s.line(Vector2(0.0, (y0 + y1) * 0.5), Vector2(LONG, (y0 + y1) * 0.5), 0.0, c[1], 0.7, 0.0006, 0.0, 0.25)  # an old score line
	# Kinks went white, floor dirt stuck underneath, scrapes along the drag
	for k in 9:
		var x := s.rng.randf() * LONG
		s.line(Vector2(x, s.rng.randf() * 0.05), Vector2(x + s.rng.randf_range(-0.008, 0.008), 0.07 + s.rng.randf() * 0.045), 0.0008, c[2], 0.55, 0.0006, 0.6, 0.25)
	s.scratches(0.0, 0.0, LONG, 0.115, 130, c[2], 0.6, 0.03)
	s.scratches(0.0, 0.0, LONG, 0.115, 60, c[1], 0.8, 0.02)
	_soil(s, Palette.DIRT, 0.6, 0.03, 5, 0.3, func(_u: float, v: float) -> float: return 0.35 if v < 0.62 else 0.72)
	s.grain(0.09)
	# The fresh cut face: matt, paler, with drag marks of the blade
	for y in range(int(0.905 * 0.13 * s.ppm), s.h):
		for x in s.w:
			var q := (c[0] as Color).lerp(Palette.CONCRETE, 0.34 + 0.3 * (n[(y % 9) * s.w + x] - 0.5) + s.rng.randf_range(-0.07, 0.07))
			s.p[y * s.w + x] = q
	return s

func _core(light: Color, mid: Color, dark: Color, hot: Color) -> Sheet:
	var s := Sheet.new(LONG, 0.08, 1100.0, 6870)
	var twist := 0.55
	var n := s.noise(0.03, 1)
	var rip := s.noise(0.006, 2, Vector2(5.0, 1.0))
	for y in s.h:
		var gouge := float(y) / s.h >= V_GOUGE.x
		for x in s.w:
			var q := fposmod((x * twist + y) / 6.5, 1.0)  # strands laid in a slow twist, each round: light back, dark seam
			var strand := int(floorf((x * twist + y) / 6.5))
			var c := dark if q < 0.2 else (mid if q < 0.45 or q > 0.82 else light)
			c = c.lerp(hot, 0.5 if q > 0.5 and q < 0.68 and n[y * s.w + x] > 0.42 else 0.0)
			c = c.lerp(mid, 0.25 * float((strand * 7) % 3) * 0.5)
			if gouge:
				# planed off flat in steps along the cut, each step black where the blade stuck and tore
				var v := rip[y * s.w + x]
				c = mid.lerp(Palette.BRICK_DARK, 0.35 + v * 0.5)
				var jolt := fposmod(x + v * 70.0, 26.0)
				if jolt < 5.0 or v < 0.3:
					c = dark.lerp(Palette.NEAR_BLACK, 0.6)
				elif jolt < 7.0:
					c = light
			s.p[y * s.w + x] = c
	s.grain(0.06)
	return s

func _core_copper() -> Sheet:
	return _core(Palette.COPPER.lerp(Palette.COPPER_DARK, 0.5), Palette.COPPER_DARK.lerp(Palette.RUST, 0.4), Palette.MUD, Palette.BRASS_DARK)

func _core_aluminium() -> Sheet:
	return _core(Palette.ALUMINIUM, Palette.CONCRETE, Palette.LEAD_GREY, Palette.ALUMINIUM_LIGHT)

func _scuff() -> Sheet:  # what a blade that never bit leaves on the sheath: pale scrapes and lifted hairs, cut out by alpha
	var s := Sheet.new(LONG, 0.05, 1100.0, 6880)
	s.clear_alpha()
	var n := s.noise(0.012, 1, Vector2(3.0, 0.5))
	for y in s.h:
		for x in s.w:
			var mid := 1.0 - absf(float(y) / s.h - 0.5) * 2.0
			if n[y * s.w + x] * 0.7 + mid * 0.35 > 0.58 and (y + int(n[y * s.w + x] * 9.0)) % 3 != 0:
				s.p[y * s.w + x] = [Palette.CONCRETE, Palette.CONCRETE_DARK, Palette.FENCE_GREY][s.rng.randi() % 3]
	return s

func _blade() -> Sheet:  # ground out of an old hacksaw blade: 0.12 x 0.026 m, x = tip to handle, bottom = the edge
	var s := Sheet.new(0.15, 0.026, 2400.0, 6890)
	_tone(s, [Palette.LEAD_GREY, Palette.CONCRETE_DARK, Palette.CONCRETE_DARK, Palette.CONCRETE], 0.012)
	_soil(s, Palette.RUST, 0.8, 0.008, 2, 0.3, func(u: float, v: float) -> float: return 0.4 + 0.35 * u + 0.25 * (1.0 - v))
	_soil(s, Palette.NEAR_BLACK, 0.7, 0.005, 3, 0.33, func(u: float, v: float) -> float: return 0.35 + 0.4 * u + 0.2 * (1.0 - v))
	s.rect(0.0, 0.0185, 0.15, 0.0075, Palette.CONCRETE, 0.75)  # the ground bevel
	s.line(Vector2(0.0, 0.0185), Vector2(0.15, 0.0178), 0.0, Palette.STEEL_DARK, 0.85, 0.0002)
	for i in 70:
		var x := s.rng.randf() * 0.12
		s.line(Vector2(x, 0.0186), Vector2(x - 0.003, 0.026), 0.0, Palette.ALUMINIUM_LIGHT if i % 3 else Palette.LEAD_GREY, 0.55)
	s.scratches(0.0, 0.0, 0.12, 0.018, 60, Palette.ALUMINIUM, 0.5, 0.014)
	for x: float in [0.031, 0.034, 0.071]:  # nicks in the edge
		s.disc(x, 0.026, 0.0011, Palette.NEAR_BLACK, 0.9)
	s.grain(0.06)
	return s

func _handle() -> Sheet:  # 0.36 m of stick under cloth tape (x = blade to butt, y once round), filthy where it is held
	var s := Sheet.new(0.36, 0.08, 1500.0, 6891)
	_tone(s, [Palette.MUD, Palette.WOOD_DARK, Palette.DIRT, Palette.CINDER], 0.03, Vector2.ONE)
	var weave := s.noise(0.004, 9)
	for i in s.p.size():  # the threads of the cloth
		if (i % s.w + i / s.w) % 3 == 0:
			s.p[i] = s.p[i].lerp(Palette.FOG_CELLAR, 0.16 + 0.3 * weave[i])
	for k in 23:  # each turn overlaps the last: a black step, a pale frayed lip, threads hanging out of it
		var x := k * 0.0159 + s.rng.randf_range(-0.0014, 0.0014)
		var lean := Vector2(0.0085, 0.08)
		s.line(Vector2(x, 0.0), Vector2(x, 0.0) + lean, 0.0011, Palette.NEAR_BLACK, 0.8, 0.0005, 0.6)
		s.line(Vector2(x + 0.0019, 0.0), Vector2(x + 0.0019, 0.0) + lean, 0.0, Palette.WOOL_DARK, 0.85, 0.0005, 0.0, 0.35)
		for q in 5:
			var o := Vector2(x, 0.0) + lean * s.rng.randf()
			s.line(o, o + Vector2(-s.rng.randf_range(0.001, 0.004), s.rng.randf_range(-0.001, 0.002)), 0.0, Palette.WOOL_DARK, 0.7, 0.0003)
	for o: Array in [[0.105, 0.05, 0.02, 0.013], [0.2, 0.03, 0.013, 0.01]]:  # rubbed through to the wood, dark round the hole, split along the grain
		var n := s.noise(0.007, 20)
		for y in range(int((o[1] - o[3]) * s.ppm), int((o[1] + o[3]) * s.ppm)):
			for x in range(int((o[0] - o[2]) * s.ppm), int((o[0] + o[2]) * s.ppm)):
				var d := Vector2((x / s.ppm - o[0]) / o[2], (y / s.ppm - o[1]) / o[3]).length() + (n[y * s.w + x] - 0.5) * 0.9
				if d < 0.72:
					s.mix(x, y, Palette.VARNISH if (y + int(n[y * s.w + x] * 5.0)) % 4 else Palette.WOOD_DARK, 0.95)
				elif d < 0.86:
					s.mix(x, y, Palette.NEAR_BLACK, 0.75)
		s.line(Vector2(o[0] - o[2] * 0.55, o[1]), Vector2(o[0] + o[2] * 0.55, o[1] + 0.001), 0.0, Palette.NEAR_BLACK, 0.9, 0.0004)
	_soil(s, Palette.SOOT, 0.8, 0.02, 4, 0.2, func(u: float, _v: float) -> float: return 0.8 - absf(u - 0.27) * 1.0)
	_soil(s, Palette.NEAR_BLACK, 0.6, 0.009, 5, 0.34, func(u: float, _v: float) -> float: return 0.66 - absf(u - 0.23) * 0.9)
	_soil(s, Palette.RUST, 0.75, 0.01, 6, 0.2, func(u: float, _v: float) -> float: return 0.9 - u * 12.0)  # rust off the tang at the neck
	s.grain(0.09)
	return s

func _can() -> Sheet:  # a stew tin without its label: once round 0.24 x 0.075 m
	var s := Sheet.new(0.24, 0.075, 1000.0, 6892)
	_tone(s, [Palette.CONCRETE_DARK, Palette.CONCRETE, Palette.CONCRETE, Palette.ALUMINIUM], 0.02)
	for y: float in [0.004, 0.022, 0.029, 0.046, 0.053, 0.071]:
		s.rect(0.0, y, 0.24, 0.0016, Palette.LEAD_GREY, 0.85)
		s.rect(0.0, y + 0.0016, 0.24, 0.001, Palette.ALUMINIUM_LIGHT, 0.6)
	s.peel([Palette.PAPER, Palette.WALLPAPER], 0.86, 0.04, 6, 0.012, 0.066, func(u: float, _v: float) -> float: return 0.4 - absf(u - 0.55) * 0.6)  # glue and paper left over
	for x: float in [0.02, 0.05, 0.09, 0.15, 0.2, 0.23]:
		s.run(x, 0.003, s.rng.randf_range(0.02, 0.06), 0.005, Palette.RUST, 0.85)
	_soil(s, Palette.RUST, 0.8, 0.012, 7, 0.3, func(_u: float, v: float) -> float: return 0.3 + 0.5 * v)
	_soil(s, Palette.SOOT, 0.6, 0.03, 8, 0.3, func(_u: float, v: float) -> float: return 0.35 + 0.35 * v)
	s.grain(0.07)
	return s

func _can_in() -> Sheet:  # looking into the tin: darkness and offcuts
	var s := Sheet.new(0.08, 0.08, 1100.0, 6893)
	_tone(s, [Palette.NEAR_BLACK, Palette.SOOT], 0.02)
	for i in 34:
		var a := Vector2(s.rng.randf_range(0.01, 0.07), s.rng.randf_range(0.01, 0.07))
		s.line(a, a + Vector2.from_angle(s.rng.randf() * TAU) * 0.018, 0.0006, [Palette.COPPER, Palette.COPPER_DARK, Palette.RUST][i % 3], 0.9, 0.0008)
	return s

func _stone() -> Sheet:  # whetstone, hollowed and black with oil in the middle
	var s := Sheet.new(0.15, 0.05, 1000.0, 6894)
	_tone(s, [Palette.SILICATE_DARK, Palette.CONCRETE_DARK, Palette.MORTAR_GREY], 0.02)
	_soil(s, Palette.SOOT, 0.75, 0.02, 2, 0.26, func(u: float, v: float) -> float: return 0.85 - absf(u - 0.5) * 0.9 - absf(v - 0.5) * 0.6)
	_soil(s, Palette.RUST, 0.45, 0.012, 3, 0.36, func(_u: float, _v: float) -> float: return 0.5)
	s.scratches(0.0, 0.0, 0.15, 0.05, 40, Palette.CONCRETE, 0.5, 0.03)
	s.edge_wear(Palette.CONCRETE, 0.6, 0.004, 4)
	s.grain(0.1)
	return s

func _steel() -> Sheet:  # pliers, nails
	var s := Sheet.new(0.18, 0.05, 1100.0, 6895)
	_tone(s, [Palette.STEEL_DARK, Palette.LEAD_GREY, Palette.LEAD_GREY, Palette.CONCRETE_DARK], 0.012)
	_soil(s, Palette.RUST, 0.85, 0.014, 2, 0.28, func(_u: float, _v: float) -> float: return 0.55)
	_soil(s, Palette.RUST_BRIGHT, 0.6, 0.006, 3, 0.36, func(_u: float, _v: float) -> float: return 0.5)
	s.edge_wear(Palette.CONCRETE, 0.6, 0.003, 4)
	s.scratches(0.0, 0.0, 0.18, 0.05, 50, Palette.ALUMINIUM, 0.5, 0.012)
	s.grain(0.09)
	return s

func _tin() -> Sheet:  # the strap cut from a tin that holds the cable down; nail heads at both ends
	var s := Sheet.new(0.12, 0.018, 1400.0, 6896)
	_tone(s, [Palette.CONCRETE_DARK, Palette.CONCRETE, Palette.ALUMINIUM], 0.012)
	_soil(s, Palette.RUST, 0.85, 0.008, 2, 0.3, func(u: float, _v: float) -> float: return 0.4 + 0.7 * absf(u - 0.5))
	for x: float in [0.008, 0.112]:
		s.disc(x, 0.009, 0.005, Palette.RUST, 0.9, 0.3)
		s.disc(x, 0.009, 0.0034, Palette.LEAD_GREY)
	s.edge_wear(Palette.NEAR_BLACK, 0.8, 0.0015, 3)
	s.grain(0.07)
	return s
