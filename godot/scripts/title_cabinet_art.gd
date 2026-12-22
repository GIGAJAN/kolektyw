# Painter of what is inside the fuse cabinet of the title stairwell (#671): the settings, as 1990s block electrics.
# Same hand and helpers as title_stairwell_art.gd (Sheet: metres in, hard pixels out); baked by tools/bake_title_stairwell.gd.
extends RefCounted

const Base := preload("res://scripts/title_stairwell_art.gd")
const Sheet := Base.Sheet
const DIR := Base.DIR
const NAMES := ["cab_in", "cab_door_in", "cab_volt", "cab_coil", "cab_scale", "cab_switch", "cab_bake", "cab_copper", "cab_buttons",
	"cab_pills", "cab_fuse", "cab_labels", "cab_web"]

# Where each label lies on cab_labels.png, in metres of that sheet. Wider ones carry longer names.
const LABELS := {
	"volume": Rect2(0.0, 0.0, 0.19, 0.078), "keys": Rect2(0.0, 0.084, 0.284, 0.042), "comfort": Rect2(0.2, 0.0, 0.136, 0.042),
	"mouse": Rect2(0.0, 0.132, 0.284, 0.042), "invertY": Rect2(0.0, 0.18, 0.2, 0.078), "retro": Rect2(0.0, 0.264, 0.216, 0.078),
	"back": Rect2(0.225, 0.18, 0.08, 0.075),
}
const LABEL_SHEET := Vector2(0.34, 0.345)
# The dial of the volume: centre of the needle and its swing, in metres from the top left of its 0.18 x 0.18 face
const DIAL := {"pivot": Vector2(0.09, 0.122), "needle": 0.072, "swing": 58.0}

static func paint(name: String) -> Image:
	return (load("res://scripts/title_cabinet_art.gd").new().call("_" + name) as Sheet).image()

# Thirty years of dust lie on every upper edge: a ragged pale fringe.
static func _dust(s: Sheet, xm: float, ym: float, wm: float, deep: float, a := 0.75) -> void:
	for x in range(int(xm * s.ppm), int((xm + wm) * s.ppm)):
		var n := deep * s.ppm * s.rng.randf_range(0.3, 1.15)
		for y in int(ceilf(n)):
			s.mix(x, int(ym * s.ppm) + y, Palette.WALLPAPER_LIGHT, a * (1.0 - y / maxf(1.0, n) * 0.6))

func _cab_in() -> Sheet:  # back of the open cabinet, 0.5 x 0.7: a mounting board, wires, the scorch
	var s := Base._s(0.5, 0.7, 256.0, 6710)
	s.base([Palette.SOOT, Palette.STEEL_DARK, Palette.SOOT], 0.12)
	s.rect(0.018, 0.016, 0.464, 0.668, Palette.WOOD, 0.95)
	var gr := s.noise(0.2, 4, Vector2(0.06, 1.8))  # plywood grain, standing
	for y in range(int(0.016 * s.ppm), int(0.684 * s.ppm)):
		for x in range(int(0.018 * s.ppm), int(0.482 * s.ppm)):
			if gr[y * s.w + x] > 0.56:
				s.mix(x, y, Palette.WOOD_DARK, 0.55)
			elif gr[y * s.w + x] < 0.36:
				s.mix(x, y, Palette.VARNISH, 0.6)
	s.lip(0.018, 0.016, 0.464, 0.668, Palette.VARNISH_LIGHT, Palette.NEAR_BLACK, 0.7)
	# The wires come in top left, run down the middle in a bundle and leave it one by one
	var cols := [Palette.BRICK, Palette.WHITEWASH_DARK, Palette.CABLE_BLACK, Palette.WALLPAPER, Palette.GUARD_OLD_CAP_TOP]
	for i in 5:
		var x := 0.219 + i * 0.009
		s.line(Vector2(0.07 + i * 0.008, 0.0), Vector2(0.075 + i * 0.008, 0.02), 0.004, cols[i], 1.0)
		s.line(Vector2(x, 0.02 + i * 0.004), Vector2(0.08, 0.02 + i * 0.004), 0.004, cols[i], 1.0, 0.002, 0.1)
		s.line(Vector2(x, 0.02), Vector2(x + 0.002, 0.42 + i * 0.012), 0.004, cols[i], 1.0, 0.003, 0.1)
		s.line(Vector2(x + 0.002, 0.42 + i * 0.012), Vector2([0.1, 0.4, 0.25, 0.1, 0.4][i], 0.43 + i * 0.012), 0.004, cols[i], 1.0, 0.003, 0.1)
	for y: float in [0.12, 0.29, 0.395]:  # tin clips holding the bundle
		s.rect(0.208, y, 0.058, 0.009, Palette.ALUMINIUM, 0.9)
		s.lip(0.208, y, 0.058, 0.009, Palette.WHITEWASH_LIGHT, Palette.NEAR_BLACK, 0.7)
	# The scorch round the burnt fuse: soot climbs up the board from it
	var n := s.noise(0.05, 33)
	for y in s.h:
		for x in s.w:
			var q := Vector2(x, y) / s.ppm - Vector2(0.25, 0.6)
			q.y *= 0.45 if q.y < 0.0 else 1.6
			var v := 1.25 - q.length() / 0.085 + (n[y * s.w + x] - 0.5) * 1.3
			if v > 0.55:
				s.mix(x, y, Palette.NEAR_BLACK, 0.95)
			elif v > 0.2:
				s.mix(x, y, Palette.SOOT, 0.75)
	s.dirt(Palette.FOG_CELLAR, 0.65, 0.1, 41, 0.45, func(_x: float, y: float) -> float: return 0.35 + y * 0.6)
	s.dirt(Palette.WALLPAPER_DARK, 0.55, 0.03, 43, 0.5, func(_x: float, y: float) -> float: return maxf(0.0, y - 0.9) * 8.0)
	s.grain(0.07)
	return s

func _cab_door_in() -> Sheet:  # inside of the door, 0.5 x 0.7, hinge on the left: somebody kept the readings here in pencil
	var s := Base._tin(Base._s(0.5, 0.7, 224.0, 6711), Palette.TILE_GREEN_GREY, Palette.PAINT_GREEN_FADED)
	s.lip(0.03, 0.03, 0.44, 0.64, Palette.FOG_CELLAR, Palette.WHITEWASH_LIGHT, 0.6)
	s.lip(0.045, 0.045, 0.41, 0.61, Palette.WHITEWASH_LIGHT, Palette.FOG_CELLAR, 0.4)
	var rows := ["1.12  220 В", "3.12  205 В", "9.12  180 В", "14.12 140 В", "20.12  НЕТ"]
	for i in rows.size():
		s.write(rows[i], 0.075 + s.rng.randf() * 0.012, 0.09 + i * 0.062, 0.021, 0.036, 0.0095, 0.0022, Palette.PANEL_DARK, 0.85, 0.0008, 0.1, 0.12)
	s.line(Vector2(0.07, 0.392), Vector2(0.38, 0.384), 0.002, Palette.PANEL_DARK, 0.85, 0.002)
	s.line(Vector2(0.075, 0.4), Vector2(0.3, 0.396), 0.002, Palette.PANEL_DARK, 0.8, 0.002)
	s.write("НЕ ТРОНЬ", 0.075, 0.535, 0.033, 0.055, 0.0135, 0.0055, Palette.EYE_VEIN, 0.9, 0.001, 0.4, 0.1, 0.12)
	s.scratches(0.36, 0.3, 0.12, 0.16, 26, Palette.ALUMINIUM, 0.6, 0.05)
	s.dirt(Palette.FOG_CELLAR, 0.6, 0.06, 44, 0.42, func(x: float, y: float) -> float: return clampf(1.1 - Vector2((x - 0.92) * 0.7, y - 0.5).length() * 5.0, 0.0, 1.0))  # greasy hands
	return s

func _cab_volt() -> Sheet:  # panel voltmeter 0.18 x 0.18: black bakelite, cream dial 0 .. 10
	var s := Base._s(0.18, 0.18, 384.0, 6712)
	s.base([Palette.FELT_BLACK, Palette.STEEL_DARK, Palette.FELT_BLACK, Palette.CABLE_BLACK], 0.04)
	s.lip(0.0, 0.0, 0.18, 0.18, Palette.FENCE_GREY, Palette.NEAR_BLACK, 0.9)
	s.disc(0.09, 0.088, 0.084, Palette.FENCE_GREY)
	s.disc(0.091, 0.09, 0.083, Palette.NEAR_BLACK)
	s.disc(0.09, 0.089, 0.079, Palette.TEXT_PAPER)
	var stain := s.noise(0.05, 9)
	for y in s.h:
		for x in s.w:
			if Vector2(x / s.ppm - 0.09, y / s.ppm - 0.089).length() < 0.079:
				var v := stain[y * s.w + x]
				s.mix(x, y, Palette.PAPER, 0.8 if v > 0.6 else (0.35 if v > 0.5 else 0.0))
	var o: Vector2 = DIAL["pivot"]
	var sw := deg_to_rad(float(DIAL["swing"]))
	var at := func(t: float, r: float) -> Vector2: return o + Vector2(sin(lerpf(-sw, sw, t)), -cos(lerpf(-sw, sw, t))) * r
	for i in 240:  # the arc, its last fifth red
		var t := i / 239.0
		s.disc(at.call(t, 0.0735).x, at.call(t, 0.0735).y, 0.0026 if t > 0.8 else 0.0014, Palette.EYE_VEIN if t > 0.8 else Palette.NEAR_BLACK)
	for i in 11:
		var long := i % 2 == 0
		s.line(at.call(i / 10.0, 0.062 if long else 0.067), at.call(i / 10.0, 0.0735), 0.0018 if long else 0.001, Palette.NEAR_BLACK, 1.0, 0.0, 0.0)
	for i in 3:
		var q: Vector2 = at.call(i / 2.0, 0.048)
		var ink := Palette.EYE_VEIN if i == 2 else Palette.NEAR_BLACK
		s.write(["0", "5", "10"][i], q.x - (0.0135 if i == 2 else 0.006), q.y - 0.009, 0.012, 0.019, 0.005, 0.0022, ink, 1.0, 0.0, 0.0)
	# Lower half: the bakelite mask over the works, a slot screw, a serial number
	for y in range(int(0.128 * s.ppm), int(0.17 * s.ppm)):
		for x in s.w:
			if Vector2(x / s.ppm - 0.09, y / s.ppm - 0.089).length() < 0.081:
				s.mix(x, y, Palette.STEEL_DARK if s.rng.randf() > 0.15 else Palette.FELT_BLACK, 1.0)
	s.rect(0.026, 0.127, 0.128, 0.0035, Palette.FENCE_GREY, 0.9)
	s.disc(0.09, 0.15, 0.0075, Palette.BRASS_DARK)
	s.line(Vector2(0.085, 0.147), Vector2(0.095, 0.153), 0.0012, Palette.NEAR_BLACK, 1.0, 0.0, 0.0)
	for q: Vector2 in [Vector2(0.013, 0.013), Vector2(0.167, 0.013), Vector2(0.013, 0.167), Vector2(0.167, 0.167)]:
		s.bolt(q.x, q.y, 0.0055, 0.014)
	# A cracked glass, a chipped corner, dust
	s.line(Vector2(0.03, 0.05), Vector2(0.062, 0.078), 0.0, Palette.WHITEWASH_DARK, 0.9, 0.002, 0.0)
	s.line(Vector2(0.062, 0.078), Vector2(0.058, 0.12), 0.0, Palette.CONCRETE, 0.8, 0.002, 0.0)
	s.dirt(Palette.VARNISH, 0.5, 0.03, 41, 0.5, func(_x: float, y: float) -> float: return 0.25 + y * 0.45)
	_dust(s, 0.0, 0.0, 0.18, 0.007)
	_dust(s, 0.03, 0.128, 0.12, 0.004, 0.6)
	s.grain(0.05)
	return s

func _cab_coil() -> Sheet:  # wire-wound ceramic tube, 0.4 long, 0.07 round: hundreds of turns, some burnt, some pulled apart
	var s := Base._s(0.4, 0.07, 320.0, 6713)
	s.base([Palette.WHITEWASH_DARK, Palette.WHITEWASH_LIGHT, Palette.WALLPAPER_LIGHT], 0.03)
	var x := int(0.022 * s.ppm)
	while x < int(0.378 * s.ppm):
		var c: Color = [Palette.COPPER_DARK, Palette.VARNISH_LIGHT, Palette.RUST_BRIGHT, Palette.COPPER_DARK][s.rng.randi() % 4]
		var burnt := absf(x / s.ppm - 0.27) < 0.03
		for y in s.h:
			var lean := int(float(y) / s.h * 1.6)
			s.mix(x + lean, y, c.lerp(Palette.SOOT, 0.75 if burnt else 0.0), 1.0)
			s.mix(x + lean + 1, y, Palette.PANEL_DARK, 0.9)
		x += 2 if s.rng.randf() > 0.06 else 4
	s.rect(0.02, 0.026, 0.36, 0.008, Palette.COPPER, 0.6)  # where the slider has rubbed the wire bright
	s.dirt(Palette.SOOT, 0.5, 0.03, 41, 0.5, func(_x: float, _y: float) -> float: return 0.5)
	_dust(s, 0.0, 0.0, 0.4, 0.012, 0.6)
	s.grain(0.08)
	return s

func _cab_scale() -> Sheet:  # the painted scale under it, 0.42 x 0.036, from 0.2 to 3
	var s := Base._s(0.42, 0.036, 384.0, 6714)
	s.base([Palette.ALUMINIUM, Palette.CONCRETE_LIGHT, Palette.ALUMINIUM], 0.05)
	s.lip(0.0, 0.0, 0.42, 0.036, Palette.TEXT_PAPER, Palette.SOOT, 0.7)
	for i in 29:
		var v := 0.2 + i * 0.1
		var x := 0.04 + 0.34 * i / 28.0
		var whole := absf(v - roundf(v)) < 0.01
		var half := absf(v * 2.0 - roundf(v * 2.0)) < 0.01
		s.line(Vector2(x, 0.002), Vector2(x, 0.013 if whole else (0.01 if half else 0.006)), 0.0017 if whole else 0.0009, Palette.NEAR_BLACK, 1.0, 0.0, 0.0)
		if whole:
			s.write(str(int(roundf(v))), x - 0.0055, 0.0165, 0.011, 0.0145, 0.0, 0.002, Palette.NEAR_BLACK, 1.0, 0.0, 0.0)
	s.edge_wear(Palette.RUST, 0.8, 0.005, 51)
	s.dirt(Palette.WALLPAPER_DARK, 0.5, 0.03, 41, 0.55, func(_x: float, y: float) -> float: return 0.35 + y * 0.3)
	s.bolt(0.012, 0.018, 0.005, 0.012)
	s.bolt(0.408, 0.018, 0.005, 0.012)
	s.grain(0.06)
	return s

func _cab_switch() -> Sheet:  # porcelain base of a knife switch, 0.12 x 0.15: 1 = on is up, 0 = off is down
	var s := Base._s(0.12, 0.15, 384.0, 6715)
	s.base([Palette.WHITEWASH_LIGHT, Palette.TEXT_PAPER, Palette.WHITEWASH_LIGHT], 0.05)
	s.lip(0.0, 0.0, 0.12, 0.15, Palette.TEXT_PAPER, Palette.SOOT, 0.9)
	s.lip(0.006, 0.006, 0.108, 0.138, Palette.SOOT, Palette.TEXT_PAPER, 0.3)
	for y: float in [0.03, 0.12]:  # soot of thirty years of sparks where the blade lands
		s.disc(0.05, y, 0.03, Palette.SOOT, 0.45, 0.5)
		s.disc(0.05, y, 0.019, Palette.NEAR_BLACK, 0.5, 0.5)
	s.write("1", 0.0065, 0.014, 0.014, 0.024, 0.0, 0.0024, Palette.LAMPERIA_LINE, 1.0, 0.0, 0.1)
	s.write("0", 0.0075, 0.112, 0.013, 0.024, 0.0, 0.0024, Palette.EYE_VEIN, 1.0, 0.0, 0.1)
	s.disc(0.1, 0.03, 0.0145, Palette.SOOT)  # the socket of the pilot lamp
	s.disc(0.1, 0.03, 0.0125, Palette.BRASS_DARK)
	s.bolt(0.1, 0.075, 0.006, 0.03)
	s.bolt(0.1, 0.13, 0.006, 0.012)
	s.crack(0.07, 0.15, 0.07, -1.2, Palette.SOOT, 0.9)
	s.edge_wear(Palette.WALLPAPER_DARK, 0.85, 0.007, 51)
	s.dirt(Palette.VARNISH, 0.45, 0.04, 41, 0.52, func(_x: float, y: float) -> float: return 0.3 + y * 0.4)
	_dust(s, 0.0, 0.0, 0.12, 0.006)
	s.grain(0.05)
	return s

func _cab_bake() -> Sheet:  # black bakelite handle, 0.1 x 0.05, rubbed brown where fingers go
	var s := Base._s(0.1, 0.05, 256.0, 6716)
	s.base([Palette.FELT_BLACK, Palette.CABLE_BLACK, Palette.STEEL_DARK], 0.03)
	s.disc(0.05, 0.022, 0.024, Palette.WOOD_DARK, 0.8, 0.4)
	s.disc(0.047, 0.018, 0.01, Palette.RUST, 0.6, 0.4)
	s.lip(0.0, 0.0, 0.1, 0.05, Palette.CONCRETE, Palette.NEAR_BLACK, 0.8)
	s.scratches(0.0, 0.0, 0.1, 0.05, 8, Palette.CONCRETE, 0.6, 0.02)
	s.grain(0.08)
	return s

func _cab_copper() -> Sheet:
	var s := Base._s(0.05, 0.1, 256.0, 6717)
	s.base([Palette.COPPER_DARK, Palette.COPPER, Palette.RUST_BRIGHT], 0.03)
	s.lip(0.0, 0.0, 0.05, 0.1, Palette.BRASS, Palette.PANEL_DARK, 0.8)
	s.dirt(Palette.SOOT, 0.7, 0.02, 41, 0.5, func(_x: float, y: float) -> float: return 0.75 - y * 0.4)
	s.grain(0.08)
	return s

# Push-button post: left part 0.23 x 0.085 = the box, then four caps 0.045 x 0.045 in a row below it.
func _cab_buttons() -> Sheet:
	var s := Base._s(0.23, 0.13, 320.0, 6718)
	s.base([Palette.GUARD_OLD_CAP_TOP, Palette.GUARD_OLD_CAP_CROWN, Palette.GUARD_OLD_CAP_TOP], 0.06)
	s.peel([Palette.RUST, Palette.RUST_BRIGHT], 0.72, 0.03, 12, 0.0, 0.085, func(x: float, y: float) -> float: return maxf(0.0, 0.1 - minf(minf(x, 1.0 - x), minf(y, absf(0.65 - y)))) * 3.0)
	s.lip(0.0, 0.0, 0.23, 0.085, Palette.WHITEWASH_LIGHT, Palette.NEAR_BLACK, 0.8)
	for i in 4:
		s.disc(0.034 + i * 0.054, 0.045, 0.026, Palette.NEAR_BLACK, 0.95, 0.12)
	for q: Vector2 in [Vector2(0.008, 0.008), Vector2(0.222, 0.008), Vector2(0.008, 0.077), Vector2(0.222, 0.077)]:
		s.bolt(q.x, q.y, 0.0045, 0.02)
	_dust(s, 0.0, 0.0, 0.23, 0.007)
	for i in 4:
		var x := i * 0.05
		var red := i == 3
		for y in range(int(0.0855 * s.ppm), s.h):
			for q in range(int(x * s.ppm), int((x + 0.045) * s.ppm)):
				s.mix(q, y, (Palette.BRICK if red else Palette.FELT_BLACK) if s.rng.randf() > 0.2 else (Palette.OXIDE_RED if red else Palette.STEEL_DARK), 1.0)
		s.lip(x, 0.086, 0.045, 0.044, Palette.CONCRETE, Palette.NEAR_BLACK, 0.8)
		var c := Vector2(x + 0.0225, 0.108)
		if not red:  # arrows, half worn away by thumbs
			var d: Vector2 = [Vector2.LEFT, Vector2.UP, Vector2.RIGHT][i]
			s.line(c - d * 0.011, c + d * 0.011, 0.0022, Palette.TEXT_PAPER, 1.0, 0.0, 0.1, 0.06)
			for side: Vector2 in [d.orthogonal(), -d.orthogonal()]:
				s.line(c + d * 0.012, c + d * 0.002 + side * 0.009, 0.0022, Palette.TEXT_PAPER, 1.0, 0.0, 0.1, 0.06)
	s.grain(0.06)
	return s

# A box of tablets against the swaying (comfort = motion sickness): the front 0.13 x 0.06, below it the strip that sticks out.
func _cab_pills() -> Sheet:
	var s := Base._s(0.13, 0.095, 384.0, 6719)
	s.base([Palette.TEXT_PAPER, Palette.COAX_CREAM, Palette.WHITEWASH_LIGHT], 0.05)
	s.rect(0.0, 0.0, 0.13, 0.013, Palette.BRICK)
	s.rect(0.0, 0.049, 0.13, 0.011, Palette.BRICK)
	s.write("ОТ КАЧКИ", 0.007, 0.021, 0.0102, 0.0205, 0.0045, 0.002, Palette.GUARD_ARMBAND, 1.0, 0.0, 0.1)
	s.lip(0.0, 0.0, 0.13, 0.06, Palette.TEXT_PAPER, Palette.SOOT, 0.7)
	s.crack(0.095, 0.0, 0.06, 1.8, Palette.WALLPAPER_DARK, 0.9)  # squashed corner
	s.dirt(Palette.WALLPAPER, 0.5, 0.03, 41, 0.55, func(_x: float, y: float) -> float: return 0.4 + y * 0.2)
	s.rect(0.0, 0.0605, 0.13, 0.035, Palette.ALUMINIUM)
	for i in 5:
		var x := 0.014 + i * 0.0255
		s.disc(x, 0.078, 0.0098, Palette.SOOT, 0.8)
		if i < 3:
			s.disc(x - 0.001, 0.077, 0.0085, Palette.COAX_CREAM)
		else:  # already taken: torn foil
			s.disc(x, 0.078, 0.007, Palette.NEAR_BLACK, 1.0, 0.4)
	s.grain(0.05)
	return s

# Left half: a whole porcelain screw fuse. Right half: a burnt-out socket (the bent nail across it is a model).
func _cab_fuse() -> Sheet:
	var s := Base._s(0.12, 0.06, 384.0, 6720)
	for i in 2:
		var x := i * 0.06
		var burnt := i == 1
		s.base([Palette.WHITEWASH_LIGHT, Palette.TEXT_PAPER, Palette.WHITEWASH_DARK], 0.03, int(x * s.ppm), 0, int((x + 0.06) * s.ppm))
		s.lip(x, 0.0, 0.06, 0.06, Palette.TEXT_PAPER, Palette.SOOT, 0.9)
		if burnt:
			s.disc(x + 0.03, 0.03, 0.031, Palette.SOOT, 0.8, 0.35)
			s.disc(x + 0.03, 0.026, 0.02, Palette.NEAR_BLACK)
			s.disc(x + 0.03, 0.014, 0.005, Palette.COPPER_DARK)
			s.disc(x + 0.03, 0.046, 0.005, Palette.COPPER_DARK)
		else:
			s.disc(x + 0.031, 0.032, 0.025, Palette.SOOT)
			s.disc(x + 0.03, 0.03, 0.024, Palette.TEXT_PAPER)
			s.disc(x + 0.03, 0.03, 0.017, Palette.WHITEWASH_DARK)
			s.disc(x + 0.029, 0.029, 0.0155, Palette.COAX_CREAM)
			s.disc(x + 0.03, 0.03, 0.0065, Palette.GLASS_DIRTY)
			s.write("6", x + 0.044, 0.044, 0.007, 0.012, 0.0, 0.0012, Palette.EYE_VEIN, 1.0, 0.0, 0.0)
	s.edge_wear(Palette.WALLPAPER_DARK, 0.8, 0.005, 51)
	_dust(s, 0.0, 0.0, 0.12, 0.005)
	s.grain(0.05)
	return s

# All the labels on one sheet, still without words (world_screen.gd writes those in the player's language and the game's font).
func _cab_labels() -> Sheet:
	var s := Base._s(LABEL_SHEET.x, LABEL_SHEET.y, 384.0, 6721)
	s.clear_alpha()
	for id: String in LABELS:
		var r: Rect2 = LABELS[id]
		match id:
			"volume", "keys": _enamel(s, r)
			"back": _card(s, r)
			_: _sticking_plaster(s, r, id == "comfort")
	return s

static func _put(s: Sheet, x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < s.w and y < s.h:
		s.p[y * s.w + x] = c

static func _enamel(s: Sheet, r: Rect2) -> void:  # white enamel plate: chips down to the black iron and rust at the screws
	for y in range(int(r.position.y * s.ppm), int(r.end.y * s.ppm)):
		for x in range(int(r.position.x * s.ppm), int(r.end.x * s.ppm)):
			_put(s, x, y, Palette.TEXT_PAPER if s.rng.randf() > 0.12 else Palette.WHITEWASH_LIGHT)
	s.lip(r.position.x + 0.003, r.position.y + 0.003, r.size.x - 0.006, r.size.y - 0.006, Palette.GUARD_ARMBAND, Palette.GUARD_ARMBAND, 0.85)
	s.lip(r.position.x, r.position.y, r.size.x, r.size.y, Palette.COAX_CREAM, Palette.SOOT, 0.9)
	for i in 4:
		var c := Vector2(r.position.x if i % 2 == 0 else r.end.x, r.position.y if i < 2 else r.end.y)
		var reach := s.rng.randf_range(0.004, 0.011)
		s.disc(c.x, c.y, reach * 1.35, Palette.RUST, 0.8, 0.35)
		s.disc(c.x, c.y, reach, Palette.NEAR_BLACK, 0.95, 0.25)
	for i in 5:
		var q := Vector2(r.position.x + s.rng.randf() * r.size.x, r.position.y + (0.001 if i % 2 == 0 else r.size.y - 0.002))
		s.disc(q.x, q.y, s.rng.randf_range(0.002, 0.004), Palette.NEAR_BLACK, 0.95, 0.3)
		s.run(q.x, q.y, 0.012, 0.004, Palette.RUST_BRIGHT, 0.5)
	_dust(s, r.position.x, r.position.y, r.size.x, 0.004, 0.5)

static func _sticking_plaster(s: Sheet, r: Rect2, fresh: bool) -> void:  # cloth plaster torn off by hand: ragged ends, weave, dirty edges
	var a := r.position * s.ppm
	var b := r.end * s.ppm
	for y in range(int(a.y), int(b.y)):
		var l := a.x + s.rng.randf_range(0.0, 3.5)
		var e := b.x - s.rng.randf_range(0.0, 3.5)
		for x in range(int(l), int(e)):
			var c := Palette.EYE_SCLERA if (x + y) % 2 == 0 else Palette.EYE_SCLERA.lerp(Palette.PAPER, 0.5)
			var d := minf(minf(x - l, e - x), minf(y - a.y, b.y - y))
			if d < 3.0 and s.rng.randf() < (0.35 if fresh else 0.75):
				c = c.lerp(Palette.VARNISH, 0.55)
			_put(s, x, y, c)
	for i in 3:
		var q := Vector2(r.position.x + s.rng.randf_range(0.08, 0.92) * r.size.x, r.position.y + s.rng.randf_range(0.1, 0.9) * r.size.y)
		s.disc(q.x, q.y, s.rng.randf_range(0.005, 0.011), Palette.WALLPAPER, 0.3, 0.3)
	s.line(r.position + Vector2(r.size.x * 0.7, 0.0), r.position + Vector2(r.size.x * 0.73, r.size.y - 0.001), 0.0, Palette.WALLPAPER, 0.8, 0.001, 0.0)  # a crease

static func _card(s: Sheet, r: Rect2) -> void:  # cardboard tag with a hole for the string
	var a := r.position * s.ppm
	var b := r.end * s.ppm
	for y in range(int(a.y), int(b.y)):
		for x in range(int(a.x), int(b.x)):
			var cut := minf(x - a.x, b.x - 1 - x) + (y - a.y)
			if cut > 9.0:
				var edge := minf(minf(x - a.x, b.x - 1 - x), b.y - 1 - y) < 2.0 + s.rng.randf() * 2.0
				_put(s, x, y, Palette.VARNISH_LIGHT if edge else (Palette.PAPER if s.rng.randf() > 0.2 else Palette.WALLPAPER_LIGHT))
	s.disc(r.get_center().x, r.position.y + 0.009, 0.0045, Palette.NEAR_BLACK)
	s.disc(r.position.x + 0.062, r.position.y + 0.058, 0.012, Palette.VARNISH, 0.35, 0.3)  # a greasy thumb

func _cab_web() -> Sheet:  # cobweb in a corner (top left of the picture), 0.16 x 0.16, cut out by alpha
	var s := Base._s(0.16, 0.16, 320.0, 6722)
	s.clear_alpha()
	var ends := []
	for i in 6:
		var ang := (i + s.rng.randf_range(-0.25, 0.25)) / 5.0 * PI * 0.5
		ends.append(Vector2.from_angle(clampf(ang, 0.0, PI * 0.5)) * s.rng.randf_range(0.1, 0.158))
	var thread := func(p0: Vector2, p1: Vector2, sag: float) -> void:
		var n := int(p0.distance_to(p1) * s.ppm * 1.5) + 1
		for j in n + 1:
			var t := float(j) / n
			var q := p0.lerp(p1, t) + Vector2(-0.4, -0.4) * sag * sin(t * PI)
			_put(s, int(q.x * s.ppm), int(q.y * s.ppm), Palette.WHITEWASH_DARK if s.rng.randf() > 0.3 else Palette.CONCRETE)
	for e: Vector2 in ends:
		thread.call(Vector2.ZERO, e, 0.0)
	for ring in 5:
		for i in 5:
			if s.rng.randf() > 0.15:  # torn here and there
				var t := 0.2 + ring * 0.17
				thread.call(ends[i] * t, ends[i + 1] * t, 0.012 * (0.5 + ring * 0.25))
	return s
