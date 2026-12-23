# Painter of what only the title at the allotment gate has (#1049): the road side of the plate over the gate, and the puddles on the
# road with the gate's lamp in them. Same hand and helpers as title_stairwell_art.gd (Sheet: metres in, hard pixels out); baked by
# tools/bake_title_stairwell.gd.
extends RefCounted

const Base := preload("res://scripts/title_stairwell_art.gd")
const Sheet := Base.Sheet
const DIR := Base.DIR
const NAMES := ["gate_sign", "gate_puddles"]

const PLATE := Vector2(1.63, 0.52)
# The puddles on their sheet, metres: the far edge on top. The lamp's streak runs down the middle of each.
const PUDDLES := [Rect2(0.0, 0.0, 1.7, 0.95), Rect2(0.0, 0.95, 1.5, 0.9), Rect2(0.0, 1.85, 1.1, 0.6)]
const STREAK := [1.0, 0.85, 0.0]   # how much of the lamp lies in each; the third holds only the sky

static func paint(n: String) -> Image:
	return ((load("res://scripts/title_gate_art.gd") as GDScript).new().call("_" + n) as Sheet).image()

# The side the road sees was gone over with the brush once more: the name of the gardens can be read.
func _gate_sign() -> Sheet:
	var s := Sheet.new(PLATE.x, PLATE.y, 112.0, 10491)
	s.base([Palette.WALLPAPER, Palette.PAPER.lerp(Palette.WALLPAPER, 0.55), Palette.WALLPAPER], 0.3)
	s.dirt(Palette.SILICATE_DARK, 0.5, 0.16, 21, 0.62, func(_x: float, y: float) -> float: return 0.5 + 0.5 * y)
	s.dirt(Palette.RUST, 0.8, 0.09, 22, 0.66, func(x: float, y: float) -> float: return 0.35 + absf(x - 0.5) * 0.9 + absf(y - 0.5) * 0.5)
	for x: float in [0.07, 0.83, 1.55]:
		s.bolt(x, 0.05, 0.014, s.rng.randf_range(0.14, 0.34))
	var ink := Palette.BRICK_SOOT.lerp(Palette.NEAR_BLACK, 0.45)
	s.write("САДЫ", 0.2, 0.07, 0.115, 0.15, 0.05, 0.0125, ink, 0.95, 0.003, 0.12, 0.02, 0.06)
	s.write("РАССВЕТ-2", 0.13, 0.29, 0.105, 0.15, 0.048, 0.0125, ink, 0.95, 0.003, 0.12, 0.02, 0.06)
	s.line(Vector2(1.2, 0.372), Vector2(1.262, 0.366), 0.0125, ink, 0.95, 0.003, 0.12)  # the dash; the brush's alphabet has none
	s.edge_wear(Palette.RUST, 0.8, 0.028, 23)
	s.scratches(0.1, 0.1, 1.4, 0.35, 14, Palette.SILICATE_DARK, 0.45)
	s.grain(0.06)
	return s

func _gate_puddles() -> Sheet:
	var s := Sheet.new(1.7, 2.45, 64.0, 10492)
	s.clear_alpha()
	var shore := s.noise(0.34, 31, Vector2.ONE, 3)
	var ripple := s.noise(0.05, 32, Vector2(5.0, 1.0), 2)   # lies across, as water does
	var broken := s.noise(0.06, 33, Vector2(3.0, 1.0), 2)
	for i in PUDDLES.size():
		var r: Rect2 = PUDDLES[i]
		for y in range(int(r.position.y * s.ppm), int(r.end.y * s.ppm)):
			for x in range(int(r.position.x * s.ppm), int(r.end.x * s.ppm)):
				var k := y * s.w + x
				var q := ((Vector2(x + 0.5, y + 0.5) / s.ppm - r.position) / r.size - Vector2(0.5, 0.5)) * 2.0
				var d := q.length() + (shore[k] - 0.5) * 0.5
				if d > 0.86:
					continue
				var c := Palette.NIGHT_SKY.lerp(Palette.GLASS_DIRTY, 0.42 if ripple[k] > 0.56 else 0.16)
				if d > 0.76:  # the wet rim
					c = Palette.NEAR_BLACK
				# The lamp in the water: a column broken by the ripples, widest and most torn near you
				var wide := lerpf(0.05, 0.13, (q.y + 1.0) * 0.5)
				var off := absf(q.x * r.size.x * 0.5 + (ripple[k] - 0.5) * 0.12)
				if d < 0.76 and STREAK[i] > 0.0:
					if off < wide and broken[k] > 0.40 + 0.12 * q.y:
						c = Palette.TORCH_BULB.lerp(c, 0.12 if off < wide * 0.55 else 0.5) if STREAK[i] > 0.9 else Palette.TORCH_BULB.lerp(c, 0.35 if off < wide * 0.55 else 0.65)
					elif off < wide * 2.6 and broken[k] > 0.6:
						c = Palette.SODIUM_LAMP.lerp(c, 0.72)
				c.a = 1.0
				s.p[k] = c
	return s
