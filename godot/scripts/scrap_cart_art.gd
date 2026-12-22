# The look of the scrap cart (#850): a home-welded two-wheeled handcart. Provisional (the art worker repaints it later).
# One mesh with vertex colours: every face is cut into small pieces and each corner gets its own wear, so rust, dirt and
# grey wood run over the whole object and nothing is one flat colour or a repeating tile. Forward is -Z, y 0 is the ground.
extends RefCounted

const PaletteScript := preload("res://scripts/palette.gd")

const BED_Y := 0.42        # top of the planks: the load lies here
const WHEEL_R := 0.28
const HANDLE := Vector3(0.0, 0.86, 0.74)

static func build() -> Node3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var noise := FastNoiseLite.new()
	noise.seed = 850
	noise.frequency = 3.0
	var iron := PaletteScript.STEEL_DARK
	# Plank bed: five boards of uneven length, gaps between them.
	for i in 5:
		var x := -0.28 + i * 0.14
		var len_off := noise.get_noise_1d(i * 7.3) * 0.05
		_beam(st, noise, Vector3(x, BED_Y - 0.02, -0.66 + len_off), Vector3(x, BED_Y - 0.02, 0.44), 0.128, 0.035,
				PaletteScript.WOOD if i % 2 == 0 else PaletteScript.WOOD_DARK, PaletteScript.FENCE_GREY, 10)
	# Angle-iron frame under the planks, a low lip round the bed, the legs it rests on at the handle end.
	for x: float in [-0.35, 0.35]:
		_beam(st, noise, Vector3(x, 0.37, -0.66), Vector3(x, 0.37, 0.48), 0.035, 0.05, iron, PaletteScript.RUST, 10)
		_beam(st, noise, Vector3(x, 0.50, -0.66), Vector3(x, 0.50, 0.44), 0.02, 0.02, iron, PaletteScript.RUST_BRIGHT, 10)
		for z: float in [-0.65, -0.1, 0.43]:
			_beam(st, noise, Vector3(x, 0.37, z), Vector3(x, 0.51, z), 0.025, 0.025, iron, PaletteScript.RUST, 2)
		_beam(st, noise, Vector3(x * 0.85, 0.37, 0.4), Vector3(x * 0.85, 0.0, 0.46), 0.03, 0.03, iron, PaletteScript.RUST, 5)
	for z: float in [-0.65, 0.0, 0.46]:
		_beam(st, noise, Vector3(-0.36, 0.36, z), Vector3(0.36, 0.36, z), 0.04, 0.035, iron, PaletteScript.RUST, 8)
	_beam(st, noise, Vector3(-0.36, 0.50, -0.65), Vector3(0.36, 0.50, -0.65), 0.02, 0.02, iron, PaletteScript.RUST_BRIGHT, 8)
	# The wire handle: two bent rods up from the frame and the grip across.
	for x: float in [-0.3, 0.3]:
		_beam(st, noise, Vector3(x, 0.37, 0.46), Vector3(x, 0.62, 0.66), 0.022, 0.022, iron, PaletteScript.RUST, 5)
		_beam(st, noise, Vector3(x, 0.62, 0.66), Vector3(x, HANDLE.y, HANDLE.z), 0.022, 0.022, iron, PaletteScript.RUST, 5)
	_beam(st, noise, Vector3(-0.32, HANDLE.y, HANDLE.z), Vector3(0.32, HANDLE.y, HANDLE.z), 0.03, 0.03,
			PaletteScript.WOOD_DARK, PaletteScript.SOOT, 8)
	# Axle and two bicycle wheels: tyre, rim, spokes, hub.
	_beam(st, noise, Vector3(-0.42, WHEEL_R, 0.0), Vector3(0.42, WHEEL_R, 0.0), 0.028, 0.028, iron, PaletteScript.RUST, 8)
	for x: float in [-0.41, 0.41]:
		var c := Vector3(x, WHEEL_R, 0.0)
		for k in 16:
			var a := TAU * k / 16.0
			var b := TAU * (k + 1) / 16.0
			var da := Vector3(0, sin(a), cos(a))
			var db := Vector3(0, sin(b), cos(b))
			_beam(st, noise, c + da * (WHEEL_R - 0.022), c + db * (WHEEL_R - 0.022), 0.045, 0.044, PaletteScript.SOOT, PaletteScript.DIRT, 1)
			_beam(st, noise, c + da * (WHEEL_R - 0.052), c + db * (WHEEL_R - 0.052), 0.028, 0.018, PaletteScript.CONCRETE_DARK, PaletteScript.RUST, 1)
			if k % 2 == 0:
				_beam(st, noise, c, c + da * (WHEEL_R - 0.055), 0.008, 0.008, PaletteScript.CONCRETE, PaletteScript.RUST, 2)
		_beam(st, noise, c - Vector3(0.04, 0, 0), c + Vector3(0.04, 0, 0), 0.07, 0.07, iron, PaletteScript.RUST_BRIGHT, 2)
	st.generate_normals()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 1.0
	mat.metallic_specular = 0.1
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := MeshInstance3D.new()
	mi.name = "Body"
	mi.mesh = st.commit()
	mi.material_override = mat
	var root := Node3D.new()
	root.name = "Look"
	root.add_child(mi)
	return root

# A square bar from a to b (w across, h the other way), cut in `n` pieces so the wear can change along it.
static func _beam(st: SurfaceTool, noise: FastNoiseLite, a: Vector3, b: Vector3, w: float, h: float, base: Color, wear: Color, n: int) -> void:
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
				_vertex(st, noise, pt, base, wear)
	for end: Vector3 in [a, b]:
		for pt: Vector3 in [end + ring[0], end + ring[1], end + ring[2], end + ring[0], end + ring[2], end + ring[3]]:
			_vertex(st, noise, pt, base, wear)

static func _vertex(st: SurfaceTool, noise: FastNoiseLite, p: Vector3, base: Color, wear: Color) -> void:
	var c := base.lerp(wear, clampf(noise.get_noise_3dv(p * 2.0) * 1.8, 0.0, 0.85))
	c = c.lerp(PaletteScript.DIRT, clampf((0.3 - p.y) * 1.6, 0.0, 0.5))   # mud from the road
	var shade := 1.0 + noise.get_noise_3dv(p * 9.0 + Vector3(11, 3, 7)) * 0.35
	st.set_color(Color(c.r * shade, c.g * shade, c.b * shade))
	st.add_vertex(p)
