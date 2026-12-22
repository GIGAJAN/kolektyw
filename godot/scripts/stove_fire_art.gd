# Pictures for the barrel stove's fire (#682), painted in code once per game with a fixed seed: the tangle of cable in the
# firebox (a height map read by shaders/stove_mouth.gdshader) and the rusty steel of the door frame.
extends RefCounted

const PILE := 64

static var _pile: ImageTexture
static var _steel: ImageTexture

# r = height / 0.2 m, g = when this spot burns (0..1), b = shade of the round wire, a = 1 wire core, 0.5 sheath only, 0 nothing.
# u runs across the stove, v from the back to the door.
static func pile(seed_no: int) -> ImageTexture:
	if _pile != null:
		return _pile
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_no
	var img := Image.create(PILE, PILE, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var wobble := FastNoiseLite.new()
	wobble.seed = seed_no
	wobble.frequency = 0.045
	var loops := 17
	for i in loops:
		var k := float(i) / (loops - 1)
		# Loops lie in a heap: wide at the bottom, small on top, and nearer to the door than to the back.
		var c := Vector2(rng.randf_range(20, 44), rng.randf_range(32, 48)).lerp(Vector2(32, 42), k * 0.7)
		var r := Vector2(rng.randf_range(9, 19), rng.randf_range(7, 14)) * (1.0 - 0.35 * k)
		var turn := rng.randf_range(0, PI)
		var from := rng.randf_range(0, TAU)
		var sweep := rng.randf_range(3.6, 6.6)
		var base := 0.02 + 0.115 * k
		var lean := rng.randf_range(-0.02, 0.02)
		var n := 150
		for s in n:
			var a := from + sweep * s / n
			var p := c + Vector2(cos(a) * r.x, sin(a) * r.y).rotated(turn) * (1.0 + 0.12 * sin(a * 3.0 + i))
			_dab(img, p, base + lean * cos(a), wobble, 0.5 * k)
	_pile = ImageTexture.create_from_image(img)
	return _pile

static func _dab(img: Image, p: Vector2, base: float, wobble: FastNoiseLite, late: float) -> void:
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			var q := Vector2i(int(p.x) + dx, int(p.y) + dy)
			var d := (Vector2(q) + Vector2(0.5, 0.5) - p).length()
			if d > 2.3 or q.x < 1 or q.y < 1 or q.x >= PILE - 1 or q.y >= PILE - 1:
				continue
			var tube := sqrt(maxf(0.0, 1.0 - d * d / 5.6))
			var h := (base + 0.022 * tube) / 0.2
			if h <= img.get_pixelv(q).r:
				continue
			# It catches at the bottom and in patches; the last black bits sit on top.
			var when := clampf(0.42 + 0.75 * wobble.get_noise_2d(q.x * 1.6, q.y * 1.6) + (late - 0.25) * 0.7, 0.04, 0.97)
			img.set_pixelv(q, Color(h, when, 0.25 + 0.75 * tube, 1.0 if d < 1.15 else 0.5))

# Old plate steel of the door frame and the upper door: rust in patches, rubbed edges, soot, bolts painted in.
static func steel(seed_no: int) -> ImageTexture:
	if _steel != null:
		return _steel
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_no + 1
	var big := FastNoiseLite.new()
	big.seed = seed_no
	big.frequency = 0.05
	var fine := FastNoiseLite.new()
	fine.seed = seed_no + 5
	fine.frequency = 0.19
	var img := Image.create(64, 64, true, Image.FORMAT_RGB8)
	for y in 64:
		for x in 64:
			var n := 0.5 + 0.5 * big.get_noise_2d(x, y) + 0.3 * fine.get_noise_2d(x, y) + rng.randf_range(-0.06, 0.06)
			var c := Palette.SOOT.lerp(Palette.RUST, smoothstep(0.35, 0.62, n))
			if n > 0.72:
				c = Palette.RUST_BRIGHT
			elif n < 0.3:
				c = Palette.STEEL_DARK
			img.set_pixel(x, y, c.darkened(rng.randf_range(0.0, 0.14)))
	for b in 9:  # bolts: a pale head, a dark ring under it, rust running down
		var at := Vector2i(rng.randi_range(3, 59), rng.randi_range(3, 50))
		for s in rng.randi_range(4, 10):
			img.set_pixel(at.x + (s % 2), at.y + 2 + s, Palette.RUST_BRIGHT.darkened(0.05 * s))
		img.fill_rect(Rect2i(at, Vector2i(3, 3)), Palette.NEAR_BLACK)
		img.fill_rect(Rect2i(at, Vector2i(2, 2)), Palette.CONCRETE_DARK)
	for s in 14:  # scratches
		var at := Vector2i(rng.randi_range(0, 55), rng.randi_range(0, 63))
		for k in rng.randi_range(3, 8):
			img.set_pixel(at.x + k, clampi(at.y + k / 4, 0, 63), Palette.CONCRETE_DARK)
	img.generate_mipmaps()
	_steel = ImageTexture.create_from_image(img)
	return _steel
