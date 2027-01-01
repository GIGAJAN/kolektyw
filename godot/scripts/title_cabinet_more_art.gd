# Painter of the second part of the settings (#672): the comfort box under the fuse cabinet and the list of keys glued inside
# its door. Same hand and helpers as title_cabinet_art.gd; baked by tools/bake_title_stairwell.gd.
extends RefCounted

const Base := preload("res://scripts/title_stairwell_art.gd")
const Cab := preload("res://scripts/title_cabinet_art.gd")
const Sheet := Base.Sheet
const DIR := Base.DIR
const NAMES := ["cmf_in", "cmf_flap_in", "cmf_dial", "cmf_knob", "cmf_core", "cmf_scale", "cmf_bar", "cmf_breaker", "cmf_lever", "cmf_labels",
	"cab_keys", "cab_type", "cab_runner"]

# Where each label lies on cmf_labels.png, in metres of that sheet.
const LABELS := {
	"headBob": Rect2(0.0, 0.0, 0.2, 0.07), "fov": Rect2(0.21, 0.0, 0.15, 0.096), "tilt": Rect2(0.0, 0.1, 0.355, 0.0615),
	"sprintFov": Rect2(0.0, 0.17, 0.345, 0.0615), "landDip": Rect2(0.0, 0.24, 0.362, 0.0615), "dot": Rect2(0.0, 0.31, 0.315, 0.0615),
	"back": Rect2(0.0, 0.38, 0.08, 0.075), "fullscreen": Rect2(0.09, 0.38, 0.25, 0.0615),
}
const LABEL_SHEET := Vector2(0.38, 0.46)
const KNOB := {"swing": 125.0}
const RUN := 0.093   # the clamp on the bar goes this far up and down from the middle

# The sheet of keys, in metres from its top left. ROW = from line to line, TYPE = the height of one line of letters.
const PAPER := Vector2(0.474, 0.676)
const MARGIN := 0.0095
const FIRST := 0.0455
const ROW := 0.0203
const TYPE := 0.0305
const GROUP_GAP := 0.003
const GROUPS := [10, 9, 2]   # lines under each heading of data/controls.json; the rules are printed for these
const LINES := {"title": Rect2(0.0095, 0.01, 0.27, 0.0305), "stamp": Rect2(0.294, 0.007, 0.168, 0.0635), "remark": Rect2(0.0095, 0.5455, 0.455, 0.1215)}

static func paint(name: String) -> Image:
	return (load("res://scripts/title_cabinet_more_art.gd").new().call("_" + name) as Sheet).image()

func _cmf_in() -> Sheet:  # back of the box, 0.5 x 0.5: a slab of grey asbestos cement, wires from the bar to the breakers
	var s := Base._s(0.5, 0.5, 256.0, 6721)
	s.base([Palette.CONCRETE_DARK, Palette.ETERNIT_DARK, Palette.CONCRETE_DARK], 0.16)
	s.lip(0.012, 0.012, 0.476, 0.476, Palette.CONCRETE, Palette.NEAR_BLACK, 0.8)
	var cols := [Palette.BRICK, Palette.CABLE_BLACK, Palette.WHITEWASH_DARK, Palette.GUARD_OLD_CAP_TOP]
	for i in 4:  # one wire per colour; the fifth breaker hangs on the last one
		var x := 0.232 + i * 0.008
		s.line(Vector2(0.3, 0.06 + i * 0.01), Vector2(x, 0.075 + i * 0.012), 0.0035, cols[i], 1.0, 0.002, 0.1)
		s.line(Vector2(x, 0.075 + i * 0.012), Vector2(x - 0.002, 0.23), 0.0035, cols[i], 1.0, 0.002, 0.1)
		s.line(Vector2(x - 0.002, 0.23), Vector2(0.1 + i * 0.006, 0.239 + i * 0.049), 0.0035, cols[i], 1.0, 0.002, 0.1)
	s.crack(0.3, 0.0, 0.5, 1.7, Palette.NEAR_BLACK, 0.9)
	# It stands low: damp came up from below, soot of the breakers over each of them
	for i in 4:
		s.disc(0.05, 0.249 + i * 0.049, 0.03, Palette.SOOT, 0.55, 0.5)
	s.disc(0.05, 0.445, 0.03, Palette.SOOT, 0.45, 0.5)
	s.dirt(Palette.RUST, 0.6, 0.05, 43, 0.45, func(_x: float, y: float) -> float: return maxf(0.0, y - 0.72) * 3.0)
	s.dirt(Palette.FOG_CELLAR, 0.65, 0.09, 41, 0.45, func(_x: float, y: float) -> float: return 0.4 + absf(y - 0.5) * 0.6)
	for q: Vector2 in [Vector2(0.026, 0.026), Vector2(0.474, 0.026), Vector2(0.474, 0.474), Vector2(0.026, 0.474)]:
		s.bolt(q.x, q.y, 0.006, 0.03)
	s.grain(0.07)
	return s

func _cmf_flap_in() -> Sheet:  # inside of its flap, top = the hinge: here somebody noted the falling voltage in pencil
	var s := Base._tin(Base._s(0.5, 0.5, 224.0, 6722), Palette.TILE_GREEN_GREY, Palette.PAINT_GREEN_FADED)
	s.lip(0.03, 0.03, 0.44, 0.44, Palette.FOG_CELLAR, Palette.WHITEWASH_LIGHT, 0.6)
	var rows := ["1.12  220 В", "3.12  205 В", "9.12  180 В", "14.12 140 В", "20.12  НЕТ"]
	for i in rows.size():
		s.write(rows[i], 0.075 + s.rng.randf() * 0.012, 0.045 + i * 0.05, 0.02, 0.032, 0.0095, 0.0022, Palette.PANEL_DARK, 0.85, 0.0008, 0.1, 0.12)
	s.line(Vector2(0.07, 0.294), Vector2(0.38, 0.287), 0.002, Palette.PANEL_DARK, 0.85, 0.002)
	s.write("НЕ ТРОНЬ", 0.075, 0.35, 0.033, 0.055, 0.0135, 0.0055, Palette.EYE_VEIN, 0.9, 0.001, 0.4, 0.1, 0.12)
	s.scratches(0.36, 0.05, 0.1, 0.2, 22, Palette.ALUMINIUM, 0.6, 0.05)
	s.dirt(Palette.RUST, 0.7, 0.05, 44, 0.45, func(x: float, y: float) -> float: return maxf(0.0, 0.16 - minf(minf(x, 1.0 - x), minf(y, 1.0 - y))) * 5.0)
	return s

func _cmf_dial() -> Sheet:  # plate of the head-bob knob, 0.17 x 0.17: a wedge that grows from nothing to thick, 0 .. 100
	var s := Base._s(0.17, 0.17, 384.0, 6723)
	s.clear_alpha()
	for y in s.h:  # a round porcelain plate
		for x in s.w:
			var d := Vector2(x + 0.5, y + 0.5).distance_to(Vector2(s.w, s.h) * 0.5) / s.ppm
			if d < 0.0845:
				Cab._put(s, x, y, Palette.SOOT if d > 0.0815 else (Palette.TEXT_PAPER if s.rng.randf() > 0.15 else Palette.WHITEWASH_LIGHT))
	var o := Vector2(0.085, 0.085)
	var sw := deg_to_rad(float(KNOB["swing"]))
	var at := func(t: float, r: float) -> Vector2: return o + Vector2(sin(lerpf(-sw, sw, t)), -cos(lerpf(-sw, sw, t))) * r
	for i in 400:
		var t := i / 399.0
		var wide := lerpf(0.0006, 0.0095, t)
		s.line(at.call(t, 0.05), at.call(t, 0.05 + wide), 0.0011, Palette.EYE_VEIN if t > 0.8 else Palette.NEAR_BLACK, 1.0, 0.0, 0.0)
	for i in 11:
		s.line(at.call(i / 10.0, 0.047), at.call(i / 10.0, 0.05), 0.0009, Palette.NEAR_BLACK, 1.0, 0.0, 0.0)
	for a: Array in [["0", 0.0385, 0.1265], ["50", 0.0755, 0.0095], ["100", 0.1095, 0.1265]]:
		s.write(a[0], a[1], a[2], 0.0095 if a[0] == "0" else 0.0078, 0.0135, 0.0033, 0.0016, Palette.EYE_VEIN if a[0] == "100" else Palette.NEAR_BLACK, 1.0, 0.0, 0.0)
	s.disc(0.085, 0.085, 0.034, Palette.SOOT, 0.5, 0.35)  # greasy from fingers round the knob
	s.crack(0.03, 0.02, 0.1, 0.9, Palette.SOOT, 0.85)
	s.disc(0.085, 0.158, 0.0045, Palette.BRASS_DARK)
	s.line(Vector2(0.082, 0.156), Vector2(0.088, 0.16), 0.001, Palette.NEAR_BLACK, 1.0, 0.0, 0.0)
	s.dirt(Palette.VARNISH, 0.45, 0.035, 41, 0.52, func(_x: float, y: float) -> float: return 0.3 + y * 0.35)
	s.grain(0.05)
	return s

func _cmf_knob() -> Sheet:  # the cockerel handle, 0.03 x 0.08: black bakelite, a white line that is worn at the grip
	var s := Base._s(0.03, 0.08, 384.0, 6724)
	s.base([Palette.FELT_BLACK, Palette.CABLE_BLACK, Palette.STEEL_DARK], 0.03)
	s.lip(0.0, 0.0, 0.03, 0.08, Palette.CONCRETE, Palette.NEAR_BLACK, 0.8)
	s.disc(0.015, 0.06, 0.014, Palette.WOOD_DARK, 0.8, 0.4)
	s.rect(0.0125, 0.0, 0.005, 0.05, Palette.TEXT_PAPER)
	s.line(Vector2(0.012, 0.036), Vector2(0.018, 0.051), 0.002, Palette.WALLPAPER_DARK, 0.8, 0.001, 0.4)
	s.grain(0.06)
	return s

func _cmf_core() -> Sheet:  # a rewound choke, 0.12 x 0.1: steel plates above and below, oiled paper and twine between
	var s := Base._s(0.12, 0.1, 320.0, 6725)
	s.base([Palette.STEEL_DARK, Palette.SOOT, Palette.FELT_GREY], 0.03)
	for i in 8:  # the plates of the core
		for band: float in [0.0, 0.082]:
			s.rect(0.0, band + i * 0.0025, 0.12, 0.0008, Palette.RUST if i % 3 else Palette.CONCRETE_DARK, 0.8)
	s.rect(0.012, 0.018, 0.096, 0.064, Palette.VARNISH_LIGHT)
	var n := s.noise(0.03, 7, Vector2(1.5, 0.3))
	for y in range(int(0.018 * s.ppm), int(0.082 * s.ppm)):
		for x in range(int(0.012 * s.ppm), int(0.108 * s.ppm)):
			if n[y * s.w + x] > 0.55:
				s.mix(x, y, Palette.VARNISH, 0.8)
			elif n[y * s.w + x] < 0.38:
				s.mix(x, y, Palette.STRAW, 0.7)
	for x: float in [0.026, 0.056, 0.088]:
		s.line(Vector2(x, 0.018), Vector2(x + 0.004, 0.082), 0.0012, Palette.WHITEWASH_DARK, 0.95, 0.001, 0.0)
	s.lip(0.012, 0.018, 0.096, 0.064, Palette.PAPER, Palette.NEAR_BLACK, 0.8)
	s.line(Vector2(0.108, 0.03), Vector2(0.12, 0.024), 0.0018, Palette.COPPER, 1.0, 0.0, 0.0)
	s.line(Vector2(0.108, 0.07), Vector2(0.12, 0.076), 0.0018, Palette.COPPER, 1.0, 0.0, 0.0)
	s.disc(0.072, 0.066, 0.018, Palette.NEAR_BLACK, 0.75, 0.5)  # it got hot here once
	Cab._dust(s, 0.0, 0.0, 0.12, 0.005)
	s.grain(0.07)
	return s

# Tin scale beside the bar, 0.056 x 0.236: 60 at the bottom .. 100 at the top (degrees).
func _cmf_scale() -> Sheet:
	var s := Base._s(0.056, 0.236, 384.0, 6726)
	s.base([Palette.ALUMINIUM, Palette.CONCRETE_LIGHT, Palette.ALUMINIUM], 0.05)
	s.lip(0.0, 0.0, 0.056, 0.236, Palette.TEXT_PAPER, Palette.SOOT, 0.7)
	for i in 41:
		var y := 0.118 + RUN - 2.0 * RUN * i / 40.0
		var ten := i % 10 == 0
		if i % 2 == 0:
			s.line(Vector2(0.055, y), Vector2(0.0425 if ten else (0.047 if i % 10 == 0 else 0.0505), y), 0.0015 if ten else 0.0007, Palette.NEAR_BLACK, 1.0, 0.0, 0.0)
		if ten:
			var text := str(60 + i)
			s.write(text, 0.0035 if text.length() == 3 else 0.0145, clampf(y - 0.0078, 0.012, 0.21), 0.0092, 0.0155, 0.0032, 0.0017, Palette.NEAR_BLACK, 1.0, 0.0, 0.0)
	s.edge_wear(Palette.RUST, 0.8, 0.004, 51)
	s.dirt(Palette.WALLPAPER_DARK, 0.5, 0.03, 41, 0.55, func(_x: float, y: float) -> float: return 0.3 + y * 0.3)
	s.grain(0.06)
	return s

func _cmf_bar() -> Sheet:  # the notched brass bar, 0.02 x 0.236
	var s := Base._s(0.02, 0.236, 384.0, 6727)
	s.base([Palette.BRASS_DARK, Palette.GUARD_BRASS, Palette.BRASS_DARK], 0.03)
	for i in 41:
		var y := 0.118 + RUN - 2.0 * RUN * i / 40.0
		s.rect(0.0, y - 0.0009, 0.02 if i % 10 == 0 else 0.0125, 0.0018, Palette.NEAR_BLACK)
	s.lip(0.0, 0.0, 0.02, 0.236, Palette.BRASS, Palette.PANEL_DARK, 0.8)
	s.dirt(Palette.SOOT, 0.6, 0.02, 41, 0.5, func(_x: float, y: float) -> float: return 0.35 + absf(y - 0.45) * 0.8)
	s.grain(0.07)
	return s

# Four breakers one above another on the sheet, each 0.1 x 0.055: 0 = left, 1 = right, and thirty years apart.
func _cmf_breaker() -> Sheet:
	var s := Base._s(0.1, 0.22, 512.0, 6728)
	for i in 4:
		var y := i * 0.055
		var cols: Array = [[Palette.FELT_BLACK, Palette.STEEL_DARK, Palette.CABLE_BLACK], [Palette.WOOD_DARK, Palette.RUST, Palette.WOOD_DARK],
			[Palette.STEEL_DARK, Palette.FELT_BLACK, Palette.STEEL_DARK], [Palette.WHITEWASH_DARK, Palette.CONCRETE, Palette.WHITEWASH_DARK]][i]
		s.base(cols, 0.03, 0, int(y * s.ppm), 99999, int((y + 0.055) * s.ppm))
		s.lip(0.0, y, 0.1, 0.055, Palette.FENCE_GREY, Palette.NEAR_BLACK, 0.9)
		s.rect(0.0185, y + 0.0155, 0.063, 0.024, Palette.NEAR_BLACK)  # the slot of the lever
		s.lip(0.0185, y + 0.0155, 0.063, 0.024, Palette.CONCRETE, Palette.NEAR_BLACK, 0.8, false)
		s.write("0", 0.005, y + 0.0175, 0.009, 0.02, 0.0, 0.0018, Palette.EYE_VEIN if i == 3 else Palette.WARNING_RED, 1.0, 0.0, 0.0)
		s.write("1", 0.0845, y + 0.0175, 0.011, 0.02, 0.0, 0.0018, Palette.NEAR_BLACK if i == 3 else Palette.TEXT_PAPER, 1.0, 0.0, 0.0)
		for q: Vector2 in [Vector2(0.008, 0.008), Vector2(0.092, 0.047)]:
			s.bolt(q.x, y + q.y, 0.0032, 0.006)
		s.scratches(0.012, y + 0.002, 0.075, 0.05, 7, Palette.CONCRETE, 0.6, 0.012)
		Cab._dust(s, 0.0, y, 0.1, 0.004, 0.6)
	# One got too warm: its case is burnt over the slot
	s.disc(0.06, 0.119, 0.013, Palette.NEAR_BLACK, 0.8, 0.5)
	s.grain(0.06)
	return s

# The four levers side by side, each 0.018 x 0.034: ivory plastic, a whittled peg, ivory again, one wound with blue tape.
func _cmf_lever() -> Sheet:
	var s := Base._s(0.072, 0.034, 512.0, 6729)
	for i in 4:
		var x := i * 0.018
		var cols: Array = [[Palette.COAX_CREAM, Palette.TEXT_PAPER], [Palette.VARNISH_LIGHT, Palette.PAPER], [Palette.TEXT_PAPER, Palette.PAPER], [Palette.COAX_CREAM, Palette.WHITEWASH_LIGHT]][i]
		s.base(cols, 0.01, int(x * s.ppm), 0, int((x + 0.018) * s.ppm))
		s.lip(x, 0.0, 0.018, 0.034, Palette.TEXT_PAPER, Palette.SOOT, 0.8)
		s.line(Vector2(x + 0.006, 0.006), Vector2(x + 0.006, 0.028), 0.0, Palette.SOOT, 0.6, 0.0, 0.0)  # grooves for the thumb
		s.line(Vector2(x + 0.012, 0.006), Vector2(x + 0.012, 0.028), 0.0, Palette.SOOT, 0.6, 0.0, 0.0)
		s.disc(x + 0.009, 0.018, 0.006, Palette.VARNISH, 0.4, 0.5)
		if i == 3:
			s.rect(x, 0.011, 0.018, 0.013, Palette.GUARD_OLD_CAP_TOP)
			for j in 2:
				s.line(Vector2(x, 0.013 + j * 0.006), Vector2(x + 0.018, 0.016 + j * 0.006), 0.0, Palette.NEAR_BLACK, 0.9, 0.0, 0.0)
	s.grain(0.05)
	return s

func _cmf_labels() -> Sheet:  # still without words, like cab_labels
	var s := Base._s(LABEL_SHEET.x, LABEL_SHEET.y, 384.0, 6730)
	s.clear_alpha()
	for id: String in LABELS:
		match id:
			"headBob", "fov": Cab._enamel(s, LABELS[id])
			"back": Cab._card(s, LABELS[id])
			_: Cab._sticking_plaster(s, LABELS[id], id == "dot" or id == "fullscreen")
	return s

# The list of keys: thin office paper, folded in four, glued to the tin by its corners; read with dirty hands for years.
func _cab_keys() -> Sheet:
	var s := Base._s(PAPER.x, PAPER.y, 512.0, 6731)
	var old := Palette.TEXT_PAPER.lerp(Palette.PAPER, 0.6)
	s.base([old, Palette.TEXT_PAPER.lerp(Palette.PAPER, 0.35), old, old], 0.3)
	s.dirt(Palette.PAPER, 0.75, 0.16, 11, 0.42, func(x: float, y: float) -> float: return 0.25 + 1.5 * maxf(0.0, absf(x - 0.5) - 0.25) + 1.2 * maxf(0.0, absf(y - 0.5) - 0.3))
	# Glue soaked through where the corners are stuck
	for q: Vector2 in [Vector2(0.012, 0.012), Vector2(0.462, 0.01), Vector2(0.01, 0.664), Vector2(0.464, 0.666)]:
		s.disc(q.x, q.y, 0.03, Palette.PAPER, 0.8, 0.3)
		s.disc(q.x, q.y, 0.019, Palette.WALLPAPER, 0.6, 0.35)
	# A ring of tea, thumbs of grease down the right edge where the keys are, one long smear
	for i in 260:
		var a := TAU * i / 260.0
		if sin(a * 2.0 + 0.6) > -0.75:
			s.disc(0.33 + cos(a) * 0.052, 0.606 + sin(a) * 0.05, 0.0016, Palette.VARNISH_LIGHT, 0.3, 0.6)
	for q: Array in [[0.447, 0.2, 0.017], [0.455, 0.235, 0.014], [0.45, 0.39, 0.016], [0.02, 0.47, 0.018], [0.24, 0.355, 0.02]]:
		s.disc(q[0], q[1], q[2], Palette.VARNISH, 0.24, 0.25)
		s.disc(q[0] + 0.002, q[1] + 0.002, q[2] * 0.6, Palette.VARNISH, 0.16, 0.4)
	s.line(Vector2(0.25, 0.35), Vector2(0.33, 0.395), 0.009, Palette.VARNISH, 0.03, 0.002, 0.5)
	# The folds: a dark crease with a light lip, dirt caught in it
	var fold := PAPER.y * 0.497
	s.line(Vector2(0.0, fold), Vector2(PAPER.x, fold + 0.002), 0.0, Palette.WALLPAPER_DARK, 0.65, 0.001, 0.0)
	s.line(Vector2(0.0, fold + 0.0022), Vector2(PAPER.x, fold + 0.0042), 0.0, Palette.COAX_CREAM, 0.8, 0.001, 0.0)
	s.line(Vector2(0.238, 0.0), Vector2(0.236, PAPER.y), 0.0, Palette.WALLPAPER, 0.7, 0.001, 0.0)
	s.disc(0.237, fold + 0.001, 0.0045, Palette.SOOT, 0.9, 0.5)  # worn through where they cross
	# What the printer put there: rules under the headings, a double one over the remarks
	var y := FIRST
	for n: int in GROUPS:
		s.line(Vector2(MARGIN, y + ROW + 0.0008), Vector2(PAPER.x * 0.36, y + ROW + 0.0008), 0.0, Palette.PANEL_DARK, 0.8, 0.0, 0.0, 0.06)
		y += ROW * (n + 1) + GROUP_GAP
	var top: float = LINES["remark"].position.y - 0.001
	for d: float in [0.0, 0.004]:
		s.line(Vector2(MARGIN, top - d), Vector2(PAPER.x - MARGIN, top - d), 0.0, Palette.PANEL_DARK, 0.85, 0.0, 0.0, 0.05)
	# The frame of the rubber stamp: pressed harder on one side
	var r: Rect2 = LINES["stamp"]
	for inset: float in [0.0015, 0.0055]:
		var f := r.grow(-inset)
		var c := [f.position, Vector2(f.end.x, f.position.y), f.end, Vector2(f.position.x, f.end.y)]
		for i in 4:
			s.line(c[i], c[(i + 1) % 4], 0.001 if inset < 0.003 else 0.0, Palette.GUARD_ARMBAND, 0.85 if i in [1, 2] else 0.6, 0.0004, 0.2, 0.12 if i in [1, 2] else 0.3)
	s.edge_wear(Palette.WALLPAPER_DARK, 0.7, 0.006, 51)
	# Torn edges: bites out of the rim, so the tin shows
	var n := s.noise(0.02, 77)
	for yy in s.h:
		for x in s.w:
			var d := minf(minf(x, s.w - 1 - x), minf(yy, s.h - 1 - yy))
			var i := yy * s.w + x
			if d < 3.0 and d < (n[i] - 0.42) * 12.0:
				s.p[i] = Color(s.p[i], 0.0)
			elif d < 6.0 and d < (n[i] - 0.42) * 12.0 + 1.5:
				s.mix(x, yy, Palette.WALLPAPER_DARK, 0.6)
	for yy in range(0, 26):  # the lower right corner is gone
		for x in range(0, 26 - yy + s.rng.randi_range(0, 3)):
			var i := (s.h - 1 - yy) * s.w + s.w - 1 - x
			s.p[i] = Color(s.p[i], 0.0)
	s.grain(0.035)
	return s

# The same paper as you see it from further away: typing too small to read, words and dots in the same lines.
func _cab_type() -> Sheet:
	var s := _cab_keys()
	var word := func(x0: float, y0: float, letters: int, c: Color) -> void:
		for i in letters:
			for q in 26:
				s.mix(int((x0 + i * 0.015) * s.ppm) + s.rng.randi_range(0, 5), int(y0 * s.ppm) + s.rng.randi_range(0, 7), c, 0.95)
	word.call(LINES["title"].position.x, LINES["title"].position.y + 0.007, 13, Palette.NEAR_BLACK)
	for i in 2:
		word.call(LINES["stamp"].position.x + 0.02, LINES["stamp"].position.y + 0.012 + i * 0.025, 8, Palette.GUARD_ARMBAND)
	var y := FIRST + 0.004
	for n: int in GROUPS:
		word.call(MARGIN, y, 5, Palette.NEAR_BLACK)
		for i in n:
			y += ROW
			var long := s.rng.randi_range(5, 19)
			word.call(MARGIN, y, long, Palette.NEAR_BLACK)
			for d in range(long + 1, 27):
				s.rect(MARGIN + d * 0.015, y + 0.012, 0.004, 0.004, Palette.NEAR_BLACK)
			word.call(MARGIN + 28 * 0.015, y, 2, Palette.NEAR_BLACK)
		y += ROW + GROUP_GAP
	return s

func _cab_runner() -> Sheet:  # red celluloid, 0.5 x 0.03, scratched and gone dull
	var s := Base._s(0.5, 0.03, 384.0, 6732)
	s.base([Palette.EYE_VEIN, Palette.GUARD_VEINS, Palette.EYE_VEIN], 0.02)
	s.scratches(0.0, 0.0, 0.5, 0.03, 50, Palette.EYE_LID_RIM, 0.8, 0.02)
	s.rect(0.0, 0.0, 0.5, 0.0015, Palette.EYE_LID_RIM, 0.9)
	s.grain(0.05)
	return s
