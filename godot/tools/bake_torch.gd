# Paints the picture of the hand torch (#837), hard pixels, palette colours only, nothing mixed, seeded:
#   godot --headless --path godot -s res://tools/bake_torch.gd ; then --import   (test/torch_hand_test.gd compares with a fresh bake)
#   - materials/torch/torch.png (256 x 512): round the torch from left to right, cap at the top, rim at the bottom of the body; below that
#     the reflector, the switch plate with its button, and the cord (scripts/fp_torch_mesh.gd says where).
extends SceneTree

const TorchMesh := preload("res://scripts/fp_torch_mesh.gd")

static var _n := FastNoiseLite.new()

func _initialize() -> void:
	var img := torch()
	img.save_png(ProjectSettings.globalize_path(TorchMesh.SHEET))
	print("BAKED %s: %d x %d, %d colours" % [TorchMesh.SHEET, img.get_width(), img.get_height(), colours(img)])
	quit()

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

const TIN: Array[Color] = [Palette.NEAR_BLACK, Palette.FELT_BLACK, Palette.STEEL_DARK, Palette.CONCRETE_DARK, Palette.GUARD_TORCH, Palette.GUARD_CUFF_STEEL, Palette.ALUMINIUM]
const ENAMEL: Array[Color] = [Palette.FELT_BLACK, Palette.OIL_GREEN_DARK, Palette.GUARD_GREEN_DARK, Palette.LOCO_GREEN, Palette.LAMPERIA_GREEN]

static func torch() -> Image:
	_n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_n.seed = 1986
	_n.frequency = 1.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 1986
	var w := int(TorchMesh.SIZE.x)
	var img := Image.create_empty(w, int(TorchMesh.SIZE.y), false, Image.FORMAT_RGBA8)
	img.fill(Color(TIN[2], 1.0))
	var first: float = TorchMesh.PROFILE[0][0]
	var last: float = TorchMesh.PROFILE[-1][0]
	for y in int(TorchMesh.BODY_PX):
		var z := first - (y - 10.0) / (TorchMesh.BODY_PX - 12.0) * (first - last)
		for x in w:
			img.set_pixel(x, y, _tin(x, y, z, x * 360.0 / w, rng))
	for i in 60:   # scratches: along the barrel from the pocket, across the rim from concrete
		var rim := i % 3 == 0
		var p := Vector2(rng.randf() * w, rng.randf_range(312, 390) if rim else rng.randf_range(80, 300))
		var d := Vector2.from_angle(rng.randf_range(-0.5, 0.5) if rim else rng.randf_range(1.2, 1.9))
		for k in rng.randi_range(4, 16):
			var q := p + d * k
			img.set_pixel(posmod(int(q.x), w), clampi(int(q.y), 0, int(TorchMesh.BODY_PX) - 1), TIN[6] if i % 4 else TIN[1])
	# the reflector: bright rings gone cloudy, the bulb in the middle, a crack across the glass
	var c: Vector2 = TorchMesh.FACE_AT
	for y in range(400, 512):
		for x in 128:
			var d := Vector2(x + 0.5, y + 0.5) - c
			var r := d.length() / TorchMesh.FACE_R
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
	var o: Vector2 = TorchMesh.PLATE_AT.position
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
