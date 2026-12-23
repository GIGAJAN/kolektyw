# Paints the sheets of the new first-person hands and torch (#837), hard pixels, palette colours only, nothing mixed, seeded:
#   godot --headless --path godot -s res://tools/bake_fp_hands.gd ; then --import   (test/fp_hands_new_test.gd compares with a fresh bake)
#   - materials/hands/hand_right.png, hand_left.png (512 px): skin and jacket sleeve on the unrolled faces of scripts/fp_hand_mesh.gd.
#     Every pixel knows where on the hand it is (degrees round and metres along a finger, metres across the palm), so a crease, a nail or a
#     vein is laid out in millimetres and dirt never repeats or breaks at a seam. The two hands have their own dirt, cuts and scars.
#   - materials/hands/torch_new.png (256 x 512): the tin torch (scripts/fp_torch_new.gd).
extends SceneTree

const HandMesh := preload("res://scripts/fp_hand_mesh.gd")
const TorchNew := preload("res://scripts/fp_torch_new.gd")
const OUT := "res://materials/hands/"
# Dark to light. Sallow skin, a cold red for the knuckles, tips and rims, dirt.
const SKIN: Array[Color] = [Palette.EYE_BAG, Palette.EYE_CREASE, Palette.GUARD_SKIN_DRIED_SHADE, Palette.GUARD_SKIN_DRIED, Palette.GUARD_SKIN_YOUNG_SHADE, Palette.GUARD_SKIN_YOUNG]
const RED: Array[Color] = [Palette.EYE_BAG, Palette.EYE_CREASE, Palette.EYE_CREASE, Palette.EYE_SKIN, Palette.EYE_SKIN, Palette.EYE_SCLERA_RED]
const CLOTH: Array[Color] = [Palette.NEAR_BLACK, Palette.FELT_BLACK, Palette.STEEL_DARK, Palette.GUARD_GREEN_DARK, Palette.GUARD_GREEN, Palette.BUM_PATCH_A, Palette.PAINT_GREEN_FADED]

static var _n := FastNoiseLite.new()
static var _side := 0

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	for job: Array in jobs():
		var img: Image = (job[1] as Callable).call()
		img.save_png(ProjectSettings.globalize_path(OUT + job[0]))
		print("BAKED %s: %d x %d, %d colours" % [job[0], img.get_width(), img.get_height(), colours(img)])
	quit()

static func jobs() -> Array:
	return [["hand_right.png", hand.bind(0)], ["hand_left.png", hand.bind(1)], ["torch_new.png", torch]]

static func colours(img: Image) -> int:
	var seen := {}
	for y in img.get_height():
		for x in img.get_width():
			if img.get_pixel(x, y).a > 0.5:
				seen[img.get_pixel(x, y).to_rgba32()] = true
	return seen.size()

# 0..1; `size` metres a blotch, the same all round the object.
static func _noise(p: Vector3, size: float, off := 0.0) -> float:
	return clampf(0.5 + 0.75 * _n.get_noise_3dv(p / size + Vector3(off * 7.3, off * 3.1, 0.0)), 0.0, 1.0)

static func _tone(ramp: Array[Color], v: float) -> Color:
	return ramp[clampi(roundi(v), 0, ramp.size() - 1)]

static func hand(side: int) -> Image:
	_side = side
	_n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_n.seed = 837 + side * 50
	_n.frequency = 1.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 8371 + side
	var img := Image.create_empty(512, 512, false, Image.FORMAT_RGBA8)
	img.fill(Color(SKIN[2], 1.0))
	var done := PackedByteArray()
	done.resize(512 * 512)
	for grow: float in [0.0, 1.6]:       # first the faces, then a rim round them so that no seam shows its neighbour
		for f: Array in HandMesh.faces(HandMesh.REST):
			_face(img, done, f, grow, rng)
	return img

static func _face(img: Image, done: PackedByteArray, f: Array, grow: float, rng: RandomNumberGenerator) -> void:
	var a: Vector2 = f[0][1]
	var b: Vector2 = f[1][1]
	var c: Vector2 = f[2][1]
	var whole := (b - a).cross(c - a)
	if absf(whole) < 0.01:
		return
	var from := (a.min(b).min(c) - Vector2.ONE * (grow + 1.0)).floor().max(Vector2.ZERO)
	var to := (a.max(b).max(c) + Vector2.ONE * (grow + 1.0)).ceil().min(Vector2(511, 511))
	for y in range(int(from.y), int(to.y) + 1):
		for x in range(int(from.x), int(to.x) + 1):
			if done[y * 512 + x] == 1:
				continue
			var p := Vector2(x + 0.5, y + 0.5)
			var wa := (b - p).cross(c - p) / whole
			var wb := (c - p).cross(a - p) / whole
			var wc := 1.0 - wa - wb
			if minf(wa, minf(wb, wc)) < -0.0001:
				if grow == 0.0:
					continue
				var near := 99.0
				for e: Array in [[a, b], [b, c], [c, a]]:
					near = minf(near, Geometry2D.get_closest_point_to_segment(p, e[0], e[1]).distance_to(p))
				if near > grow:
					continue
			done[y * 512 + x] = 1
			var at: Vector3 = f[0][0] * wa + f[1][0] * wb + f[2][0] * wc
			var u: float = f[0][3] * wa + f[1][3] * wb + f[2][3] * wc
			var s: float = f[0][4] * wa + f[1][4] * wb + f[2][4] * wc
			var part: int = f[0][2]
			if part == 7:
				img.set_pixel(x, y, _cloth(x, y, u, s, rng))
			else:
				img.set_pixel(x, y, _skin(at, part, u, s, rng))

# A dark line: how much of it is here, 1 in the middle, 0 at `wide` metres.
static func _line(d: float, wide: float) -> float:
	return clampf(1.0 - absf(d) / wide, 0.0, 1.0)

static func _near(p: Vector2, way: Array) -> float:
	var best := 9.0
	for i in way.size() - 1:
		best = minf(best, Geometry2D.get_closest_point_to_segment(p, way[i], way[i + 1]).distance_to(p))
	return best

const VEINS := [[Vector2(-0.034, -0.040), Vector2(-0.022, -0.052), Vector2(-0.018, -0.074), Vector2(-0.006, -0.096), Vector2(-0.004, -0.125)],
	[Vector2(0.012, -0.020), Vector2(0.013, -0.044), Vector2(0.002, -0.062), Vector2(-0.004, -0.080)], [Vector2(-0.012, -0.022), Vector2(-0.010, -0.040), Vector2(-0.020, -0.056)],
	[Vector2(0.030, -0.062), Vector2(0.022, -0.085), Vector2(0.018, -0.120)]]
const PALM_LINES := [[Vector2(0.034, -0.030), Vector2(0.018, -0.030), Vector2(0.004, -0.046), Vector2(-0.001, -0.070), Vector2(0.002, -0.098)],
	[Vector2(0.034, -0.026), Vector2(0.012, -0.030), Vector2(-0.012, -0.040), Vector2(-0.030, -0.054)], [Vector2(-0.047, -0.022), Vector2(-0.026, -0.020), Vector2(-0.004, -0.012), Vector2(0.012, 0.000)],
	[Vector2(-0.006, -0.050), Vector2(-0.010, -0.080), Vector2(-0.006, -0.100)]]
# Healed cuts on the back of the hand and one fresh scab, [right hand, left hand].
const CUTS := [[[Vector2(0.018, -0.040), Vector2(-0.006, -0.056)], [Vector2(-0.030, -0.066), Vector2(-0.024, -0.050)]], [[Vector2(-0.018, -0.034), Vector2(-0.004, -0.060)], [Vector2(0.022, -0.070), Vector2(0.030, -0.052)]]]

static func _skin(at: Vector3, part: int, u: float, s: float, rng: RandomNumberGenerator) -> Color:
	var v := 2.35 + (_noise(at, 0.028) - 0.5) * 1.5 + (_noise(at, 0.007, 1.0) - 0.5) * 0.8 + rng.randf_range(-0.18, 0.18)
	var red := (_noise(at, 0.035, 2.0) - 0.62) * 1.6
	var dirt := (_noise(at, 0.020, 3.0) - 0.46) * 3.0        # smears that fit no joint
	var crease := 0.0
	var wob := (_noise(at, 0.009, 5.0) - 0.5) * 0.0018
	if part <= 4:
		var bones: Array = HandMesh.BONES[part] if part < 4 else HandMesh.THUMB_BONES
		var j1: float = bones[0]
		var j2: float = j1 + float(bones[1])
		var end: float = j2 + float(bones[2])
		var phi := fposmod(u + 180.0, 360.0) - 180.0
		var r := 0.0115 if part < 4 else 0.0140
		var x := deg_to_rad(phi) * r                          # metres round from the middle of the back
		var back := absf(phi) < 100.0
		dirt *= 0.65
		if back:
			v += lerpf(0.3, 1.0, smoothstep(0.019, 0.034, s)) - minf(pow(absf(phi) / 50.0, 2.0) * 1.9, 2.5 + (_noise(at, 0.01, 15.0) - 0.5) * 1.6) * (smoothstep(0.012, 0.045, s) if part == 4 else 1.0)      # the sides fall into shadow, finger from finger
			# the folds over the two joints: short curved lines that bow away from each other
			for j: Array in [[j1, 1.0], [j2, 0.62]]:
				var d := s - float(j[0])
				var k: float = j[1]
				var bump := Vector2(x / 0.0095, d / 0.0085).length() / k
				red = maxf(red, 1.0 - bump * 0.6 + (_noise(at, 0.007, 13.0) - 0.5) * 0.9)
				v += clampf(1.0 - bump, 0.0, 1.0) * 0.8
				for l: Array in [[0.0, 0.0085], [0.0040, 0.0066], [-0.0042, 0.0062]]:
					if absf(x) < float(l[1]) * k and (k == 1.0 or absf(l[0]) < 0.005):
						crease = maxf(crease, _line(d - float(l[0]) * k * (1.0 - pow(x / (0.013 * k), 2.0)) + wob, 0.0011) * (1.0 if l[0] == 0.0 else 0.7))
				dirt = maxf(dirt, 0.98 - bump * 0.42 + (_noise(at, 0.006, 6.0) - 0.5) * 0.9)
		else:
			v += 0.35 - absf(absf(phi) - 180.0) / 80.0 * 0.6
			red = maxf(red, 0.35)
			for j: Array in [[j1, 0.0], [j1 + 0.0022, 0.3], [j2, 0.1], [0.45 * j1 + 0.0015, 0.0], [0.45 * j1 + 0.004, 0.3]]:
				crease = maxf(crease, _line(s - float(j[0]) + wob * 0.5, 0.0011) - float(j[1]))
			dirt = maxf(dirt, (_noise(at, 0.012, 7.0) - 0.45) * 1.8 + smoothstep(j2, end, s) * 0.45)
		# finger tips: cold and red, black in every line
		red = maxf(red, smoothstep(j2 + 0.004, end, s) * 0.55 + (_noise(at, 0.008, 14.0) - 0.4) * 0.6)
		# the nail: a flat plate, dirt under the edge and round the sides, a pale rim, one of them split
		var root := j2 + (end - j2) * 0.36
		var tip := end - (end - j2) * 0.07
		var half := 0.0066 * (1.0 if part < 4 else 1.35) * (0.86 if part == 3 else 1.0)
		if absf(phi) < 95.0 and s > root - 0.0022:
			var low := root + 0.0032 * pow(absf(x) / half, 2.2)          # round at the bottom
			if absf(x) < half + 0.0013 and s > low - 0.0014 and s < tip + 0.0016:
				if absf(x) > half - 0.0001 or s < low or s > tip:
					return Palette.MUD if s > tip - 0.002 else (SKIN[1] if absf(x) < half + 0.0008 or rng.randf() < 0.4 else SKIN[2])
				if s > tip - 0.0017 + wob:
					return Palette.WALLPAPER_LIGHT if _noise(at, 0.003, 8.0) > 0.42 else Palette.MUD
				if part == [2, 1][_side] and s > tip - 0.007 and absf(x - 0.002 - wob) < 0.0005:
					return Palette.MUD                                  # split down the edge
				if part == [1, 4][_side] and Vector2(x + half * 0.7, (s - root - 0.004) * 0.6).length() < 0.0034 + wob * 2.5:
					return Palette.BRICK_SOOT                          # a hammer hit it
				var shine := absf(x + half * 0.35) < 0.0016 and s > low + 0.002
				var soil := _noise(at, 0.005, 9.0) + smoothstep(half * 0.3, half, absf(x)) * 0.35
				if soil > 0.72:
					return SKIN[2] if soil > 0.86 else SKIN[3]
				return Palette.EYE_SCLERA_RED if s < low + 0.0014 else (Palette.WALLPAPER_LIGHT if shine else Palette.GUARD_SKIN_YOUNG)
	elif part == 5:
		var p := Vector2(at.x, at.z)
		for f in 4:
			var k: Vector3 = HandMesh.KNUCKLE[f]
			var to := Vector2(k.x, k.z)
			var bump := ((p - to) / Vector2(0.0098, 0.0110)).length()
			red = maxf(red, 1.05 - bump * 0.6 + (_noise(at, 0.007, 13.0) - 0.5) * 0.9)
			v += clampf(1.15 - bump, 0.0, 1.0) * 1.1
			dirt = maxf(dirt, 1.05 - bump * 0.40 + (_noise(at, 0.006, 6.0) - 0.5) * 0.9)
			for l: float in [-0.0035, 0.0005, 0.0045]:
				if absf(p.x - to.x) < 0.0070:
					crease = maxf(crease, _line(p.y - to.y - l + wob * 2.0, 0.0011) * 0.75)
			# the tendon runs from the knuckle to the wrist: a light ridge with a shadow on its little-finger side
			var way := [to + Vector2(0, -0.008), Vector2(k.x * 0.35 + 0.002, -0.105)]
			var fade := 1.0 - smoothstep(-0.045, -0.085, p.y)
			var t := _near(p, way)
			var off := Geometry2D.get_closest_point_to_segment(p, way[0], way[1]).x - p.x
			if p.y < to.y - 0.006:
				v += (_line(t, 0.0035) * 0.9 - _line(off - 0.0055, 0.0030) * 0.9) * (0.35 + 0.65 * fade)
			if f < 3:   # the hollow between two knuckles
				var between: Vector3 = (k + HandMesh.KNUCKLE[f + 1]) * 0.5
				var h := (p - Vector2(between.x, between.z + 0.001)) / Vector2(0.0042, 0.018)
				v -= clampf(1.0 - h.length(), 0.0, 1.0) * 2.2
				dirt = maxf(dirt, 0.75 - h.length() * 0.8)
		for w: Array in VEINS:
			var d := _near(p + Vector2(wob, 0.0), w)
			if d < 0.0011:
				v -= 1.15
				red -= 0.6
			elif d < 0.0024:
				v += 0.45
		for c: Array in CUTS[_side]:
			var d := Geometry2D.get_closest_point_to_segment(p + Vector2(wob * 0.7, 0), c[0], c[1]).distance_to(p)
			if d < 0.0008:
				return Palette.EYE_SCLERA_RED
			if d < 0.0018:
				v -= 1.0
		v -= smoothstep(0.034, 0.044, absf(p.x + 0.004)) * 0.5
		v += _line((p - Vector2(-0.022, -0.112)).length(), 0.012) * 1.2     # the wrist bone
		v -= _line((p - Vector2(-0.022, -0.100)).length(), 0.008) * 0.8
		dirt = maxf(dirt, _line((p - Vector2(0.032, -0.030)).length(), 0.022) * 0.55 * _noise(at, 0.008, 9.0))
	else:
		var p := Vector2(at.x, at.z)
		v += 0.35
		red = maxf(red, 0.2 + (_noise(at, 0.02, 4.0) - 0.5))
		for i in PALM_LINES.size():
			crease = maxf(crease, _line(_near(p + Vector2(wob, wob), PALM_LINES[i]), 0.0013) - (0.35 if i == 3 else 0.0))
		for f in 4:   # hard skin under the fingers
			var k: Vector3 = HandMesh.KNUCKLE[f]
			var b := ((p - Vector2(k.x, k.z + 0.003)) / Vector2(0.009, 0.008)).length()
			v += clampf(1.0 - b, 0.0, 1.0) * 1.2
		v -= _line(_near(p, PALM_LINES[0]), 0.006) * 0.7
		if p.y < -0.105:
			for z: float in [-0.108, -0.112, -0.120]:
				crease = maxf(crease, _line(p.y - z + wob, 0.0010) * 0.8)
		dirt = maxf(dirt, (_noise(at, 0.014, 7.0) - 0.42) * 1.9)
	if part >= 5:
		var low := smoothstep(-0.105, -0.150, at.z)    # grey towards the sleeve that rubs it
		v -= low * 1.4
		dirt = maxf(dirt, low * 0.6 * _noise(at, 0.008, 11.0) * 2.0)
	# together: dirt fills the lines first, then lies on the skin as a stain
	dirt = clampf(dirt, 0.0, 1.0)
	if crease > 0.32:
		if crease * 0.7 + dirt * 0.6 > 0.95:
			return Palette.MUD if dirt > 0.55 else SKIN[0]
		return SKIN[1]
	if crease > 0.12:
		v -= 0.9
	if dirt > 0.80 and _noise(at, 0.004, 12.0) > 0.64:
		return Palette.MUD
	v -= dirt * 1.35
	if red > 0.62 + rng.randf_range(-0.16, 0.16):
		return _tone(RED, v + 0.55)
	return _tone(SKIN, v)

# u round the arm 0..1, s 0 (inside the mouth) .. 1 (elbow).
static func _cloth(x: int, y: int, u: float, s: float, rng: RandomNumberGenerator) -> Color:
	var a := Vector3(cos(u * TAU) * 0.05, sin(u * TAU) * 0.05, s * 0.27)
	var v := 3.5 + (_noise(a, 0.06, 20.0) - 0.5) * 1.3 + (_noise(a, 0.004, 21.0) - 0.5) * 0.9 + (0.24 if (x + y) % 4 < 2 else -0.24)
	if s < 0.066:
		return _tone(CLOTH, 0.4 + s / 0.066 * 1.8 + (_noise(a, 0.02, 28.0) - 0.5) + (0.4 if (x + y) % 4 < 2 else -0.3))   # the lining
	var frays := 0.074 + _noise(a, 0.004, 22.0) * 0.022
	if s < frays:   # worn through at the edge: threads and holes
		if rng.randf() < 0.42:
			return Color(0, 0, 0, 0)
		return [Palette.WOOL_DARK, Palette.WOOL_DARK, Palette.BUM_PATCH_A][rng.randi() % 3]
	if s < 0.24:    # the cuff band: sewn twice, greasy, a button
		v += 0.3 - smoothstep(0.19, 0.24, s) * 1.6
		if (absf(s - 0.112) < 0.0028 or absf(s - 0.215) < 0.0028) and y % 5 < 3:
			return Palette.WOOL_DARK
		var b := Vector2((u - 0.70) * 0.24, (s - 0.162) * 0.20)
		if b.length() < 0.0062:
			if minf((b - Vector2(0.0015, 0)).length(), (b + Vector2(0.0015, 0)).length()) < 0.0008:
				return Palette.NEAR_BLACK
			return Palette.BUM_TROUSERS if b.length() > 0.0048 else (Palette.MORTAR_DARK if b.x + b.y > 0.0 else Palette.PAINT_GREEN_FADED)
		if b.length() < 0.0085:
			v -= 1.8
		if absf(u - 0.655) < 0.007:                 # where the band overlaps
			v -= 2.4
	elif s < 0.262:
		v -= 2.4                                     # the gathered seam behind it
	else:
		var fold := sin((s * 9.0 + _noise(a, 0.05, 23.0) * 2.4 + sin(u * TAU) * 0.5) * TAU * 0.5)
		v += fold * 0.95 - smoothstep(0.32, 0.262, s) * 1.0
		if absf(u - 0.02 - _noise(a, 0.08, 24.0) * 0.01) < 0.006:   # the seam up the arm
			v -= 1.7
		var q := Vector2((u - 0.80) * 0.33, (s - 0.60) * 0.20) - Vector2(1, -1) * (_noise(a, 0.02, 25.0) - 0.5) * 0.004
		var h := Vector2(0.026, 0.021)
		if absf(q.x) < h.x and absf(q.y) < h.y:      # a patch of other cloth, sewn on by hand
			var rim := minf(h.x - absf(q.x), h.y - absf(q.y))
			if rim < 0.0024:
				return Palette.WALLPAPER_LIGHT if int((q.x + q.y + 1.0) / 0.0045) % 2 else Palette.FELT_BLACK
			return [Palette.BUM_TROUSERS, Palette.MORTAR_DARK, Palette.BUM_PATCH_A][clampi(int(_noise(a, 0.008, 26.0) * 3.0 + (0.4 if (x + y) % 3 == 0 else 0.0)), 0, 2)]
	var grease := _noise(a, 0.03, 27.0) - 0.74 + 0.22 * smoothstep(0.45, 0.10, s)
	if grease > 0.12:
		return [Palette.FELT_BLACK, Palette.STEEL_DARK][rng.randi() % 2] if grease > 0.2 else _tone(CLOTH, v - 1.6)
	return _tone(CLOTH, v)

# ---- the torch ----

const TIN: Array[Color] = [Palette.NEAR_BLACK, Palette.FELT_BLACK, Palette.STEEL_DARK, Palette.CONCRETE_DARK, Palette.GUARD_TORCH, Palette.GUARD_CUFF_STEEL, Palette.ALUMINIUM]
const ENAMEL: Array[Color] = [Palette.FELT_BLACK, Palette.OIL_GREEN_DARK, Palette.GUARD_GREEN_DARK, Palette.LOCO_GREEN, Palette.LAMPERIA_GREEN]

static func torch() -> Image:
	_n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_n.seed = 1986
	_n.frequency = 1.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 1986
	var w := int(TorchNew.SIZE.x)
	var img := Image.create_empty(w, int(TorchNew.SIZE.y), false, Image.FORMAT_RGBA8)
	img.fill(Color(TIN[2], 1.0))
	var first: float = TorchNew.PROFILE[0][0]
	var last: float = TorchNew.PROFILE[-1][0]
	for y in int(TorchNew.BODY_PX):
		var z := first - (y - 10.0) / (TorchNew.BODY_PX - 12.0) * (first - last)
		for x in w:
			img.set_pixel(x, y, _tin(x, y, z, x * 360.0 / w, rng))
	for i in 60:   # scratches: along the barrel from the pocket, across the rim from concrete
		var rim := i % 3 == 0
		var p := Vector2(rng.randf() * w, rng.randf_range(312, 390) if rim else rng.randf_range(80, 300))
		var d := Vector2.from_angle(rng.randf_range(-0.5, 0.5) if rim else rng.randf_range(1.2, 1.9))
		for k in rng.randi_range(4, 16):
			var q := p + d * k
			img.set_pixel(posmod(int(q.x), w), clampi(int(q.y), 0, int(TorchNew.BODY_PX) - 1), TIN[6] if i % 4 else TIN[1])
	# the reflector: bright rings gone cloudy, the bulb in the middle, a crack across the glass
	var c: Vector2 = TorchNew.FACE_AT
	for y in range(400, 512):
		for x in 128:
			var d := Vector2(x + 0.5, y + 0.5) - c
			var r := d.length() / TorchNew.FACE_R
			var a := d.angle()
			var v := 4.6 + sin(a * 9.0) * 0.5 + (0.7 if int(r * 14.0) % 3 == 0 else 0.0) - smoothstep(0.75, 1.0, r) * 2.2
			var t := Palette.GUARD_LENS
			if r > 0.19:
				t = _tone(TIN, v)
				if _noise(Vector3(d.x, d.y, 9.0) * 0.001, 0.010) > 0.66:
					t = Palette.WALLPAPER_LIGHT
				elif v > 5.0:
					t = Palette.GUARD_LENS
			elif r > 0.15:
				t = Palette.FELT_BLACK
			if absf(d.y - d.x * 0.45 - 9.0 - sin(d.x * 0.25) * 1.5) < 0.6 and d.x > -8.0:
				t = TIN[2]
			img.set_pixel(x, y, t)
	# the switch plate: two rivets, a slot, rust; the button
	var o: Vector2 = TorchNew.PLATE_AT.position
	for y in range(400, 508):
		for x in range(132, 180):
			var q := Vector2(x, y) - o
			var n := _noise(Vector3(x, y, 0) * 0.001, 0.006)
			var t := _tone(TIN, 4.4 + (n - 0.5) * 3.0 - (1.8 if q.x < 3 or q.x > 36 or q.y < 3 or q.y > 72 else 0.0))
			if n > 0.68:
				t = Palette.RUST
			for rivet: Vector2 in [Vector2(20, 9), Vector2(20, 67)]:
				if q.distance_to(rivet) < 4.6:
					t = TIN[1] if q.distance_to(rivet) > 3.2 else TIN[5]
			if absf(q.x - 20) < 7 and q.y > 18 and q.y < 58:
				t = TIN[0]
			if q.y >= 78:   # the button, red once
				t = Palette.OXIDE_RED if n > 0.34 else TIN[5]
				if int(q.y) % 5 == 0:
					t = Palette.BRICK_SOOT
			img.set_pixel(x, y, t)
	for y in range(400, 512):
		for x in range(182, 206):
			img.set_pixel(x, y, [Palette.WOOL_DARK, Palette.BUM_PATCH_A, Palette.MUD][(x + y) % 3] if _noise(Vector3(x, y, 5) * 0.001, 0.008) > 0.35 else Palette.MUD)
	return img

static func _tin(x: int, y: int, z: float, turn: float, rng: RandomNumberGenerator) -> Color:
	var a := Vector3(cos(deg_to_rad(turn)) * 0.02, sin(deg_to_rad(turn)) * 0.02, z)
	var big := _noise(a, 0.026)
	var small := _noise(a, 0.0045, 1.0)
	var v := 4.1 + (big - 0.5) * 2.2 + (small - 0.5) * 1.4
	var seam := 9.0
	for s: float in [0.0780, -0.056, -0.059, -0.072, -0.075, -0.119, -0.1215]:
		seam = minf(seam, absf(z - s))
	var rust := small * 0.55 + big * 0.5 - seam * 60.0 - 0.42
	var enamel := z < 0.077 and z > -0.056 or z < -0.075 and z > -0.1190
	var grip := z < 0.070 and z > -0.012
	if z > -0.0165 and z < -0.0005:                          # black tape round the crack, its end coming loose
		var turnup := 0.0012 * sin(deg_to_rad(turn * 2.0)) + (0.003 if turn > 60 and turn < 100 else 0.0)
		if z > -0.0150 + turnup and z < -0.0015 + turnup:
			var t := 1.0 + (small - 0.5) * 2.4 + (1.3 if absf(z + 0.008 - turnup) < 0.0006 else 0.0)
			return [Palette.NEAR_BLACK, Palette.FELT_BLACK, Palette.STEEL_DARK][clampi(roundi(t), 0, 2)]
	if enamel:
		# worn through where the palm sits, at every edge and in long rubbed streaks
		var worn := small * 0.45 + big * 0.55 + smoothstep(0.006, 0.0, seam) * 0.32 + (0.05 if grip else 0.0)
		var streak := _noise(Vector3(a.x * 3.0, a.y * 3.0, z * 0.35), 0.012, 3.0) + (0.04 if grip else -0.03)
		if worn > 0.69 or streak > 0.84:
			v += 0.7
			if worn < 0.715 or streak > 0.84 and streak < 0.855:
				return Palette.OXIDE_RED                     # primer round the chip
			if rust > 0.02 and small > 0.6:
				return Palette.RUST
			return _tone(TIN, v)
		v = 1.8 + (big - 0.5) * 2.2 + (small - 0.5) * 1.3
		if z > -0.075 and int(turn / 15.0 + 0.5) % 2 == 0 and absf(fposmod(turn + 7.5, 15.0) - 7.5) < 1.7 and z < 0.066 and z > -0.050:
			v -= 1.3                                        # pressed grooves along the barrel
		if z < -0.075:
			v += 0.2
			if turn > 60.0 and turn < 170.0:                # a stamped price, half gone: numbers only
				var q := Vector2((turn - 78.0) / 5.6, (z + 0.090) / 0.0012)
				if _stamp(q) and small > 0.3:
					return Palette.WALLPAPER_LIGHT
		if rust > 0.24:
			return Palette.RUST if small < 0.7 else Palette.RUST_BRIGHT
		if seam > 0.0008:
			return _tone(ENAMEL, v)
	if z > 0.0785 or z < -0.059 and z > -0.072:             # knurled: cap and collar
		if int(turn / 7.5) % 2 == 0:
			v -= 1.7
	if z < -0.1215:                                          # the rim: turned grooves, chewed
		v += -0.3 - (1.7 if y % 7 == 0 else 0.0)
	if z > 0.0985:
		rust += 0.2
	if seam < 0.0008:
		return TIN[0] if small < 0.7 else Palette.RUST
	if rust > 0.13:
		return Palette.RUST_BRIGHT if small > 0.74 else (Palette.RUST if rust > 0.16 else Palette.BRICK_SOOT)
	return _tone(TIN, v)

# "1-40" in a 3 x 5 stencil, a cell a character pixel.
static func _stamp(q: Vector2) -> bool:
	const ROWS := ["010000001010111", "110000001010101", "010011101110101", "010000000010101", "111000000010111"]
	var c := Vector2i(floori(q.x), 4 - floori(q.y + 2.5))
	return c.y >= 0 and c.y < 5 and c.x >= 0 and c.x < 15 and ROWS[c.y][c.x] == "1"
