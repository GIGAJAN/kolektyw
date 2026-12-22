# The body of the hand torch (#837): a cheap 1990s tin torch, nickel over sheet steel, dented by falls. One turned shape, one picture
# (materials/torch/torch.png, painted by tools/make_arms_texture.gd: u round it, v from the butt to the lens). Used by fp_hand.gd
# (_build_torch) in its units: the axis is z, the lens looks along -z, barrel radius R; scripts/torch.gd scales it to the fist.
extends RefCounted

const SHEET := "res://materials/torch/torch.png"
const R := 0.0175
const SIDES := 16
# From the butt to the lens: [z, radius as a share of R, where on the picture (0..1)]. Between the caps never thicker than R: the fist is there.
const PROFILE := [[0.066, 0.0, 0.0], [0.066, 0.62, 0.06], [0.0635, 0.93, 0.1], [0.0615, 1.0, 0.11], [0.047, 1.0, 0.19], [0.046, 0.93, 0.2],
	[0.042, 0.93, 0.23], [0.020, 0.95, 0.42], [-0.020, 0.95, 0.60], [-0.048, 0.95, 0.72], [-0.052, 1.12, 0.735], [-0.058, 1.15, 0.76], [-0.078, 1.72, 0.85],
	[-0.092, 1.80, 0.91], [-0.094, 1.98, 0.92], [-0.112, 1.98, 0.975], [-0.1155, 1.86, 0.99], [-0.1155, 1.62, 1.0]]
# Dents: [z, turn 0..1, size, how deep, both as a share of R]: one in the butt cap, one long one in the barrel, one in the rim of the head.
const DENTS := [[0.057, 0.30, 0.55, 0.2], [0.032, 0.16, 0.6, 0.16], [-0.103, 0.24, 1.0, 0.3], [-0.080, 0.55, 0.9, 0.25]]

static func body() -> MeshInstance3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load(SHEET) as Texture2D
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	mat.roughness = 0.85
	mat.metallic_specular = 0.2
	var m := MeshInstance3D.new()
	m.name = "Body"
	m.mesh = _mesh()
	m.material_override = mat
	return m

## The glass, seen only by whoever looks into the beam.
static func glass() -> MeshInstance3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Palette.TORCH_BULB
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in range(1, SIDES - 1):
		for k: int in [0, j, j + 1]:
			var a := TAU * k / SIDES
			st.set_normal(Vector3.FORWARD)
			st.add_vertex(Vector3(cos(a), sin(a), 0.0) * R * 1.62 + Vector3(0, 0, -0.1145))
	var m := MeshInstance3D.new()
	m.name = "Glass"
	m.mesh = st.commit()
	m.material_override = mat
	return m

static func _point(i: int, j: int) -> Vector3:
	var a := TAU * j / SIDES
	var r: float = float(PROFILE[i][1])
	var p := Vector3(cos(a) * r, sin(a) * r, float(PROFILE[i][0]) / R)
	for d: Array in DENTS:
		var b := TAU * float(d[1])
		var at := Vector3(cos(b) * r, sin(b) * r, float(d[0]) / R)
		var k := maxf(0.0, 1.0 - p.distance_to(at) / float(d[2]))
		p -= Vector3(cos(a), sin(a), 0.0) * float(d[3]) * k * minf(r, 1.0)
	return p * R

static func _mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in PROFILE.size() - 1:
		for j in SIDES:
			var c := [[i, j], [i, j + 1], [i + 1, j + 1], [i, j], [i + 1, j + 1], [i + 1, j]]
			for t in 2:
				if i == 0 and t == 0:
					continue   # the middle of the butt is one point
				for k in 3:
					var v: Array = c[t * 3 + k]
					st.set_smooth_group(0 if i < 2 else 1)
					st.set_uv(Vector2(v[1] / float(SIDES), PROFILE[v[0]][2]))
					st.add_vertex(_point(v[0], v[1] % SIDES))
	st.generate_normals()
	return st.commit()
