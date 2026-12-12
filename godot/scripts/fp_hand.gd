# Our own first-person hands, built from code (no model files, nothing licensed). Smooth, fairly realistic shapes (about 70 percent
# real): every finger, the thumb, the palm and the forearm is ONE swept tube with a radius profile and smooth normals, so the joints
# have no seams. One plain diffuse texture per part (skin, work-jacket sleeve, torch enamel), painted in code in palette colours.
#   - the RIGHT hand holds an old metal torch in a hammer fist (the grip is part of the model, so it cannot look broken): forearm
#     from the bottom right, back of the hand to the right, four fingers wrapped round the torch, the thumb flat along its top
#     toward the lens, the lens head sticking out in front of the fist.
#   - the LEFT hand is an open palm that slides up and pushes a door (push_door()).
# Drawn by player.gd on its own render layer (no wall clipping). Local axes: x right, y up, -z forward, origin at the eyes.
extends Node3D

# Where the torch sits in front of the eyes (metres): low in the bottom-right corner; and how it points (a little down, toward
# the middle). The fist is about 3 cm to the right of the torch axis.
const FIST_POS := Vector3(0.145, -0.145, -0.42)
const FIST_PITCH_DEG := -7.0
const FIST_YAW_DEG := 4.0
const SLIDE_DOWN := 0.30          # how far below the view the hands wait when not used
const SLIDE_SECONDS := 0.2
const PUSH_UP := 0.2
const PUSH_FORWARD := 0.45
const PUSH_BACK := 0.25
const PUSH_REACH := 0.13
# Palette colours (docs/MOODBOARD.md): friends' skin tones, guard coat, rust, wood, canvas, dark steel, old-bulb yellow.
const SKIN_LIGHT := "#9a7262"
const SKIN := "#8d7059"
const SKIN_DARK := "#7a5a47"
const CREASE := "#5e4034"
const SOOT := "#2e2620"
const COAT := "#4a4f3f"
const COAT_DARK := "#3a3d36"
const CANVAS := "#7a7260"
const WOOD := "#5a4632"
const RUST := "#5a3a26"
const ENAMEL := "#4f5a45"
const STEEL_DARK := "#2b2d27"
const STEEL := "#8f8d84"
const LENS := "#ffd98a"
const SIDES := 12

var _torch_hand: Node3D
var _push_hand: Node3D
var _lens_marker: Node3D
var _torch_on := true
var _torch_slide := 0.0           # 0 = up in view, 1 = down below the screen
var _push_t := -1.0               # seconds since the push started, -1 = not pushing
var _walk_amt := 0.0
var _walk_phase := 0.0
var _time := 0.0
var _rng := RandomNumberGenerator.new()
## true: build only the torch (fp_arms.gd uses it on the pack's arms); the hands are not built.
var torch_only := false
var _skin: StandardMaterial3D
var _sleeve: StandardMaterial3D
var _metal: StandardMaterial3D
var _lens_mat: StandardMaterial3D

func _ready() -> void:
	_rng.seed = 385
	_skin = _material(_skin_texture(256))
	_sleeve = _material(_sleeve_texture(128))
	_metal = _material(_torch_texture(128))
	_metal.albedo_color = Color(0.72, 0.72, 0.72)  # a bit darker: the enamel read too bright next to the room
	_lens_mat = StandardMaterial3D.new()
	_lens_mat.albedo_color = Color(LENS)
	_lens_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if torch_only:
		_build_torch(self)
		_lens_marker = Node3D.new()
		_lens_marker.position = Vector3(0.0, 0.0, -0.1157)
		add_child(_lens_marker)
		set_process(false)
		return
	_torch_hand = Node3D.new()
	_torch_hand.name = "TorchHand"
	add_child(_torch_hand)
	_build_torch_hand(_torch_hand)
	_lens_marker = Node3D.new()
	_lens_marker.position = Vector3(0.0, 0.0, -0.116)
	_torch_hand.add_child(_lens_marker)
	_push_hand = Node3D.new()
	_push_hand.name = "PushHand"
	add_child(_push_hand)
	_build_push_hand(_push_hand)
	_apply(0.0)

# --- public ---------------------------------------------------------------------------------------------------------------

func set_torch(on: bool) -> void:
	_torch_on = on

## The left hand pushes: slides up, pushes, slides back. Returns the time until the push has reached the door.
func push_door() -> float:
	_push_t = 0.0
	return PUSH_UP + PUSH_FORWARD

func lens_position() -> Vector3:
	return _lens_marker.global_position

## Walking sway: amount 0..1.2 and the bob phase (radians) from player.gd.
func set_walk(amount: float, phase: float) -> void:
	_walk_amt = amount
	_walk_phase = phase

func _process(delta: float) -> void:
	_time += delta
	_torch_slide = move_toward(_torch_slide, 0.0 if _torch_on else 1.0, delta / SLIDE_SECONDS)
	if _push_t >= 0.0:
		_push_t += delta
		if _push_t > PUSH_UP + PUSH_FORWARD + PUSH_BACK:
			_push_t = -1.0
	_apply(delta)

func _apply(_delta: float) -> void:
	var sway := Vector3(sin(_walk_phase) * 0.006, absf(sin(_walk_phase * 2.0)) * -0.006, 0.0) * _walk_amt
	sway += Vector3(sin(_time * 0.9) * 0.0012, sin(_time * 1.6) * 0.0016, 0.0)  # breathing
	var ease_s := _torch_slide * _torch_slide * (3.0 - 2.0 * _torch_slide)
	_torch_hand.position = FIST_POS + sway + Vector3(0.0, -SLIDE_DOWN * ease_s, 0.0)
	_torch_hand.rotation_degrees = Vector3(FIST_PITCH_DEG, FIST_YAW_DEG, 0.0)
	# Left hand: waits below the view, comes up, reaches forward, goes back.
	var up := 0.0
	var reach := 0.0
	if _push_t >= 0.0:
		if _push_t < PUSH_UP:
			up = _smooth(_push_t / PUSH_UP)
		elif _push_t < PUSH_UP + PUSH_FORWARD:
			up = 1.0
			reach = sin((_push_t - PUSH_UP) / PUSH_FORWARD * PI)  # there and back within the push
		else:
			up = 1.0 - _smooth((_push_t - PUSH_UP - PUSH_FORWARD) / PUSH_BACK)
	_push_hand.position = Vector3(-0.03, -0.17 - SLIDE_DOWN * (1.0 - up), -0.40 - PUSH_REACH * reach) + sway * 0.5
	_push_hand.visible = up > 0.001

func _smooth(t: float) -> float:
	t = clampf(t, 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)

# --- materials and textures: one plain diffuse map each, soft, linear filtering ---------------------------------------------

func _material(tex: Texture2D) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	m.roughness = 1.0
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

# Smooth value noise, `cells` cells across the texture, wrapping, smoothstep-interpolated.
func _noise(cells: int) -> Callable:
	var grid: Array[float] = []
	for i in cells * cells:
		grid.append(_rng.randf())
	return func(u: float, v: float) -> float:
		var fx: float = u * cells
		var fy: float = v * cells
		var x0: int = int(floor(fx)) % cells
		var y0: int = int(floor(fy)) % cells
		var x1: int = (x0 + 1) % cells
		var y1: int = (y0 + 1) % cells
		var tx: float = fx - floor(fx)
		var ty: float = fy - floor(fy)
		tx = tx * tx * (3.0 - 2.0 * tx)
		ty = ty * ty * (3.0 - 2.0 * ty)
		var a: float = lerpf(grid[y0 * cells + x0], grid[y0 * cells + x1], tx)
		var b: float = lerpf(grid[y1 * cells + x0], grid[y1 * cells + x1], tx)
		return lerpf(a, b, ty)

# Skin: warm tan with soft blotches, a few soft soot smears and dirt marks, thin soft creases where the finger joints are
# (v = 0.36 and 0.64 along a finger) and dirt at the tip (v > 0.92, under the nail).
func _skin_texture(n: int) -> Texture2D:
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	var big := _noise(4)
	var mid := _noise(9)
	var fine := _noise(32)
	for y in n:
		for x in n:
			var u := float(x) / n
			var v := float(y) / n
			var t: float = float(big.call(u, v)) * 0.6 + float(mid.call(u, v)) * 0.4
			var c := Color(SKIN_DARK).lerp(Color(SKIN), clampf(t * 1.6 - 0.1, 0.0, 1.0)).lerp(Color(SKIN_LIGHT), clampf((t - 0.62) * 2.0, 0.0, 0.7))
			c = c.lerp(Color(SOOT), clampf((float(mid.call(u * 1.3 + 0.4, v * 1.1)) - 0.62) * 3.0, 0.0, 0.55))  # soft soot smears
			c = c.lerp(Color(CREASE), clampf(1.0 - absf(v - 0.36) * 50.0, 0.0, 0.32) + clampf(1.0 - absf(v - 0.64) * 50.0, 0.0, 0.32))
			c = c.lerp(Color(SOOT), clampf((v - 0.9) * 8.0, 0.0, 0.7) * float(fine.call(u * 2.0, v)))  # dirt under the nail
			c = c.darkened((float(fine.call(u, v)) - 0.5) * 0.12)
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)

# Work jacket: guard-coat green, a faint twill weave, soft brown patches and oil stains, frayed pale threads at v > 0.9 (the cuff).
func _sleeve_texture(n: int) -> Texture2D:
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	var big := _noise(4)
	var fine := _noise(24)
	for y in n:
		for x in n:
			var u := float(x) / n
			var v := float(y) / n
			var twill := 1.0 + (0.025 if ((x + y) % 4) < 2 else -0.025)
			var c := Color(COAT_DARK).lerp(Color(COAT), clampf(float(big.call(u, v)) * 1.5, 0.0, 1.0)) * twill
			c = c.lerp(Color(WOOD), clampf((float(big.call(u + 0.5, v * 0.8 + 0.2)) - 0.62) * 3.0, 0.0, 0.7))
			c = c.lerp(Color(SOOT), clampf((float(big.call(u * 1.3, v * 1.9 + 0.5)) - 0.66) * 3.0, 0.0, 0.6))
			if v > 0.9:
				c = c.lerp(Color(CANVAS), clampf((v - 0.9) * 10.0, 0.0, 1.0) * (0.5 + float(fine.call(u, v)) * 0.5))
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)

# Old Soviet-style metal torch: faded green enamel chipped down to rust and bare metal (edges first), a dent shadow, a dark seam.
func _torch_texture(n: int) -> Texture2D:
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	var big := _noise(4)
	var fine := _noise(20)
	for y in n:
		for x in n:
			var u := float(x) / n
			var v := float(y) / n
			var c := Color(STEEL_DARK).lerp(Color(ENAMEL), clampf(float(big.call(u, v)) * 1.6, 0.0, 1.0))
			var chip: float = float(fine.call(u * 1.7, v * 1.4)) + (0.28 if (v < 0.1 or v > 0.9) else 0.0)
			c = c.lerp(Color(RUST), clampf((chip - 0.7) * 6.0, 0.0, 1.0))
			c = c.lerp(Color(STEEL), clampf((chip - 0.84) * 8.0, 0.0, 1.0))
			c = c.lerp(Color(STEEL_DARK), clampf(1.0 - absf(v - 0.5) * 60.0, 0.0, 0.7))
			c = c.darkened(clampf((float(big.call(u * 2.0 + 0.1, v * 2.0)) - 0.7) * 2.0, 0.0, 0.4))
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)

# --- geometry -----------------------------------------------------------------------------------------------------------------

# Collects triangles for one material. Sweeps give smooth vertex normals; winding follows Godot (clockwise seen from outside).
class Mesher:
	var st := SurfaceTool.new()
	var rng: RandomNumberGenerator
	func _init(r: RandomNumberGenerator) -> void:
		rng = r
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
	func tri(a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3, ua: Vector2, ub: Vector2, uc: Vector2) -> void:
		var g := (b - a).cross(c - a)
		if g.length_squared() < 1e-14:
			return
		# Right-hand normal along the shading normal = counter-clockwise from outside; Godot wants clockwise: swap.
		if g.dot(na + nb + nc) > 0.0:
			var tp := b
			b = c
			c = tp
			var tn := nb
			nb = nc
			nc = tn
			var tu := ub
			ub = uc
			uc = tu
		for tri_v in [[a, na, ua], [b, nb, ub], [c, nc, uc]]:
			st.set_normal(tri_v[1])
			st.set_uv(tri_v[2])
			st.add_vertex(tri_v[0])
	# A tube swept along `pts` (the path), with elliptical radii rx (toward `side`) and ry (across), one value per point.
	# Parallel-transport frames, smooth normals. Ends are closed with a fan.
	func sweep(pts: Array[Vector3], rx: Array[float], ry: Array[float], side: Vector3, sides: int, jit := 0.0003) -> void:
		var n := pts.size()
		var rings: Array = []
		var norms: Array = []
		var s1 := side
		for i in n:
			var t := (pts[mini(i + 1, n - 1)] - pts[maxi(i - 1, 0)]).normalized()
			s1 = (s1 - t * s1.dot(t)).normalized()
			if s1.length_squared() < 0.5:
				s1 = t.cross(Vector3.UP).normalized()
			var s2 := t.cross(s1).normalized()
			var ring: Array[Vector3] = []
			var nr: Array[Vector3] = []
			for k in sides:
				var ang := TAU * float(k) / sides
				var cs := cos(ang)
				var sn := sin(ang)
				ring.append(pts[i] + s1 * (cs * rx[i]) + s2 * (sn * ry[i]) + Vector3(rng.randf_range(-jit, jit), rng.randf_range(-jit, jit), rng.randf_range(-jit, jit)))
				nr.append((s1 * (cs * ry[i]) + s2 * (sn * rx[i])).normalized())
			rings.append(ring)
			norms.append(nr)
		for i in n - 1:
			for k in sides:
				var k2 := (k + 1) % sides
				var u0 := float(k) / sides
				var u1 := float(k + 1) / sides
				var v0 := float(i) / (n - 1)
				var v1 := float(i + 1) / (n - 1)
				tri(rings[i][k], rings[i][k2], rings[i + 1][k2], norms[i][k], norms[i][k2], norms[i + 1][k2], Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1))
				tri(rings[i][k], rings[i + 1][k2], rings[i + 1][k], norms[i][k], norms[i + 1][k2], norms[i + 1][k], Vector2(u0, v0), Vector2(u1, v1), Vector2(u0, v1))
		for end in [0, n - 1]:
			var dir: Vector3 = (pts[0] - pts[mini(1, n - 1)]) if end == 0 else (pts[n - 1] - pts[maxi(n - 2, 0)])
			dir = dir.normalized()
			for k in sides:
				var k2 := (k + 1) % sides
				var vv := 0.5
				tri(pts[end], rings[end][k], rings[end][k2], dir, dir, dir, Vector2(0.5, vv), Vector2(0.5, vv), Vector2(0.5, vv))
	func commit(mat: Material) -> MeshInstance3D:
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = mat
		return mi

# Catmull-Rom through the control points, `sub` samples per span; radii interpolated linearly. Returns [points, rx, ry].
static func _curve(ctrl: Array[Vector3], rx: Array[float], ry: Array[float], sub: int) -> Array:
	var pts: Array[Vector3] = []
	var ox: Array[float] = []
	var oy: Array[float] = []
	var n := ctrl.size()
	for i in n - 1:
		var p0 := ctrl[maxi(i - 1, 0)]
		var p1 := ctrl[i]
		var p2 := ctrl[i + 1]
		var p3 := ctrl[mini(i + 2, n - 1)]
		for s in sub:
			var t := float(s) / sub
			var t2 := t * t
			var t3 := t2 * t
			pts.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3))
			ox.append(lerpf(rx[i], rx[i + 1], t))
			oy.append(lerpf(ry[i], ry[i + 1], t))
	pts.append(ctrl[n - 1])
	ox.append(rx[n - 1])
	oy.append(ry[n - 1])
	return [pts, ox, oy]

# Add a smooth tube through control points. rx/ry: radii at the control points.
func _limb(m: Mesher, ctrl: Array[Vector3], rx: Array[float], ry: Array[float], side: Vector3, sub := 4, sides := SIDES) -> void:
	var c := _curve(ctrl, rx, ry, sub)
	m.sweep(c[0], c[1], c[2], side, sides)

func _v(a: Array) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for p in a:
		out.append(p)
	return out

func _f(a: Array) -> Array[float]:
	var out: Array[float] = []
	for p in a:
		out.append(p)
	return out

# The torch alone, in "grip space": axis along z, lens toward -z (the lens face at z = -0.116), middle near the origin.
func _build_torch(root: Node3D) -> void:
	var metal := Mesher.new(_rng)
	var lens := Mesher.new(_rng)
	# Torch: 3.5 cm body, a flared head with a lens that sticks out about 7 cm in front of the index finger, a dented tail cap.
	var r_t := 0.0175
	var t_pts := _v([Vector3(0, 0, 0.078), Vector3(0, 0, 0.074), Vector3(0, 0, 0.05), Vector3(0, 0, -0.045), Vector3(0, 0, -0.07),
		Vector3(0, 0, -0.09), Vector3(0, 0, -0.112), Vector3(0, 0, -0.1155)])
	var t_r := _f([0.003, r_t * 0.9, r_t, r_t * 0.98, r_t * 1.08, r_t * 1.5, r_t * 1.58, r_t * 1.58])
	metal.sweep(t_pts, t_r, t_r, Vector3.RIGHT, 14, 0.0004)
	lens.sweep(_v([Vector3(0, 0, -0.1157), Vector3(0, 0, -0.1160)]), _f([r_t * 1.4, r_t * 1.4]), _f([r_t * 1.4, r_t * 1.4]), Vector3.RIGHT, 14, 0.0)
	root.add_child(metal.commit(_metal))
	root.add_child(lens.commit(_lens_mat))

# The torch hand, in "grip space": the torch axis runs along z (lens toward -z), its middle near the origin; the fist is on the
# right (x > 0) with the knuckles up and the fingers wrapped over the top, down the left side and under the torch.
func _build_torch_hand(root: Node3D) -> void:
	var skin := Mesher.new(_rng)
	var sleeve := Mesher.new(_rng)
	var r_t := 0.0175
	_build_torch(root)
	# Back of the hand: a rounded block on the right of the torch, narrowing toward the wrist at the bottom.
	var palm := _curve(_v([Vector3(0.052, -0.066, 0.0), Vector3(0.050, -0.040, 0.0), Vector3(0.046, 0.0, 0.0), Vector3(0.044, 0.022, 0.0), Vector3(0.043, 0.034, 0.0), Vector3(0.043, 0.040, 0.0)]),
		_f([0.030, 0.040, 0.046, 0.045, 0.034, 0.010]), _f([0.018, 0.019, 0.019, 0.018, 0.014, 0.005]), 4)
	skin.sweep(palm[0], palm[1], palm[2], Vector3(0, 0, 1), SIDES, 0.0005)
	# Four fingers: index in front (toward the lens), pinky at the back. Each starts inside the palm at the knuckle, wraps over
	# the top, down the left side and under the torch. One smooth tube each, thinner toward the tip.
	var zs := [-0.030, -0.010, 0.010, 0.030]
	var radii := [0.0102, 0.0105, 0.0098, 0.0084]
	var wraps := [[78.0, -8.0, -78.0, -145.0, -190.0], [76.0, -10.0, -82.0, -150.0, -195.0],
		[74.0, -12.0, -84.0, -152.0, -197.0], [72.0, -14.0, -82.0, -146.0, -188.0]]
	for k in 4:
		var rf: float = r_t + radii[k] * 0.92
		var ctrl: Array[Vector3] = [Vector3(0.046, 0.026, zs[k])]  # the knuckle, inside the back of the hand
		var rr: Array[float] = [radii[k] * 1.25]
		var fall := [1.0, 0.98, 0.94, 0.9, 0.62]
		var i := 0
		for a in wraps[k]:
			var phi := deg_to_rad(a)
			ctrl.append(Vector3(rf * sin(phi), rf * cos(phi), zs[k]))
			rr.append(radii[k] * fall[i])
			i += 1
		_limb(skin, ctrl, rr, rr, Vector3(0, 0, 1), 4, 10)
	# Thumb: from the thumb base on the palm, forward along the very top of the torch toward the lens, lying flat on the index finger.
	var thumb := _curve(_v([Vector3(0.046, -0.018, -0.026), Vector3(0.036, 0.012, -0.036), Vector3(0.020, 0.040, -0.048),
		Vector3(0.008, 0.0475, -0.072), Vector3(0.004, 0.0465, -0.098)]), _f([0.0135, 0.0128, 0.0118, 0.0108, 0.0072]), _f([0.0125, 0.0115, 0.0108, 0.0098, 0.0066]), 4)
	skin.sweep(thumb[0], thumb[1], thumb[2], Vector3(0, 0, 1), 10, 0.0004)
	# Wrist and forearm go from the bottom of the palm toward the bottom right and the camera; the sleeve is thin and tapers.
	var w := Vector3(0.052, -0.066, 0.004)
	var d := Vector3(0.50, -0.52, 0.69).normalized()
	var fore := _curve(_v([w - d * 0.01, w + d * 0.03, w + d * 0.06]), _f([0.026, 0.028, 0.030]), _f([0.021, 0.023, 0.025]), 3)
	skin.sweep(fore[0], fore[1], fore[2], Vector3.UP, SIDES, 0.0004)
	var sl := _curve(_v([w + d * 0.04, w + d * 0.08, w + d * 0.3, w + d * 0.62]), _f([0.040, 0.041, 0.046, 0.054]), _f([0.036, 0.037, 0.041, 0.048]), 4)
	sleeve.sweep(sl[0], sl[1], sl[2], Vector3.UP, SIDES, 0.0014)
	# Frayed cuff: a few loose threads of cloth hang out of the sleeve's open end.
	var up := d.cross(Vector3.UP).normalized()
	var side := d.cross(up).normalized()
	for i in 7:
		var ang := TAU * float(i) / 7.0 + 0.4
		var dir := up * cos(ang) + side * sin(ang)
		var p0 := w + d * 0.04 + dir * 0.039
		var p1 := p0 - d * _rng.randf_range(0.012, 0.024) + dir * 0.002
		sleeve.sweep(_v([p0, p1]), _f([0.0035, 0.0018]), _f([0.0035, 0.0018]), up, 5, 0.0006)
	root.add_child(skin.commit(_skin))
	root.add_child(sleeve.commit(_sleeve))

# The left hand: an open palm facing forward (-z), fingers up and slightly apart, the thumb toward the middle (+x); the forearm
# goes down and back toward the bottom left.
func _build_push_hand(root: Node3D) -> void:
	var skin := Mesher.new(_rng)
	var sleeve := Mesher.new(_rng)
	var palm := _curve(_v([Vector3(0.0, -0.062, 0.0), Vector3(0.0, -0.02, 0.0), Vector3(0.0, 0.03, 0.0), Vector3(0.0, 0.044, 0.0)]),
		_f([0.030, 0.043, 0.045, 0.040]), _f([0.016, 0.0125, 0.0115, 0.009]), 4)
	skin.sweep(palm[0], palm[1], palm[2], Vector3.RIGHT, SIDES, 0.0004)
	var xs := [0.030, 0.010, -0.010, -0.029]             # index (nearest the thumb) .. pinky
	var lens_f := [0.078, 0.084, 0.076, 0.062]
	for k in 4:
		var total: float = lens_f[k]
		var tilt: float = 0.18 * (k - 1.5)                # fingers fan out a little
		var ctrl: Array[Vector3] = []
		var rr: Array[float] = []
		var rad := 0.0100 * (0.88 if k == 3 else 1.0)
		var prof := [1.15, 1.0, 0.95, 0.9, 0.6]
		for j in 5:
			var f := float(j) / 4.0
			ctrl.append(Vector3(xs[k] + tilt * f * total * 0.5, 0.036 + total * f, -0.004 * sin(f * PI) - 0.004 * f))  # a slight curl toward the viewer
			rr.append(rad * prof[j])
		_limb(skin, ctrl, rr, rr, Vector3.RIGHT, 3, 10)
	var thumb := _curve(_v([Vector3(0.036, -0.030, -0.002), Vector3(0.058, -0.010, -0.006), Vector3(0.074, 0.014, -0.010), Vector3(0.082, 0.036, -0.012)]),
		_f([0.014, 0.0125, 0.0112, 0.0085]), _f([0.012, 0.011, 0.0100, 0.0078]), 4)
	skin.sweep(thumb[0], thumb[1], thumb[2], Vector3(0, 0, 1), 10, 0.0004)
	var w := Vector3(0.0, -0.06, 0.0)
	var d := Vector3(-0.25, -0.62, 0.74).normalized()
	var fore := _curve(_v([w - d * 0.01, w + d * 0.03, w + d * 0.06]), _f([0.026, 0.028, 0.030]), _f([0.021, 0.023, 0.025]), 3)
	skin.sweep(fore[0], fore[1], fore[2], Vector3.RIGHT, SIDES, 0.0004)
	var sl := _curve(_v([w + d * 0.04, w + d * 0.08, w + d * 0.3, w + d * 0.62]), _f([0.040, 0.041, 0.046, 0.054]), _f([0.036, 0.037, 0.041, 0.048]), 4)
	sleeve.sweep(sl[0], sl[1], sl[2], Vector3.RIGHT, SIDES, 0.0014)
	root.add_child(skin.commit(_skin))
	root.add_child(sleeve.commit(_sleeve))
