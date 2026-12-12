# Our own first-person hands, built from code (no model files, nothing licensed): faceted low-poly boxes and tapered prisms
# with small generated textures (64 px, palette colours from docs/MOODBOARD.md, dirt and wear painted in, see PROP_STYLE_LESSONS.md).
#   - the RIGHT hand holds an old metal torch in a hammer fist (the grip is part of the model, so it cannot look broken):
#     the forearm comes from the bottom right, back of the hand to the right, four fingers wrapped round the torch (three
#     segments each, visible knuckles), the thumb along the top toward the lens. The lens points forward and a little down.
#   - the LEFT hand is a flat open palm that slides up and pushes a door (push_door()).
# Drawn by player.gd on its own render layer (no wall clipping). Local axes: x right, y up, -z forward, origin at the eyes.
extends Node3D

# Where the fist sits in front of the eyes (metres), and how the torch points: a little down and toward the middle.
const FIST_POS := Vector3(0.13, -0.12, -0.42)
const FIST_PITCH_DEG := -7.0
const FIST_YAW_DEG := 4.0
const SLIDE_DOWN := 0.30          # how far below the view the hands wait when not used
const SLIDE_SECONDS := 0.2
const PUSH_UP := 0.2
const PUSH_FORWARD := 0.45
const PUSH_BACK := 0.25
const PUSH_REACH := 0.13
# Palette colours (docs/MOODBOARD.md): skin tones of the friends and the worker, guard coat, rust, wood, canvas, dark steel.
const SKIN_RAMP := ["#3a2b24", "#5e4034", "#7a5a47", "#8d7059", "#9a7262"]
const SOOT := "#2e2620"
const SLEEVE_RAMP := ["#2b2d27", "#3a3d36", "#41463a", "#4a4f3f", "#5a4632", "#7a7260"]
const TORCH_RAMP := ["#14160f", "#2b2d27", "#4f5a45", "#5a3a26", "#8f8d84", "#a7adaf"]
const LENS := "#ffd98a"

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
var _skin: StandardMaterial3D
var _sleeve: StandardMaterial3D
var _metal: StandardMaterial3D
var _lens_mat: StandardMaterial3D

func _ready() -> void:
	_rng.seed = 385
	_skin = _material(_skin_texture())
	_sleeve = _material(_sleeve_texture())
	_metal = _material(_torch_texture())
	_lens_mat = StandardMaterial3D.new()
	_lens_mat.albedo_color = Color(LENS)
	_lens_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_torch_hand = Node3D.new()
	_torch_hand.name = "TorchHand"
	add_child(_torch_hand)
	_build_torch_hand(_torch_hand)
	_lens_marker = Node3D.new()
	_lens_marker.position = Vector3(0.0, 0.0, -0.092)
	_torch_hand.add_child(_lens_marker)
	_push_hand = Node3D.new()
	_push_hand.name = "PushHand"
	add_child(_push_hand)
	_build_push_hand(_push_hand)
	_apply(0.0)

# --- public ---------------------------------------------------------------------------------------------------------------

func set_torch(on: bool) -> void:
	_torch_on = on

## The left hand pushes: slides up, pushes, slides back. Returns the time it takes.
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
			var k := (_push_t - PUSH_UP) / PUSH_FORWARD
			reach = sin(k * PI)  # there and back within the push
		else:
			up = 1.0 - _smooth((_push_t - PUSH_UP - PUSH_FORWARD) / PUSH_BACK)
	_push_hand.position = Vector3(-0.04, -0.20 - SLIDE_DOWN * (1.0 - up), -0.40 - PUSH_REACH * reach) + sway * 0.5
	_push_hand.visible = up > 0.001

func _smooth(t: float) -> float:
	t = clampf(t, 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)

# --- materials and textures ---------------------------------------------------------------------------------------------------

func _material(tex: Texture2D) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.roughness = 1.0
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

func _snap(c: Color, ramp: Array) -> Color:
	var best := Color(ramp[0])
	var bd := 9.0
	for h in ramp:
		var r := Color(h)
		var d := (r.r - c.r) * (r.r - c.r) + (r.g - c.g) * (r.g - c.g) + (r.b - c.b) * (r.b - c.b)
		if d < bd:
			bd = d
			best = r
	return best

# Smooth value noise on a 64 px grid, `cells` cells across, wrapping.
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
		var a: float = lerpf(grid[y0 * cells + x0], grid[y0 * cells + x1], tx)
		var b: float = lerpf(grid[y1 * cells + x0], grid[y1 * cells + x1], tx)
		return lerpf(a, b, ty)

# Skin: tan, dirty. v runs along a finger or the forearm: dark creases at both ends (joints), dirt in the last rows (under the
# nail), soot smears and a few scratches. u runs around.
func _skin_texture() -> Texture2D:
	var n := 64
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	var big := _noise(5)
	var fine := _noise(16)
	for y in n:
		for x in n:
			var u := float(x) / n
			var v := float(y) / n
			var t: float = 0.42 + (float(big.call(u, v)) - 0.5) * 0.5 + (float(fine.call(u, v)) - 0.5) * 0.18
			var c := Color(SKIN_RAMP[clampi(int(t * 5.0), 0, 4)])
			var crease: bool = (v < 0.07 or v > 0.93) or (absf(v - 0.5) < 0.03 and float(fine.call(v, u)) > 0.45)
			if crease:
				c = Color(SKIN_RAMP[1])
			if v > 0.86 and float(fine.call(u * 2.0, v)) > 0.35:
				c = Color(SOOT)  # dirt under the nail
			if float(big.call(u * 1.7 + 0.3, v * 1.3)) > 0.62:
				c = c.lerp(Color(SOOT), 0.6)  # soot smear
			img.set_pixel(x, y, _snap(c, SKIN_RAMP + [SOOT]))
	for s in 6:  # scratches
		var sx := _rng.randi_range(0, n - 12)
		var sy := _rng.randi_range(0, n - 1)
		for k in _rng.randi_range(5, 11):
			img.set_pixel(sx + k, clampi(sy + k / 4, 0, n - 1), Color(SKIN_RAMP[3]).lightened(0.12))
	return ImageTexture.create_from_image(img)

# Work jacket: guard-coat green, twill weave, brown faded patches, oil stains, and a frayed cuff at v > 0.8.
func _sleeve_texture() -> Texture2D:
	var n := 64
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	var big := _noise(4)
	var fine := _noise(20)
	for y in n:
		for x in n:
			var u := float(x) / n
			var v := float(y) / n
			var twill := 1.0 if ((x + y) % 4) < 2 else 0.86
			var t: float = (0.45 + (float(big.call(u, v)) - 0.5) * 0.6) * twill + (float(fine.call(u, v)) - 0.5) * 0.15
			var c := Color(SLEEVE_RAMP[clampi(int(t * 4.0) + 1, 0, 3)])
			if float(big.call(u + 0.5, v * 0.8 + 0.2)) > 0.8:
				c = Color(SLEEVE_RAMP[4])  # faded brown patch
			if float(big.call(u * 1.3, v * 1.9 + 0.5)) > 0.78:
				c = Color(SOOT)              # oil / soot stain
			if v > 0.82:
				var h := float(((x * 73856093) ^ (y * 19349663)) & 1023) / 1023.0
				c = Color(SLEEVE_RAMP[5]) if h < 0.45 else (Color(SLEEVE_RAMP[0]) if h < 0.7 else c)  # frayed threads
			img.set_pixel(x, y, _snap(c, SLEEVE_RAMP + [SOOT]))
	return ImageTexture.create_from_image(img)

# Old Soviet-style metal torch: faded green enamel chipped to rust and bare metal, dented, with a worn bright ring at both ends.
func _torch_texture() -> Texture2D:
	var n := 64
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	var big := _noise(4)
	var fine := _noise(24)
	for y in n:
		for x in n:
			var u := float(x) / n
			var v := float(y) / n
			var t: float = 0.5 + (float(big.call(u, v)) - 0.5) * 0.5 + (float(fine.call(u, v)) - 0.5) * 0.15
			var c := Color(TORCH_RAMP[1 if t < 0.42 else 2])
			var chip: float = float(fine.call(u * 1.7, v * 1.4)) + (0.25 if (v < 0.12 or v > 0.88) else 0.0)  # edges chip first
			if chip > 0.72:
				c = Color(TORCH_RAMP[3])      # rust
			if chip > 0.86:
				c = Color(TORCH_RAMP[4])      # bare metal
			if absf(v - 0.5) < 0.012 and float(fine.call(v, u)) > 0.3:
				c = Color(TORCH_RAMP[0])      # seam
			if float(big.call(u * 2.0 + 0.1, v * 2.0)) > 0.78:
				c = c.darkened(0.35)          # dent shadow / grime
			img.set_pixel(x, y, _snap(c, TORCH_RAMP))
	return ImageTexture.create_from_image(img)

# --- geometry -----------------------------------------------------------------------------------------------------------------

# Collects triangles per material. Winding follows Godot (clockwise seen from outside), normals are explicit and flat.
class Mesher:
	var st := SurfaceTool.new()
	var rng: RandomNumberGenerator
	func _init(r: RandomNumberGenerator) -> void:
		rng = r
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
	func tri(a: Vector3, b: Vector3, c: Vector3, ua: Vector2, ub: Vector2, uc: Vector2, outward: Vector3) -> void:
		var n := (b - a).cross(c - a)
		if n.length_squared() < 1e-12:
			return
		n = n.normalized()
		# Right-hand normal pointing outward means counter-clockwise from outside: swap to get Godot's clockwise front face.
		if n.dot(outward) > 0.0:
			var tp := b
			b = c
			c = tp
			var tu := ub
			ub = uc
			uc = tu
			n = -n
		var nn := -n  # n now points inward (clockwise front): the explicit shading normal is the outward one
		for pair in [[a, ua], [b, ub], [c, uc]]:
			st.set_normal(nn)
			st.set_uv(pair[1])
			st.add_vertex(pair[0])
	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, outward: Vector3, uv0 := Vector2(0, 0), uv1 := Vector2(1, 1)) -> void:
		tri(a, b, c, Vector2(uv0.x, uv0.y), Vector2(uv1.x, uv0.y), Vector2(uv1.x, uv1.y), outward)
		tri(a, c, d, Vector2(uv0.x, uv0.y), Vector2(uv1.x, uv1.y), Vector2(uv0.x, uv1.y), outward)
	# Tapered prism from a to b (radius ra to rb, squashed by sq in its two cross directions), a little ragged.
	func tube(a: Vector3, b: Vector3, ra: float, rb: float, sides := 6, sq := Vector2.ONE, jit := 0.0015, cap_a := true, cap_b := true) -> void:
		var axis := (b - a).normalized()
		var ref := Vector3.UP if absf(axis.dot(Vector3.UP)) < 0.9 else Vector3.RIGHT
		var s1 := axis.cross(ref).normalized()
		var s2 := axis.cross(s1).normalized()
		var ring_a: Array[Vector3] = []
		var ring_b: Array[Vector3] = []
		for i in sides:
			var ang := TAU * float(i) / sides + 0.4
			var dir := s1 * cos(ang) * sq.x + s2 * sin(ang) * sq.y
			ring_a.append(a + dir * ra + Vector3(rng.randf_range(-jit, jit), rng.randf_range(-jit, jit), rng.randf_range(-jit, jit)))
			ring_b.append(b + dir * rb + Vector3(rng.randf_range(-jit, jit), rng.randf_range(-jit, jit), rng.randf_range(-jit, jit)))
		for i in sides:
			var j := (i + 1) % sides
			var mid := (ring_a[i] + ring_a[j] + ring_b[i] + ring_b[j]) * 0.25
			var centre := a.lerp(b, 0.5)
			var out := mid - centre
			out -= axis * out.dot(axis)
			quad(ring_a[i], ring_a[j], ring_b[j], ring_b[i], out, Vector2(float(i) / sides, 0), Vector2(float(i + 1) / sides, 1))
		if cap_a:
			for i in sides:
				tri(a, ring_a[i], ring_a[(i + 1) % sides], Vector2(0.5, 0.5), Vector2(0.5, 0.5), Vector2(0.5, 0.5), -axis)
		if cap_b:
			for i in sides:
				tri(b, ring_b[i], ring_b[(i + 1) % sides], Vector2(0.5, 0.5), Vector2(0.5, 0.5), Vector2(0.5, 0.5), axis)
	func box(centre: Vector3, size: Vector3, basis := Basis.IDENTITY, jit := 0.001) -> void:
		var h := size * 0.5
		var corners: Array[Vector3] = []
		for i in 8:
			var s := Vector3(1.0 if (i & 1) else -1.0, 1.0 if (i & 2) else -1.0, 1.0 if (i & 4) else -1.0)
			corners.append(centre + basis * (s * h) + Vector3(rng.randf_range(-jit, jit), rng.randf_range(-jit, jit), rng.randf_range(-jit, jit)))
		var faces := [[0, 1, 3, 2, Vector3(0, 0, -1)], [4, 6, 7, 5, Vector3(0, 0, 1)], [0, 2, 6, 4, Vector3(-1, 0, 0)],
			[1, 5, 7, 3, Vector3(1, 0, 0)], [0, 4, 5, 1, Vector3(0, -1, 0)], [2, 3, 7, 6, Vector3(0, 1, 0)]]
		for f in faces:
			quad(corners[f[0]], corners[f[1]], corners[f[2]], corners[f[3]], basis * (f[4] as Vector3))
	func commit(mat: Material) -> MeshInstance3D:
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = mat
		return mi

# The torch hand, in "grip space": the torch axis runs along z (lens toward -z), its middle at the origin; the fist is on the right
# (x > 0) with the knuckles up and the fingers wrapped over the top, down the left side and under the torch.
func _build_torch_hand(root: Node3D) -> void:
	var skin := Mesher.new(_rng)
	var sleeve := Mesher.new(_rng)
	var metal := Mesher.new(_rng)
	var lens := Mesher.new(_rng)
	# Torch: 3.5 cm body, flared head with a lens, dented tail cap. 18 cm long.
	var r_t := 0.0175
	metal.tube(Vector3(0, 0, 0.09), Vector3(0, 0, -0.048), r_t, r_t * 0.97, 8, Vector2(1.0, 1.0), 0.0006, true, false)
	metal.tube(Vector3(0, 0, -0.048), Vector3(0, 0, -0.07), r_t * 1.05, r_t * 1.45, 8, Vector2.ONE, 0.0005, false, false)
	metal.tube(Vector3(0, 0, -0.07), Vector3(0, 0, -0.09), r_t * 1.45, r_t * 1.5, 8, Vector2.ONE, 0.0006, false, true)
	metal.tube(Vector3(0, 0.0, 0.06), Vector3(0, 0.0, 0.066), r_t * 1.12, r_t * 1.12, 8, Vector2.ONE, 0.0004, true, true)  # tail ring
	lens.tube(Vector3(0, 0, -0.0903), Vector3(0, 0, -0.0912), r_t * 1.3, r_t * 1.3, 8, Vector2.ONE, 0.0, true, true)
	# Back of the hand: a block on the right of the torch, knuckle row on top, narrowing toward the wrist at the bottom.
	var palm_basis := Basis(Vector3.FORWARD, deg_to_rad(-8.0))
	skin.tube(Vector3(0.050, -0.056, 0.0), Vector3(0.045, 0.024, 0.0), 0.040, 0.046, 8, Vector2(1.0, 0.42), 0.0012, true, true)  # back of the hand
	# Four fingers: index in front (toward the lens), pinky at the back. Each wraps over the top, down the left side and under.
	var zs := [-0.030, -0.010, 0.010, 0.030]
	var radii := [0.0098, 0.0100, 0.0095, 0.0082]
	var wraps := [[75.0, -15.0, -85.0, -150.0, -192.0], [72.0, -18.0, -90.0, -155.0, -196.0],
		[70.0, -20.0, -92.0, -157.0, -198.0], [68.0, -22.0, -90.0, -150.0, -188.0]]
	for k in 4:
		var rf: float = r_t + radii[k] * 0.9
		var pts: Array[Vector3] = []
		for a in wraps[k]:
			var phi := deg_to_rad(a)
			pts.append(Vector3(rf * sin(phi), rf * cos(phi), zs[k]))
		for s in 4:
			var r0: float = radii[k] * (1.0 - 0.1 * s)
			var r1: float = radii[k] * (1.0 - 0.1 * (s + 1))
			skin.tube(pts[s], pts[s + 1], r0 * 1.06, r1 * 0.96, 8, Vector2(1.0, 0.9), 0.0007, s == 0, s == 3)  # fat at the joint, thinner at the end
	# Thumb: from the base of the thumb on the front-right of the palm, forward along the top of the torch toward the lens.
	var th: Array[Vector3] = [Vector3(0.040, 0.004, -0.030), Vector3(0.019, 0.044, -0.048), Vector3(0.006, 0.047, -0.088)]
	skin.tube(th[0], th[1], 0.0125, 0.0112, 8, Vector2(1.0, 0.9), 0.001, true, false)
	skin.tube(th[1], th[2], 0.0112, 0.0095, 8, Vector2(1.0, 0.9), 0.001, false, true)
	# Wrist and forearm go from the bottom of the palm toward the bottom right and the camera.
	var w := Vector3(0.050, -0.058, 0.004)
	var d := Vector3(0.50, -0.52, 0.69).normalized()
	skin.tube(w - d * 0.01, w + d * 0.045, 0.026, 0.028, 7, Vector2(1.0, 0.78), 0.001, true, false)
	sleeve.tube(w + d * 0.04, w + d * 0.62, 0.044, 0.056, 8, Vector2(1.0, 0.92), 0.0025, true, true)
	# Frayed cuff: loose bits of cloth stick out of the sleeve's open end.
	var cuff := w + d * 0.04
	var up := d.cross(Vector3.UP).normalized()
	var side := d.cross(up).normalized()
	var cuff_basis := Basis(up, side, d)
	for i in 9:
		var ang := TAU * float(i) / 9.0 + 0.3
		var dir := up * cos(ang) + side * sin(ang)
		var p := cuff + dir * 0.0445 + d * _rng.randf_range(-0.002, 0.008)
		sleeve.box(p, Vector3(0.007, 0.007, _rng.randf_range(0.012, 0.026)), cuff_basis.rotated(d, ang), 0.002)
	root.add_child(skin.commit(_skin))
	root.add_child(sleeve.commit(_sleeve))
	root.add_child(metal.commit(_metal))
	root.add_child(lens.commit(_lens_mat))

# The left hand: an open flat palm facing forward (-z), fingers up, the thumb toward the middle (+x); the forearm goes down and
# back toward the bottom left.
func _build_push_hand(root: Node3D) -> void:
	var skin := Mesher.new(_rng)
	var sleeve := Mesher.new(_rng)
	skin.box(Vector3(0, 0, 0), Vector3(0.086, 0.094, 0.022), Basis.IDENTITY, 0.0012)  # palm
	var xs := [0.030, 0.010, -0.010, -0.029]             # index (nearest the thumb) .. pinky
	var lens_f := [0.074, 0.080, 0.072, 0.058]
	for k in 4:
		var base := Vector3(xs[k], 0.047, 0.0)
		var total: float = lens_f[k]
		var segs := [total * 0.44, total * 0.31, total * 0.25]
		var y := base.y
		for s in 3:
			var r := 0.0098 * (1.0 - 0.1 * s) * (0.85 if k == 3 else 1.0)
			var a := Vector3(xs[k], y, 0.0)
			var b := Vector3(xs[k] + (0.002 * (k - 1.5)), y + segs[s], 0.0)
			skin.tube(a, b, r, r * 0.92, 6, Vector2(1.0, 0.85), 0.0008, s == 0, s == 2)
			y += segs[s]
	skin.tube(Vector3(0.040, -0.020, 0.002), Vector3(0.072, 0.010, 0.002), 0.0125, 0.0105, 6, Vector2(1.0, 0.85), 0.001, true, true)
	skin.tube(Vector3(0.072, 0.010, 0.002), Vector3(0.087, 0.038, 0.002), 0.0105, 0.0092, 6, Vector2(1.0, 0.85), 0.001, false, true)
	var w := Vector3(0.0, -0.05, 0.0)
	var d := Vector3(-0.25, -0.62, 0.74).normalized()
	skin.tube(w - d * 0.005, w + d * 0.05, 0.026, 0.028, 7, Vector2(1.0, 0.78), 0.001, true, false)
	sleeve.tube(w + d * 0.045, w + d * 0.62, 0.044, 0.056, 8, Vector2(1.0, 0.92), 0.0025, true, true)
	root.add_child(skin.commit(_skin))
	root.add_child(sleeve.commit(_sleeve))
