# The dirty rag wound round the hurt hand (#773): one long torn strip, wrist, across the back of the hand, palm, back to the wrist, a loose
# end. It is fitted to the hand it is given (rays onto the posed skin), so it follows if the hand's shape or pose is reworked (#837).
# fp_arms.gd puts it on the hand bone while the arms are hurt. One sheet for the whole rag: materials/rag/rag.png, painted by
# tools/bake_rag.gd from strips() below: re-bake when the numbers here or the hand change. Test: test/rag_test.gd.
extends MeshInstance3D

const SHEET := "res://materials/rag/rag.png"
const SHEET_PX := 256
const ROW_PX := 32              # one row of the sheet per 256 mm of rag (1 pixel = 1 mm)
const STRIP_PX := 26            # how much of a row the width of the strip takes
const TAIL_ROW := 7
const STEPS := 14               # corners per turn
const TURNS := 6.5
const START_TURN := 0.5         # half a turn off, so that both crossings lie on the side you see
# Along the rag: [turn, metres from the wrist joint towards the knuckles].
const WAY := [[0.0, -0.040], [1.0, -0.027], [2.0, 0.002], [2.5, 0.035], [3.0, 0.068], [4.0, 0.083], [4.9, 0.062], [5.5, 0.020], [6.0, -0.010], [6.5, -0.020]]
const WIDTH := 0.024
const WIDTH_WOBBLE := 0.004
const LIFT := 0.0012            # cloth above skin; every turn lies a little higher than the one under it
const LIFT_TURN := 0.0007
const PUFF := 0.0016            # the middle of the strip bulges
const TORCH_GAP := 0.0045      # between two corners the strip runs straight, so a little nearer than this
const SKIP := ["thumb.02", "thumb.03", "f_"]   # the rag goes past the fingers and the free part of the thumb

## `torch`: [a point on the axis, its direction, barrel radius], in the skeleton's space. `to_eye`: unit vector to the eyes, same space.
func fit(skel: Skeleton3D, skin_mesh: MeshInstance3D, torch: Array, to_eye: Vector3) -> void:
	name = "Rag"
	mesh = _mesh(strips(skel, skin_mesh, torch, to_eye))
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load(SHEET) as Texture2D
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR   # torn edges
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 1.0
	mat.metallic_specular = 0.0
	material_override = mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# The rag as strips of columns, in the hand bone's space. A column: {px: where on the sheet, row, p: [edge, middle, edge], out: normal}.
static func strips(skel: Skeleton3D, skin_mesh: MeshInstance3D, torch: Array, to_eye: Vector3) -> Array:
	var at := func(bone: String) -> Vector3: return skel.get_bone_global_pose(skel.find_bone(bone)).origin
	var wrist: Vector3 = at.call("hand.R")
	var arm: Vector3 = (wrist - at.call("forearm.R")).normalized()
	var hand: Vector3 = (((at.call("f_index.01.R") as Vector3) + at.call("f_pinky.01.R")) * 0.5 - wrist).normalized()
	var skin := TriangleMesh.new()
	skin.create_from_faces(_skin_faces(skel, skin_mesh))
	var rng := RandomNumberGenerator.new()
	rng.seed = 773
	var n := int(TURNS * STEPS)
	var rows: Array = [[], [], []]   # per row across the strip: [centre, direction, radius]
	for i in n + 1:
		var turn := float(i) / STEPS
		var x := _way(turn) + rng.randf_range(-0.0015, 0.0015)
		var half := (WIDTH + rng.randf_range(-WIDTH_WOBBLE, WIDTH_WOBBLE)) * 0.5
		for k in 3:
			var xk := x + half * (k - 1)
			var axis := arm.lerp(hand, smoothstep(-0.02, 0.035, xk)).normalized()
			var c := wrist + (hand if xk > 0.0 else arm) * xk
			var e1 := (to_eye - axis * to_eye.dot(axis)).normalized()
			var a := (turn + START_TURN) * TAU
			var dir := e1 * cos(a) + axis.cross(e1) * sin(a)
			var hit := skin.intersect_ray(c + dir * 0.12, -dir)
			var r: float = c.distance_to(hit["position"]) if not hit.is_empty() else 0.0
			rows[k].append([c, dir, r])
	var to_bone := skel.get_bone_global_pose(skel.find_bone("hand.R")).affine_inverse()
	var cols := []
	var bend := cos(TAU / STEPS)
	for k in 3:   # cloth under tension runs straight across a hollow, it does not dip into it
		for _pass in 12:
			for i in range(1, n):
				var ra: float = rows[k][i - 1][2]
				var rb: float = rows[k][i + 1][2]
				rows[k][i][2] = maxf(rows[k][i][2], 2.0 * ra * rb * bend / maxf(ra + rb, 0.001))
	var length := 0.0
	var last := Vector3.ZERO
	for i in n + 1:
		var lift := LIFT + LIFT_TURN * i / STEPS
		var p := []
		for k in 3:
			var ray: Array = rows[k][i]
			var q: Vector3 = ray[0] + ray[1] * (float(ray[2]) + lift + (PUFF if k == 1 else 0.0))
			p.append(to_bone * _clear_of_torch(q, ray[0], torch))
		if i > 0:
			length += last.distance_to(p[1])
		last = p[1]
		cols.append({"px": length * 1000.0, "p": p, "out": to_bone.basis * (rows[1][i][1] as Vector3)})
	return [cols, _tail(cols[n], to_bone, rng, 0.052, 0), _tail(cols[n], to_bone, rng, 0.028, 1), _knot(cols[n], to_bone)]

# A loose end from the last column: hangs down, twisted; its end is torn.
static func _tail(from: Dictionary, to_bone: Transform3D, rng: RandomNumberGenerator, long: float, which: int) -> Array:
	var down := (to_bone.basis * Vector3.DOWN).normalized()
	var out: Vector3 = from["out"]
	var side := down.cross(out).normalized()
	var at: Vector3 = from["p"][1] + out * 0.002
	var cols := []
	var steps := 5
	for i in steps + 1:
		var t := float(i) / steps
		var twist := side.rotated(down, (0.5 if which == 0 else -0.9) + t * (1.1 if which == 0 else -0.7) + rng.randf_range(-0.12, 0.12))
		var half := lerpf(0.004, 0.0085, minf(1.0, t * 2.5)) + rng.randf_range(-0.001, 0.001)
		var lean := side * (0.35 if which == 0 else -0.75)
		var p := at + (down + lean).normalized() * long * t + out * (sin(t * PI) * 0.007 + 0.001)
		cols.append({"px": 4.0 + which * 128.0 + t * long * 1000.0, "row": TAIL_ROW, "p": [p - twist * half, p + out * 0.002, p + twist * half], "out": out})
	return cols

# The lump where the two ends are tied.
static func _knot(from: Dictionary, to_bone: Transform3D) -> Array:
	var down := (to_bone.basis * Vector3.DOWN).normalized()
	var out: Vector3 = from["out"]
	var side := down.cross(out).normalized().rotated(out, 0.4)
	var tall := side.cross(out)
	var cols := []
	for i in 5:
		var t := i / 4.0
		var p: Vector3 = from["p"][1] + side * (t - 0.5) * 0.017 + out * (sin(t * PI) * 0.007 - 0.001)
		var half := 0.0035 + sin(t * PI) * 0.0035
		cols.append({"px": 200.0 + t * 24.0, "row": TAIL_ROW, "p": [p - tall * half - out * 0.003, p, p + tall * half - out * 0.003], "out": out})
	return cols

static func _way(turn: float) -> float:
	for i in WAY.size() - 1:
		if turn <= float(WAY[i + 1][0]):
			return lerpf(WAY[i][1], WAY[i + 1][1], smoothstep(WAY[i][0], WAY[i + 1][0], turn))
	return WAY[-1][1]

# In the palm the rag lies between the hand and the torch: the point is drawn back along its ray to where the barrel begins.
static func _clear_of_torch(p: Vector3, inner: Vector3, torch: Array) -> Vector3:
	var d: Vector3 = torch[1]
	var from := inner - (torch[0] as Vector3)
	from -= d * from.dot(d)
	var ray := p - inner
	var flat := ray - d * ray.dot(d)
	var need := float(torch[2]) + TORCH_GAP
	var a := flat.length_squared()
	var b := from.dot(flat)
	var root := b * b - a * (from.length_squared() - need * need)
	if a < 1e-9 or root < 0.0 or b >= 0.0:
		return p
	var t := (-b - sqrt(root)) / a
	return inner + ray * clampf(t, 0.0, 1.0)

# The posed skin of the wrist and the palm, three corners per triangle, in the skeleton's space.
static func _skin_faces(skel: Skeleton3D, mi: MeshInstance3D) -> PackedVector3Array:
	var arr := mi.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
	var mats: Array[Transform3D] = []
	var wanted: Array[bool] = []
	for i in mi.skin.get_bind_count():
		var b := mi.skin.get_bind_bone(i)
		if b < 0:
			b = skel.find_bone(mi.skin.get_bind_name(i))
		var bone := skel.get_bone_name(b)
		mats.append(skel.get_bone_global_pose(b) * mi.skin.get_bind_pose(i))
		wanted.append(bone.ends_with(".R") and not SKIP.any(func(s: String) -> bool: return bone.begins_with(s)))
	var per := bones.size() / verts.size()
	var posed := PackedVector3Array()
	var ours: Array[bool] = []
	for v in verts.size():
		var p := Vector3.ZERO
		var share := 0.0
		for k in per:
			var w := weights[v * per + k]
			if w > 0.0:
				p += (mats[bones[v * per + k]] * verts[v]) * w
				share += w if wanted[bones[v * per + k]] else 0.0
		posed.append(p)
		ours.append(share >= 0.5)
	var out := PackedVector3Array()
	var index: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	for i in range(0, index.size(), 3):
		if ours[index[i]] and ours[index[i + 1]] and ours[index[i + 2]]:
			out.append_array([posed[index[i]], posed[index[i + 1]], posed[index[i + 2]]])
	return out

# Where a point of a strip lies on the sheet, in pixels: rows of 256 mm one under the other; `across` 0..1.
static func sheet_at(col: Dictionary, across: float, row: int) -> Vector2:
	return Vector2(float(col["px"]) - (0 if col.has("row") else row * SHEET_PX), row * ROW_PX + (ROW_PX - STRIP_PX) * 0.5 + across * STRIP_PX)

static func row_of(a: Dictionary) -> int:
	return int(a["row"]) if a.has("row") else int(float(a["px"]) / SHEET_PX)

# A column part of the way from a to b (a strip is cut where its row on the sheet ends).
static func between(a: Dictionary, b: Dictionary, t: float) -> Dictionary:
	var p := []
	for k in 3:
		p.append((a["p"][k] as Vector3).lerp(b["p"][k], t))
	var c := {"px": lerpf(a["px"], b["px"], t), "p": p, "out": (a["out"] as Vector3).lerp(b["out"], t)}
	if a.has("row"):
		c["row"] = a["row"]
	return c

# The pieces between neighbouring columns: [column, column, row of the sheet].
static func pieces(all: Array) -> Array:
	var out := []
	for cols: Array in all:
		for i in cols.size() - 1:
			var a: Dictionary = cols[i]
			var b: Dictionary = cols[i + 1]
			var ra := row_of(a)
			if a.has("row") or float(b["px"]) <= (ra + 1) * SHEET_PX:
				out.append([a, b, ra])
				continue
			var m := between(a, b, ((ra + 1) * SHEET_PX - float(a["px"])) / (float(b["px"]) - float(a["px"])))
			out.append([a, m, ra])
			out.append([m, b, ra + 1])
	return out

static func _mesh(all: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for piece: Array in pieces(all):
		for k in 2:
			var a: Array = piece[0]["p"]
			var b: Array = piece[1]["p"]
			var corners := [[0, k], [1, k], [1, k + 1], [0, k], [1, k + 1], [0, k + 1]]
			# The front faces outwards (Godot: clockwise): a double-sided material turns the normal of a back face round, it would go black.
			if ((b[k + 1] as Vector3) - a[k]).cross((b[k] as Vector3) - a[k]).dot(piece[0]["out"]) < 0.0:
				corners.reverse()
			for c: Array in corners:
				var col: Dictionary = piece[c[0]]
				var edge: Vector3 = ((col["p"][2] as Vector3) - col["p"][0]).normalized()
				st.set_normal(((col["out"] as Vector3) + edge * (float(c[1]) - 1.0) * 0.7).normalized())
				st.set_uv(sheet_at(col, c[1] * 0.5, piece[2]) / SHEET_PX)
				st.add_vertex(col["p"][c[1]])
	return st.commit()
