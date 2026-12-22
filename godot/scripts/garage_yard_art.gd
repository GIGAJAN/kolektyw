# Painter of the garage yard (#687): a row of brick lock-ups at night, their tin doors, the wet ground, and one whole picture for
# each vehicle. Same brush and rules as the scrapyard and the pawnshop: colours only from Palette, lettering as strokes.
# Baked once by tools/bake_garage_yard.gd to materials/garage/. Only the prices are written at open time: chalk(), card().
extends RefCounted

const Title := preload("res://scripts/title_stairwell_art.gd")
const Pen := preload("res://scripts/scrapyard_scale_art.gd")
const Rides := preload("res://scripts/garage_yard_rides.gd")

const DIR := "res://materials/garage/"
const NAMES := ["ground", "puddle", "row", "eaves", "door0", "door1", "door2", "door3", "door4", "door_in", "inside", "sky", "chain",
	"car", "van", "bike", "spokes", "bay", "card", "drum", "drum_top"]

# The yard as seen from above, metres: x -8 .. 8, z -1 .. 9. The top of the picture is at the garages.
const YARD := Rect2(-8.0, -1.0, 16.0, 10.0)
const WALL := Vector2(16.0, 2.75)
const DOOR := Vector2(1.3, 2.2)  # one leaf
const GATES := [-7.2, -3.6, 0.0, 3.6, 7.2]
const POOLS := [[-1.7, 3.5, 1.1, 0.34], [2.0, 4.3, 1.25, 0.3], [0.5, 5.4, 0.9, 0.26], [-4.4, 3.7, 0.9, 0.24], [5.2, 4.6, 1.0, 0.26], [-2.7, 5.9, 1.0, 0.3], [2.6, 1.0, 0.55, 0.14]]

static func paint(n: String) -> Image:
	var me: RefCounted = (load("res://scripts/garage_yard_art.gd") as GDScript).new()
	var s: Title.Sheet = me.call("_door", int(n.right(1))) if n.begins_with("door") and n != "door_in" else me.call("_" + n)
	return s.image()

static func _s(wm: float, hm: float, ppm: float, rnd_seed: int) -> Title.Sheet:
	return Title.Sheet.new(wm, hm, ppm, rnd_seed)

# ---- prices, written at open time ----

static func _thick(img: Image, text: String, at: Vector2, pitch: float, size: Vector2, c: Color, al: float, rng: RandomNumberGenerator) -> void:
	var keep := rng.seed
	for o: Vector2 in [Vector2.ZERO, Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]:
		rng.seed = keep
		Pen.hand(img, text, at + o, pitch, size, c, al, rng)

# On the inner side of a door leaf, over last year's price that somebody wiped off with a sleeve.
static func chalk(leaf: Image, price: int, rnd_seed: int) -> Image:
	var img := leaf.duplicate() as Image
	var rng := RandomNumberGenerator.new()
	rng.seed = rnd_seed
	var w := img.get_width()
	for i in 500:
		var p := Vector2i(rng.randi_range(8, w - 9), int(rng.randfn(52.0, 9.0)))
		if p.y > 20 and p.y < 90:
			img.set_pixelv(p, img.get_pixelv(p).lerp(Palette.WHITEWASH_DARK, 0.4))
	var t := str(price)
	var pitch := minf(21.0, (w - 12.0) / t.length())
	_thick(img, t, Vector2((w - pitch * t.length()) * 0.5 + 1.0, 36), pitch, Vector2(pitch * 0.68, 27), Palette.TEXT_PAPER, 0.9, rng)
	_thick(img, "РYБ", Vector2(w * 0.5 - 21, 73), 14.0, Vector2(9, 12), Palette.TEXT_PAPER, 0.75, rng)
	img.generate_mipmaps()
	return img

# The seller's cardboard behind the wiper.
static func card(blank: Image, price: int, rnd_seed: int) -> Image:
	var img := blank.duplicate() as Image
	var rng := RandomNumberGenerator.new()
	rng.seed = rnd_seed
	var t := str(price)
	var pitch := minf(17.0, (img.get_width() - 8.0) / t.length())
	_thick(img, t, Vector2((img.get_width() - pitch * t.length()) * 0.5 + 1.0, 9), pitch, Vector2(pitch * 0.66, 22), Palette.GUARD_ARMBAND.lerp(Palette.NEAR_BLACK, 0.55), 0.95, rng)
	img.generate_mipmaps()
	return img

# ---- the yard ----

func _in_pool(x: float, z: float, wob: float) -> float:  # > 0 = under water
	var best := -1.0
	for q: Array in POOLS:
		best = maxf(best, 1.0 - Vector2((x - q[0]) / q[2], (z - q[1]) / q[3]).length() + (wob - 0.5) * 1.1)
	return best

func _ground() -> Title.Sheet:
	var ppm := 56.0
	var s := _s(YARD.size.x, YARD.size.y, ppm, 6870)
	s.base([Palette.MUD, Palette.CINDER.lerp(Palette.MUD, 0.5), Palette.CINDER, Palette.DIRT.lerp(Palette.CINDER, 0.5)], 1.3)
	var fine := s.noise(0.06, 3)
	var pool := s.noise(0.5, 4)
	var bend := s.noise(2.0, 5)
	for y in s.h:
		for x in s.w:
			var wx := x / ppm + YARD.position.x
			var wz := y / ppm + YARD.position.y
			var i := y * s.w + x
			if fine[i] > 0.66:  # cinders and brick crumbs trodden in
				s.mix(x, y, Palette.CONCRETE_DARK if fine[i] > 0.71 else Palette.SOOT, 0.7)
			# Two ruts out of every gate: they swing towards the lane on the left, tread marks at the bottom
			for g: float in GATES:
				var mid := g - 0.05 * wz * wz + (bend[i] - 0.5) * 0.5
				for side: float in [-0.68, 0.68]:
					var d := absf(wx - mid - side)
					if d < 0.17 and wz > 0.7 and pool[i] > 0.27:
						s.mix(x, y, Palette.MUD.lerp(Palette.NEAR_BLACK, 0.45), 0.8)
						if fposmod(wz * 9.0 + absf(wx - mid - side) * 7.0, 1.0) < 0.32:
							s.mix(x, y, Palette.DIRT, 0.4)
					elif d < 0.25 and wz > 0.7 and fine[i] > 0.42:
						s.mix(x, y, Palette.DIRT, 0.55)  # squeezed-out lip
			var k := _in_pool(wx, wz, pool[i])
			if k > 0.0:
				s.mix(x, y, Palette.NEAR_BLACK, 0.7)
			elif k > -0.16:
				s.mix(x, y, Palette.MUD.lerp(Palette.NEAR_BLACK, 0.35), 0.75)
	# A poured apron along the doors, broken at its edge
	var rag := s.noise(0.3, 7)
	var slab := s.noise(0.7, 8)
	for y in int(2.0 * ppm):
		for x in s.w:
			var edge := (1.75 + (rag[x] - 0.5) * 0.9) * ppm
			if y < edge:
				var c := Palette.CONCRETE_DARK.lerp(Palette.SILICATE_DARK, 0.6 if slab[y * s.w + x] > 0.55 else 0.15)
				if fine[y * s.w + x] > 0.62:
					c = Palette.CINDER
				if fposmod(x / ppm + 0.6, 1.8) < 0.03 or y > edge - 2.0:
					c = Palette.SOOT
				s.mix(x, y, c, 1.0)
	for q: Array in [[1.1, 1.3, 0.5, 1.2], [5.6, 1.55, 0.7, -0.5], [8.6, 1.4, 1.0, 1.0], [13.0, 1.2, 0.4, 1.7], [10.4, 1.6, 0.5, -1.2]]:
		s.crack(q[0], q[1], q[2], q[3], Palette.NEAR_BLACK, 0.85)
	# Oil under the places where the cars stand, dripped in the same spot for years
	for q: Array in [[0.0, 1.5, 0.55], [3.8, 1.4, 0.6], [-0.5, 2.6, 0.4], [3.4, 2.7, 0.42], [-7.1, 0.4, 0.5], [7.3, 0.4, 0.4], [0.2, 0.1, 0.5], [3.7, 0.1, 0.5]]:
		for n in 26:
			var o := Vector2(q[0] - YARD.position.x + s.rng.randfn(0.0, q[2] * 0.4), q[1] - YARD.position.y + s.rng.randfn(0.0, q[2] * 0.4))
			s.disc(o.x, o.y, s.rng.randf_range(0.03, q[2] * 0.32), Palette.NEAR_BLACK, 0.55, 0.35)
	# Fag ends, bottle caps, a flattened tin
	for i in 70:
		var o := Vector2(s.rng.randf() * YARD.size.x, 1.2 + s.rng.randf() * 7.0)
		s.line(o, o + Vector2.from_angle(s.rng.randf() * TAU) * 0.05, 0.0, [Palette.TEXT_PAPER, Palette.ALUMINIUM, Palette.RUST_BRIGHT][i % 3], 0.7)
	s.grain(0.1)
	return s

func _puddle() -> Title.Sheet:  # the water itself, same place as the ground; alpha = where it stands
	var ppm := 56.0
	var s := _s(YARD.size.x, YARD.size.y, ppm, 6870)
	var pool := s.noise(0.5, 4)
	var film := s.noise(0.12, 9, Vector2(2.5, 1.0))
	for y in s.h:
		for x in s.w:
			var k := _in_pool(x / ppm + YARD.position.x, y / ppm + YARD.position.y, pool[y * s.w + x])
			var c := Palette.NIGHT_SKY
			if film[y * s.w + x] > 0.63:
				c = Palette.FOG_RAID
			c.a = 1.0 if k > 0.0 else 0.0
			s.p[y * s.w + x] = c
	return s

func _row() -> Title.Sheet:  # the front wall of the whole row, x -8 .. 8, y 2.75 .. 0; the gates are cut out of it
	var ppm := 56.0
	var s := _s(WALL.x, WALL.y, ppm, 6871)
	var tone := s.noise(1.6, 2)
	var damp := s.noise(0.5, 3)
	var fine := s.noise(0.05, 4)
	for y in s.h:
		var row := y / 5  # a brick course is 4 pixels and a joint
		for x in s.w:
			var bx := x + (9 if row % 2 else 0)
			var i := y * s.w + x
			var wx := x / ppm - 8.0
			var h := Ps1Draw.hash01(row, bx / 18, 687)
			# Every owner built his own bay: red brick, grey silicate, red again
			var mine := int(floorf((wx + 9.0 + (0.12 if row % 2 else 0.0)) / 3.6))
			var set3: Array = [Palette.SILICATE_DARK, Palette.SILICATE, Palette.CONCRETE_DARK] if mine % 2 == 0 else [Palette.BRICK_DARK, Palette.BRICK_RED, Palette.BRICK_SOOT]
			var c: Color = set3[0 if h < 0.45 else 1 if h < 0.8 else 2]
			if y % 5 == 0 or bx % 18 == 0:
				c = Palette.MORTAR_DARK
			elif fine[i] > 0.72:
				c = c.lerp(Palette.SOOT, 0.6)
			c = c.lerp(Palette.SOOT, 0.3 if tone[i] > 0.52 else 0.08)
			s.p[i] = c
			var up := 1.0 - float(y) / s.h
			if damp[i] + 0.5 - up * 1.7 > 0.62:  # wet foot
				s.mix(x, y, Palette.MUD, 0.65)
			if up < 0.3 and damp[i] - up > 0.42:
				s.mix(x, y, Palette.MOSS, 0.4)
	# Lintel beams over the gates, with the numbers the owners painted on
	for n in GATES.size():
		var x0: float = GATES[n] + 8.0 - 1.5
		for y in range(int((WALL.y - 2.47) * ppm), int((WALL.y - 2.2) * ppm)):
			for x in range(int(x0 * ppm), mini(s.w, int((x0 + 3.0) * ppm))):
				if x >= 0:
					s.mix(x, y, Palette.CONCRETE_DARK if fine[y * s.w + x] > 0.45 else Palette.CONCRETE, 1.0)
		s.line(Vector2(x0, WALL.y - 2.2), Vector2(x0 + 3.0, WALL.y - 2.2), 0.012, Palette.NEAR_BLACK, 0.8)
		Pen.letters(s, str(23 + n), x0 + [0.2, 2.2, 0.28, 2.3, 0.3][n], WALL.y - 2.44, 0.14, 0.2, 0.07, 0.017, [Palette.TEXT_PAPER, Palette.WARNING_RED, Palette.TEXT_PAPER, Palette.TEXT_PAPER, Palette.WARNING_RED][n], 0.85, 0.008, 0.3, 0.05)
		for k in 7:  # the beam's rust and the tar from the roof
			s.run(x0 + s.rng.randf() * 3.0, WALL.y - 2.22, s.rng.randf_range(0.1, 0.5), 0.03, Palette.RUST, 0.55)
	for k in 46:
		s.run(s.rng.randf() * WALL.x, 0.0, s.rng.randf_range(0.1, 0.75), 0.05, Palette.TAR, 0.6)
	# Where the hinges are let into the piers, rust has run down for decades
	for g: float in GATES:
		for side: float in [-1.36, 1.36]:
			for y: float in [0.85, 2.2]:
				var o := Vector2(g + 8.0 + side, y)
				if o.x > 0.0 and o.x < WALL.x:
					s.rect(o.x - 0.05, o.y - 0.03, 0.1, 0.07, Palette.STEEL_DARK)
					s.run(o.x, o.y + 0.03, 0.5, 0.09, Palette.RUST, 0.8)
					s.run(o.x + 0.02, o.y + 0.03, 0.35, 0.03, Palette.RUST_BRIGHT, 0.6)
	Pen.letters(s, "НЕ", 9.52, 1.05, 0.13, 0.19, 0.06, 0.015, Palette.TEXT_PAPER, 0.8, 0.012, 0.3, 0.12)
	Pen.letters(s, "СТАВИТЬ", 9.43, 1.33, 0.075, 0.15, 0.035, 0.012, Palette.TEXT_PAPER, 0.8, 0.01, 0.3, 0.12)
	s.grain(0.07)
	return s

func _eaves() -> Title.Sheet:  # the roof's edge: tarred felt hanging over a concrete slab
	var s := _s(16.0, 0.3, 56.0, 6872)
	s.base([Palette.FELT_BLACK, Palette.TAR, Palette.FELT_GREY], 0.4)
	var rag := s.noise(0.25, 3)
	for x in s.w:
		for y in range(int((0.14 + (rag[x] - 0.5) * 0.12) * s.ppm), s.h):
			s.mix(x, y, Palette.CONCRETE_DARK, 1.0)
	s.dirt(Palette.MOSS, 0.7, 0.2, 5, 0.5, func(_x: float, y: float) -> float: return 0.75 - y)
	s.grain(0.08)
	return s

const PAINTS := [Palette.PAINT_GREEN_FADED, Palette.GUARD_OLD_CAP_TOP, Palette.OXIDE_RED, Palette.LAMPERIA_GREEN, Palette.SILICATE_DARK]

func _door(n: int) -> Title.Sheet:  # both leaves shut, from outside, 2.6 x 2.2; the gap is in the middle
	var s := _s(DOOR.x * 2.0, DOOR.y, 72.0, 6880 + n)
	var c: Color = PAINTS[n]
	s.base([c.lerp(Palette.SOOT, 0.35), c, c, c.lerp(Palette.WHITEWASH_DARK, 0.15)], 0.7)
	_leaf_iron(s, 0.0)
	_leaf_iron(s, DOOR.x)
	s.line(Vector2(DOOR.x, 0.0), Vector2(DOOR.x, DOOR.y), 0.012, Palette.NEAR_BLACK, 0.95)
	# Paint has let go at the bottom, where the snow lay, and round the bolt
	s.peel([Palette.RUST, Palette.RUST_BRIGHT], 0.98, 0.3, 11, 0.0, 9.0, func(x: float, y: float) -> float: return maxf(0.2 + maxf(0.0, y - 0.55) * 0.75, 0.62 - Vector2((x - 0.5) * 2.2, (y - 0.5) * 2.6).length()))
	for x: float in [0.03, DOOR.x * 2.0 - 0.03]:
		for y: float in [0.3, 1.65]:
			s.run(x, y, 0.55, 0.1, Palette.RUST, 0.8)
			s.run(x + 0.02, y, 0.4, 0.04, Palette.RUST_BRIGHT, 0.6)
	# Bolt and padlock
	s.rect(DOOR.x - 0.2, 1.08, 0.4, 0.05, Palette.STEEL_DARK)
	s.rect(DOOR.x - 0.05, 1.1, 0.1, 0.11, Palette.GUARD_BRASS)
	s.lip(DOOR.x - 0.05, 1.1, 0.1, 0.11, Palette.BRASS, Palette.SOOT)
	s.run(DOOR.x, 1.22, 0.4, 0.05, Palette.RUST, 0.7)
	Pen.letters(s, str(23 + n), 0.42, 0.42, 0.2, 0.32, 0.09, 0.022, Palette.TEXT_PAPER, 0.85, 0.012, 0.3, 0.06)
	s.wash(Palette.MUD, 0.7, func(_x: float, y: float) -> float: return (y - 0.86) * 6.0)
	s.grain(0.07)
	return s

func _leaf_iron(s: Title.Sheet, x0: float) -> void:  # sheet on a frame of angle iron: the ribs press through
	s.lip(x0 + 0.03, 0.03, DOOR.x - 0.06, DOOR.y - 0.06, Palette.WHITEWASH_DARK, Palette.NEAR_BLACK, 0.45)
	for y: float in [0.72, 1.44]:
		s.line(Vector2(x0 + 0.05, y), Vector2(x0 + DOOR.x - 0.05, y + 0.006), 0.008, Palette.SOOT, 0.55)
		s.line(Vector2(x0 + 0.05, y - 0.02), Vector2(x0 + DOOR.x - 0.05, y - 0.014), 0.0, Palette.WHITEWASH_DARK, 0.4)

func _door_in() -> Title.Sheet:  # one leaf from inside, hinges on the left: primer, angle iron, a diagonal; 94 x 158 pixels
	var s := _s(DOOR.x, DOOR.y, 72.0, 6886)
	s.base([Palette.OXIDE_RED.lerp(Palette.SOOT, 0.45), Palette.OXIDE_RED.lerp(Palette.SOOT, 0.2), Palette.OXIDE_RED], 0.6)
	s.dirt(Palette.RUST, 0.8, 0.2, 3, 0.55, func(_x: float, y: float) -> float: return 0.35 + y * 0.55)
	s.line(Vector2(0.08, 2.1), Vector2(1.22, 1.42), 0.026, Palette.STEEL_DARK, 0.95)
	s.line(Vector2(0.08, 2.08), Vector2(1.22, 1.4), 0.0, Palette.PHONE_GREY, 0.5)
	for q: Array in [[0.0, 0.0, 1.3, 0.05], [0.0, 2.15, 1.3, 0.05], [0.0, 1.36, 1.3, 0.05], [0.0, 0.0, 0.05, 2.2], [1.25, 0.0, 0.05, 2.2]]:
		s.rect(q[0], q[1], q[2], q[3], Palette.STEEL_DARK)
		s.lip(q[0], q[1], q[2], q[3], Palette.PHONE_GREY, Palette.NEAR_BLACK, 0.6)
	for y: float in [0.3, 1.65]:
		s.run(0.05, y, 0.5, 0.09, Palette.RUST, 0.85)
		s.run(0.07, y, 0.35, 0.03, Palette.RUST_BRIGHT, 0.7)
	s.scratches(0.3, 0.3, 0.9, 1.7, 25, Palette.WHITEWASH_DARK, 0.35, 0.12)
	s.grain(0.07)
	return s

func _inside() -> Title.Sheet:  # the garage's back wall with a shelf, tyres, a calendar's pale square; also its side walls
	var s := _s(2.6, 2.3, 48.0, 6887)
	s.base([Palette.SOOT, Palette.SOOT.lerp(Palette.BRICK_SOOT, 0.4), Palette.SOOT.lerp(Palette.CONCRETE_DARK, 0.3)], 0.6)
	s.rect(1.5, 0.45, 0.32, 0.42, Palette.WALLPAPER_DARK)
	s.rect(0.1, 0.8, 1.2, 0.05, Palette.WOOD)
	for i in 6:
		s.rect(0.16 + i * 0.19, 0.8 - 0.1 - (i % 3) * 0.06, 0.12, 0.1 + (i % 3) * 0.06, [Palette.TILE_GREEN_GREY, Palette.RUST_BRIGHT, Palette.WOOD_DARK][i % 3])
	for y: float in [1.5, 1.9]:
		s.disc(2.15, y, 0.24, Palette.NEAR_BLACK)
		s.disc(2.15, y, 0.12, Palette.SOOT)
	s.grain(0.1)
	return s

func _sky() -> Title.Sheet:  # what stands behind the garages: blocks of flats, a chimney, wires, bare trees; 38 x 13 m
	var ppm := 15.0
	var s := _s(38.0, 13.0, ppm, 6888)
	var cloud := s.noise(5.0, 2, Vector2(2.2, 0.7))
	for y in s.h:
		for x in s.w:
			var glow := clampf(float(y) / s.h * 0.9 + (cloud[y * s.w + x] - 0.5) * 0.7, 0.0, 1.0)
			s.p[y * s.w + x] = Palette.NEAR_BLACK.lerp(Palette.NIGHT_SKY, 0.8).lerp(Palette.FOG_RAID, floorf(glow * 5.0) / 5.0 * 0.75)
	for b: Array in [[1.5, 5.6, 10.0], [15.5, 7.4, 5.2], [22.0, 4.3, 12.5]]:
		s.rect(b[0], b[1], b[2], 13.0 - b[1], Palette.FOG_CELLAR.lerp(Palette.NIGHT_SKY, 0.45))
		s.rect(b[0], b[1], b[2], 0.14, Palette.NEAR_BLACK)
		var floors := int((13.0 - b[1]) / 0.75)
		for f in floors:
			for i in int(b[2] / 0.62):
				var lit := s.rng.randf()
				var c := Palette.NEAR_BLACK
				if lit > 0.9:
					c = [Palette.STRAW, Palette.WALLPAPER, Palette.RUST_BRIGHT, Palette.GUARD_OLD_CAP_TOP][s.rng.randi() % 4]
				s.rect(b[0] + 0.2 + i * 0.62, b[1] + 0.35 + f * 0.75, 0.27, 0.34, c, 1.0 if lit > 0.9 else 0.55)
	s.rect(13.3, 2.2, 0.55, 11.0, Palette.FOG_CELLAR)  # the boiler house chimney
	s.rect(13.3, 3.0, 0.55, 0.3, Palette.OXIDE_RED, 0.5)
	for i in 40:
		s.disc(13.6 + i * 0.13 + s.rng.randf() * 0.3, 2.0 - i * 0.035 + s.rng.randfn(0.0, 0.12), 0.12 + i * 0.012, Palette.FOG_RAID, 0.3, 0.4)
	for q: Array in [[12.2, 3.6], [20.9, 4.4], [35.2, 4.6], [0.7, 4.0]]:  # poplars without leaves
		s.line(Vector2(q[0], 13.0), Vector2(q[0] + 0.1, 13.0 - q[1] - 4.0), 0.06, Palette.NEAR_BLACK, 1.0)
		for i in 44:
			var o := Vector2(q[0] + 0.05, 13.0 - s.rng.randf_range(2.5, q[1] + 3.8))
			s.line(o, o + Vector2((1.0 if i % 2 else -1.0) * s.rng.randf_range(0.25, 0.9), -s.rng.randf_range(0.5, 1.5)), 0.0, Palette.NEAR_BLACK, 0.9)
	return s

func _chain() -> Title.Sheet:  # links across one gate, alpha; 2.6 x 0.12
	var s := _s(2.6, 0.12, 72.0, 6889)
	s.clear_alpha()
	for i in 29:
		var x := 3 + i * 6
		for y in range(1, 8):
			for k in range(0, 6):
				var ring := (y == 1 or y == 7 or k == 0 or k == 5) if i % 2 == 0 else (y == 3 or y == 4)
				if ring and x + k < s.w:
					s.p[y * s.w + x + k] = [Palette.PHONE_GREY, Palette.ALUMINIUM, Palette.RUST][(i + k) % 3]
	return s

# ---- the vehicles: side, front, top and back on one picture, laid out by garage_yard_rides.gd ----

# Draws in metres of the vehicle: d.at(x, y) on its side, d.nose(z, y), d.top(x, z), d.tail(z, y).
class Body:
	var s: Title.Sheet
	var k: Dictionary

	func at(x: float, y: float) -> Vector2:
		return Rides.place(k, Vector3(x, y, 0), 0)
	func nose(z: float, y: float) -> Vector2:
		return Rides.place(k, Vector3(0, y, z), 1)
	func top(x: float, z: float) -> Vector2:
		return Rides.place(k, Vector3(x, 0, z), 2)
	func tail(z: float, y: float) -> Vector2:
		return Rides.place(k, Vector3(0, y, z), 3)

	# A filled box between two corners given on the picture.
	func fill(a: Vector2, b: Vector2, c: Color, al := 1.0) -> void:
		s.rect(minf(a.x, b.x), minf(a.y, b.y), absf(a.x - b.x), absf(a.y - b.y), c, al)

	# Glass: near black, a paler smear of dirt, the rubber round it.
	func glass(a: Vector2, b: Vector2) -> void:
		var o := Vector2(minf(a.x, b.x), minf(a.y, b.y))
		var z := (a - b).abs()
		s.rect(o.x - 0.025, o.y - 0.025, z.x + 0.05, z.y + 0.05, Palette.NEAR_BLACK)
		s.rect(o.x, o.y, z.x, z.y, Palette.CAB_GLASS)
		for y in range(int(o.y * s.ppm), int((o.y + z.y) * s.ppm)):
			for x in range(int(o.x * s.ppm), int((o.x + z.x) * s.ppm)):
				var q := fposmod(x + y * 0.8, 37.0)
				if q < 7.0 or (q > 10.0 and q < 12.0):
					s.mix(x, y, Palette.GLASS_DIRTY, 0.75)
				if y > (o.y + z.y) * s.ppm - 4.0 - s.rng.randf() * 3.0:
					s.mix(x, y, Palette.DIRT, 0.6)

	func seam(a: Vector2, b: Vector2) -> void:
		s.line(a, b, 0.0, Palette.NEAR_BLACK, 0.85)
		s.line(a + Vector2(1.0, 1.0) / s.ppm, b + Vector2(1.0, 1.0) / s.ppm, 0.0, Palette.WHITEWASH_DARK, 0.18)

	func wheel(x: float, r: float, hub: float) -> void:
		var o := at(x, r)
		s.disc(o.x, o.y - 0.02, r + 0.09, Palette.NEAR_BLACK)
		s.disc(o.x, o.y, r + 0.012, Palette.FELT_BLACK)
		s.disc(o.x, o.y, r - 0.035, Palette.FELT_GREY, 0.5, 0.2)
		s.disc(o.x, o.y, hub + 0.05, Palette.STEEL_DARK)
		s.disc(o.x, o.y, hub, Palette.PHONE_GREY, 1.0, 0.1)
		s.disc(o.x, o.y, hub * 0.45, Palette.STEEL_DARK)
		for i in 5:
			var b := o + Vector2.from_angle(i * TAU / 5.0 + 0.3) * hub * 0.7
			s.disc(b.x, b.y, 0.014, Palette.NEAR_BLACK)
		for i in 60:  # mud thrown on it and rust from the nuts
			var a := s.rng.randf() * TAU
			var q := o + Vector2.from_angle(a) * s.rng.randf() * r
			s.disc(q.x, q.y, 0.014, Palette.DIRT if i % 3 else Palette.RUST, 0.6)

	# Rust that eats in from an edge: a ragged heart, brighter islands, blistered paint round it.
	func rot(o: Vector2, rx: float, ry: float) -> void:
		for i in int(rx * ry * 2600.0) + 14:
			var q := o + Vector2(s.rng.randfn(0.0, 0.42) * rx, s.rng.randfn(0.0, 0.42) * ry)
			s.disc(q.x, q.y, s.rng.randf_range(0.012, 0.035), Palette.RUST if i % 4 else Palette.RUST_BRIGHT, 0.85, 0.3)
		s.run(o.x, o.y, ry * 1.6, 0.035, Palette.RUST, 0.6)

func _body(kind: String, ppm: float, rnd_seed: int) -> Body:
	var d := Body.new()
	d.k = Rides.KINDS[kind]
	var z := Rides.sheet_size(d.k)
	d.s = _s(z.x, z.y, ppm, rnd_seed)
	return d

func _car() -> Title.Sheet:
	var d := _body("car", 72.0, 6890)
	var s := d.s
	var red := Palette.BRICK.lerp(Palette.EYE_VEIN, 0.25)
	s.base([red.lerp(Palette.SOOT, 0.35), red, red, red.lerp(Palette.BRICK_LIGHT, 0.55)], 0.9)
	# Sun has eaten the paint on everything that faces up
	var h: float = d.k["h"]
	s.dirt(Palette.WALLPAPER_DARK, 0.45, 0.3, 21, 0.5, func(_x: float, y: float) -> float: return 0.62 if y * s.h / s.ppm > h else 0.2)
	# Side: windows, doors, the black strip, the sill
	d.glass(d.at(0.62, 1.42), d.at(-0.16, 1.0))
	d.glass(d.at(-0.27, 1.42), d.at(-0.92, 1.0))
	d.seam(d.at(0.42, 1.42), d.at(0.42, 1.0))
	for x: float in [0.72, -0.21, -0.98]:
		d.seam(d.at(x, 0.98), d.at(x, 0.4))
	d.seam(d.at(0.72, 0.4), d.at(-0.98, 0.4))
	d.seam(d.at(2.05, 0.84), d.at(-2.05, 0.86))
	d.fill(d.at(2.0, 0.66), d.at(-2.0, 0.615), Palette.FELT_BLACK)
	d.fill(d.at(2.0, 0.66), d.at(-2.0, 0.65), Palette.PHONE_GREY, 0.6)
	for x: float in [-0.1, -0.86]:
		d.fill(d.at(x, 0.83), d.at(x + 0.15, 0.785), Palette.NEAR_BLACK)
		d.fill(d.at(x, 0.83), d.at(x + 0.15, 0.815), Palette.ALUMINIUM)
	d.fill(d.at(1.72, 0.76), d.at(1.82, 0.72), Palette.CORD_ORANGE, 0.8)
	d.fill(d.at(2.1, 0.38), d.at(-2.1, 0.0), Palette.SOOT, 0.7)
	for x: float in [-1.3, 1.3]:
		d.wheel(x, 0.31, 0.14)
	for q: Array in [[0.85, 0.42, 0.2, 0.09], [-0.85, 0.42, 0.24, 0.12], [1.72, 0.45, 0.12, 0.14], [-1.75, 0.5, 0.16, 0.18], [0.1, 0.4, 0.4, 0.05], [0.8, 0.8, 0.05, 0.1]]:
		d.rot(d.at(q[0], q[1]), q[2], q[3])
	# One rear door came from another car
	for y in range(int(d.at(0, 0.97).y * s.ppm), int(d.at(0, 0.67).y * s.ppm)):
		for x in range(int(d.at(-0.97, 0).x * s.ppm), int(d.at(-0.22, 0).x * s.ppm)):
			s.mix(x, y, Palette.SILICATE_DARK, 0.42)
	# Nose: black grille between two square lamps, plate, bumper
	d.fill(d.nose(-0.8, 0.8), d.nose(0.8, 0.58), Palette.FELT_BLACK)
	for i in 7:
		d.fill(d.nose(-0.4, 0.785 - i * 0.03), d.nose(0.4, 0.775 - i * 0.03), Palette.PHONE_GREY, 0.75)
	for z: float in [-0.6, 0.6]:
		d.fill(d.nose(z - 0.17, 0.79), d.nose(z + 0.17, 0.61), Palette.GLASS_BLOCK)
		d.fill(d.nose(z - 0.13, 0.76), d.nose(z + 0.02, 0.66), Palette.WHITEWASH_LIGHT)
		d.seam(d.nose(z + 0.06, 0.79), d.nose(z + 0.06, 0.61))
		d.fill(d.nose(z - 0.12, 0.56), d.nose(z + 0.12, 0.52), Palette.CORD_ORANGE, 0.7)
	d.glass(d.nose(-0.62, 1.42), d.nose(0.62, 1.0))
	for z: float in [-0.3, 0.28]:
		s.line(d.nose(z, 1.0), d.nose(z + 0.32, 1.1), 0.008, Palette.NEAR_BLACK, 1.0)
	d.glass(d.tail(-0.6, 1.42), d.tail(0.6, 1.04))
	d.fill(d.tail(-0.75, 0.8), d.tail(-0.45, 0.65), Palette.GUARD_VEINS)
	d.fill(d.tail(0.75, 0.8), d.tail(0.45, 0.65), Palette.GUARD_VEINS)
	for f: Callable in [d.nose, d.tail]:
		d.fill(f.call(-0.85, 0.51), f.call(0.85, 0.33), Palette.PHONE_GREY)
		d.fill(f.call(-0.85, 0.44), f.call(0.85, 0.39), Palette.FELT_BLACK)
		d.fill(f.call(-0.26, 0.5), f.call(0.26, 0.38), Palette.WHITEWASH_LIGHT)
		Pen.letters(s, "17-43", f.call(0.0, 0.0).x - 0.2, f.call(0.0, 0.475).y, 0.05, 0.07, 0.035, 0.0, Palette.NEAR_BLACK, 1.0)
		d.fill(f.call(-0.9, 0.33), f.call(0.9, 0.0), Palette.SOOT, 0.75)
	d.rot(d.nose(-0.72, 0.52), 0.12, 0.08)
	d.rot(d.nose(0.3, 0.9), 0.22, 0.04)
	# Lids and roof from above
	d.seam(d.top(0.95, -0.72), d.top(2.0, -0.66))
	d.seam(d.top(0.95, 0.72), d.top(2.0, 0.66))
	d.seam(d.top(0.95, -0.72), d.top(0.95, 0.72))
	for q: Array in [[0.5, -0.3, 0.2, 0.1], [-0.9, 0.35, 0.25, 0.16], [1.9, -0.3, 0.1, 0.3], [1.2, 0.5, 0.2, 0.12], [-1.8, -0.4, 0.2, 0.2]]:
		d.rot(d.top(q[0], q[1]), q[2], q[3])
	_road_dirt(d, 0.5)
	s.grain(0.06)
	return s

# Mud thrown up by the wheels: thick at the sill, gone at the door handles. On the side, the nose and the tail alike.
func _road_dirt(d: Body, up_to: float) -> void:
	var s := d.s
	var n := s.noise(0.16, 41)
	var h: float = d.k["h"]
	var l: float = d.k["l"]
	for y in s.h:
		for x in s.w:
			var ym := y / s.ppm
			var y0 := h - ym if ym < h else h * 2.0 - ym
			if (ym >= h and x / s.ppm < l) or y0 < 0.0:
				continue
			var v := n[y * s.w + x] + (up_to - y0) * 0.9
			if v > 0.62:
				s.mix(x, y, Palette.DIRT if v < 0.8 else Palette.MUD, 0.6)

func _van() -> Title.Sheet:
	var d := _body("van", 72.0, 6891)
	var s := d.s
	var green := Palette.GUARD_GREEN.lerp(Palette.GAS_BOTTLE_GREEN, 0.5)
	s.base([green.lerp(Palette.SOOT, 0.35), green, green, green.lerp(Palette.PAINT_GREEN_FADED, 0.6)], 1.0)
	# Pressed ribs along the loaf, gutter under the roof
	for y: float in [1.3, 1.22, 0.86]:
		d.seam(d.at(2.1, y), d.at(-2.1, y))
	d.fill(d.at(2.05, 1.94), d.at(-2.1, 1.91), Palette.SOOT)
	d.fill(d.at(2.05, 1.95), d.at(-2.1, 1.94), Palette.PAINT_GREEN_FADED)
	# Cab door with its window, a side window, a second one closed with a tin sheet, louvres
	for x: float in [1.76, 0.98]:
		d.seam(d.at(x, 1.9), d.at(x, 0.74))
	d.seam(d.at(1.76, 0.74), d.at(0.98, 0.74))
	d.glass(d.at(1.68, 1.82), d.at(1.06, 1.4))
	d.glass(d.at(0.72, 1.8), d.at(0.06, 1.4))
	d.fill(d.at(-0.2, 1.84), d.at(-0.9, 1.36), Palette.SILICATE_DARK)
	s.lip(d.at(-0.9, 1.84).x, d.at(0, 1.84).y, 0.7, 0.48, Palette.CONCRETE_LIGHT, Palette.NEAR_BLACK)
	for q: Vector2 in [Vector2(-0.24, 1.8), Vector2(-0.86, 1.8), Vector2(-0.24, 1.41), Vector2(-0.86, 1.41)]:
		var o := d.at(q.x, q.y)
		s.bolt(o.x, o.y, 0.014, 0.2)
	for i in 6:
		d.fill(d.at(-1.3 - i * 0.09, 1.75), d.at(-1.34 - i * 0.09, 1.42), Palette.NEAR_BLACK)
	d.fill(d.at(1.04, 1.18), d.at(1.2, 1.12), Palette.ALUMINIUM)
	d.fill(d.at(2.2, 0.62), d.at(-2.2, 0.0), Palette.NEAR_BLACK, 0.8)
	for x: float in [-1.15, 1.15]:
		d.wheel(x, 0.38, 0.17)
	for q: Array in [[0.4, 0.66, 0.5, 0.1], [-0.35, 0.64, 0.3, 0.12], [1.78, 0.7, 0.14, 0.18], [-1.85, 0.7, 0.2, 0.2], [0.72, 1.36, 0.08, 0.1], [-1.5, 1.92, 0.3, 0.05]]:
		d.rot(d.at(q[0], q[1]), q[2], q[3])
	# Face: a split windscreen, two round lamps, a slatted mouth
	d.glass(d.nose(-0.76, 1.84), d.nose(-0.05, 1.36))
	d.glass(d.nose(0.05, 1.84), d.nose(0.76, 1.36))
	for z: float in [-0.5, 0.2]:
		s.line(d.nose(z, 1.36), d.nose(z + 0.3, 1.52), 0.009, Palette.NEAR_BLACK, 1.0)
	for i in 5:
		d.fill(d.nose(-0.34, 1.12 - i * 0.06), d.nose(0.34, 1.085 - i * 0.06), Palette.NEAR_BLACK)
	for z: float in [-0.62, 0.62]:
		var o := d.nose(z, 1.0)
		s.disc(o.x, o.y, 0.17, Palette.SOOT)
		s.disc(o.x, o.y, 0.14, Palette.PHONE_GREY)
		s.disc(o.x, o.y, 0.115, Palette.GLASS_BLOCK)
		s.disc(o.x + 0.03, o.y - 0.03, 0.05, Palette.WHITEWASH_LIGHT)
		o = d.nose(z * 1.1, 1.24)
		s.disc(o.x, o.y, 0.045, Palette.CORD_ORANGE, 0.8)
	d.seam(d.nose(-0.9, 1.3), d.nose(0.9, 1.3))
	# Back: two doors, two small windows
	d.seam(d.tail(0.0, 1.95), d.tail(0.0, 0.65))
	d.glass(d.tail(-0.6, 1.8), d.tail(-0.12, 1.45))
	d.glass(d.tail(0.12, 1.8), d.tail(0.6, 1.45))
	for f: Callable in [d.nose, d.tail]:
		d.fill(f.call(-0.92, 0.65), f.call(0.92, 0.47), Palette.WHITEWASH_DARK)
		s.lip(minf(f.call(-0.92, 0.0).x, f.call(0.92, 0.0).x), f.call(0.0, 0.65).y, 1.84, 0.18, Palette.WHITEWASH_LIGHT, Palette.NEAR_BLACK)
		d.fill(f.call(-0.24, 0.63), f.call(0.24, 0.5), Palette.FELT_BLACK)
		Pen.letters(s, "80-06", f.call(0.0, 0.0).x - 0.2, f.call(0.0, 0.6).y, 0.05, 0.075, 0.035, 0.0, Palette.TEXT_PAPER, 1.0)
		d.rot(f.call(0.7, 0.62), 0.16, 0.07)
	d.rot(d.nose(-0.3, 1.32), 0.3, 0.05)
	for q: Array in [[0.8, -0.4, 0.4, 0.2], [-1.0, 0.3, 0.5, 0.3], [1.8, 0.5, 0.2, 0.2]]:
		d.rot(d.top(q[0], q[1]), q[2], q[3])
	_road_dirt(d, 0.72)
	s.grain(0.06)
	return s

func _bike() -> Title.Sheet:  # only its side; thin tubes, so the paint is laid by place: green left between the rust, chrome, leather
	var d := _body("bike", 150.0, 6892)
	var s := d.s
	s.base([Palette.RUST, Palette.RUST.lerp(Palette.RUST_BRIGHT, 0.5), Palette.OXIDE_RED], 0.12)
	s.dirt(Palette.PAINT_GREEN_FADED, 0.95, 0.09, 3, 0.45, func(x: float, _y: float) -> float: return 0.93 - absf(x - 0.52) * 0.8)
	d.fill(d.at(0.36, 1.1), d.at(0.6, 0.83), Palette.PHONE_GREY)
	d.fill(d.at(-0.3, 0.95), d.at(0.05, 0.82), Palette.WOOD_DARK)
	s.scratches(d.at(-0.3, 0.0).x, d.at(0, 0.95).y, 0.35, 0.13, 20, Palette.VARNISH_LIGHT, 0.7, 0.04)
	d.fill(d.at(-1.0, 0.66), d.at(-0.48, 0.58), Palette.STEEL_DARK)
	s.scratches(d.at(-1.0, 0.0).x, d.at(0, 0.66).y, 0.5, 0.07, 26, Palette.ALUMINIUM, 0.6, 0.04)
	for x: float in [-0.58, 0.58]:
		var o := d.at(x, 0.36)
		for y in range(int((o.y - 0.4) * s.ppm), int((o.y + 0.4) * s.ppm)):
			for i in range(int((o.x - 0.4) * s.ppm), int((o.x + 0.4) * s.ppm)):
				var r := Vector2(i / s.ppm - o.x, y / s.ppm - o.y).length()
				if r > 0.295 and r < 0.4:
					s.mix(i, y, Palette.DIRT if s.rng.randf() < 0.18 else Palette.FELT_GREY if r < 0.325 else Palette.FELT_BLACK, 1.0)
	s.grain(0.08)
	return s

func _spokes() -> Title.Sheet:  # one bicycle wheel's inside, alpha: rim, spokes, hub; one spoke is missing, two are bent
	var s := _s(0.7, 0.7, 150.0, 6893)
	s.clear_alpha()
	var o := Vector2(0.35, 0.35)
	var dot := func(p: Vector2, c: Color) -> void:
		var i := Vector2i(p * s.ppm)
		if i.x >= 0 and i.y >= 0 and i.x < s.w and i.y < s.h:
			s.p[i.y * s.w + i.x] = c
	for i in 500:
		var a := i * TAU / 500.0
		for r: float in [0.298, 0.305, 0.312]:
			dot.call(o + Vector2.from_angle(a) * r, Palette.RUST if s.rng.randf() < 0.35 else Palette.PHONE_GREY)
	for n in 18:
		if n == 7:
			continue
		var a := n * TAU / 18.0
		for i in 50:
			var r := 0.3 * i / 50.0
			dot.call(o + Vector2.from_angle(a + (0.25 if n % 2 else -0.25) * (1.0 - r / 0.3) + (0.05 * sin(r * 12.0) if n in [3, 11] else 0.0)) * r, Palette.RUST if (n + i / 9) % 3 == 0 else Palette.ALUMINIUM)
	for i in 150:
		dot.call(o + Vector2.from_angle(i * 0.7) * 0.03 * (i / 150.0), Palette.STEEL_DARK)
	return s

func _bay() -> Title.Sheet:  # under the bonnet, from above, 1.1 (along the car) x 1.4: block, filter pan, battery, hoses
	var s := _s(1.1, 1.4, 72.0, 6894)
	s.base([Palette.NEAR_BLACK, Palette.SOOT, Palette.STEEL_DARK], 0.2)
	s.rect(0.2, 0.42, 0.7, 0.42, Palette.STEEL_DARK)
	s.lip(0.2, 0.42, 0.7, 0.42, Palette.PHONE_GREY, Palette.NEAR_BLACK)
	s.disc(0.5, 0.74, 0.19, Palette.PHONE_GREY)
	s.disc(0.5, 0.74, 0.15, Palette.STEEL_DARK)
	s.disc(0.5, 0.74, 0.03, Palette.ALUMINIUM)
	s.rect(0.1, 1.05, 0.3, 0.22, Palette.WALLPAPER_DARK)
	s.lip(0.1, 1.05, 0.3, 0.22, Palette.WALLPAPER_LIGHT, Palette.NEAR_BLACK)
	s.rect(0.96, 0.25, 0.1, 0.9, Palette.PHONE_GREY)
	for i in 4:
		s.line(Vector2(0.3 + i * 0.14, 0.46), Vector2(0.35 + i * 0.1, 0.2), 0.012, Palette.GUARD_VEINS if i % 2 else Palette.FELT_GREY, 0.95, 0.01)
	s.line(Vector2(0.95, 0.35), Vector2(0.75, 0.5), 0.03, Palette.FELT_GREY, 1.0, 0.01)
	s.dirt(Palette.RUST, 0.7, 0.1, 5, 0.6, func(_x: float, _y: float) -> float: return 0.95)
	s.grain(0.1)
	return s

func _card() -> Title.Sheet:  # a flap torn off a box, 78 x 43 pixels; the price is written on it at open time
	var s := _s(0.65, 0.36, 120.0, 6895)
	s.base([Palette.WALLPAPER, Palette.PAPER.lerp(Palette.WALLPAPER, 0.4), Palette.PAPER], 0.2)
	for x in range(0, s.w, 5):
		s.line(Vector2(x / 120.0, 0.0), Vector2(x / 120.0, 0.36), 0.0, Palette.WALLPAPER_DARK, 0.18)
	s.dirt(Palette.WOOD, 0.5, 0.1, 4, 0.5, func(x: float, y: float) -> float: return 0.4 + maxf(absf(x - 0.5), absf(y - 0.5)) * 0.9)
	s.edge_wear(Palette.WALLPAPER_DARK, 0.8, 0.02, 7)
	s.grain(0.06)
	return s

func _drum() -> Title.Sheet:  # an oil drum rolled out, 1.82 x 0.88
	var s := _s(1.82, 0.88, 110.0, 6896)
	s.base([Palette.GUARD_OLD_CAP_CROWN, Palette.GUARD_OLD_CAP_TOP, Palette.GUARD_OLD_COAT], 0.3)
	s.peel([Palette.RUST, Palette.RUST_BRIGHT], 0.9, 0.16, 8, 0.0, 9.0, func(_x: float, y: float) -> float: return 0.28 + absf(y - 0.45) * 0.6)
	for y: float in [0.29, 0.58]:
		s.line(Vector2(0, y), Vector2(1.82, y), 0.016, Palette.SOOT, 0.6)
		s.line(Vector2(0, y - 0.018), Vector2(1.82, y - 0.018), 0.0, Palette.PHONE_GREY, 0.7)
	for i in 16:
		s.run(s.rng.randf() * 1.82, 0.0, s.rng.randf_range(0.15, 0.7), 0.03, Palette.NEAR_BLACK, 0.7)
	s.grain(0.07)
	return s

func _drum_top() -> Title.Sheet:
	var s := _s(0.6, 0.6, 150.0, 6897)
	s.base([Palette.RUST, Palette.STEEL_DARK, Palette.GUARD_OLD_CAP_CROWN], 0.14)
	for i in 260:
		var a := i * TAU / 260.0
		s.disc(0.3 + cos(a) * 0.268, 0.3 + sin(a) * 0.268, 0.008, Palette.PHONE_GREY, 0.7, 0.3)
	for q: Array in [[0.42, 0.36, 0.05], [0.2, 0.2, 0.03]]:
		s.disc(q[0], q[1], q[2], Palette.NEAR_BLACK, 0.8, 0.2)
	s.scratches(0.08, 0.08, 0.44, 0.44, 30, Palette.ALUMINIUM, 0.4, 0.08)
	s.grain(0.08)
	return s
