# Painter of the folding bicycle (#1160): colours every pixel by where it lies on the bike (folding_bike.gd knows), so the wear
# belongs to the whole object: rust starts at welds, clamps and low down, faded green paint survives in the middle of the tubes,
# mud sits near the ground. Baked once by tools/bake_folding_bike.gd. Colours only from Palette.
extends RefCounted

const Bike := preload("res://scripts/folding_bike.gd")

# Welds, clamps and brackets: water stays there, so the rust and the grime start there. x, y (metres), how far it reaches.
const JOINTS := [Vector3(-0.07, 0.27, 0.075), Vector3(-0.164, 0.55, 0.06), Vector3(-0.105, 0.38, 0.05), Vector3(0.12, 0.41, 0.085), Vector3(0.35, 0.585, 0.06),
	Vector3(0.369, 0.52, 0.055), Vector3(-0.5, 0.255, 0.07), Vector3(0.5, 0.255, 0.07), Vector3(0.24, 0.9, 0.045), Vector3(-0.255, 0.835, 0.04), Vector3(0.32, 0.67, 0.035)]
const RUST_SHARE := 0.10    # higher = less paint left
const SEED := 1160

var _big := _noise(5.0, 0)
var _mid := _noise(17.0, 1)
var _fine := _noise(70.0, 2)
var _run := _noise(1.0, 3)     # fed with stretched positions: streaks running down
var _rng := RandomNumberGenerator.new()

static func _noise(per_metre: float, i: int) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = SEED + i
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.fractal_type = FastNoiseLite.FRACTAL_NONE
	n.frequency = per_metre
	return n

static func paint() -> Image:
	return (load("res://scripts/folding_bike_art.gd") as GDScript).new()._paint()

func _paint() -> Image:
	_rng.seed = SEED
	var img := Image.create_empty(Bike.SIZE, Bike.SIZE, false, Image.FORMAT_RGBA8)
	img.fill(Palette.RUST)
	for q: Dictionary in Bike.new().patches:
		if q.has("same"):
			continue
		var at: Rect2i = q["at"]
		for y in range(-1, at.size.y + 1):
			for x in range(-1, at.size.x + 1):
				var uv := Vector2((x + 0.5) / at.size.x, (y + 0.5) / at.size.y)
				var c: Color
				if q.has("tri"):
					c = _flat(q["m"], (uv - Vector2(0.5, 0.5)) * q["size"] * Vector2(1, -1))
				else:
					var w: Array = Bike.point(q, uv.x, uv.y)
					c = _solid(q["m"], w[0], w[1], uv.x * q["size"].x, clampf(uv.y, 0.0, 1.0))
				img.set_pixel(at.position.x + x, at.position.y + y, c)
	return img

func _joint(p: Vector3) -> float:
	var best := 0.0
	for j: Vector3 in JOINTS:
		best = maxf(best, 1.0 - Vector2(p.x - j.x, p.y - j.y).length() / j.z)
	return best

# p, n = place and direction on the bike; s = metres along the part, t = 0..1 round it.
func _solid(m: int, p: Vector3, n: Vector3, s: float, t: float) -> Color:
	var big := _big.get_noise_3dv(p)
	var mid := _mid.get_noise_3dv(p)
	var fine := _fine.get_noise_3dv(p)
	var run := _run.get_noise_3d(p.x * 60.0, p.y * 9.0, p.z * 60.0)
	var j := _joint(p)
	var c: Color
	match m:
		Bike.PAINT:
			c = _painted(p, n, big, mid, fine, run, j)
		Bike.CHROME:
			c = _chrome(n, big, mid, fine, j)
		Bike.TYRE:
			c = _tyre(p, s, t, big, mid, fine)
		Bike.LEATHER:
			c = _leather(p, n, mid, fine, t)
		Bike.SPRING:  # the turns of the coil, with the dark between them
			c = Palette.NEAR_BLACK if fposmod(s / 0.0187 + t, 1.0) < 0.42 else Palette.RUST if fine > 0.1 else Palette.LEAD_GREY.lerp(Palette.RUST, 0.4)
		Bike.GRIP:
			c = Palette.FELT_BLACK if fposmod(s, 0.0134) < 0.0067 else Palette.FELT_GREY
			c = c.lerp(Palette.DIRT, clampf(mid * 1.1, 0.0, 0.6))
		Bike.LENS:
			c = Palette.GLASS_BLOCK.lerp(Palette.TEXT_PAPER, 0.45) if fposmod(p.z, 0.0134) < 0.0067 else Palette.CONCRETE
			c = c.lerp(Palette.DIRT, clampf(0.35 + mid - (p.y - Bike.LAMP.y) * 8.0, 0.0, 0.75))
		Bike.REFLECTOR:
			c = Palette.GUARD_RIBBON if fposmod(p.y + p.z, 0.012) < 0.007 else Palette.OXIDE_RED
			c = c.lerp(Palette.DIRT, clampf(mid + 0.2, 0.0, 0.5))
		Bike.CHAIN:  # links, dry and brown
			c = Palette.RUST.lerp(Palette.STEEL_DARK, 0.35) if fposmod(s, 0.0134) < 0.0075 else Palette.SOOT
		Bike.CLOTH:
			c = Palette.STRAW if fposmod(s / 0.014 + t * 2.0, 1.0) < 0.6 else Palette.WALLPAPER_DARK
			c = c.lerp(Palette.SOOT, clampf(mid * 1.2, 0.0, 0.5))
		_:
			c = Palette.STEEL_DARK.lerp(Palette.PHONE_GREY, 0.45 if n.y > 0.35 else 0.15)
			if mid * 0.7 + fine * 0.5 + j * 0.3 > 0.05:
				c = Palette.RUST.lerp(Palette.SOOT, clampf(0.35 - fine * 0.5, 0.0, 0.6))
	# Grime in the corners, mud thrown up from the road, and what light there is comes from above
	if m != Bike.LEATHER and m != Bike.LENS and m != Bike.TYRE:
		c = c.lerp(Palette.SOOT, clampf(j * 0.75 - 0.2 + fine * 0.3, 0.0, 0.6))
		var mud := clampf((0.24 - p.y) * 2.6 + mid * 0.55 + fine * 0.35 - 0.18, 0.0, 1.0)
		if mud > 0.22:
			c = c.lerp(Palette.DIRT if fine > -0.1 else Palette.MUD, 0.72 if mud > 0.45 else 0.4)
	return _shade(c, 0.97 + 0.15 * n.y + fine * 0.13 + big * 0.12)

static func _shade(c: Color, k: float) -> Color:
	return Color(clampf(c.r * k, 0.0, 1.0), clampf(c.g * k, 0.0, 1.0), clampf(c.b * k, 0.0, 1.0), 1.0)

func _painted(p: Vector3, n: Vector3, big: float, mid: float, fine: float, run: float, j: float) -> Color:
	var badge := _badge(p, n, fine)
	if badge.a > 0.0:
		return badge
	var low := clampf((0.42 - p.y) * 1.3, 0.0, 0.4)
	var r := RUST_SHARE + big * 0.75 + mid * 0.5 + fine * 0.22 + run * 0.3 + j * 0.75 + low - (0.12 if n.y < -0.3 else 0.0)
	if r > 0.16:
		if mid + run * 0.8 > 0.62:
			return Palette.RUST_BRIGHT.lerp(Palette.RUST, 0.5)
		if big - mid * 0.6 > 0.42:  # what is left of the red primer
			return Palette.OXIDE_RED.lerp(Palette.SOOT, clampf(0.4 + run * 0.6 + fine * 0.35, 0.1, 0.75))
		if fine > 0.3:
			return Palette.RUST.lerp(Palette.RUST_BRIGHT, 0.2)
		return Palette.RUST.lerp(Palette.SOOT, clampf(0.32 - mid * 0.7, 0.0, 0.65))  # old rust is nearly black
	if r > 0.08:  # the edge of a chip: red primer, then bright rust
		return Palette.OXIDE_RED.lerp(Palette.RUST, 0.5)
	if run > 0.42 and r > -0.25:
		return Palette.PAINT_GREEN_FADED.lerp(Palette.RUST, 0.55)
	if fine > 0.6:
		return Palette.CONCRETE
	return Palette.PAINT_GREEN_FADED.lerp(Palette.GAS_BOTTLE_GREEN, clampf(0.35 - mid * 0.9, 0.0, 0.85))

# A tin plate on the head tube nobody can read any more, and two worn cream bands on the seat tube.
func _badge(p: Vector3, n: Vector3, fine: float) -> Color:
	var up := (p - Bike.HEAD_LOW).dot((Bike.HEAD_TOP - Bike.HEAD_LOW).normalized())
	if n.x > 0.45 and absf(p.z) < 0.013 and up > 0.045 and up < 0.098 and p.x > 0.33 and fine < 0.34:
		var row := int((up - 0.045) / 0.0067)
		if row in [0, 7]:
			return Palette.BRASS.lerp(Palette.RUST, 0.5)
		return Palette.PLASTER.lerp(Palette.DIRT, 0.35) if row in [2, 5] and absf(p.z) < 0.009 else Palette.BRICK_DARK
	if p.x < -0.12 and p.x > -0.16 and absf(p.z) < 0.02 and p.y > 0.455 and p.y < 0.505 and absf(p.y - 0.48) > 0.008 and absf(p.y - 0.48) < 0.022 and fine < 0.12:
		return Palette.PLASTER.lerp(Palette.DIRT, 0.25)
	return Color(0, 0, 0, 0)

func _chrome(n: Vector3, big: float, mid: float, fine: float, j: float) -> Color:
	var r := mid * 0.7 + fine * 0.6 + big * 0.5 + j * 0.45
	if r > 0.52:
		return Palette.RUST if fine > 0.2 else Palette.RUST.lerp(Palette.SOOT, 0.35)
	if r > 0.36:
		return Palette.PHONE_GREY.lerp(Palette.RUST, 0.6)
	# A dead shine painted on: the sky along the top, the ground underneath, one hard line between
	if n.y > 0.55 or (absf(n.y) < 0.3 and absf(n.z) > 0.8):
		return Palette.PHONE_GREY.lerp(Palette.ALUMINIUM, clampf(0.45 + fine * 0.8, 0.0, 1.0))
	return Palette.LEAD_GREY if n.y < -0.2 else Palette.LEAD_GREY.lerp(Palette.PHONE_GREY, clampf(0.45 + fine * 0.6, 0.0, 1.0))

func _tyre(_p: Vector3, s: float, t: float, big: float, mid: float, fine: float) -> Color:
	var side := absf(t - 0.5) * 2.0       # 0 = the middle of the tread, 1 = at the rim
	var c := Palette.FELT_BLACK
	if side < 0.44:
		if fposmod(s + side * 0.012, 0.0134) < 0.0067 and side > 0.08:
			c = Palette.NEAR_BLACK
		elif mid > 0.0:
			c = Palette.FELT_GREY
		if fposmod(s + side * 0.012, 0.0134) < 0.0067 and mid + big > -0.2:  # mud stays in the tread
			c = c.lerp(Palette.DIRT, 0.55)
	elif side > 0.80 and side < 0.88:
		c = Palette.FELT_GREY.lerp(Palette.CONCRETE_DARK, 0.6)
	elif absf(mid) < 0.05 and fine > 0.0:  # dry rubber cracks
		c = Palette.NEAR_BLACK
	elif fine > 0.3:
		c = Palette.FELT_BLACK.lerp(Palette.FELT_GREY, 0.6)
	return c.lerp(Palette.DIRT, clampf(big * 0.8 + mid * 0.45 + fine * 0.12 - 0.05, 0.0, 0.5))  # dried splashes, soft on black rubber

func _leather(p: Vector3, n: Vector3, mid: float, fine: float, t: float) -> Color:
	var c := Palette.WOOD_DARK.lerp(Palette.VARNISH, clampf(0.15 + mid * 0.6, 0.0, 0.6))
	if n.y > 0.6 and p.x < -0.30 and absf(absf(p.z) - 0.045) < 0.034 + mid * 0.02:  # rubbed pale where people sat
		c = c.lerp(Palette.VARNISH_LIGHT, 0.35)
	# Worn to pale hide where the top turns down into the side, all along it: the saddle's outline against a dark coat and a dark field
	var ridge := 1.0 - absf(t - (0.27 if t < 0.5 else 0.73)) / 0.13 + fine * 0.5 + mid * 0.4
	if ridge > 0.25:
		c = c.lerp(Palette.VARNISH_LIGHT, 0.75 if ridge > 0.6 else 0.45)
	if absf(_run.get_noise_3d(p.x * 34.0, 0.0, p.z * 60.0)) < 0.055 and mid > -0.35:
		c = Palette.SOOT  # cracks across it
	if (t < 0.07 or t > 0.93) or p.x < -0.397:
		c = Palette.SOOT.lerp(Palette.WOOD_DARK, 0.4 + fine * 0.5)
	for r: Vector2 in [Vector2(-0.386, 0.066), Vector2(-0.386, 0.0), Vector2(-0.386, -0.066), Vector2(-0.152, 0.0)]:
		if n.y > 0.2 and Vector2(p.x, p.z).distance_to(r) < 0.0065:
			c = Palette.BRASS.lerp(Palette.RUST, 0.55)
	return c

# ---- the sheets with holes ----

const HOLE := 0.0

func _hole() -> Color:
	return Color(Palette.PHONE_GREY.lerp(Palette.RUST, 0.5), HOLE)

func _flat(m: int, q: Vector2) -> Color:
	var r := q.length()
	var fine := _fine.get_noise_2dv(q + Vector2(3.0 * m, 0.7))
	var mid := _mid.get_noise_2dv(q + Vector2(3.0 * m, 0.7))
	var wide := 0.5 / Bike.PPM
	match m:
		Bike.SPOKES_REAR, Bike.SPOKES_FRONT:
			if r < 0.02:
				return _shade(Palette.STEEL_DARK if fine < 0.1 else Palette.RUST, 1.0)
			for i in 14:
				if i == (4 if m == Bike.SPOKES_REAR else 9):
					continue  # one is missing
				var a := i * TAU / 14.0
				var hub := Vector2.from_angle(a + (1.15 if i % 2 else -1.15)) * 0.019  # crossed near the hub, as they are laced
				var rim := Vector2.from_angle(a) * 0.215
				var near := Geometry2D.get_closest_point_to_segment(q, hub, rim)
				if m == Bike.SPOKES_FRONT and i == 3:  # and one is bent
					near += Vector2.from_angle(a + PI * 0.5) * 0.012 * sin(clampf((r - 0.05) / 0.12, 0.0, 1.0) * PI)
				if q.distance_to(near) < wide * 1.12:
					return _shade(Palette.RUST if mid + fine * 0.5 > 0.1 else Palette.PHONE_GREY, 1.0 + fine * 0.2)
			return _hole()
		Bike.RING:
			var tooth := 0.0855 if fposmod(q.angle() * 30.0 / TAU, 1.0) < 0.5 else 0.081
			var arm := absf(angle_difference(fposmod(q.angle(), TAU / 5.0), TAU / 10.0)) * r
			if r > tooth or (r > 0.026 and r < 0.066 and arm > 0.0085):
				return _hole()
			var c := Palette.SOOT if r > 0.077 else Palette.RUST if mid + fine * 0.6 > 0.05 else Palette.PHONE_GREY.lerp(Palette.LEAD_GREY, 0.5)
			return _shade(c, 1.0 + fine * 0.25)
		_:
			if r > (0.037 if fposmod(q.angle() * 16.0 / TAU, 1.0) < 0.5 else 0.032):
				return _hole()
			return _shade(Palette.SOOT if r > 0.026 else Palette.RUST, 1.0 + fine * 0.3)
