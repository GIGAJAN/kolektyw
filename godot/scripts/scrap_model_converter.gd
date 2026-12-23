# The catalytic converter at the anvil (#865): whole it is the very can you carried home (the bag's model), opened it is
# the two halves of the shell with the grey ceramic core knocked out in lumps and crumbs. Apart from scrap_model.gd so the
# anvil's own art can change without touching it. Metres; a thing stands on y = 0 at its own origin.
extends RefCounted

const M := preload("res://scripts/dismantle_model.gd")
const Items := preload("res://scripts/bag_sack_items.gd")

const ITEM := "catalytic_converter"
# (radius, x along the can) of the shell, as bag_sack_items.gd draws it: fat, pushed in in the middle, narrowing to the pipes.
const PROFILE := [[0.03, -0.17], [0.07, -0.14], [0.085, -0.1], [0.086, -0.04], [0.072, 0.01], [0.085, 0.06], [0.084, 0.11], [0.068, 0.14], [0.03, 0.17]]
const FLAT := 0.65

static func whole(parent: Node3D) -> Node3D:
	var n := M.node(parent)
	var mi := MeshInstance3D.new()
	mi.mesh = Items.mesh_of(ITEM)
	mi.material_override = Items.material()
	mi.scale = Vector3.ONE * 0.9
	n.add_child(mi)
	return n

# The ones waiting to be broken open, two at most to be seen.
static func heap(parent: Node3D, count: int) -> Node3D:
	var n := M.node(parent)
	for i in mini(count, 2):
		var can := whole(n)
		can.scale = Vector3.ONE * 0.75
		can.position = Vector3(i * 0.05 - 0.02, 0.0, -i * 0.11)
		can.rotation.y = i * 0.4 - 0.15
	return n

static func opened(parent: Node3D) -> Node3D:
	var n := M.node(parent)
	# the lower half stays on the face, its mouth up; the upper one is flung back, inside showing
	var low := _half(n, false)
	low.position = Vector3(-0.02, 0.054, 0.015)
	var lid := _half(n, true)
	lid.position = Vector3(0.0, 0.035, -0.13)
	lid.rotation = Vector3(-0.7, 0.18, 0.0)
	var core := M.mat(Palette.CONCRETE_LIGHT, Palette.LEAD_GREY, 0.8)
	var dark := M.mat(Palette.LEAD_GREY, Palette.SOOT, 0.7)
	# the big broken lumps of the honeycomb, knocked out towards you
	var lumps := [[Vector3(0.07, 0.036, 0.05), Vector3(-0.11, 0.02, 0.06), 0.5], [Vector3(0.055, 0.045, 0.045), Vector3(0.02, 0.024, 0.075), -0.7],
		[Vector3(0.04, 0.03, 0.04), Vector3(0.1, 0.016, 0.055), 1.1], [Vector3(0.06, 0.035, 0.05), Vector3(-0.03, 0.03, 0.01), 0.15]]
	for l: Array in lumps:
		var size: Vector3 = l[0]
		var b := M.box(n, size, l[1], core)
		b.rotation = Vector3(float(l[2]) * 0.25, l[2], float(l[2]) * 0.15)
		for row in 3:  # the dark channels of the honeycomb on its broken face
			M.box(b, Vector3(size.x * 0.8, size.y * 0.1, 0.002), Vector3(0, (row - 1) * size.y * 0.28, size.z * 0.5 + 0.001), dark)
	var rng := RandomNumberGenerator.new()
	rng.seed = 865
	for i in 60:  # crumbs over the face, and the ones that went to the floor
		var on_floor := i >= 40
		var at := Vector3(rng.randf_range(-0.2, 0.17), 0.004, rng.randf_range(0.0, 0.075))
		if on_floor:
			at = Vector3(rng.randf_range(-0.25, 0.3), -0.55 + 0.005, rng.randf_range(0.18, 0.34))
		var s := rng.randf_range(0.006, 0.016)
		M.box(n, Vector3(s, s * 0.7, s), at, core if i % 3 != 0 else dark).rotation.y = rng.randf() * TAU
	return n

# Half the shell, split along the seam: a trough open upwards, rusty outside and scorched inside, with its pipe stubs.
static func _half(parent: Node3D, upper: bool) -> Node3D:
	var n := M.node(parent)
	for side in 2:  # 0 the outside, 1 the inside
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var shrink := 1.0 if side == 0 else 0.9
		for i in PROFILE.size() - 1:
			for k in 6:
				var quad := [[i, k], [i + 1, k], [i + 1, k + 1], [i, k], [i + 1, k + 1], [i, k + 1]]
				if side == 1:
					quad.reverse()
				for c: Array in quad:
					var r := float(PROFILE[c[0]][0]) * shrink
					var a := PI * float(c[1]) / 6.0
					st.set_uv(Vector2(float(c[0]) / 3.0, float(c[1]) / 6.0))
					st.add_vertex(Vector3(PROFILE[c[0]][1], -sin(a) * r * FLAT, cos(a) * r))
		st.generate_normals()
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		var skin := M.mat(Palette.RUST, Palette.STEEL_DARK, 0.7, 0.3) if side == 0 else M.mat(Palette.SOOT, Palette.RUST, 0.7)
		var both := skin.duplicate() as StandardMaterial3D
		both.cull_mode = BaseMaterial3D.CULL_DISABLED
		mi.material_override = both
		n.add_child(mi)
	var seam := M.mat(Palette.RUST_BRIGHT, Palette.SOOT, 0.6, 0.4)  # the cut edges, bright where the torch went
	for i in PROFILE.size() - 1:
		var from := Vector2(PROFILE[i][1], PROFILE[i][0])
		var to := Vector2(PROFILE[i + 1][1], PROFILE[i + 1][0])
		for s: float in [-1.0, 1.0]:
			var edge := M.box(n, Vector3(from.distance_to(to), 0.006, 0.006), Vector3((from.x + to.x) * 0.5, 0, s * (from.y + to.y) * 0.5), seam)
			edge.rotation.y = -atan2(s * (to.y - from.y), to.x - from.x)
	if not upper:
		for s: float in [-1.0, 1.0]:
			M.drum(n, 0.024, 0.075, Vector3(s * 0.2, -0.01, 0), M.mat(Palette.RUST, Palette.SOOT, 0.6, 0.3), -1.0, 7).rotation.z = PI * 0.5
	return n
