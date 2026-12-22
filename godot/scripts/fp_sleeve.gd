# The worn jacket sleeve on the first-person arms (#837): a loose tube of cloth with a ragged, folded cuff and a few rolls, hung on the
# forearm bone. It hides the pack's bare arm from the wrist up. Same picture as the hand (props/fp_arms/arms_grimy.png, the block CLOTH
# there, painted by tools/make_arms_texture.gd); it lies like the pack's own arm: along the arm from right (cuff) to left, round it downwards. Used by fp_arms.gd and fp_throw_hand.gd.
extends BoneAttachment3D

const CLOTH := Rect2(0, 290, 406, 222)   # pixels of the sheet; right of it is the bare wrist
const SHEET := 512.0
const SIDES := 14
# [metres from the wrist towards the elbow, how far off the arm]: the bottom of the mouth (closed, inside the arm), the cuff's fold, then rolls of loose cloth.
const RINGS := [[0.070, -0.012], [0.053, 0.004], [0.050, 0.008], [0.062, 0.0105], [0.075, 0.010], [0.079, 0.006], [0.090, 0.014],
	[0.102, 0.008], [0.117, 0.016], [0.133, 0.011], [0.155, 0.018], [0.20, 0.018], [0.27, 0.030]]
const RAGGED := 0.0045           # the edge of the cuff is this uneven

## `slid`: metres the sleeve has slipped down towards the hand.
func build(skel: Skeleton3D, side: String, skin: Material, layer: int, slid := 0.0) -> void:
	name = "Sleeve" + side
	skel.add_child(self)
	bone_name = "forearm." + side
	var m := MeshInstance3D.new()
	m.mesh = _mesh(skel, side)
	m.material_override = skin
	m.layers = layer
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.position = slid * (skel.get_bone_global_rest(skel.find_bone("forearm." + side)).affine_inverse() * skel.get_bone_global_rest(skel.find_bone("hand." + side)).origin).normalized()
	add_child(m)

# In the forearm bone's own space, from the rest pose (the pack's forearm does not bend, so it fits in every pose).
static func _mesh(skel: Skeleton3D, side: String) -> ArrayMesh:
	var bone := skel.get_bone_global_rest(skel.find_bone("forearm." + side))
	var wrist := skel.get_bone_global_rest(skel.find_bone("hand." + side)).origin
	var up := (bone.origin - wrist).normalized()
	var e1 := Vector3.BACK.slide(up).normalized()       # towards the thumb
	var e2 := up.cross(e1)
	var rng := RandomNumberGenerator.new()
	rng.seed = 837
	var rows := []
	var length := 0.0
	var along := []
	for i in RINGS.size():
		var x: float = RINGS[i][0]
		var row := []
		var fat := smoothstep(0.0, 0.14, x)
		for j in SIDES:
			var a := TAU * j / SIDES
			var off: float = float(RINGS[i][1]) + (rng.randf_range(-0.0025, 0.0025) if i > 2 else 0.0)
			var at := x + (rng.randf_range(-RAGGED, RAGGED) if i > 2 else RAGGED * sin(a * 3.0 + 1.0) * cos(a * 2.0))
			row.append(wrist + up * at + e1 * cos(a) * (lerpf(0.037, 0.051, fat) + off) + e2 * sin(a) * (lerpf(0.030, 0.049, fat) + off))
		if i > 0:
			length += (row[0] as Vector3).distance_to(rows[-1][0])
		rows.append(row)
		along.append(length)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var inv := bone.affine_inverse()
	for i in RINGS.size() - 1:
		for j in SIDES:
			var q := []
			for k: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				q.append([inv * (rows[i + k.y][(j + k.x) % SIDES] as Vector3), (CLOTH.position + CLOTH.size * Vector2(1.0 - along[i + k.y] / length, (j + k.x) / float(SIDES))) / SHEET])
			var out: Vector3 = inv.basis * (e1 * cos(TAU * (j + 0.5) / SIDES) + e2 * sin(TAU * (j + 0.5) / SIDES)) * (-1.0 if i == 0 else 1.0)
			# Godot: the front face runs clockwise
			if ((q[1][0] - q[0][0]) as Vector3).cross(q[2][0] - q[0][0]).dot(out) > 0.0:
				q = [q[0], q[2], q[1], q[3], q[5], q[4]]
			for c: Array in q:
				st.set_smooth_group(i if i < 2 else 2)   # hard edges only at the fold of the cuff
				st.set_uv(c[1])
				st.add_vertex(c[0])
	st.generate_normals()
	return st.commit()
