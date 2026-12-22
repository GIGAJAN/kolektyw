# Painter of the cellar wardrobe (#679): every board of it is one whole picture (never a tile), and so are the small things
# only the stash has (metal ready to sell, the two tins, the padlock). All on ONE atlas. Colours only from Palette.
# Baked once by tools/bake_stash_cupboard.gd to materials/stash/; the game only loads the picture. Everything is in pixels.
extends RefCounted

const Sheet := preload("res://scripts/title_stairwell_art.gd").Sheet
const PATH := "res://materials/stash/cupboard.png"
const ATLAS := 1024
const PAD := 4  # each part's rim is repeated outwards, so far mipmaps don't pull in the neighbour

# Part -> [width, height]. The wardrobe is painted at 240 pixels a metre.
const PARTS := {
	"front": [240, 416], "inside": [240, 416], "back": [230, 406], "side": [132, 416], "inner": [120, 406],
	"shelf0": [230, 110], "shelf1": [230, 110], "shelf2": [230, 110], "shelf3": [230, 110], "shelf4": [230, 110],
	"top": [250, 140], "cornice": [250, 14], "raw": [120, 24], "fringe": [230, 24],
	"nail": [32, 8], "handle": [48, 12], "lock": [40, 52], "rope": [128, 8],
	"steel_bar": [112, 32], "steel_end": [24, 24], "lead_pig": [80, 48], "ingot": [80, 48], "brass": [96, 40],
	"wire_alu": [256, 12], "wire_burnt": [256, 12], "wire_bright": [256, 12],
	"b_silver": [24, 24], "b_gold": [24, 24], "b_palladium": [24, 24], "b_platinum": [24, 24],
	"l_silver": [44, 28], "l_gold": [44, 28], "l_palladium": [44, 28], "l_platinum": [44, 28], "matchbox": [48, 16],
	"tin_in": [128, 88], "tin_out": [160, 20], "caddy": [160, 72], "caddy_in": [40, 40], "note": [72, 32], "note_roll": [48, 32],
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
	return Rect2(r.position / ATLAS, r.size / ATLAS)

static func paint() -> Image:
	var me: RefCounted = load("res://scripts/stash_cupboard_art.gd").new()
	var img := Image.create(ATLAS, ATLAS, false, Image.FORMAT_RGBA8)
	img.fill(Palette.SOOT)
	for n: String in PARTS:
		rect(n)
		var s := Sheet.new(PARTS[n][0], PARTS[n][1], 1.0, 679 + absi(n.hash()) % 5000)
		if n.begins_with("shelf"):
			me.call("_shelf", s, int(n.right(1)))
		elif n.begins_with("b_"):
			me.call("_button", s, n.substr(2))
		elif n.begins_with("l_"):
			me.call("_label", s, n.substr(2))
		else:
			me.call("_p_" + n, s)
		var pic := s.image()
		var o := Vector2i((_rects[n] as Rect2).position)
		for y in range(-PAD, s.h + PAD):
			for x in range(-PAD, s.w + PAD):
				img.set_pixel(o.x + x, o.y + y, pic.get_pixel(clampi(x, 0, s.w - 1), clampi(y, 0, s.h - 1)))
	return img

# ---- wood ----

# Lacquered veneer: the long flames of a tree cut along its middle. `cx` = where the flame stands.
func _veneer(s: Sheet, x0: int, x1: int, cx: float, off: int) -> void:
	var big := s.noise(110, off, Vector2(0.5, 3.2), 2)
	var fine := s.noise(8, off + 1, Vector2(0.4, 14.0), 2)
	var tone := s.noise(150, off + 2)
	for y in s.h:
		for x in range(x0, x1):
			var i := y * s.w + x
			var d := (x - cx) / 26.0
			var ring := fposmod(d * d * 1.6 + y * 0.012 + big[i] * 7.0, 1.0)
			var c := Palette.VARNISH.lerp(Palette.VARNISH_LIGHT, clampf(tone[i] * 1.5 - 0.35, 0.0, 1.0))
			c = c.lerp(Palette.WOOD_DARK, 0.62 if ring < 0.16 else (0.3 if ring < 0.34 else 0.0))
			s.p[i] = c.lerp(Palette.SOOT, 0.12 + clampf((fine[i] - 0.5) * 1.1, 0.0, 0.42))

func _boards(s: Sheet, wide: float, off: int, dark: float) -> void:
	var fine := s.noise(9, off, Vector2(0.45, 12.0), 3)
	var tone := s.noise(70, off + 1, Vector2(1, 2))
	for x in s.w:
		var n := int(x / wide)
		var own := Ps1Draw.hash01(n, off, 679)
		for y in s.h:
			var i := y * s.w + x
			var c := Palette.WOOD.lerp(Palette.VARNISH, own * 0.7).lerp(Palette.WOOD_DARK, clampf((fine[i] - 0.4) * 2.2, 0.0, 0.7))
			c = c.lerp(Palette.DIRT, clampf(tone[i] - 0.45, 0.0, 0.4))
			if fposmod(x, wide) < 1.0:
				c = Palette.NEAR_BLACK
			s.p[i] = c.lerp(Palette.SOOT, dark)

# Veneer that let go: long splinters along the grain, plywood under them, a shadow at the upper left rim. `where` 0..1.
func _lost_veneer(s: Sheet, off: int, where: Callable) -> void:
	var n := s.noise(26, off, Vector2(0.55, 2.4), 3)
	var ply := s.noise(12, off + 1, Vector2(5.0, 0.5), 2)
	var gone := func(x: int, y: int) -> bool:
		return x >= 0 and y >= 0 and x < s.w and y < s.h and n[y * s.w + x] + float(where.call(float(x) / s.w, float(y) / s.h)) > 1.0
	for y in s.h:
		for x in s.w:
			if gone.call(x, y):
				var c := Palette.STRAW.lerp(Palette.WALLPAPER, 0.5).lerp(Palette.WOOD_DARK, 0.25 + 0.5 * ply[y * s.w + x])
				if not gone.call(x, y - 1) or not gone.call(x - 1, y):
					c = Palette.NEAR_BLACK
				elif not gone.call(x, y - 2) or not gone.call(x - 2, y):
					c = c.lerp(Palette.SOOT, 0.55)
				s.mix(x, y, c, 1.0)
			elif gone.call(x + 1, y) or gone.call(x, y - 1):
				s.mix(x, y, Palette.WALLPAPER_LIGHT, 0.3)  # the lifted rim catches the light

# Both doors closed, with the frame round them: 1.0 x 1.73 m.
func _p_front(s: Sheet) -> void:
	_veneer(s, 0, 120, 52, 10)
	_veneer(s, 120, 240, 190, 20)
	# Bleached by a window it stood under for twenty years, somewhere else; one square is darker: a mirror hung there
	s.wash(Palette.WALLPAPER_LIGHT, 0.13, func(x: float, y: float) -> float: return 1.0 - y * 1.7 - absf(x - 0.35) * 0.5)
	s.rect(24, 62, 62, 120, Palette.SOOT, 0.3)
	s.lip(24, 62, 62, 120, Palette.WALLPAPER_LIGHT, Palette.NEAR_BLACK, 0.3, false)
	for q: Vector2 in [Vector2(28, 60), Vector2(81, 61), Vector2(30, 183), Vector2(80, 184)]:
		s.disc(q.x, q.y, 1.6, Palette.NEAR_BLACK)
		s.run(q.x, q.y, 22, 2, Palette.RUST, 0.5)
	# A water-slide picture, half of it scratched off: a rose, once pink
	for i in 9:
		var p := Vector2(180, 92) + Vector2.from_angle(i * 2.4) * (2.0 + i * 1.25)
		s.disc(p.x, p.y, 5.0 - i * 0.2, Palette.EYE_SCLERA_RED.lerp(Palette.EYE_LID_RIM, 0.2 + 0.1 * (i % 4)).lerp(Palette.VARNISH, 0.25), 0.9, 0.3)
	for i in 3:
		s.disc(168 + i * 13, 109 + (i % 2) * 5, 5.5, Palette.OIL_GREEN_LIGHT.lerp(Palette.VARNISH, 0.35), 0.85, 0.4)
	s.line(Vector2(181, 104), Vector2(176, 134), 1.2, Palette.OIL_GREEN_DARK, 0.85, 0.3)
	s.scratches(164, 78, 36, 50, 26, Palette.WOOD_DARK, 0.9, 16)
	# Hands: greasy and dark round the handles, scratches of keys and of everything carried past
	s.dirt(Palette.SOOT, 0.55, 30, 31, 0.52, func(x: float, y: float) -> float: return 1.12 - Vector2((x - 0.5) * 3.2, (y - 0.52) * 3.4).length())
	s.scratches(96, 190, 48, 60, 24, Palette.WALLPAPER_LIGHT, 0.55, 14)
	s.scratches(4, 230, 232, 170, 46, Palette.STRAW, 0.45, 30)
	for i in 7:  # soot that ran down with the damp from the ceiling
		s.run(s.rng.randf_range(6, 234), 1, s.rng.randf_range(60, 230), s.rng.randf_range(5, 13), Palette.SOOT, 0.42)
	s.dirt(Palette.SOOT, 0.4, 70, 34, 0.56, func(x: float, y: float) -> float: return 0.72 + absf(x - 0.5) * 0.45 - y * 0.1)
	s.crack(20, 330, 50, 1.4, Palette.NEAR_BLACK, 0.8)
	# It stood in water once: tide lines, black rot at the foot, the veneer came off there and along the free edges
	s.dirt(Palette.WOOD_DARK, 0.75, 60, 32, 0.5, func(_x: float, y: float) -> float: return 0.1 + pow(y, 3.0) * 1.05)
	_lost_veneer(s, 40, func(x: float, y: float) -> float:
		return maxf(maxf((y - 0.8) * 2.5, 0.42 - absf(x - 0.03) * 9.0 - absf(y - 0.55) * 2.0), maxf(0.45 - absf(x - 0.53) * 12.0 - absf(y - 0.2) * 3.0, 0.5 - Vector2((x - 0.95) * 4.0, (y - 0.72) * 3.0).length())))
	for x in s.w:
		var y := 352 + int(sin(x * 0.05) * 4 + sin(x * 0.17) * 2)
		s.mix(x, y, Palette.WHITEWASH_DARK, 0.4)
		s.mix(x, y + 7, Palette.WHITEWASH_DARK, 0.22)
	s.dirt(Palette.SOOT, 0.8, 26, 33, 0.5, func(_x: float, y: float) -> float: return (y - 0.86) * 7.5)
	# The gaps: round the doors and between them
	for r: Array in [[0, 0, 240, 1], [0, 415, 240, 1], [0, 0, 1, 416], [239, 0, 1, 416], [119, 0, 2, 416]]:
		s.rect(r[0], r[1], r[2], r[3], Palette.NEAR_BLACK, 0.95)
	s.rect(121, 0, 1, 416, Palette.WALLPAPER_LIGHT, 0.3)
	s.grain(0.07)

func _p_side(s: Sheet) -> void:
	_veneer(s, 0, 132, 60, 50)
	s.scratches(0, 150, 132, 240, 40, Palette.STRAW, 0.45, 34)
	s.dirt(Palette.WOOD_DARK, 0.75, 60, 52, 0.5, func(_x: float, y: float) -> float: return 0.1 + pow(y, 3.0) * 1.05)
	_lost_veneer(s, 54, func(x: float, y: float) -> float: return maxf((y - 0.84) * 3.0, 0.5 - Vector2((x - 0.95) * 3.0, (y - 0.3) * 2.6).length()))
	s.dirt(Palette.SOOT, 0.8, 26, 53, 0.5, func(_x: float, y: float) -> float: return (y - 0.86) * 7.5)
	# An inventory number of an office that no longer exists
	s.write("ИНВ 412", 34, 40, 6, 11, 3, 0.9, Palette.WHITEWASH_LIGHT, 0.75, 0.4, 0.4, 0.1)
	s.grain(0.07)

# The inside of both doors, side by side with the hinges in the middle: raw boards, two battens, pasted-over cracks.
func _p_inside(s: Sheet) -> void:
	_boards(s, 24.0, 60, 0.12)
	for y in [42, 218, 372]:
		for d in 2:
			var x := 6 + d * 122
			s.rect(x, y, 106, 17, Palette.WOOD.lerp(Palette.VARNISH, 0.5), 0.92)
			s.lip(x, y, 106, 17, Palette.WALLPAPER, Palette.NEAR_BLACK, 0.6)
			for k in 4:
				s.disc(x + 9 + k * 29, y + 8 + (k % 2) * 3, 1.3, Palette.NEAR_BLACK)
				s.run(x + 9 + k * 29, y + 9, 12, 1.5, Palette.RUST, 0.6)
	_print(s, Rect2(16, 80, 66, 88), -0.05, 71)
	_print(s, Rect2(166, 262, 60, 78), 0.06, 72)
	# What he counted: sacks, in pencil, in fives
	for g in 4:
		for k in 4 if g < 3 else 2:
			s.line(Vector2(176 + g * 13 + k * 2.6, 74), Vector2(175 + g * 13 + k * 2.6, 88), 0.0, Palette.NEAR_BLACK, 0.85, 0.2)
		if g < 3:
			s.line(Vector2(173 + g * 13, 86), Vector2(186 + g * 13, 77), 0.0, Palette.NEAR_BLACK, 0.85, 0.2)
	s.write("МЕДЬ", 172, 100, 8, 13, 4, 0.9, Palette.GUARD_ARMBAND, 0.85, 0.5, 0.3)
	s.dirt(Palette.SOOT, 0.55, 50, 62, 0.58, func(_x: float, y: float) -> float: return 0.8 + absf(y - 0.5) * 0.4)
	s.dirt(Palette.RUST, 0.45, 26, 63, 0.7, func(_x: float, _y: float) -> float: return 0.94)
	s.dirt(Palette.WOOD_DARK, 0.8, 40, 64, 0.5, func(_x: float, y: float) -> float: return (y - 0.75) * 3.6)
	s.rect(119, 0, 2, 416, Palette.NEAR_BLACK, 0.9)
	s.grain(0.08)

# An invented newspaper: columns of grey, a headline, a photograph nobody can make out. Turned by `skew` (rise per pixel).
func _print(s: Sheet, r: Rect2, skew: float, off: int, title := "") -> void:
	var blot := s.noise(14, off, Vector2.ONE, 3)
	var cols := maxi(2, int(r.size.x / 24.0))
	for y in int(r.size.y):
		var rag := int(s.rng.randf() * 2.0)
		for x in range(rag, int(r.size.x) - rag):
			var px := int(r.position.x + x - y * skew)
			var py := int(r.position.y + y + x * skew)
			if px < 0 or py < 0 or px >= s.w or py >= s.h:
				continue
			var c := Palette.PAPER.lerp(Palette.WALLPAPER, 0.55).lerp(Palette.DIRT, clampf(blot[py * s.w + px] * 1.1 - 0.35, 0.0, 0.7))
			var cw := r.size.x / cols
			var col := int(x / cw)
			var body := y > 17 and x > 2 and x < r.size.x - 3 and y < r.size.y - 3
			if body and fposmod(x, cw) > 3.0:
				var picture: bool = col == off % cols and y > 22 and y < 22 + cw * 0.9
				if picture:
					c = c.lerp(Palette.SOOT, 0.35 + 0.5 * blot[py * s.w + px])
				elif y % 3 == 0 and Ps1Draw.hash01(int(x / 2.0) + off, y, 679) > 0.24:
					c = c.lerp(Palette.SOOT, 0.55)
			s.mix(px, py, c, 1.0)
		s.mix(int(r.position.x + r.size.x - y * skew), int(r.position.y + y + r.size.x * skew) + 1, Palette.NEAR_BLACK, 0.5)
	for x in int(r.size.x):
		s.mix(int(r.position.x + x - r.size.y * skew), int(r.position.y + r.size.y + x * skew), Palette.NEAR_BLACK, 0.5)
	if title == "":
		s.line(r.position + Vector2(5, 8), r.position + Vector2(r.size.x - 8, 8 + r.size.x * skew), 2.0, Palette.SOOT, 0.8, 0.0, 0.2, 0.12)
	else:
		s.write(title, r.position.x + 6, r.position.y + 4, 6, 9, 2.6, 0.9, Palette.SOOT, 0.9, 0.1, 0.2)

# The back wall inside: wallpaper left over from some flat, let go in one corner; damp climbs up it.
func _p_back(s: Sheet) -> void:
	var tone := s.noise(80, 1)
	for y in s.h:
		for x in s.w:
			var c := Palette.WALLPAPER.lerp(Palette.WALLPAPER_DARK, 0.35 + 0.5 * tone[y * s.w + x])
			if x % 23 < 2:
				c = c.lerp(Palette.OIL_GREEN_DARK, 0.5)
			var q := Vector2(posmod(x, 23) - 12, posmod(y + (x / 23 % 2) * 14, 28) - 14)
			if absf(q.x) + absf(q.y) < 4.5 and absf(q.x) + absf(q.y) > 1.5:
				c = c.lerp(Palette.OXIDE_RED, 0.45)
			s.p[y * s.w + x] = c
	_lost_paper(s)
	s.dirt(Palette.WOOD_DARK, 0.7, 60, 3, 0.5, func(x: float, y: float) -> float: return 0.12 + y * 0.8 + absf(x - 0.5) * 0.5)
	s.dirt(Palette.SOOT, 0.7, 34, 4, 0.55, func(x: float, y: float) -> float: return 0.35 + pow(absf(x - 0.5) * 2.0, 3.0) * 0.6 + pow(y, 4.0) * 0.5)
	s.wash(Palette.FOG_CELLAR, 0.5, func(x: float, _y: float) -> float: return pow(absf(x - 0.5) * 2.0, 6.0))
	s.grain(0.07)

func _lost_paper(s: Sheet) -> void:
	var n := s.noise(44, 5)
	for y in s.h:
		for x in s.w:
			var v := n[y * s.w + x] + 0.75 - Vector2((x - 210.0) / 90.0, (y - 40.0) / 110.0).length()
			if v > 0.6:
				var c := Palette.WOOD_DARK.lerp(Palette.WOOD, 0.4 + 0.4 * Ps1Draw.hash01(x, int(y / 9.0), 679))
				s.mix(x, y, Palette.NEAR_BLACK if v < 0.62 else c, 1.0)
			elif v > 0.57:
				s.mix(x, y, Palette.PAPER, 0.5)

func _p_inner(s: Sheet) -> void:
	_boards(s, 40.0, 80, 0.25)
	s.dirt(Palette.WOOD_DARK, 0.7, 60, 3, 0.5, func(_x: float, y: float) -> float: return 0.3 + y * 0.6)
	s.scratches(0, 0, s.w, s.h, 40, Palette.STRAW, 0.4, 24)
	s.grain(0.08)

# Shelves seen from above, the back on top. 0 is the bottom: boards, rust, crumbs, and in the corner the mice were here.
func _shelf(s: Sheet, n: int) -> void:
	_boards(s, 500.0, 90 + n, 0.2)
	if n > 0:
		var x := -6.0
		while x < s.w:
			var wide := s.rng.randf_range(76, 104)
			_print(s, Rect2(x, s.rng.randf_range(-14, 3), wide, 140), s.rng.randf_range(-0.05, 0.05), 100 + n * 7 + int(x), "ДНО НЕДЕЛИ" if n == 3 and x > 60 and x < 130 else "")
			x += wide - s.rng.randf_range(4, 10)
	var heavy := 1.0 - n * 0.18
	for i in 5:  # rings and squares of what stood here before
		var q := Vector2(s.rng.randf_range(20, s.w - 20), s.rng.randf_range(30, s.h - 14))
		var r := s.rng.randf_range(7, 18)
		for k in 90:
			if s.rng.randf() < 0.75:
				var e := q + Vector2.from_angle(k * TAU / 90) * Vector2(r, r * 0.95)
				s.disc(e.x, e.y, 1.1, Palette.RUST, 0.6 * heavy, 0.3)
	s.dirt(Palette.RUST, 0.6 * heavy, 30, 6, 0.6, func(_x: float, _y: float) -> float: return 0.94)
	s.dirt(Palette.SOOT, 0.65, 40, 7, 0.55, func(_x: float, y: float) -> float: return 1.25 - y * 0.75)
	for i in 160 if n == 0 else 40:
		var q := Vector2(s.rng.randf() * s.w, s.rng.randf() * s.h)
		s.disc(q.x, q.y, s.rng.randf_range(0.5, 1.6 if n == 0 else 1.0), [Palette.RUST_BRIGHT, Palette.NEAR_BLACK, Palette.CONCRETE, Palette.RUST][i % 4], 0.85, 0.3)
	if n in [0, 2]:  # mouse droppings
		for i in 26:
			var q := Vector2(s.w - 8 - absf(s.rng.randfn(0, 14)), 92 - absf(s.rng.randfn(0, 14)))
			s.line(q, q + Vector2.from_angle(s.rng.randf() * TAU) * 2.2, 0.6, Palette.NEAR_BLACK, 1.0)
	s.wash(Palette.FOG_CELLAR, 0.45, func(_x: float, y: float) -> float: return 0.8 - y * 1.6)
	s.grain(0.07)

# The newspaper folded over the edge of a shelf, cut in points with scissors, the way kitchens had it.
func _p_fringe(s: Sheet) -> void:
	s.rect(0, 0, s.w, s.h, Palette.PAPER)
	for i in 3:
		_print(s, Rect2(i * 80 - 4, -26, 84, 60), 0.0, 130 + i)
	s.rect(0, 0, s.w, 2, Palette.TEXT_PAPER, 0.35)
	s.dirt(Palette.DIRT, 0.6, 30, 3, 0.55, func(_x: float, _y: float) -> float: return 0.95)
	s.grain(0.06)

func _p_top(s: Sheet) -> void:
	_boards(s, 500.0, 140, 0.1)
	s.dirt(Palette.CONCRETE, 0.6, 50, 2, 0.35, func(_x: float, _y: float) -> float: return 1.0)  # dust
	s.dirt(Palette.CONCRETE_DARK, 0.6, 20, 3, 0.5, func(_x: float, _y: float) -> float: return 0.95)
	s.grain(0.09)

func _p_cornice(s: Sheet) -> void:
	_veneer(s, 0, s.w, 700, 150)
	s.rect(0, 0, s.w, 2, Palette.WALLPAPER_LIGHT, 0.4)
	s.rect(0, s.h - 3, s.w, 3, Palette.NEAR_BLACK, 0.6)
	for x: int in [31, 118, 122, 203]:
		s.rect(x, 0, s.rng.randf_range(4, 16), s.rng.randf_range(4, 9), Palette.STRAW.lerp(Palette.WOOD_DARK, 0.3), 1.0)
	s.grain(0.08)

func _p_raw(s: Sheet) -> void:
	s.base([Palette.WOOD_DARK, Palette.WOOD, Palette.VARNISH], 14)
	s.scratches(0, 0, s.w, s.h, 14, Palette.STRAW, 0.5, 14)
	s.grain(0.1)

# ---- iron and small things ----

func _p_nail(s: Sheet) -> void:
	s.base([Palette.RUST, Palette.STEEL_DARK, Palette.RUST_BRIGHT], 6)
	s.rect(0, 2, s.w, 1, Palette.CONCRETE, 0.5)

func _p_handle(s: Sheet) -> void:
	s.base([Palette.GUARD_BRASS, Palette.GUARD_BRASS.lerp(Palette.STEEL_DARK, 0.5), Palette.GUARD_ZIP], 12)
	s.rect(6, 3, s.w - 12, 2, Palette.BRASS_DARK, 0.6)
	s.grain(0.1)

func _p_lock(s: Sheet) -> void:
	s.base([Palette.STEEL_DARK, Palette.GUARD_ZIP, Palette.STEEL_DARK.lerp(Palette.RUST, 0.5)], 18)
	s.lip(0, 0, s.w, s.h, Palette.CONCRETE, Palette.NEAR_BLACK, 0.7)
	s.disc(20, 24, 6, Palette.GUARD_BRASS, 1.0, 0.1)
	s.disc(20, 23, 2, Palette.NEAR_BLACK)
	s.rect(19, 23, 2, 6, Palette.NEAR_BLACK)
	s.dirt(Palette.RUST, 0.8, 14, 2, 0.6, func(_x: float, y: float) -> float: return 0.75 + y * 0.3)
	s.scratches(0, 0, s.w, s.h, 8, Palette.CONCRETE_LIGHT, 0.6, 10)

func _p_rope(s: Sheet) -> void:
	for y in s.h:
		for x in s.w:
			s.p[y * s.w + x] = Palette.STRAW.lerp(Palette.WOOD_DARK, 0.65 if (x + y) % 6 < 2 else 0.15)
	s.grain(0.1)

func _p_steel_bar(s: Sheet) -> void:
	s.base([Palette.STEEL_DARK.lerp(Palette.GUARD_CUFF_STEEL, 0.3), Palette.GUARD_ZIP, Palette.GUARD_CUFF_STEEL.lerp(Palette.LEAD_GREY, 0.4)], 26)
	s.dirt(Palette.RUST, 0.7, 22, 2, 0.62, func(_x: float, _y: float) -> float: return 0.94)
	s.scratches(0, 0, s.w, s.h, 12, Palette.CONCRETE_LIGHT, 0.6, 20)
	s.grain(0.1)

func _p_steel_end(s: Sheet) -> void:  # sawn through: bright, with the lines of the saw
	s.rect(0, 0, s.w, s.h, Palette.GUARD_CUFF_STEEL)
	for y in range(0, s.h, 3):
		s.rect(0, y, s.w, 1, Palette.GUARD_ZIP, 0.7)
	s.grain(0.12)

# A cast bar seen from above and along its sides: the skin of metal that set in a sand mould.
func _cast(s: Sheet, low: Color, mid: Color, high: Color, bloom: Color) -> void:
	s.base([low, mid, mid, high], 18)
	for i in 26:
		s.disc(s.rng.randf() * s.w, s.rng.randf() * s.h, s.rng.randf_range(0.6, 2.2), low, 0.8, 0.3)
	s.dirt(bloom, 0.55, 16, 2, 0.66, func(_x: float, _y: float) -> float: return 0.95)
	s.lip(0, 0, s.w, s.h, high, low, 0.7)
	s.grain(0.1)

func _p_lead_pig(s: Sheet) -> void:
	_cast(s, Palette.STEEL_DARK, Palette.LEAD_GREY, Palette.GUARD_ZIP, Palette.WHITEWASH_DARK)

func _p_ingot(s: Sheet) -> void:
	_cast(s, Palette.RUST, Palette.COPPER_DARK, Palette.COPPER, Palette.WOOD_DARK)

func _p_brass(s: Sheet) -> void:
	s.base([Palette.GUARD_BRASS, Palette.BRASS_DARK, Palette.GUARD_BRASS.lerp(Palette.WOOD_DARK, 0.5)], 14)
	for x in range(0, 34, 3):  # a thread
		s.rect(x, 0, 1, s.h, Palette.WOOD_DARK, 0.7)
	s.dirt(Palette.OIL_GREEN_LIGHT, 0.6, 12, 2, 0.7, func(_x: float, _y: float) -> float: return 0.96)
	s.grain(0.1)

func _wire(s: Sheet, low: Color, mid: Color, high: Color) -> void:
	s.base([low, mid, high, mid], 16)
	for x in range(0, s.w, 5):
		s.line(Vector2(x, 0), Vector2(x + 7, s.h), 0.0, low, 0.75)  # the twist of the strands
	s.grain(0.1)
func _p_wire_alu(s: Sheet) -> void:
	_wire(s, Palette.GUARD_ZIP, Palette.ALUMINIUM, Palette.ALUMINIUM_LIGHT)
func _p_wire_burnt(s: Sheet) -> void:  # out of the stove: scaled, sooty, here and there still red
	_wire(s, Palette.SOOT, Palette.OXIDE_RED, Palette.COPPER_DARK)
	s.dirt(Palette.NEAR_BLACK, 0.75, 14, 2, 0.64, func(_x: float, _y: float) -> float: return 0.95)
	s.dirt(Palette.CONCRETE, 0.5, 10, 3, 0.74, func(_x: float, _y: float) -> float: return 0.97)
func _p_wire_bright(s: Sheet) -> void:
	_wire(s, Palette.COPPER_DARK, Palette.COPPER, Palette.CORD_ORANGE.lerp(Palette.PAPER, 0.35))

func _tone(metal: String) -> Array:
	return {"silver": [Palette.GUARD_CUFF_STEEL, Palette.ALUMINIUM_LIGHT], "gold": [Palette.GUARD_GOLD_TOOTH.lerp(Palette.WOOD_DARK, 0.3), Palette.BRASS],
		"palladium": [Palette.GUARD_ZIP, Palette.CONCRETE_LIGHT], "platinum": [Palette.LEAD_GREY, Palette.WHITEWASH_LIGHT]}[metal]
func _button(s: Sheet, metal: String) -> void:
	s.base([_tone(metal)[0], _tone(metal)[1], _tone(metal)[0]], 9)
	s.disc(9, 8, 4, Palette.TEXT_PAPER, 0.5, 0.3)
	s.grain(0.08)

# A matchbox label turned round and written on with a ballpoint: the sign of the metal.
func _label(s: Sheet, metal: String) -> void:
	s.base([Palette.PAPER, Palette.PAPER.lerp(Palette.TEXT_PAPER, 0.5)], 16)
	var sign: Array = {"silver": ["A", "g"], "gold": ["A", "u"], "palladium": ["P", "d"], "platinum": ["P", "t"]}[metal]
	var ink := Palette.GUARD_ARMBAND
	var big: Dictionary = {"A": [[0, 6, 2, 0, 4, 6], [1, 4, 3, 4]], "P": [[0, 6, 0, 0, 3, 0, 4, 1, 4, 2, 3, 3, 0, 3]]}
	var small: Dictionary = {"g": [[4, 2, 1, 2, 0, 3, 0, 4, 1, 5, 4, 5], [4, 2, 4, 7, 1, 7]], "u": [[0, 2, 0, 5, 1, 6, 4, 6], [4, 2, 4, 6]],
		"d": [[4, 0, 4, 6, 1, 6, 0, 5, 0, 3, 1, 2, 4, 2]], "t": [[2, 0, 2, 5, 3, 6, 4, 6], [0, 2, 4, 2]]}
	for part: Array in [[big[sign[0]], 6.0], [small[sign[1]], 25.0]]:
		for st: Array in part[0]:
			for k in range(0, st.size() - 2, 2):
				s.line(Vector2(part[1] + st[k] * 3.2, 5 + st[k + 1] * 2.9), Vector2(part[1] + st[k + 2] * 3.2, 5 + st[k + 3] * 2.9), 1.3, ink, 0.95, 0.2, 0.1)
	s.dirt(Palette.DIRT, 0.5, 14, 3, 0.66, func(_x: float, _y: float) -> float: return 0.95)
	s.lip(0, 0, s.w, s.h, Palette.TEXT_PAPER, Palette.DIRT, 0.6)

func _p_matchbox(s: Sheet) -> void:
	s.rect(0, 0, s.w, s.h, Palette.STRAW)
	s.rect(0, 4, s.w, 9, Palette.OXIDE_RED.lerp(Palette.SOOT, 0.4))  # the striking side, worn
	s.scratches(0, 4, s.w, 9, 12, Palette.STRAW, 0.7, 12)
	s.grain(0.1)

# The biscuit tin the valuables lie in: a scrap of worn velvet on its bottom.
func _p_tin_in(s: Sheet) -> void:
	s.base([Palette.GUARD_ARMBAND.lerp(Palette.SOOT, 0.55), Palette.GUARD_ARMBAND.lerp(Palette.SOOT, 0.4), Palette.GUARD_TIDY_COAT], 24)
	s.dirt(Palette.CONCRETE_DARK, 0.4, 20, 2, 0.62, func(_x: float, _y: float) -> float: return 0.95)
	s.lip(0, 0, s.w, s.h, Palette.GUARD_ZIP, Palette.NEAR_BLACK, 0.8, false)
	for i in 40:
		s.mix(s.rng.randi() % s.w, s.rng.randi() % s.h, Palette.STRAW, 0.6)
	s.grain(0.09)

func _tin_paint(s: Sheet, c: Color, off: int) -> void:
	s.base([c, c.lerp(Palette.SOOT, 0.2), c], 30)
	s.dirt(Palette.RUST, 0.9, 18, off, 0.62, func(_x: float, y: float) -> float: return 0.8 + absf(y - 0.5) * 0.45)
	s.dirt(Palette.STEEL_DARK, 0.8, 10, off + 1, 0.72, func(_x: float, _y: float) -> float: return 0.95)

func _p_tin_out(s: Sheet) -> void:
	_tin_paint(s, Palette.BUM_SCARF, 2)
	s.rect(0, 5, s.w, 2, Palette.GUARD_BRASS, 0.8)
	s.rect(0, 14, s.w, 1, Palette.GUARD_BRASS, 0.7)
	s.grain(0.08)

func _p_caddy(s: Sheet) -> void:  # a tea tin, once green and gold
	_tin_paint(s, Palette.LOCO_GREEN.lerp(Palette.OIL_GREEN_DARK, 0.4), 4)
	s.rect(0, 6, s.w, 3, Palette.GUARD_BRASS, 0.85)
	s.rect(0, 62, s.w, 3, Palette.GUARD_BRASS, 0.85)
	for x: float in [18.0, 98.0]:
		s.rect(x, 18, 46, 34, Palette.PAPER.lerp(Palette.WALLPAPER, 0.4), 0.95)
		s.write("ЧАИ", x + 6, 25, 9, 19, 4, 1.7, Palette.EYE_VEIN, 0.9, 0.2, 0.2)
		s.line(Vector2(x + 34, 21), Vector2(x + 39, 21), 1.0, Palette.EYE_VEIN, 0.9)
	s.grain(0.08)

func _p_caddy_in(s: Sheet) -> void:
	s.rect(0, 0, s.w, s.h, Palette.NEAR_BLACK)

func _p_note(s: Sheet) -> void:  # an invented banknote: a frame, a wheel, no face and no eagle
	s.base([Palette.PAINT_GREEN_FADED.lerp(Palette.PAPER, 0.55), Palette.PAINT_GREEN_FADED.lerp(Palette.PAPER, 0.4)], 12)
	s.lip(2, 2, s.w - 4, s.h - 4, Palette.OIL_GREEN_DARK, Palette.OIL_GREEN_DARK, 0.9)
	s.disc(50, 16, 9, Palette.OIL_GREEN_DARK, 0.7, 0.2)
	s.disc(50, 16, 5, Palette.PAPER, 0.8, 0.2)
	s.write("50", 9, 9, 8, 13, 4, 1.2, Palette.OIL_GREEN_DARK, 0.9)
	s.dirt(Palette.DIRT, 0.4, 12, 2, 0.6, func(_x: float, _y: float) -> float: return 0.95)
	s.grain(0.06)

func _p_note_roll(s: Sheet) -> void:
	s.base([Palette.PAINT_GREEN_FADED.lerp(Palette.PAPER, 0.5), Palette.PAINT_GREEN_FADED.lerp(Palette.PAPER, 0.3)], 12)
	for x in range(0, s.w, 7):
		s.rect(x, 0, 1, s.h, Palette.OIL_GREEN_DARK, 0.6)
	s.rect(0, 17, s.w, 4, Palette.OXIDE_RED, 0.95)  # a rubber band
	s.grain(0.06)
