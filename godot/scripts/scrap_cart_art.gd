# The look of the scrap cart (#850): a home-welded two-wheeled handcart. Provisional (the art worker repaints it later).
# One mesh with vertex colours: every face is cut into small pieces and each corner gets its own wear, so rust, dirt and
# grey wood run over the whole object and nothing is one flat colour or a repeating tile. Forward is -Z, y 0 is the ground.
extends RefCounted

const PaletteScript := preload("res://scripts/palette.gd")

const BED_Y := 0.42        # top of the planks: the load lies here
const WHEEL_R := 0.28
const HANDLE := Vector3(0.0, 0.86, 0.74)
const WRECK_LEAN := 13.0   # degrees the wreck sags to the side that lost its wheel
const WRECK_RUST := 0.6    # how far the wreck's iron has gone over to rust

static func build() -> Node3D:
	var noise := _noise()
	var st := _tool()
	_bed(st, noise)
	_legs(st, noise, [-0.35, 0.35])
	_handle(st, noise)
	_axle(st, noise)
	for x: float in [-0.41, 0.41]:
		_wheel(st, noise, Vector3(x, WHEEL_R, 0.0))
	st.generate_normals()
	return _look(st)

# The wreck on the allotments (#852), the same parts: the left wheel off and lying beside it, the bed down on that side,
# a leg gone, the handle bent, weeds up through it, rust over everything.
static func build_wreck() -> Node3D:
	var noise := _noise()
	var out := _tool()
	# Everything on the axle leans round the hub of the wheel that is still on.
	var hub := Vector3(0.41, WHEEL_R, 0.0)
	var lean := Transform3D(Basis.IDENTITY, hub) * Transform3D(Basis(Vector3.BACK, deg_to_rad(WRECK_LEAN)), -hub)
	var st := _tool()
	_bed(st, noise, WRECK_RUST)
	_legs(st, noise, [0.35], WRECK_RUST)
	_axle(st, noise, WRECK_RUST)
	_wheel(st, noise, hub, WRECK_RUST)
	_add(out, st, lean)
	# The handle, bent over sideways and down at the grip.
	st = _tool()
	_handle(st, noise, WRECK_RUST)
	var mount := Vector3(0.0, 0.37, 0.46)
	_add(out, st, lean * Transform3D(Basis.IDENTITY, mount) * Transform3D(Basis(Vector3.RIGHT, deg_to_rad(28.0)) * Basis(Vector3.BACK, deg_to_rad(-14.0)), -mount))
	# The wheel that came off, flat in the grass.
	st = _tool()
	_wheel(st, noise, Vector3.ZERO, WRECK_RUST)
	_add(out, st, Transform3D(Basis(Vector3.UP, 0.4) * Basis(Vector3.BACK, deg_to_rad(86.0)), Vector3(-0.78, 0.07, 0.16)))
	st = _tool()
	_weeds(st, noise)
	_add(out, st, Transform3D.IDENTITY)
	return _look(out)

# A plank on a stake with a scrap of paper nailed to it, for the price of the repair (the words are a Label3D, plots_cart.gd).
# 0, 0 = the foot of the stake, the face looks to +z.
static func build_note() -> Node3D:
	var noise := _noise()
	var st := _tool()
	_beam(st, noise, Vector3(0, 0, -0.03), Vector3(0.02, 0.62, -0.03), 0.06, 0.05, PaletteScript.WOOD_DARK, PaletteScript.SOOT, 8)
	for i in 3:
		_beam(st, noise, Vector3(-0.30, 0.56 + i * 0.13, 0), Vector3(0.30, 0.565 + i * 0.13, 0), 0.03, 0.125, PaletteScript.WOOD, PaletteScript.FENCE_GREY, 12)
	for i in 4:
		_beam(st, noise, Vector3(-0.25, 0.59 + i * 0.09, 0.02), Vector3(0.25, 0.592 + i * 0.09, 0.02), 0.008, 0.09, PaletteScript.PAPER, PaletteScript.WALLPAPER, 14)
	st.generate_normals()
	return _look(st)

static func _noise() -> FastNoiseLite:
	var noise := FastNoiseLite.new()
	noise.seed = 850
	noise.frequency = 3.0
	return noise

static func _tool() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st

static func _add(out: SurfaceTool, part: SurfaceTool, at: Transform3D) -> void:
	part.generate_normals()
	out.append_from(part.commit(), 0, at)

static func _look(st: SurfaceTool) -> Node3D:
	var mesh := st.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 1.0
	mat.metallic_specular = 0.1
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := MeshInstance3D.new()
	mi.name = "Body"
	mi.mesh = mesh
	mi.material_override = mat
	var root := Node3D.new()
	root.name = "Look"
	root.add_child(mi)
	return root

# Plank bed, frame and lip.
static func _bed(st: SurfaceTool, noise: FastNoiseLite, rust := 0.0) -> void:
	var iron := PaletteScript.STEEL_DARK
	# Plank bed: five boards of uneven length, gaps between them.
	for i in 5:
		var x := -0.28 + i * 0.14
		var len_off := noise.get_noise_1d(i * 7.3) * 0.05
		_beam(st, noise, Vector3(x, BED_Y - 0.02, -0.66 + len_off), Vector3(x, BED_Y - 0.02, 0.44), 0.128, 0.035,
				PaletteScript.WOOD if i % 2 == 0 else PaletteScript.WOOD_DARK, PaletteScript.FENCE_GREY, 10, rust * 0.4)
	# Angle-iron frame under the planks and a low lip round the bed.
	for x: float in [-0.35, 0.35]:
		_beam(st, noise, Vector3(x, 0.37, -0.66), Vector3(x, 0.37, 0.48), 0.035, 0.05, iron, PaletteScript.RUST, 10, rust)
		_beam(st, noise, Vector3(x, 0.50, -0.66), Vector3(x, 0.50, 0.44), 0.02, 0.02, iron, PaletteScript.RUST_BRIGHT, 10, rust)
		for z: float in [-0.65, -0.1, 0.43]:
			_beam(st, noise, Vector3(x, 0.37, z), Vector3(x, 0.51, z), 0.025, 0.025, iron, PaletteScript.RUST, 2, rust)
	for z: float in [-0.65, 0.0, 0.46]:
		_beam(st, noise, Vector3(-0.36, 0.36, z), Vector3(0.36, 0.36, z), 0.04, 0.035, iron, PaletteScript.RUST, 8, rust)
	_beam(st, noise, Vector3(-0.36, 0.50, -0.65), Vector3(0.36, 0.50, -0.65), 0.02, 0.02, iron, PaletteScript.RUST_BRIGHT, 8, rust)

# The legs it rests on at the handle end.
static func _legs(st: SurfaceTool, noise: FastNoiseLite, xs: Array, rust := 0.0) -> void:
	for x: float in xs:
		_beam(st, noise, Vector3(x * 0.85, 0.37, 0.4), Vector3(x * 0.85, 0.0, 0.46), 0.03, 0.03, PaletteScript.STEEL_DARK, PaletteScript.RUST, 5, rust)

# The wire handle: two bent rods up from the frame and the grip across.
static func _handle(st: SurfaceTool, noise: FastNoiseLite, rust := 0.0) -> void:
	var iron := PaletteScript.STEEL_DARK
	for x: float in [-0.3, 0.3]:
		_beam(st, noise, Vector3(x, 0.37, 0.46), Vector3(x, 0.62, 0.66), 0.022, 0.022, iron, PaletteScript.RUST, 5, rust)
		_beam(st, noise, Vector3(x, 0.62, 0.66), Vector3(x, HANDLE.y, HANDLE.z), 0.022, 0.022, iron, PaletteScript.RUST, 5, rust)
	_beam(st, noise, Vector3(-0.32, HANDLE.y, HANDLE.z), Vector3(0.32, HANDLE.y, HANDLE.z), 0.03, 0.03,
			PaletteScript.WOOD_DARK, PaletteScript.SOOT, 8, rust * 0.4)

static func _axle(st: SurfaceTool, noise: FastNoiseLite, rust := 0.0) -> void:
	_beam(st, noise, Vector3(-0.42, WHEEL_R, 0.0), Vector3(0.42, WHEEL_R, 0.0), 0.028, 0.028, PaletteScript.STEEL_DARK, PaletteScript.RUST, 8, rust)

# A bicycle wheel round `c`: tyre, rim, spokes, hub.
static func _wheel(st: SurfaceTool, noise: FastNoiseLite, c: Vector3, rust := 0.0) -> void:
	for k in 16:
		var a := TAU * k / 16.0
		var b := TAU * (k + 1) / 16.0
		var da := Vector3(0, sin(a), cos(a))
		var db := Vector3(0, sin(b), cos(b))
		_beam(st, noise, c + da * (WHEEL_R - 0.022), c + db * (WHEEL_R - 0.022), 0.045, 0.044, PaletteScript.SOOT, PaletteScript.DIRT, 1, rust * 0.3)
		_beam(st, noise, c + da * (WHEEL_R - 0.052), c + db * (WHEEL_R - 0.052), 0.028, 0.018, PaletteScript.CONCRETE_DARK, PaletteScript.RUST, 1, rust)
		if k % 2 == 0:
			_beam(st, noise, c, c + da * (WHEEL_R - 0.055), 0.008, 0.008, PaletteScript.CONCRETE, PaletteScript.RUST, 2, rust)
	_beam(st, noise, c - Vector3(0.04, 0, 0), c + Vector3(0.04, 0, 0), 0.07, 0.07, PaletteScript.STEEL_DARK, PaletteScript.RUST_BRIGHT, 2, rust)

# Dead and dying grass stems in tufts round the wreck and through its planks.
static func _weeds(st: SurfaceTool, noise: FastNoiseLite) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 852
	for tuft: Vector2 in [Vector2(-0.45, -0.55), Vector2(-0.62, 0.42), Vector2(-0.1, -0.2), Vector2(0.07, 0.25), Vector2(0.55, -0.35),
			Vector2(0.45, 0.55), Vector2(-0.95, 0.3), Vector2(-0.2, 0.78), Vector2(0.1, -0.8), Vector2(-0.75, -0.2)]:
		for i in 9:
			var foot := Vector3(tuft.x + rng.randf_range(-0.09, 0.09), 0.0, tuft.y + rng.randf_range(-0.09, 0.09))
			var tip := foot + Vector3(rng.randf_range(-0.14, 0.14), rng.randf_range(0.18, 0.55), rng.randf_range(-0.14, 0.14))
			var green: Color = [PaletteScript.GRASS_DULL, PaletteScript.GRASS_DARK, PaletteScript.GRASS_LIGHT][i % 3]
			_beam(st, noise, foot, tip, 0.014, 0.003, green, PaletteScript.WALLPAPER_DARK, 3)

# A square bar from a to b (w across, h the other way), cut in `n` pieces so the wear can change along it.
static func _beam(st: SurfaceTool, noise: FastNoiseLite, a: Vector3, b: Vector3, w: float, h: float, base: Color, wear: Color, n: int, rust := 0.0) -> void:
	var d := (b - a).normalized()
	var side := d.cross(Vector3.UP)
	side = side.normalized() if side.length() > 0.01 else Vector3.RIGHT
	var up := side.cross(d).normalized()
	var ring := [side * w * 0.5 + up * h * 0.5, -side * w * 0.5 + up * h * 0.5, -side * w * 0.5 - up * h * 0.5, side * w * 0.5 - up * h * 0.5]
	for i in n:
		var p := a.lerp(b, float(i) / n)
		var q := a.lerp(b, float(i + 1) / n)
		for j in 4:
			var u: Vector3 = ring[j]
			var v: Vector3 = ring[(j + 1) % 4]
			for pt: Vector3 in [p + u, q + u, q + v, p + u, q + v, p + v]:
				_vertex(st, noise, pt, base, wear, rust)
	for end: Vector3 in [a, b]:
		for pt: Vector3 in [end + ring[0], end + ring[1], end + ring[2], end + ring[0], end + ring[2], end + ring[3]]:
			_vertex(st, noise, pt, base, wear, rust)

static func _vertex(st: SurfaceTool, noise: FastNoiseLite, p: Vector3, base: Color, wear: Color, rust: float) -> void:
	var c := base.lerp(wear, clampf(noise.get_noise_3dv(p * 2.0) * 1.8, 0.0, 0.85))
	c = c.lerp(PaletteScript.RUST, rust * clampf(0.75 + noise.get_noise_3dv(p * 5.0) * 1.5, 0.3, 1.0))
	c = c.lerp(PaletteScript.DIRT, clampf((0.3 - p.y) * 1.6, 0.0, 0.5))   # mud from the road
	var shade := 1.0 + noise.get_noise_3dv(p * 9.0 + Vector3(11, 3, 7)) * 0.35
	st.set_color(Color(c.r * shade, c.g * shade, c.b * shade))
	st.add_vertex(p)
