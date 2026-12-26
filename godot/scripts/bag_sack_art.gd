# Painter of the open sack (#678): the cloth (one whole picture per side, never a tile), the ground under it, and every
# thing that can lie in it. The things share ONE atlas, so a thing is one draw call. Colours only from Palette.
# Baked once by tools/bake_bag_sack.gd to materials/bag/; the game only loads the pictures. Everything here is in pixels.
extends RefCounted

const Sheet := preload("res://scripts/title_stairwell_art.gd").Sheet
const DIR := "res://materials/bag/"
const NAMES := ["cloth_in", "cloth_out", "cloth_floor", "ground", "things"]
const ATLAS := 1024      # width of the things sheet
const ATLAS_H := 1536    # its height (#785): the square was full
const PAD := 4  # each part's rim is repeated outwards, so far mipmaps don't pull in the neighbour

# Part of a thing -> [width, height]. Wires: the whole length of the coil runs along the width.
const PARTS := {
	"wire_cord": [512, 14], "wire_phone": [512, 20], "wire_power": [512, 24], "wire_power2": [512, 24], "wire_coax": [512, 14],
	"wire_lead": [512, 28], "wire_copper": [512, 14], "winding": [512, 40], "pipe": [512, 36], "string": [128, 8],
	"cut_copper": [24, 24], "cut_alu": [24, 24], "cut_lead": [32, 32], "cut_steel": [32, 32], "pairs": [64, 16], "tape": [48, 24],
	"plug": [40, 32], "socket": [96, 40], "stone": [128, 80], "laminate": [256, 48],
	"rad_front": [96, 256], "rad_side": [48, 256], "rim_face": [176, 176], "manhole_lid": [192, 192], "manhole_edge": [256, 16], "rim_barrel": [320, 56],
	"rail_side": [208, 88], "rail_top": [208, 40], "rail_end": [88, 88],
	"motor_body": [320, 128], "motor_end": [128, 128], "motor_box": [64, 48],
	"medal": [48, 48], "ribbon": [40, 40], "watch": [48, 48], "strap": [96, 24], "coin_a": [32, 32], "coin_b": [32, 32], "coin_edge": [64, 6],
	"spoon": [112, 32], "tv_front": [224, 168], "veneer": [224, 80], "radio_front": [168, 112], "radio_side": [168, 40],
	"board_a": [112, 88], "board_b": [128, 104], "chip": [40, 20], "chip_gold": [32, 32], "can": [40, 24], "contacts": [96, 16],
	"dome": [320, 128], "dome_top": [128, 128], "steel": [96, 64], "relay_base": [40, 32], "relay_coil": [48, 32], "silver": [32, 24],
	"parcel": [96, 96], "bolt": [64, 24], "sausage": [256, 48],
	"bottle": [160, 128],
	"tin": [224, 96], "tin_end": [64, 64],
	"gauze": [192, 96], "gauze_end": [64, 64],
	"ipp": [96, 64], "ipp_side": [96, 20],
	"slat": [384, 40], "splint_rag": [96, 64],
	"vodka_glass": [96, 64], "vodka_label": [96, 48],
}

static var _rects := {}

# Where a part sits on the atlas, 0..1. Tall parts first, in rows: the same every time.
static func rect(part: String) -> Rect2:
	if _rects.is_empty():
		var names := PARTS.keys()
		names.sort_custom(func(a: String, b: String) -> bool: return PARTS[a][1] > PARTS[b][1] or (PARTS[a][1] == PARTS[b][1] and a < b))
		var at := Vector2i.ZERO
		var row := 0
		for n: String in names:
			var s := Vector2i(PARTS[n][0], PARTS[n][1]) + Vector2i(PAD, PAD) * 2
			if at.x + s.x > ATLAS:
				at = Vector2i(0, at.y + row)
				row = 0
			row = maxi(row, s.y)
			_rects[n] = Rect2(at + Vector2i(PAD, PAD), Vector2i(PARTS[n][0], PARTS[n][1]))
			at.x += s.x
	var r: Rect2 = _rects[part]
	var sheet := Vector2(ATLAS, ATLAS_H)
	return Rect2(r.position / sheet, r.size / sheet)

static func paint(name: String) -> Image:
	var me: RefCounted = load("res://scripts/bag_sack_art.gd").new()
	if name != "things":
		return (me.call("_" + name) as Sheet).image()
	var img := Image.create(ATLAS, ATLAS_H, false, Image.FORMAT_RGBA8)
	img.fill(Palette.SOOT)
	for n: String in PARTS:
		rect(n)
		var s := Sheet.new(PARTS[n][0], PARTS[n][1], 1.0, 678 + absi(n.hash()) % 5000)
		me.call("_p_" + n, s)
		var pic := s.image()
		var o := Vector2i((_rects[n] as Rect2).position)
		for y in range(-PAD, s.h + PAD):
			for x in range(-PAD, s.w + PAD):
				img.set_pixel(o.x + x, o.y + y, pic.get_pixel(clampi(x, 0, s.w - 1), clampi(y, 0, s.h - 1)))
	return img

# ---- cloth ----

# Coarse jute: threads over and under each other, some thick, some pulled out. Calm: the story is painted on top of it.
func _weave(s: Sheet, dark: float) -> void:
	var tone := s.noise(120, 1)
	var warp := s.noise(40, 2, Vector2(0.05, 4.0), 2)
	var weft := s.noise(40, 3, Vector2(4.0, 0.05), 2)
	for y in s.h:
		for x in s.w:
			var i := y * s.w + x
			var over := (x / 2 + y / 2) % 2 == 0
			var c := Palette.WOOL.lerp(Palette.STRAW, 0.45) if over else Palette.WOOL_DARK.lerp(Palette.DIRT, 0.4)
			var v := (warp[i] if over else weft[i]) - 0.5
			c = c.lerp(Palette.PAPER if v > 0.0 else Palette.WOOD_DARK, minf(absf(v) * 0.9, 0.4))
			c = c.lerp(Palette.DIRT, clampf((tone[i] - 0.42) * 1.3, 0.0, 0.5))
			if (x % 2 == 1 and y % 2 == 1):
				c = c.lerp(Palette.WOOD_DARK, 0.45)  # the holes between the threads
			s.p[i] = c.lerp(Palette.WOOD_DARK, dark)

# Creases of a cloth that is folded and trodden on: a dark line with a lit edge under it, long and never straight.
func _wrinkles(s: Sheet, many: int) -> void:
	for i in many:
		var q := Vector2(s.rng.randf() * s.w, s.rng.randf() * s.h)
		var a := s.rng.randf_range(-0.9, 0.9) + (PI * 0.5 if i % 3 == 0 else 0.0)
		var n := s.rng.randi_range(18, 80)
		for k in n:
			a += s.rng.randf_range(-0.12, 0.12)
			q += Vector2.from_angle(a)
			var u := sin(PI * k / n)
			for w in 3:
				s.mix(int(q.x), int(q.y) - w, Palette.SOOT, (0.5 - w * 0.14) * u)
			s.mix(int(q.x), int(q.y) + 1, Palette.PAPER, 0.38 * u)
			s.mix(int(q.x), int(q.y) + 2, Palette.PAPER, 0.18 * u)

func _patch(s: Sheet, x: float, y: float, w: float, h: float, cloth: Color) -> void:
	# A tear sewn over with a rag: dark slit, the rag with its own weave, big uneven stitches
	var o := Vector2(x, y)
	for j in int(h):
		for i in int(w + sin(j * 0.4) * 1.5):
			var c := cloth.lerp(Palette.SOOT, 0.3 if (i / 2 + j) % 3 == 0 else 0.08 * s.rng.randf())
			if i < 2 or j < 2 or i > w - 3 or j > h - 3:
				c = c.lerp(Palette.FOG_CELLAR, 0.4)
			s.mix(int(x) + i + j / 9, int(y) + j, c, 0.95)
	s.line(o + Vector2(w + 3, h * 0.35), o + Vector2(w + 26, h * 0.1), 1.6, Palette.NEAR_BLACK, 0.95, 0.4)  # the tear runs on
	for k in 9:
		var t := k / 8.0
		for e: Array in [[Vector2(t * w, 0), Vector2(0, 1)], [Vector2(t * w + h / 9.0, h), Vector2(0, 1)], [Vector2(0, t * h), Vector2(1, 0)], [Vector2(w, t * h), Vector2(1, 0)]]:
			var m: Vector2 = o + e[0]
			var d: Vector2 = (e[1] as Vector2).rotated(s.rng.randf_range(-0.6, 0.6)) * 3.5
			s.line(m - d, m + d, 0.8, Palette.TEXT_PAPER.lerp(Palette.PAPER, 0.5), 0.9)

func _cloth_in() -> Sheet:
	var s := Sheet.new(1024, 176, 1.0, 6781)
	_weave(s, 0.12)
	# Faded stencil on the wall you look at (the middle of the picture): an old salt sack
	s.write("СОЛЬ", 432, 34, 32, 50, 12, 4.2, Palette.GUARD_ARMBAND.lerp(Palette.SOOT, 0.35), 0.62, 0.5, 0.5, 0.16)
	s.write("50", 624, 52, 18, 30, 8, 2.6, Palette.GUARD_ARMBAND.lerp(Palette.SOOT, 0.35), 0.55, 0.5, 0.5, 0.2)
	_patch(s, 300, 50, 62, 48, Palette.GUARD_OLD_COAT)
	s.dirt(Palette.WOOD_DARK, 0.6, 60, 11, 0.62, func(_x: float, y: float) -> float: return 0.55 + y * 0.75)
	s.dirt(Palette.RUST, 0.45, 34, 12, 0.72, func(_x: float, y: float) -> float: return 0.6 + y * 0.6)
	s.dirt(Palette.SOOT, 0.55, 22, 13, 0.7, func(_x: float, y: float) -> float: return 0.35 + y * 0.8)
	_wrinkles(s, 46)
	s.wash(Palette.FOG_CELLAR, 0.55, func(_x: float, y: float) -> float: return y * 1.1 - 0.5)
	s.grain(0.06)
	return s

func _cloth_out() -> Sheet:
	var s := Sheet.new(1024, 200, 1.0, 6782)
	_weave(s, 0.05)
	_patch(s, 540, 80, 54, 60, Palette.BUM_PATCH_A)
	# Mud soaked up from the ground, tide lines, greasy marks where it is always held (left and right)
	s.dirt(Palette.MUD, 0.75, 70, 21, 0.6, func(_x: float, y: float) -> float: return 0.1 + y * 1.1)
	s.dirt(Palette.SOOT, 0.5, 26, 22, 0.66, func(x: float, y: float) -> float: return 0.95 - minf(absf(x - 0.25), absf(x - 0.75)) * 3.0 - y * 0.7)
	_wrinkles(s, 60)
	s.dirt(Palette.RUST, 0.4, 40, 23, 0.7, func(_x: float, y: float) -> float: return 0.4 + y * 0.4)
	s.grain(0.06)
	return s

# The bottom of the sack: what all the scrap left there. Seen from above, the far side of the sack on top.
func _cloth_floor() -> Sheet:
	var s := Sheet.new(448, 336, 1.0, 6783)
	_weave(s, 0.22)
	_wrinkles(s, 26)
	s.dirt(Palette.WOOD_DARK, 0.7, 90, 31, 0.5, func(_x: float, _y: float) -> float: return 0.95)
	s.dirt(Palette.RUST, 0.6, 50, 32, 0.6, func(x: float, y: float) -> float: return 1.12 - Vector2(x - 0.6, y - 0.45).length() * 1.4)
	s.dirt(Palette.SOOT, 0.75, 44, 33, 0.6, func(x: float, y: float) -> float: return 1.15 - Vector2(x - 0.33, y - 0.6).length() * 1.7)
	for i in 330:  # rust flakes, bits of insulation, earth
		var q := Vector2(224, 180) + Vector2.from_angle(s.rng.randf() * TAU) * Vector2(1.3, 1.0) * absf(s.rng.randfn(0.0, 70.0))
		var c: Color = [Palette.RUST_BRIGHT, Palette.RUST, Palette.SOOT, Palette.CABLE_BLACK, Palette.COPPER_DARK, Palette.CONCRETE, Palette.DIRT][s.rng.randi() % 7]
		var r := s.rng.randf_range(0.6, 2.4)
		s.disc(q.x + 1, q.y + 1, r, Palette.NEAR_BLACK, 0.6, 0.3)
		s.disc(q.x, q.y, r, c, 0.95, 0.4)
	s.wash(Palette.FOG_CELLAR, 0.6, func(x: float, y: float) -> float: return Vector2(x - 0.5, y - 0.5).length() * 3.4 - 0.45)
	s.grain(0.08)
	return s

func _ground() -> Sheet:
	var s := Sheet.new(1152, 768, 1.0, 6784)
	s.base([Palette.CONCRETE_DARK.lerp(Palette.FLOOR_DARK, 0.6), Palette.CONCRETE_DARK.lerp(Palette.FLOOR_DARK, 0.4), Palette.CONCRETE_DARK.lerp(Palette.DIRT, 0.3)], 130)
	s.dirt(Palette.MUD, 0.7, 110, 41, 0.56, func(_x: float, y: float) -> float: return 0.85 + y * 0.2)
	s.dirt(Palette.SOOT, 0.6, 60, 42, 0.68, func(_x: float, _y: float) -> float: return 0.95)
	for k: Array in [[190, 160, 480, 0.5], [840, 120, 460, 1.9], [140, 580, 330, -0.4], [700, 640, 300, -0.2]]:
		s.crack(k[0], k[1], k[2], k[3], Palette.NEAR_BLACK, 0.85)
	for i in 900:
		var q := Vector2(s.rng.randf() * s.w, s.rng.randf() * s.h)
		var r := s.rng.randf_range(0.7, 2.6)
		s.disc(q.x + 1, q.y + 1, r, Palette.NEAR_BLACK, 0.7, 0.3)
		s.disc(q.x, q.y, r, Palette.CONCRETE.lerp(Palette.DIRT, s.rng.randf()), 0.8, 0.4)
	s.grain(0.09)
	return s

# ---- the things: wires ----

func _sheath(s: Sheet, c: Color, dirt: Color, scuff: Color) -> void:
	s.base([c.lerp(dirt, 0.3), c.lerp(dirt, 0.12), c, c.lerp(scuff, 0.18)], 26)
	s.dirt(dirt, 0.6, 30, 7, 0.6, func(_x: float, _y: float) -> float: return 0.95, Vector2(2.5, 1.0))
	s.scratches(0, 0, s.w, s.h, s.w / 9, scuff, 0.5, 14)
	for i in 5:  # old kinks: the sheath is cracked across
		s.rect(s.rng.randf() * s.w, 0, 1.0, s.h, Palette.NEAR_BLACK, 0.55)
	s.grain(0.08)

func _p_wire_cord(s: Sheet) -> void:
	_sheath(s, Palette.CORD_ORANGE.lerp(Palette.RUST_BRIGHT, 0.3), Palette.SOOT, Palette.PAPER)
	s.rect(190, 0, 26, s.h, Palette.CABLE_BLACK, 0.95)  # mended with insulating tape
func _p_wire_phone(s: Sheet) -> void:
	_sheath(s, Palette.PHONE_GREY, Palette.WOOD_DARK, Palette.ALUMINIUM_LIGHT)
func _p_wire_power(s: Sheet) -> void:
	_sheath(s, Palette.CABLE_BLACK.lerp(Palette.LEAD_GREY, 0.18), Palette.DIRT, Palette.CONCRETE)
func _p_wire_power2(s: Sheet) -> void:
	_sheath(s, Palette.CABLE_BLACK.lerp(Palette.LEAD_GREY, 0.3), Palette.CONCRETE_DARK, Palette.CONCRETE)
func _p_wire_coax(s: Sheet) -> void:
	_sheath(s, Palette.COAX_CREAM.lerp(Palette.PAPER, 0.6).lerp(Palette.DIRT, 0.25), Palette.WOOD_DARK, Palette.TEXT_PAPER)
func _p_wire_lead(s: Sheet) -> void:
	_sheath(s, Palette.LEAD_GREY, Palette.STEEL_DARK, Palette.ALUMINIUM)
	s.dirt(Palette.WHITEWASH_DARK, 0.45, 18, 9, 0.68, func(_x: float, _y: float) -> float: return 0.95)  # white lead bloom
func _p_wire_copper(s: Sheet) -> void:
	_sheath(s, Palette.COPPER_DARK, Palette.WOOD_DARK, Palette.COPPER)
	s.dirt(Palette.OIL_GREEN_LIGHT, 0.55, 14, 9, 0.74, func(_x: float, _y: float) -> float: return 0.98, Vector2(3, 1))
	s.rect(0, s.h * 0.45, s.w, 1.0, Palette.WOOD_DARK, 0.8)  # the groove of a trolley wire

# Enamelled copper wound in bundles, tied with cotton tape
func _p_winding(s: Sheet) -> void:
	for y in s.h:
		for x in s.w:
			var k := sin((x * 0.75 + y * 0.9)) * 0.5 + 0.5
			s.p[y * s.w + x] = Palette.COPPER_DARK.lerp(Palette.WOOD_DARK, 0.75 - k * 0.65)
	s.dirt(Palette.SOOT, 0.7, 34, 5, 0.6, func(_x: float, _y: float) -> float: return 0.95)
	for x in range(8, s.w, 43):
		s.rect(x + s.rng.randf_range(-4, 4), 0, 6, s.h, Palette.WALLPAPER_DARK, 0.9)
	s.grain(0.12)

func _rusty(s: Sheet, size := 24.0) -> void:
	s.base([Palette.RUST.lerp(Palette.SOOT, 0.55), Palette.RUST.lerp(Palette.SOOT, 0.2), Palette.RUST, Palette.RUST_BRIGHT.lerp(Palette.RUST, 0.4)], size)
	s.dirt(Palette.RUST_BRIGHT, 0.6, size * 0.5, 8, 0.68, func(_x: float, _y: float) -> float: return 0.95)
	s.grain(0.12)

func _p_pipe(s: Sheet) -> void:
	_rusty(s)
	s.dirt(Palette.PAINT_GREEN_FADED, 0.9, 60, 15, 0.56, func(x: float, _y: float) -> float: return 1.08 - absf(x - 0.55) * 1.1)  # what is left of the paint
	for x in range(6, 40, 4):
		s.rect(x, 0, 1.5, s.h, Palette.ALUMINIUM, 0.55)  # the thread
	s.scratches(0, 0, s.w, s.h, 26, Palette.CONCRETE_LIGHT, 0.5, 18)

func _p_string(s: Sheet) -> void:
	for y in s.h:
		for x in s.w:
			s.p[y * s.w + x] = Palette.PAPER.lerp(Palette.WOOD_DARK, 0.65 if (x + y) % 5 < 2 else 0.2)
	s.grain(0.1)

func _cut(s: Sheet, skin: Color, core: Color, strands: int, ring := Palette.NEAR_BLACK) -> void:
	var c := s.w * 0.5
	s.rect(0, 0, s.w, s.h, skin)
	s.disc(c, c, s.w * 0.4, ring)
	for i in strands:
		var a := i * 2.4
		var q := Vector2(c, c) + Vector2.from_angle(a) * sqrt((i + 0.3) / strands) * s.w * 0.33
		s.disc(q.x, q.y, s.w * 0.075, core.lerp(Palette.TEXT_PAPER, 0.25 * s.rng.randf()))
func _p_cut_copper(s: Sheet) -> void:
	_cut(s, Palette.CABLE_BLACK, Palette.COPPER, 14)
func _p_cut_alu(s: Sheet) -> void:
	_cut(s, Palette.CABLE_BLACK, Palette.ALUMINIUM_LIGHT, 14)
func _p_cut_lead(s: Sheet) -> void:
	_cut(s, Palette.LEAD_GREY, Palette.COPPER, 16, Palette.WALLPAPER_DARK)
func _p_cut_steel(s: Sheet) -> void:
	_rusty(s, 8)
	s.disc(16, 16, 10, Palette.NEAR_BLACK, 1.0, 0.1)
func _p_pairs(s: Sheet) -> void:  # the thin coloured pairs of a telephone cable, one row each
	var cols := [Palette.GUARD_RIBBON, Palette.GUARD_ARMBAND, Palette.PAPER, Palette.MOSS_LIGHT]
	for i in 4:
		s.rect(0, i * 4, 56, 4, cols[i])
		s.rect(56, i * 4, 8, 4, Palette.COPPER)
	s.grain(0.12)
func _p_tape(s: Sheet) -> void:
	s.base([Palette.CABLE_BLACK, Palette.STEEL_DARK, Palette.CABLE_BLACK], 12)
	for x in range(0, s.w, 9):
		s.rect(x, 0, 1, s.h, Palette.CONCRETE_DARK, 0.5)
	s.grain(0.1)
func _p_plug(s: Sheet) -> void:
	s.base([Palette.CABLE_BLACK, Palette.STEEL_DARK], 14)
	s.lip(1, 1, s.w - 2, s.h - 2, Palette.CONCRETE_DARK, Palette.NEAR_BLACK)
	s.scratches(0, 0, s.w, s.h, 6, Palette.CONCRETE, 0.5, 8)
func _p_socket(s: Sheet) -> void:  # a three-way socket block of yellowed plastic
	s.base([Palette.PAPER.lerp(Palette.CONCRETE, 0.4), Palette.PAPER.lerp(Palette.CONCRETE, 0.25), Palette.COAX_CREAM.lerp(Palette.PAPER, 0.6)], 22)
	for i in 3:
		var x := 17.0 + i * 31
		s.disc(x, 20, 12.5, Palette.DIRT)
		s.disc(x, 21, 11, Palette.WALLPAPER_LIGHT)
		s.disc(x - 5, 21, 2.2, Palette.NEAR_BLACK)
		s.disc(x + 5, 21, 2.2, Palette.NEAR_BLACK)
	s.disc(78, 22, 13, Palette.SOOT, 0.45, 0.6)  # one of them has burnt
	_edge(s, Palette.DIRT, 0.7, 4, 3)
	s.grain(0.06)

func _p_stone(s: Sheet) -> void:
	s.base([Palette.CONCRETE_DARK.lerp(Palette.FLOOR_DARK, 0.5), Palette.CONCRETE_DARK, Palette.CONCRETE, Palette.CONCRETE_DARK], 26)
	for i in 26:
		s.disc(s.rng.randf() * s.w, s.rng.randf() * s.h, s.rng.randf_range(0.8, 3.5), [Palette.CONCRETE_LIGHT, Palette.FLOOR_DARK, Palette.DIRT][i % 3], 0.8, 0.4)
	s.crack(20, 10, 70, 0.6, Palette.NEAR_BLACK, 0.7)
	s.grain(0.12)

# The smoked skin: darker and lighter along it, pale fat showing through, shrivelled creases round it
func _p_sausage(s: Sheet) -> void:
	s.base([Palette.SAUSAGE.lerp(Palette.WOOD_DARK, 0.45), Palette.SAUSAGE, Palette.SAUSAGE.lerp(Palette.RUST_BRIGHT, 0.4), Palette.SAUSAGE], 24)
	for i in 90:
		s.disc(s.rng.randf() * s.w, s.rng.randf() * s.h, s.rng.randf_range(0.7, 2.0), Palette.SAUSAGE.lerp(Palette.PAPER, 0.55), 0.85, 0.3)
	for x in range(9, s.w, 17):
		s.run(x, s.rng.randf() * s.h * 0.5, 22, 1, Palette.WOOD_DARK, 0.55)
	s.grain(0.1)

# Green glass, the picture running from the lip (top) to the bottom: dull glints, a torn paper label, grime (#755)
func _p_bottle(s: Sheet) -> void:
	# Top of the picture = the lip, 457 pixels to the metre: neck to 25, shoulder to 46, body to 124.
	var dark := Palette.GUARD_BOTTLE.lerp(Palette.NEAR_BLACK, 0.55)
	s.base([dark, Palette.GUARD_BOTTLE.lerp(Palette.NEAR_BLACK, 0.47), dark, Palette.GUARD_BOTTLE.lerp(Palette.WOOD_DARK, 0.6)], 46)
	for x: int in [12, 71, 118]:   # what light is left on it, broken by the dirt
		var y := s.rng.randi_range(8, 20)
		while y < s.h - 14:
			var n := s.rng.randi_range(5, 22)
			s.rect(x, y, 2, n, Palette.PAINT_GREEN_FADED, 0.5)
			y += n + s.rng.randi_range(2, 9)
	# the label: torn off at one side and along the bottom, its glue still grey round it
	var tear := s.noise(16, 3)
	for y in range(54, 101):
		for x in range(20, 112):
			var bite := (tear[y * s.w + x] - 0.5) * 34.0
			var right := 92.0 - (y - 54) * 0.55 + bite
			var low := 96.0 - maxf(0.0, 44.0 - x) * 0.35 + bite * 0.5
			if x < right and y < low and x > 22 + bite * 0.12 and y > 57 + bite * 0.1:
				var rim := x > right - 3.0 or y > low - 3.0
				s.mix(x, y, Palette.PLASTER if rim else Palette.PAPER.lerp(Palette.DIRT, 0.25 + 0.35 * tear[y * s.w + x]), 1.0)
			elif x < right + 13.0 + bite * 0.3 and y < 99:
				s.mix(x, y, Palette.SILICATE_DARK, 0.3 if (x + y) % 2 else 0.5)
	for k: Array in [[27, 62, 48, 5], [29, 71, 34, 2], [29, 76, 26, 2]]:   # print nobody can read any more
		for x in range(k[0], k[0] + k[2]):
			for y in range(k[1], k[1] + k[3]):
				if tear[y * s.w + x] < 0.58:
					s.mix(x, y, Palette.GUARD_RIBBON if k[3] == 5 else Palette.WOOD_DARK, 0.65)
	# dust on the shoulder, mud dried from the bottom up, runs of whatever was in it
	s.dirt(Palette.SILICATE_DARK, 0.7, 12, 7, 0.5, func(_x: float, y: float) -> float: return 1.0 - smoothstep(0.05, 0.2, absf(y - 0.3)))
	s.dirt(Palette.DIRT, 0.9, 14, 9, 0.5, func(_x: float, y: float) -> float: return smoothstep(0.68, 0.95, y))
	for i in 7:
		s.run(s.rng.randf() * s.w, s.rng.randf_range(2, 40), s.rng.randf_range(16, 60), 2, Palette.SOOT, 0.6)
	for i in 30:
		s.disc(s.rng.randf() * s.w, s.rng.randf_range(26.0, float(s.h)), s.rng.randf_range(0.7, 2.6), [Palette.DIRT, Palette.SOOT, Palette.SILICATE_DARK][i % 3], 0.7, 0.5)
	s.scratches(0, 28, s.w, 90, 12, Palette.PAINT_GREEN_FADED, 0.55, 12)
	# the lip: worn bright, and the raw glass where a piece is out (the corners 2 and 3 of the model)
	s.rect(0, 0, s.w, 2, Palette.PAINT_GREEN_FADED, 0.4)
	for i in 9:
		s.disc(s.rng.randf_range(24.0, 56.0), s.rng.randf_range(0.0, 9.0), s.rng.randf_range(1.2, 3.4), Palette.PAINT_GREEN_FADED.lerp(Palette.GLASS_BLOCK, 0.5), 0.9, 0.3)
	s.crack(40, 8, 26, 1.3, Palette.PAINT_GREEN_FADED, 0.8)
	s.rect(0, 122, s.w, 6, Palette.SOOT, 0.75)   # the dented underside: every ray of the disc would show
	s.grain(0.1)

# A food tin that lost its label (#756): dull tinplate with its ribs, rust in spots and along the rims, a few strips of the old
# paper and glue still stuck on. Nothing to read.
func _p_tin(s: Sheet) -> void:
	s.base([Palette.ALUMINIUM.lerp(Palette.STEEL_DARK, 0.45), Palette.CONCRETE, Palette.ALUMINIUM, Palette.CONCRETE.lerp(Palette.STEEL_DARK, 0.3)], 30)
	for y: int in [5, 12, 30, 38, 56, 64, 82, 90]:
		s.rect(0, y, s.w, 2, Palette.STEEL_DARK, 0.6)
		s.rect(0, y + 2, s.w, 1, Palette.ALUMINIUM, 0.7)
	for x: int in [22, 29, 141]:   # what is left of the label
		s.rect(x, 40, s.rng.randi_range(4, 12), s.rng.randi_range(14, 34), Palette.PAPER.lerp(Palette.DIRT, 0.5), 0.75)
	s.rect(108, 0, 3, s.h, Palette.STEEL_DARK, 0.8)   # the seam
	for i in 46:
		var y := s.rng.randf() * s.h if i % 3 else (s.rng.randf_range(0.0, 12.0) if i % 2 else s.rng.randf_range(84.0, 96.0))
		var x := s.rng.randf() * s.w
		s.disc(x, y, s.rng.randf_range(1.5, 6.0), Palette.RUST, 0.85, 0.6)
		s.disc(x, y, s.rng.randf_range(0.6, 2.0), Palette.RUST_BRIGHT, 0.8, 0.4)
	s.dirt(Palette.DIRT, 0.6, 24, 31, 0.62, func(_x: float, _y: float) -> float: return 0.95)
	s.scratches(0, 0, s.w, s.h, 10, Palette.ALUMINIUM, 0.6, 14)
	s.grain(0.09)

# Its end: the pressed rings, grease gone dark in the middle, rust round the edge
func _p_tin_end(s: Sheet) -> void:
	s.base([Palette.CONCRETE, Palette.CONCRETE.lerp(Palette.STEEL_DARK, 0.4), Palette.ALUMINIUM], 14)
	for r: float in [30.0, 23.0, 15.0]:
		s.disc(32, 32, r, Palette.STEEL_DARK, 0.7)
		s.disc(32, 32, r - 2.0, Palette.ALUMINIUM.lerp(Palette.CONCRETE, 0.5), 0.9)
	s.disc(32, 32, 11, Palette.WOOD_DARK, 0.65, 0.6)
	for i in 14:
		var p := Vector2(32, 32) + Vector2.from_angle(s.rng.randf() * TAU) * s.rng.randf_range(20.0, 31.0)
		s.disc(p.x, p.y, s.rng.randf_range(1.5, 5.0), Palette.RUST, 0.85, 0.6)
	s.grain(0.09)

# Gauze: an open weave greyed by handling, the edge of each turn showing, a brown thumb mark
func _p_gauze(s: Sheet) -> void:
	s.base([Palette.PLASTER, Palette.PLASTER.lerp(Palette.PAPER, 0.5), Palette.WALLPAPER_LIGHT, Palette.PLASTER], 20)
	for x in range(0, s.w, 4):
		s.rect(x, 0, 1, s.h, Palette.CONCRETE, 0.35)
	for y in range(0, s.h, 5):
		s.rect(0, y, s.w, 1, Palette.CONCRETE, 0.3)
	for x in range(30, s.w, 47):
		s.rect(x, 0, 2, s.h, Palette.DIRT, 0.55)  # the turns of the winding
	s.disc(s.w * 0.6, s.h * 0.4, 12, Palette.DIRT, 0.35, 0.8)
	_edge(s, Palette.DIRT, 0.6, 5, 8)
	s.grain(0.09)

# The end of the roll: turn inside turn round the dark hole
func _p_gauze_end(s: Sheet) -> void:
	s.base([Palette.PLASTER, Palette.PLASTER.lerp(Palette.PAPER, 0.5), Palette.WALLPAPER_LIGHT], 12)
	for i in 5:
		s.disc(32, 32, 30.0 - i * 5.0, Palette.DIRT, 0.55)
		s.disc(32, 32, 28.5 - i * 5.0, Palette.PLASTER.lerp(Palette.PAPER, 0.15 * i))
	s.disc(32, 32, 6, Palette.SOOT, 0.85)
	s.grain(0.08)

# Rubberised cloth of the dressing pack: grey-green, creased, rubbed pale on the folds, grime in the seams
func _rubber(s: Sheet) -> void:
	var green := Palette.PAINT_GREEN_FADED.lerp(Palette.GUARD_GREEN, 0.4)
	s.base([green.lerp(Palette.GUARD_GREEN_DARK, 0.45), green, green.lerp(Palette.CONCRETE, 0.25), green], 22)
	_wrinkles(s, 9)
	s.dirt(Palette.DIRT, 0.55, 26, 61, 0.62, func(_x: float, _y: float) -> float: return 0.95)
	_edge(s, Palette.WOOD_DARK, 0.6, 4, 7)

# The top: a red cross almost rubbed away, the smudged lines of an ink stamp under it
func _p_ipp(s: Sheet) -> void:
	_rubber(s)
	var red := Palette.GUARD_RIBBON
	s.rect(41, 10, 14, 36, red, 0.65)
	s.rect(30, 21, 11, 14, red, 0.65)
	s.rect(55, 21, 11, 14, red, 0.65)
	for i in 24:  # the paint flaked off where fingers and pockets rubbed it
		s.disc(s.rng.randf_range(28, 68), s.rng.randf_range(8, 48), s.rng.randf_range(0.8, 2.8), Palette.PAINT_GREEN_FADED, 0.6, 0.5)
	for k: Array in [[30, 51, 36], [36, 56, 22]]:
		s.rect(k[0], k[1], k[2], 2, Palette.GUARD_COAT, 0.45)
	s.grain(0.09)

func _p_ipp_side(s: Sheet) -> void:
	_rubber(s)
	s.rect(0, 9, s.w, 2, Palette.WOOD_DARK, 0.7)  # the welded seam
	s.grain(0.09)

# A splint's slat: wood weathered grey, long grain, a knot, dirty worn ends
func _p_slat(s: Sheet) -> void:
	s.base([Palette.FENCE_GREY, Palette.MORTAR_GREY, Palette.FENCE_GREY.lerp(Palette.PLASTER, 0.3), Palette.FENCE_GREY], 40)
	for i in 26:
		s.rect(s.rng.randi_range(-40, s.w - 20), s.rng.randi_range(1, s.h - 2), s.rng.randi_range(30, 140), 1, Palette.GUARD_STUBBLE, 0.6)
	s.disc(s.w * 0.64, s.h * 0.45, 5, Palette.WOOD_DARK, 0.8, 0.4)
	_edge(s, Palette.WOOD_DARK, 0.65, 6, 9)
	s.grain(0.1)

# The rag that ties it: old greyed linen with a faded check, creases and grime
func _p_splint_rag(s: Sheet) -> void:
	s.base([Palette.PLASTER, Palette.WALLPAPER_LIGHT, Palette.PLASTER.lerp(Palette.CONCRETE, 0.5), Palette.PLASTER], 24)
	for x in range(8, s.w, 22):
		s.rect(x, 0, 5, s.h, Palette.GUARD_RIBBON, 0.4)
	for y in range(10, s.h, 22):
		s.rect(0, y, s.w, 4, Palette.GUARD_RIBBON, 0.35)
	_wrinkles(s, 7)
	s.dirt(Palette.DIRT, 0.6, 22, 17, 0.6, func(_x: float, _y: float) -> float: return 0.95)
	_edge(s, Palette.DIRT, 0.7, 5, 11)
	s.grain(0.09)

# A quarter bottle (#786): pale greenish glass with the clear spirit in it, a highlight down one side
func _p_vodka_glass(s: Sheet) -> void:
	s.base([Palette.GLASS_BLOCK, Palette.GLASS_BLOCK.lerp(Palette.CONCRETE_LIGHT, 0.35), Palette.GLASS_BLOCK.lerp(Palette.GLASS_DIRTY, 0.45), Palette.GLASS_BLOCK], 20)
	for x: int in [16, 34, 66]:
		s.rect(x, 0, 3, s.h, Palette.PAPER.lerp(Palette.GLASS_BLOCK, 0.3), 0.75)
	s.rect(84, 0, 6, s.h, Palette.GLASS_DIRTY, 0.6)
	s.dirt(Palette.DIRT, 0.35, 18, 23, 0.68, func(_x: float, _y: float) -> float: return 0.9)
	s.grain(0.07)

# Its paper label, worn: a red band, smudged print, torn and rubbed edges; the face of it is a quarter round (u 0.25)
func _p_vodka_label(s: Sheet) -> void:
	s.base([Palette.PAPER, Palette.PAPER.lerp(Palette.PLASTER, 0.5), Palette.PAPER.lerp(Palette.DIRT, 0.25), Palette.PAPER], 18)
	s.rect(0, 7, s.w, 9, Palette.GUARD_RIBBON, 0.8)
	for k: Array in [[8, 22, 34], [12, 28, 24], [15, 36, 18]]:
		s.rect(k[0], k[1], k[2], 3, Palette.GUARD_COAT, 0.55)
	for i in 30:  # rubbed off in a pocket
		s.disc(s.rng.randf() * s.w, s.rng.randf() * s.h, s.rng.randf_range(0.8, 3.0), Palette.PLASTER, 0.65, 0.5)
	_edge(s, Palette.DIRT, 0.75, 5, 13)
	s.grain(0.09)

# ---- iron ----

func _p_laminate(s: Sheet) -> void:
	_rusty(s, 30)
	for y in range(0, s.h, 3):
		s.rect(0, y, s.w, 1, Palette.STEEL_DARK, 0.7)
	for x in range(20, s.w, 64):
		s.rect(x, 0, 7, s.h, Palette.GUARD_CUFF_STEEL, 0.45)  # weld seams

func _radiator(s: Sheet) -> void:
	s.base([Palette.PAPER.lerp(Palette.CONCRETE, 0.5), Palette.WALLPAPER_LIGHT.lerp(Palette.CONCRETE_LIGHT, 0.4), Palette.PLASTER], 40)
	s.peel([Palette.RUST, Palette.OXIDE_RED], 0.97, 26, 4, 0, s.h, func(_x: float, y: float) -> float: return 0.12 + absf(y - 0.5) * 0.5)
	for i in 5:
		s.run(s.rng.randf() * s.w, s.rng.randf_range(4, s.h * 0.6), 70, 3, Palette.RUST, 0.7)
	s.dirt(Palette.SOOT, 0.5, 40, 6, 0.66, func(_x: float, _y: float) -> float: return 0.95)
	_edge(s, Palette.RUST, 0.8, 4, 7)
	s.grain(0.07)
func _p_rad_front(s: Sheet) -> void:
	_radiator(s)
	s.rect(s.w * 0.5 - 2, 26, 4, s.h - 52, Palette.SOOT, 0.55)
func _p_rad_side(s: Sheet) -> void:
	_radiator(s)

func _p_rim_face(s: Sheet) -> void:
	s.base([Palette.GUARD_CUFF_STEEL.lerp(Palette.STEEL_DARK, 0.45), Palette.CONCRETE.lerp(Palette.LEAD_GREY, 0.5), Palette.GUARD_CUFF_STEEL.lerp(Palette.LEAD_GREY, 0.3)], 40)
	var c := Vector2(88, 88)
	s.disc(88, 88, 58, Palette.STEEL_DARK, 0.25, 0.1)
	s.disc(88, 88, 52, Palette.CONCRETE.lerp(Palette.LEAD_GREY, 0.4), 0.9, 0.05)
	for i in 8:  # the cooling slots
		var q := c + Vector2.from_angle(i * TAU / 8 + 0.2) * 64
		s.line(q + Vector2.from_angle(i * TAU / 8 + 0.2 + PI * 0.5) * 9, q - Vector2.from_angle(i * TAU / 8 + 0.2 + PI * 0.5) * 9, 5, Palette.NEAR_BLACK, 1.0)
	for i in 4:
		var q := c + Vector2.from_angle(i * TAU / 4 + 0.5) * 31
		s.disc(q.x, q.y, 8, Palette.RUST, 0.9, 0.3)
		s.disc(q.x, q.y, 5, Palette.NEAR_BLACK)
	s.disc(88, 88, 17, Palette.RUST, 0.9, 0.2)
	s.disc(88, 88, 14, Palette.NEAR_BLACK)
	s.dirt(Palette.RUST, 0.85, 34, 8, 0.6, func(x: float, y: float) -> float: return 0.72 + absf(Vector2(x - 0.5, y - 0.5).length() - 0.2) * 1.0)
	s.dirt(Palette.RUST_BRIGHT, 0.6, 16, 9, 0.7, func(_x: float, _y: float) -> float: return 0.93)
	s.grain(0.09)
# The manhole lid (#1128): the same painter as the one on the street, at this sheet's scale
func _p_manhole_lid(s: Sheet) -> void:
	var m := Sheet.new((s.w + 0.01) * 0.62 / s.w, (s.h + 0.01) * 0.62 / s.w, s.w / 0.62, 1128)
	m.p.fill(Palette.SOOT)
	(load("res://scripts/manhole_paint.gd") as GDScript).call("lid_on", m, Vector2(0.31, 0.31), 0.312)
	s.p = m.p

func _p_manhole_edge(s: Sheet) -> void:
	_rusty(s, 30)
	s.rect(0, 0, s.w, 3, Palette.LEAD_GREY, 0.7)
	s.rect(0, 13, s.w, 3, Palette.SOOT, 0.6)

func _p_rim_barrel(s: Sheet) -> void:
	_rusty(s, 30)
	s.dirt(Palette.GUARD_CUFF_STEEL, 0.75, 44, 18, 0.55, func(_x: float, _y: float) -> float: return 0.95)
	s.rect(0, 0, s.w, 3, Palette.CONCRETE_LIGHT, 0.5)

func _p_rail_side(s: Sheet) -> void:
	_rusty(s, 34)
	s.wash(Palette.SOOT, 0.6, func(_x: float, y: float) -> float: return 1.0 - absf(y - 0.35) * 3.5)
	s.write("50", 90, 26, 14, 20, 6, 1.4, Palette.RUST_BRIGHT, 0.75, 0.2) # rolled-in type mark
	for q in [[24, 44], [182, 44]]:  # fishplate holes
		s.disc(q[0], q[1], 9, Palette.SOOT)
		s.disc(q[0], q[1] + 1, 7, Palette.NEAR_BLACK)
func _p_rail_top(s: Sheet) -> void:
	s.base([Palette.GUARD_CUFF_STEEL.lerp(Palette.LEAD_GREY, 0.5), Palette.GUARD_CUFF_STEEL, Palette.ALUMINIUM], 40)
	_edge(s, Palette.RUST, 0.95, 5, 4)
	s.scratches(0, 8, s.w, s.h - 16, 30, Palette.STEEL_DARK, 0.6, 26)
	s.dirt(Palette.RUST_BRIGHT, 0.6, 18, 9, 0.72, func(_x: float, _y: float) -> float: return 0.95)
	s.grain(0.07)
func _p_rail_end(s: Sheet) -> void:  # cut with a torch: wavy bright steel, blue-black edge
	s.base([Palette.LEAD_GREY, Palette.GUARD_CUFF_STEEL.lerp(Palette.LEAD_GREY, 0.5), Palette.STEEL_DARK], 14)
	for x in range(0, s.w, 4):
		s.line(Vector2(x, 0), Vector2(x + 7, s.h), 0.6, Palette.STEEL_DARK, 0.8, 0.5)
	s.dirt(Palette.RUST_BRIGHT, 0.6, 16, 9, 0.66, func(_x: float, _y: float) -> float: return 0.95)
	s.grain(0.08)

func _enamel(s: Sheet, c: Color, thr := 0.98) -> void:
	s.base([c.lerp(Palette.SOOT, 0.3), c, c.lerp(Palette.CONCRETE, 0.15)], 46)
	s.peel([Palette.RUST, Palette.STEEL_DARK], thr, 18, 4, 0, s.h, func(_x: float, y: float) -> float: return 0.1 + absf(y - 0.5) * 0.4)
	s.dirt(Palette.SOOT, 0.6, 30, 6, 0.62, func(_x: float, _y: float) -> float: return 0.95)
	s.grain(0.07)
func _p_motor_body(s: Sheet) -> void:
	_enamel(s, Palette.LOCO_GREEN)
	for y in range(4, s.h, 12):
		s.rect(0, y, s.w, 5, Palette.NEAR_BLACK, 0.7)
		s.rect(0, y + 5, s.w, 1, Palette.CONCRETE, 0.4)
	s.rect(40, 36, 60, 34, Palette.ALUMINIUM.lerp(Palette.DIRT, 0.3), 0.95)
	for y in range(42, 66, 6):
		s.line(Vector2(46, y), Vector2(s.rng.randf_range(70, 94), y), 0.8, Palette.SOOT, 0.8, 0.3, 0.3, 0.3)
func _p_motor_end(s: Sheet) -> void:
	_enamel(s, Palette.LOCO_GREEN, 0.9)
	s.disc(64, 64, 46, Palette.NEAR_BLACK)
	for i in 40:
		var a := i * TAU / 40
		s.line(Vector2(64, 64) + Vector2.from_angle(a) * 24, Vector2(64, 64) + Vector2.from_angle(a + 0.2) * 45, 1.5, Palette.COPPER_DARK if i % 3 else Palette.COPPER, 0.95)
	s.disc(64, 64, 24, Palette.LEAD_GREY)
	s.disc(64, 64, 12, Palette.SOOT)
	for i in 4:
		var q := Vector2(64, 64) + Vector2.from_angle(i * TAU / 4 + PI / 4) * 56
		s.bolt(q.x, q.y, 4, 14)
func _p_motor_box(s: Sheet) -> void:
	_enamel(s, Palette.LOCO_GREEN)
	s.lip(1, 1, s.w - 2, s.h - 2, Palette.CONCRETE, Palette.NEAR_BLACK)
	for q in [[7, 7], [57, 7], [7, 41], [57, 41]]:
		s.bolt(q[0], q[1], 2.5, 8)
func _p_dome(s: Sheet) -> void:
	_enamel(s, Palette.CABLE_BLACK.lerp(Palette.LEAD_GREY, 0.25), 1.0)
	s.rect(0, 74, s.w, 5, Palette.NEAR_BLACK, 0.9)  # the welded seam round the pot
	s.rect(0, 79, s.w, 2, Palette.CONCRETE, 0.45)
	s.rect(90, 22, 62, 36, Palette.PAPER.lerp(Palette.DIRT, 0.25), 0.95)
	s.write("220", 96, 27, 11, 14, 5, 1.2, Palette.GUARD_RIBBON, 0.9)
	for y in [47, 52]:
		s.line(Vector2(96, y), Vector2(144, y), 0.7, Palette.SOOT, 0.8, 0.2, 0.2, 0.3)
	s.dirt(Palette.RUST, 0.7, 24, 16, 0.62, func(_x: float, y: float) -> float: return 0.5 + y * 0.5)
func _p_dome_top(s: Sheet) -> void:
	_enamel(s, Palette.CABLE_BLACK.lerp(Palette.LEAD_GREY, 0.3), 0.96)
	s.disc(80, 50, 12, Palette.RUST, 0.7, 0.5)
	s.scratches(20, 20, 90, 90, 12, Palette.CONCRETE, 0.6, 22)
func _p_steel(s: Sheet) -> void:
	_rusty(s, 24)
	s.dirt(Palette.LEAD_GREY, 0.9, 30, 14, 0.5, func(_x: float, _y: float) -> float: return 0.95)
	_edge(s, Palette.RUST, 0.7, 5, 6)
func _p_bolt(s: Sheet) -> void:
	_rusty(s, 10)
	for x in range(24, 64, 4):
		s.rect(x, 0, 2, s.h, Palette.GUARD_CUFF_STEEL, 0.6)

# ---- valuables ----

func _p_medal(s: Sheet) -> void:
	s.rect(0, 0, 48, 48, Palette.BRASS_DARK.lerp(Palette.WOOD, 0.3))
	s.disc(24, 24, 22, Palette.BRASS_DARK)
	s.disc(24, 24, 18, Palette.BRASS_DARK.lerp(Palette.WOOD_DARK, 0.55))
	s.disc(24, 24, 16, Palette.COPPER_DARK)
	for i in 8:  # a cog: work, not a state symbol
		s.line(Vector2(24, 24), Vector2(24, 24) + Vector2.from_angle(i * TAU / 8 + 0.1) * 11, 2, Palette.BRASS, 0.95)
	s.disc(24, 24, 7.5, Palette.BRASS)
	s.disc(24, 24, 4, Palette.WOOD_DARK)
	s.dirt(Palette.WOOD_DARK, 0.6, 12, 5, 0.66, func(_x: float, _y: float) -> float: return 0.95)
	s.grain(0.08)
func _p_ribbon(s: Sheet) -> void:
	s.rect(0, 0, 40, 40, Palette.GUARD_RIBBON)
	for x in [6, 28]:
		s.rect(x, 0, 6, 40, Palette.PAPER)
	for y in range(0, 40, 2):
		s.rect(0, y, 40, 1, Palette.SOOT, 0.25)
	s.dirt(Palette.WOOD_DARK, 0.6, 14, 5, 0.62, func(_x: float, _y: float) -> float: return 0.95)
func _p_watch(s: Sheet) -> void:
	s.rect(0, 0, 48, 48, Palette.BRASS_DARK.lerp(Palette.LEAD_GREY, 0.4))
	s.disc(24, 24, 23, Palette.BRASS_DARK)
	s.disc(24, 24, 19, Palette.SOOT)
	s.disc(24, 24, 18, Palette.TEXT_PAPER.lerp(Palette.PAPER, 0.4))
	for i in 12:
		var d := Vector2.from_angle(i * TAU / 12)
		s.line(Vector2(24, 24) + d * 13, Vector2(24, 24) + d * 16, 1.0, Palette.SOOT, 1.0)
	s.line(Vector2(24, 24), Vector2(16, 17), 1.3, Palette.NEAR_BLACK, 1.0)
	s.line(Vector2(24, 24), Vector2(29, 11), 1.0, Palette.NEAR_BLACK, 1.0)
	s.crack(12, 30, 24, -0.4, Palette.LEAD_GREY, 0.8)  # the glass
func _p_strap(s: Sheet) -> void:
	s.base([Palette.WOOD_DARK, Palette.VARNISH, Palette.WOOD], 16)
	for y in [3, 20]:
		s.line(Vector2(0, y), Vector2(96, y), 0.6, Palette.PAPER, 0.7, 0.0, 0.0, 0.4)
	for x in range(60, 92, 7):
		s.disc(x, 12, 1.6, Palette.NEAR_BLACK)
	s.scratches(0, 0, 96, 24, 16, Palette.PAPER, 0.4, 8)
	s.grain(0.1)
func _coin(s: Sheet, c: Color, n: String) -> void:
	s.rect(0, 0, 32, 32, c.lerp(Palette.SOOT, 0.4))
	s.disc(16, 16, 15, c.lerp(Palette.TEXT_PAPER, 0.2))
	s.disc(16, 16, 13, c.lerp(Palette.SOOT, 0.35))
	s.write(n, 11 if n.length() == 1 else 7, 9, 9 if n.length() == 1 else 7, 13, 3, 1.3, c.lerp(Palette.TEXT_PAPER, 0.35), 1.0)
	s.dirt(Palette.WOOD_DARK, 0.6, 9, 5, 0.64, func(_x: float, _y: float) -> float: return 0.95)
func _p_coin_a(s: Sheet) -> void:
	_coin(s, Palette.BRASS_DARK, "5")
func _p_coin_b(s: Sheet) -> void:
	_coin(s, Palette.ALUMINIUM, "20")
func _p_coin_edge(s: Sheet) -> void:
	s.rect(0, 0, 64, 6, Palette.BRASS_DARK.lerp(Palette.LEAD_GREY, 0.4))
	for x in range(0, 64, 2):
		s.rect(x, 0, 1, 6, Palette.SOOT, 0.7)
func _p_spoon(s: Sheet) -> void:  # silver gone yellow-black, bright only where fingers rubbed it
	s.base([Palette.CONCRETE_LIGHT, Palette.ALUMINIUM, Palette.ALUMINIUM_LIGHT], 30)
	s.dirt(Palette.WALLPAPER_DARK, 0.5, 26, 5, 0.62, func(x: float, _y: float) -> float: return 0.85 + absf(x - 0.4) * 0.4)
	s.dirt(Palette.SOOT, 0.6, 9, 6, 0.7, func(_x: float, _y: float) -> float: return 0.95)
	for x in range(84, 108, 5):
		s.disc(x, 16, 2.2, Palette.LEAD_GREY)
func _p_silver(s: Sheet) -> void:
	s.base([Palette.ALUMINIUM, Palette.ALUMINIUM_LIGHT, Palette.ALUMINIUM_LIGHT], 12)
	s.dirt(Palette.SOOT, 0.6, 9, 6, 0.68, func(_x: float, _y: float) -> float: return 0.95)

# ---- electronics ----

func _p_veneer(s: Sheet) -> void:
	s.base([Palette.VARNISH.lerp(Palette.WOOD_DARK, 0.5), Palette.VARNISH, Palette.VARNISH_LIGHT], 30)
	var g := s.noise(26, 5, Vector2(9.0, 0.22), 3)
	for i in g.size():
		if g[i] > 0.58:
			s.p[i] = s.p[i].lerp(Palette.WOOD_DARK, 0.5)
	s.scratches(0, 0, s.w, s.h, 14, Palette.PAPER, 0.5, 30)
	_edge(s, Palette.WALLPAPER_LIGHT, 0.7, 4, 6)
	s.dirt(Palette.SOOT, 0.5, 40, 7, 0.66, func(_x: float, _y: float) -> float: return 0.95)
	s.grain(0.06)
func _p_tv_front(s: Sheet) -> void:
	_p_veneer(s)
	s.rect(8, 8, 156, 136, Palette.CABLE_BLACK)
	# The tube: rounded corners, dead grey-green glass, dust you can wipe
	for y in range(14, 138):
		for x in range(14, 158):
			var d := Vector2(maxf(absf(x - 86.0) - 54.0, 0.0), maxf(absf(y - 76.0) - 44.0, 0.0)).length()
			if d < 18.0:
				s.mix(x, y, Palette.CAB_GLASS.lerp(Palette.GLASS_DIRTY, clampf(1.1 - Vector2(x - 60, y - 48).length() / 74.0, 0.0, 1.0)), 1.0)
	s.dirt(Palette.CONCRETE, 0.22, 40, 9, 0.6, func(x: float, _y: float) -> float: return 0.95 if x < 0.68 else 0.0)
	s.line(Vector2(34, 40), Vector2(52, 26), 3, Palette.GLASS_BLOCK, 0.6)
	s.crack(120, 100, 46, 0.7, Palette.ALUMINIUM_LIGHT, 0.6)
	# Channel knob, two small ones, the loudspeaker slots
	s.rect(170, 8, 46, 136, Palette.ALUMINIUM.lerp(Palette.DIRT, 0.35))
	s.disc(193, 34, 17, Palette.SOOT)
	s.disc(193, 33, 14, Palette.CABLE_BLACK.lerp(Palette.LEAD_GREY, 0.3))
	s.line(Vector2(193, 33), Vector2(202, 24), 2, Palette.TEXT_PAPER, 1.0)
	for x in [182, 204]:
		s.disc(x, 66, 7, Palette.SOOT)
		s.disc(x, 65, 5, Palette.CONCRETE)
	for y in range(84, 138, 6):
		s.rect(175, y, 36, 3, Palette.NEAR_BLACK)
	s.write("ЛАДОН 5", 60, 150, 8, 11, 4, 1.1, Palette.PAPER, 0.9)
	s.dirt(Palette.DIRT, 0.6, 30, 19, 0.72, func(_x: float, _y: float) -> float: return 0.95)
func _p_radio_front(s: Sheet) -> void:
	_p_veneer(s)
	s.rect(8, 8, 104, 70, Palette.WALLPAPER_DARK)
	for y in range(8, 78, 3):  # loudspeaker cloth
		s.rect(8, y, 104, 1, Palette.PAPER, 0.55)
	for x in range(8, 112, 4):
		s.rect(x, 8, 1, 70, Palette.WOOD_DARK, 0.6)
	s.disc(60, 43, 28, Palette.SOOT, 0.35, 0.1)
	s.disc(94, 62, 7, Palette.NEAR_BLACK, 0.95, 0.4)  # somebody poked a hole
	s.rect(8, 84, 152, 20, Palette.TEXT_PAPER.lerp(Palette.PAPER, 0.5))
	for x in range(14, 156, 6):
		s.rect(x, 86, 1, 5 if x % 4 else 9, Palette.SOOT)
	s.rect(96, 84, 2, 20, Palette.WARNING_RED)
	for q in [[137, 25], [137, 59]]:
		s.disc(q[0], q[1] + 1, 15, Palette.NEAR_BLACK)
		s.disc(q[0], q[1], 13, Palette.COAX_CREAM.lerp(Palette.PAPER, 0.6))
		s.disc(q[0], q[1], 6, Palette.BRASS_DARK)
	s.dirt(Palette.SOOT, 0.55, 24, 19, 0.7, func(_x: float, _y: float) -> float: return 0.95)
func _p_radio_side(s: Sheet) -> void:
	_p_veneer(s)

func _board(s: Sheet, c: Color, track: Color) -> void:
	s.base([c.lerp(Palette.SOOT, 0.25), c, c.lerp(Palette.OIL_GREEN_LIGHT, 0.25)], 30)
	for i in 34:  # tracks run square with a 45 degree step
		var q := Vector2(s.rng.randi_range(4, s.w - 4), s.rng.randi_range(4, s.h - 4)).snapped(Vector2(4, 4))
		var a := q + Vector2(s.rng.randi_range(8, 34), 0) * (1 if i % 2 else -1)
		var b := a + Vector2(4, 4 if i % 3 else -4)
		var e := b + Vector2(0, s.rng.randi_range(6, 24) * (1 if i % 3 else -1))
		for k: Array in [[q, a], [a, b], [b, e]]:
			s.line(k[0], k[1], 0.6, track, 0.85)
		s.disc(q.x, q.y, 1.8, Palette.ALUMINIUM)
		s.disc(e.x, e.y, 1.8, Palette.ALUMINIUM)
	_edge(s, Palette.WALLPAPER_DARK, 0.7, 3, 6)
	s.dirt(Palette.SOOT, 0.55, 26, 7, 0.68, func(_x: float, _y: float) -> float: return 0.95)
	s.grain(0.06)
func _p_board_a(s: Sheet) -> void:
	_board(s, Palette.CIRCUIT_GREEN, Palette.MOSS_LIGHT)
func _p_board_b(s: Sheet) -> void:
	_board(s, Palette.LAMPERIA_LINE, Palette.BRASS_DARK)
func _p_chip(s: Sheet) -> void:
	s.rect(0, 0, 40, 20, Palette.CABLE_BLACK)
	for x in range(2, 40, 5):
		s.rect(x, 0, 2, 3, Palette.ALUMINIUM)
		s.rect(x, 17, 2, 3, Palette.ALUMINIUM)
	s.line(Vector2(8, 10), Vector2(30, 10), 0.8, Palette.CONCRETE, 0.8, 0.0, 0.0, 0.3)
	s.grain(0.1)
func _p_chip_gold(s: Sheet) -> void:
	s.rect(0, 0, 32, 32, Palette.GUARD_BATON_WHITE.lerp(Palette.PAPER, 0.4))
	s.rect(7, 7, 18, 18, Palette.BRASS)
	s.lip(7, 7, 18, 18, Palette.TEXT_PAPER, Palette.WOOD)
	for x in range(1, 32, 4):
		s.rect(x, 0, 2, 3, Palette.BRASS_DARK)
		s.rect(x, 29, 2, 3, Palette.BRASS_DARK)
	s.dirt(Palette.WOOD_DARK, 0.4, 9, 5, 0.68, func(_x: float, _y: float) -> float: return 0.95)
func _p_can(s: Sheet) -> void:
	s.rect(0, 0, 40, 24, Palette.GUARD_ARMBAND)
	s.rect(28, 0, 6, 24, Palette.PAPER)
	s.rect(0, 0, 40, 2, Palette.ALUMINIUM)
	s.grain(0.12)
func _p_contacts(s: Sheet) -> void:
	s.rect(0, 0, 96, 16, Palette.WALLPAPER_DARK)
	for x in range(2, 96, 6):
		s.rect(x, 0, 4, 16, Palette.BRASS if x % 4 else Palette.BRASS_DARK)
	s.grain(0.1)
func _p_relay_base(s: Sheet) -> void:
	s.base([Palette.WOOD_DARK, Palette.OXIDE_RED.lerp(Palette.WOOD_DARK, 0.5)], 12)  # brown bakelite
	for x in range(5, 40, 8):
		s.rect(x, 22, 3, 10, Palette.ALUMINIUM)
	s.lip(0, 0, 40, 32, Palette.VARNISH_LIGHT, Palette.NEAR_BLACK)
	s.grain(0.08)
func _p_relay_coil(s: Sheet) -> void:
	for y in 32:
		for x in 48:
			s.p[y * 48 + x] = Palette.COPPER if x % 3 == 0 else Palette.COPPER_DARK.lerp(Palette.WOOD_DARK, 0.4 if x % 3 == 1 else 0.1)
	s.rect(14, 0, 14, 32, Palette.PAPER, 0.85)
	s.grain(0.1)
func _p_parcel(s: Sheet) -> void:
	s.base([Palette.PAPER.lerp(Palette.WOOD, 0.5), Palette.PAPER.lerp(Palette.WOOD, 0.35), Palette.STRAW], 30)
	s.rect(44, 0, 4, 96, Palette.WOOD_DARK, 0.8)
	s.rect(0, 50, 96, 4, Palette.WOOD_DARK, 0.8)
	s.dirt(Palette.SOOT, 0.5, 24, 7, 0.62, func(_x: float, _y: float) -> float: return 0.95)
	_edge(s, Palette.WOOD_DARK, 0.6, 4, 6)

# Edges rubbed bare in uneven bites, more at the corners (Sheet.edge_wear works in metres and combs at this scale).
func _edge(s: Sheet, c: Color, a: float, reach: float, off: int) -> void:
	var n := s.noise(16, off + 40)
	for y in s.h:
		for x in s.w:
			var dx := minf(x, s.w - 1 - x)
			var dy := minf(y, s.h - 1 - y)
			var d := minf(dx, dy) + minf(maxf(dx, dy) * 0.06, 2.0)
			if d < (n[y * s.w + x] - 0.28) * 2.2 * reach:
				s.mix(x, y, c, a)
