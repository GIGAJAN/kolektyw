# Paints the two pictures of the first-person torch hand (#837), hard pixels, palette colours only, nothing mixed, seeded:
#   godot --headless --path godot -s res://tools/make_arms_texture.gd ; then --import   (test/torch_hand_test.gd compares with a fresh bake)
#   - props/fp_arms/arms_grimy.png (512 px): skin and jacket sleeve on the UVs of the CC0 pack "PSX First Person Arms" (see CREDITS.txt
#     there; layout arms_uv.png). The pack's own picture arms_01.png only gives the light and shade of its creases and nails. Rows 0-289 the
#     hand (back of it on the left, palm on the right); below it the arm lies on its side, the wrist at the right end: bare up to the
#     block Sleeve.CLOTH, which is the jacket sleeve (scripts/fp_sleeve.gd).
#   - materials/torch/torch.png (128 x 256): the tin torch, butt at the top, lens at the bottom (scripts/fp_torch_mesh.gd).
extends SceneTree

const Sleeve := preload("res://scripts/fp_sleeve.gd")
const TorchMesh := preload("res://scripts/fp_torch_mesh.gd")
const SRC := "res://props/fp_arms/arms_01.png"
const ARMS := "res://props/fp_arms/arms_grimy.png"
# Dark to light: the guards' dried, sallow skin with the shades of the same hand on the pause watch.
const SKIN: Array[Color] = [Palette.SOOT, Palette.PLASTER_GROOVE, Palette.EYE_CREASE, Palette.GUARD_SKIN_DRIED_SHADE, Palette.GUARD_SKIN_DRIED, Palette.EYE_SKIN]
const GRIME: Array[Color] = [Palette.MUD, Palette.SOOT, Palette.PLASTER_GROOVE, Palette.WOOD_DARK]
const CLOTH: Array[Color] = [Palette.FELT_BLACK, Palette.STEEL_DARK, Palette.BALLAST, Palette.GUARD_GREEN_DARK, Palette.GUARD_GREEN, Palette.BUM_PATCH_A, Palette.PAINT_GREEN_FADED]
const TIN: Array[Color] = [Palette.NEAR_BLACK, Palette.FELT_BLACK, Palette.STEEL_DARK, Palette.BALLAST, Palette.CONCRETE_DARK, Palette.GUARD_TORCH, Palette.GUARD_CUFF_STEEL]
# On the back of the hand (pixels): where the finger joints are [middle, half size], and the nails [middle of the free edge, half width].
const JOINTS := [[Vector2(97, 152), Vector2(11, 9)], [Vector2(124, 146), Vector2(11, 10)], [Vector2(162, 143), Vector2(12, 10)], [Vector2(202, 150), Vector2(11, 10)],
	[Vector2(87, 110), Vector2(8, 6)], [Vector2(122, 93), Vector2(9, 7)], [Vector2(164, 86), Vector2(9, 7)], [Vector2(201, 95), Vector2(9, 7)],
	[Vector2(80, 84), Vector2(7, 4)], [Vector2(117, 60), Vector2(7, 5)], [Vector2(164, 46), Vector2(8, 5)], [Vector2(201, 69), Vector2(7, 5)], [Vector2(243, 157), Vector2(10, 7)]]
const NAILS := [[Vector2(74, 61), 7.0], [Vector2(115, 26), 8.0], [Vector2(164, 11), 8.5], [Vector2(202, 37), 7.5], [Vector2(244, 116), 8.0]]

static var _n := FastNoiseLite.new()

func _initialize() -> void:
	for job: Array in [[ARMS, arms()], [TorchMesh.SHEET, torch()]]:
		(job[1] as Image).save_png(ProjectSettings.globalize_path(job[0]))
		print("BAKED %s: %d colours" % [job[0], colours(job[1])])
	quit()

static func colours(img: Image) -> int:
	var seen := {}
	for y in img.get_height():
		for x in img.get_width():
			seen[img.get_pixel(x, y).to_rgba32()] = true
	return seen.size()

# 0..1, `size` pixels a blotch.
static func _noise(x: float, y: float, size: float, off: float) -> float:
	return clampf(0.5 + 0.75 * _n.get_noise_3d(x / size, y / size, off * 7.3), 0.0, 1.0)

static func _begin(s: int) -> RandomNumberGenerator:
	_n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_n.seed = s
	_n.frequency = 1.0
	var rng := RandomNumberGenerator.new()
	rng.seed = s
	return rng

static func _tone(ramp: Array[Color], v: float) -> Color:
	return ramp[clampi(roundi(v), 0, ramp.size() - 1)]

# ---- hand and sleeve ----

static func arms() -> Image:
	var rng := _begin(837)
	var src := Image.load_from_file(ProjectSettings.globalize_path(SRC))
	src.convert(Image.FORMAT_RGB8)
	var soft := src.duplicate() as Image
	soft.resize(32, 32, Image.INTERPOLATE_LANCZOS)
	soft.resize(512, 512, Image.INTERPOLATE_CUBIC)
	var img := Image.create_empty(512, 512, false, Image.FORMAT_RGB8)
	for y in 512:
		for x in 512:
			img.set_pixel(x, y, _skin(src, soft, x, y, rng))
	_nails(img, rng)
	_cuts(img, rng)
	_sleeve(img, rng)
	return img

static func _skin(src: Image, soft: Image, x: int, y: int, rng: RandomNumberGenerator) -> Color:
	var lum := src.get_pixel(x, y).get_luminance()
	var line := lum - soft.get_pixel(x, y).get_luminance()     # only the creases and ridges, without the broad shading
	var wrist := smoothstep(255.0, 283.0, y) if y < 290 else 1.0   # the hand and the arm are two pieces of the picture: one tone where they meet
	var v := 3.75 + (_noise(x, y, 34.0, 0.0) - 0.5) * 1.3 + (_noise(x, y, 7.0, 1.0) - 0.5) * 0.7
	v += (clampf((lum - 0.47) * 5.0, -1.4, 0.5) + clampf(line * 38.0, -2.6, 1.0)) * (1.0 - wrist)
	v += rng.randf_range(-0.2, 0.2)
	if y > 289:   # greyer towards the sleeve that rubs it
		v -= smoothstep(470.0, 415.0, x) * 1.8
	# Old grease rubbed into the skin: over the joints, a few smears that fit no joint; black only in the creases themselves
	var dirt := (_noise(x, y, 26.0, 3.0) - 0.58) * 3.0 * (1.0 - wrist)
	for j: Array in JOINTS:
		var d: float = ((Vector2(x, y) - j[0]) / j[1]).length()
		dirt = maxf(dirt, 1.35 - d + (_noise(x, y, 8.0, 4.0) - 0.5) * 1.2)
	if y < 285 and x > 262:   # the palm side: the fingertips are the dirtiest
		dirt = maxf(dirt, (_noise(x, y, 20.0, 5.0) - 0.5) * 2.4 + smoothstep(70.0, 20.0, y) * 0.5)
	dirt = clampf(dirt, 0.0, 1.0)
	if dirt > 0.45 and line < -0.012 or dirt > 0.8 and _noise(x, y, 5.0, 6.0) > 0.68:
		return GRIME[1 + rng.randi() % 3]
	return _tone(SKIN, v - dirt * 1.7)

# Cut short with a knife, black under the edge and round the sides.
static func _nails(img: Image, rng: RandomNumberGenerator) -> void:
	for n: Array in NAILS:
		var at: Vector2 = n[0]
		var half: float = n[1]
		for y in range(-3, 17):
			for x in range(-10, 11):
				var p := at + Vector2(x, y)
				if p.y < 0.0:
					continue
				var side := absf(x) - half + 1.5 + maxf(0.0, y - 10.0) * 0.6
				var c := Palette.GUARD_SKIN_DRIED if y > 6 or rng.randf() < 0.35 else Palette.CONCRETE_DARK
				if side > 2.0 or y > 15:
					continue
				if y < 3 + int(rng.randf() * 2.0) or side > 0.0 or y > 13:
					c = Palette.MUD
				elif x < -2 and y < 9:
					c = Palette.EYE_SKIN
				img.set_pixel(int(p.x), int(p.y), c)

# Healed cuts across the back of the hand, a scab on one knuckle.
static func _cuts(img: Image, _rng: RandomNumberGenerator) -> void:
	for cut: Array in [[Vector2(118, 196), Vector2(147, 183), Palette.EYE_CREASE], [Vector2(176, 226), Vector2(189, 203), Palette.EYE_CREASE], [Vector2(196, 141), Vector2(206, 146), Palette.EYE_BAG], [Vector2(118, 90), Vector2(126, 94), Palette.EYE_BAG]]:
		for i in 40:
			var p := (cut[0] as Vector2).lerp(cut[1], i / 39.0)
			for w in 1:
				img.set_pixel(int(p.x), int(p.y) + w, cut[2])

static func _sleeve(img: Image, rng: RandomNumberGenerator) -> void:
	var patch := PackedVector2Array([Vector2(84, 150), Vector2(96, 72), Vector2(176, 66), Vector2(182, 143)])
	var round := int(Sleeve.CLOTH.size.y)
	for x in round:                           # round the arm
		for y in int(Sleeve.CLOTH.size.x):    # along it, from the cuff
			var u := x * TAU / round          # the noise closes on itself
			var a := Vector2(cos(u), sin(u)) * 40.0
			var big := clampf(0.5 + 0.75 * _n.get_noise_3d(a.x / 20.0, a.y / 20.0, y / 34.0), 0.0, 1.0)
			var small := clampf(0.5 + 0.75 * _n.get_noise_3d(a.x / 5.0, a.y / 5.0, y / 8.0 + 50.0), 0.0, 1.0)
			var v := 3.4 + (big - 0.5) * 3.6 + (small - 0.5) * 1.0 + (0.4 if (x + y) % 4 < 2 else -0.4)
			var c := _tone(CLOTH, v)
			var grease := clampf(0.5 + 0.75 * _n.get_noise_3d(a.x / 11.0, a.y / 11.0, y / 20.0 + 90.0), 0.0, 1.0)
			if y < 38:                       # inside the mouth
				c = Palette.NEAR_BLACK if small < 0.6 else Palette.FELT_BLACK
			elif y < 41 + int(small * 6.0):  # the edge, worn through to the threads
				c = [Palette.WOOL_DARK, Palette.STRAW, Palette.BUM_PATCH_A, Palette.FELT_BLACK][rng.randi() % 4]
			elif grease > 0.80 - 0.26 * smoothstep(120.0, 45.0, y):
				c = [Palette.FELT_BLACK, Palette.STEEL_DARK, Palette.MUD][clampi(int(small * 3.0), 0, 2)]
			elif (y == 52 or y == 68) and x % 5 < 3 and rng.randf() < 0.9:   # sewn twice
				c = Palette.WOOL_DARK
			elif y == 53 or y == 71:
				c = Palette.FELT_BLACK
			var p := Vector2(y, x)
			if Geometry2D.is_point_in_polygon(p, patch):   # a patch of other cloth
				c = [Palette.BUM_TROUSERS, Palette.WOOD, Palette.BUM_PATCH_A][clampi(int(small * 3.4 - 0.2 + (0.5 if (x + y) % 3 == 0 else 0.0)), 0, 2)]
			for i in 4:
				var from := patch[i]
				var to := patch[(i + 1) % 4]
				var near := Geometry2D.get_closest_point_to_segment(p, from, to)
				if p.distance_to(near) < 2.6:   # held by big uneven stitches
					c = Palette.STRAW if _noise(near.x, near.y, 3.5, 8.0) > 0.58 else Palette.FELT_BLACK
			img.set_pixel(int(Sleeve.CLOTH.end.x) - 1 - y, int(Sleeve.CLOTH.position.y) + x, c)

# ---- torch ----

static func torch() -> Image:
	var rng := _begin(1837)
	var w := 128
	var h := 256
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGB8)
	for y in h:
		var t := float(y) / h
		for x in w:
			var u := x * TAU / w
			var a := Vector2(cos(u), sin(u)) * 20.0
			var big := clampf(0.5 + 0.75 * _n.get_noise_3d(a.x / 13.0, a.y / 13.0, y / 22.0), 0.0, 1.0)
			var small := clampf(0.5 + 0.75 * _n.get_noise_3d(a.x / 3.0, a.y / 3.0, y / 5.0 + 40.0), 0.0, 1.0)
			var v := 3.95 + (big - 0.5) * 2.6 + (small - 0.5) * 1.5
			if t > 0.23 and t < 0.72:          # pressed flutes along the barrel, polished dull by the hand
				v += [-2.3, -0.6, 0.5, 0.9, 0.5, 0.1, -0.3, -1.2][x % 8]
			elif t > 0.11 and t < 0.19 and x % 4 == 0:
				v -= 1.9                       # the knurled cap
			var seam := 99.0                   # everything collects at the joints
			for s: float in [0.06, 0.105, 0.195, 0.225, 0.728, 0.762, 0.915]:
				seam = minf(seam, absf(t - s) * h)
			if seam < 1.0:
				v = 0.6
			var rust := small * 0.6 + big * 0.5 - seam * 0.035 - 0.42
			if t < 0.06:                       # the butt: bare steel gone brown, a slot in the middle
				rust += 0.18
			var c := _tone(TIN, v)
			if rust > 0.2:
				c = Palette.RUST if small < 0.72 else Palette.RUST_BRIGHT
			elif rust > 0.12:
				c = Palette.WOOD_DARK
			if t > 0.92 and t < 0.99 and rust < 0.2:    # the lens ring: brighter, turned grooves, chewed by concrete
				c = _tone(TIN, 4.6 + (small - 0.5) * 2.4 - (1.6 if y % 5 == 0 else 0.0))
			if x > 24 and x < 42 and t > 0.63 and t < 0.715:   # the slide switch in its slot
				var knob := y > 168 and y < 176
				c = Palette.OXIDE_RED if knob and small > 0.3 else (Palette.STEEL_DARK if knob else Palette.NEAR_BLACK)
			img.set_pixel(x, y, c)
	for i in 46:   # scratches: across the head and the cap, where it is dropped and put down
		var head := i % 3 > 0
		var p := Vector2(rng.randf() * w, rng.randf_range(196, 253) if head else rng.randf_range(14, 60))
		var d := Vector2.from_angle(rng.randf_range(-0.7, 0.7))
		for k in rng.randi_range(4, 15):
			var q := p + d * k
			img.set_pixel(posmod(int(q.x), w), clampi(int(q.y), 0, h - 1), Palette.ALUMINIUM if i % 4 else Palette.FELT_BLACK)
	return img
