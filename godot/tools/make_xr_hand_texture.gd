# Paints the skin of the external hand (#837, look sample): hard pixels, palette colours only, seeded:
#   godot --headless --path godot -s res://tools/make_xr_hand_texture.gd ; then --import   (test/fp_hand_xr_test.gd compares with a fresh bake)
# props/fp_hand_xr/hand_grimy.png (512 px) on the UVs of the CC0 hand model (CREDITS.txt there). Every pixel knows its place ON the hand
# (which bone, how far from a joint, back or palm, side of a finger), so the dirt follows the hand and never shows the picture's seams.
# The model's own skin (skin_512.png) only gives the light and shade of its creases. Same style and colours as tools/make_arms_texture.gd.
extends SceneTree

const Arms := preload("res://tools/make_arms_texture.gd")
const MODEL := "res://props/fp_hand_xr/Hand_Nails_low_R.gltf"
const SRC := "res://props/fp_hand_xr/skin_512.png"
const SHEET := "res://props/fp_hand_xr/hand_grimy.png"
const S := 512
const COLD: Array[Color] = [Palette.GUARD_MOUTH, Palette.EYE_CREASE, Palette.GUARD_SKIN_SWOLLEN_SHADE]   # skin red from the cold
const BLEED := 3                          # pixels painted past the edge of an island, or its rim shows
const FINGERS := ["Index", "Middle", "Ring", "Little"]
# On the back: healed cuts and a scab, [from, to] in metres in the model's rest pose (y to the thumb, -z to the fingertips).
const CUTS := [[Vector2(0.004, -0.030), Vector2(0.018, -0.044), Palette.EYE_CREASE], [Vector2(-0.022, -0.052), Vector2(-0.014, -0.066), Palette.EYE_CREASE],
	[Vector2(0.021, -0.079), Vector2(0.027, -0.084), Palette.GUARD_SKIN_SWOLLEN_SHADE]]

func _initialize() -> void:
	var img := sheet()
	img.save_png(ProjectSettings.globalize_path(SHEET))
	print("BAKED %s: %d colours" % [SHEET, Arms.colours(img)])
	quit()

static func sheet() -> Image:
	var rng := Arms._begin(8370)
	var src := Image.load_from_file(ProjectSettings.globalize_path(SRC))
	src.convert(Image.FORMAT_RGB8)
	var soft := src.duplicate() as Image
	soft.resize(40, 40, Image.INTERPOLATE_LANCZOS)
	soft.resize(S, S, Image.INTERPOLATE_CUBIC)
	var scene := (load(MODEL) as PackedScene).instantiate()
	var skel := scene.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var mi := scene.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var joints := []          # [place, how far the grease reaches], the joints seen on the back
	for f: String in FINGERS:
		for j: Array in [["Proximal", 0.0115], ["Intermediate", 0.0085], ["Distal", 0.006]]:
			joints.append([skel.get_bone_global_rest(skel.find_bone(f + "_" + j[0] + "_R")).origin, j[1]])
	joints.append([skel.get_bone_global_rest(skel.find_bone("Thumb_Distal_R")).origin, 0.008])
	var img := Image.create_empty(S, S, false, Image.FORMAT_RGB8)
	img.fill(Palette.GUARD_SKIN_DRIED_SHADE)
	var map := _places(mi, skel)
	for key: Vector2i in map:
		img.set_pixel(key.x, key.y, _skin(map[key], src, soft, key, joints, rng))
	scene.free()
	return img

# pixel -> [place on the hand, normal, across the finger, is a finger, nail: from the root 0..1 and from the middle -1..1 (or null), distance outside]
static func _places(mi: MeshInstance3D, skel: Skeleton3D) -> Dictionary:
	var arr := mi.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var uvs: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
	var tris: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var n := bones.size() / verts.size()
	var owner := []
	for v in verts.size():
		var most := 0
		for k in n:
			if weights[v * n + k] > weights[v * n + most]:
				most = k
		owner.append(bones[v * n + most])
	var nails := {}           # bone -> [[from, to] along the finger, [from, to] across]
	for pass_no in 2:
		for i in range(0, tris.size(), 3):
			if _is_nail(uvs, tris, i):
				var b: int = owner[tris[i]]
				var rest := _bone_rest(mi, skel, b)
				for k in 3:
					var q := rest.affine_inverse() * verts[tris[i + k]]
					var s := q.dot(_across(String(skel.get_bone_name(_bone(mi, skel, b)))))
					if not nails.has(b):
						nails[b] = [q.y, q.y, s, s]
					nails[b] = [minf(nails[b][0], q.y), maxf(nails[b][1], q.y), minf(nails[b][2], s), maxf(nails[b][3], s)]
	var out := {}
	for i in range(0, tris.size(), 3):
		var a := uvs[tris[i]] * S
		var b := uvs[tris[i + 1]] * S
		var c := uvs[tris[i + 2]] * S
		var area := (b - a).cross(c - a)
		if absf(area) < 0.01:
			continue
		var nail := _is_nail(uvs, tris, i)
		var own: int = owner[tris[i]]
		var rest := _bone_rest(mi, skel, own)
		var bone_name := String(skel.get_bone_name(_bone(mi, skel, own)))
		var side := rest.basis * _across(bone_name)
		var finger := not ("Metacarpal" in bone_name or "Wrist" in bone_name or "Palm" in bone_name)
		var lo := a.min(b).min(c).floor() - Vector2.ONE * BLEED
		var hi := a.max(b).max(c).ceil() + Vector2.ONE * BLEED
		for y in range(maxi(0, int(lo.y)), mini(S, int(hi.y) + 1)):
			for x in range(maxi(0, int(lo.x)), mini(S, int(hi.x) + 1)):
				var p := Vector2(x + 0.5, y + 0.5)
				var out_by := 0.0
				var w := Vector3((b - p).cross(c - p), (c - p).cross(a - p), (a - p).cross(b - p)) / area
				if w.x < 0.0 or w.y < 0.0 or w.z < 0.0:
					var best := 99.0
					var near := p
					for e: Array in [[a, b], [b, c], [c, a]]:
						var q := Geometry2D.get_closest_point_to_segment(p, e[0], e[1])
						if p.distance_to(q) < best:
							best = p.distance_to(q)
							near = q
					if best > BLEED:
						continue
					out_by = best
					w = Vector3((b - near).cross(c - near), (c - near).cross(a - near), (a - near).cross(b - near)) / area
				var key := Vector2i(x, y)
				if out.has(key) and float(out[key][5]) <= out_by:
					continue
				var at := verts[tris[i]] * w.x + verts[tris[i + 1]] * w.y + verts[tris[i + 2]] * w.z
				var up := (normals[tris[i]] * w.x + normals[tris[i + 1]] * w.y + normals[tris[i + 2]] * w.z).normalized()
				var on_nail: Variant = null
				if nail:
					var q := rest.affine_inverse() * at
					var r: Array = nails[own]
					on_nail = Vector2(inverse_lerp(r[0], r[1], q.y), remap(q.dot(_across(bone_name)), r[2], r[3], -1.0, 1.0))
				out[key] = [at, up, side, finger, on_nail, out_by]
	return out

static func _is_nail(uvs: PackedVector2Array, tris: PackedInt32Array, i: int) -> bool:
	var m := (uvs[tris[i]] + uvs[tris[i + 1]] + uvs[tris[i + 2]]) / 3.0   # the nails have their own corner of the model's sheet
	return m.x > 0.48 and m.y < 0.17 or m.x > 0.83 and m.y < 0.26

# Across a finger, in its bone's space: the fingers bend about z, the thumb about its own axis (scripts/fp_hand_xr.gd).
static func _across(bone_name: String) -> Vector3:
	return Vector3(-0.970, 0.0, 0.243) if bone_name.begins_with("Thumb") else Vector3.BACK

static func _bone(mi: MeshInstance3D, skel: Skeleton3D, bind: int) -> int:
	var b := mi.skin.get_bind_bone(bind)
	return b if b >= 0 else skel.find_bone(mi.skin.get_bind_name(bind))

static func _bone_rest(mi: MeshInstance3D, skel: Skeleton3D, bind: int) -> Transform3D:
	return skel.get_bone_global_rest(_bone(mi, skel, bind))

static func _skin(e: Array, src: Image, soft: Image, px: Vector2i, joints: Array, rng: RandomNumberGenerator) -> Color:
	var at: Vector3 = e[0]
	var up: Vector3 = e[1]
	var mm := at * 1000.0
	var n := func(size: float, off: float) -> float: return clampf(0.5 + 0.75 * Arms._n.get_noise_3d(mm.x / size + off * 7.3, mm.y / size, mm.z / size), 0.0, 1.0)
	if e[4] != null:
		return _nail(e[4], n, rng)
	var back := smoothstep(-0.15, 0.35, up.x)
	var line := src.get_pixelv(px).get_luminance() - soft.get_pixelv(px).get_luminance()
	var v: float = 3.5 + (n.call(24.0, 0.0) - 0.5) * 1.3 + (n.call(5.0, 1.0) - 0.5) * 0.8 + clampf(line * 34.0, -2.2, 1.0) + rng.randf_range(-0.2, 0.2)
	var side := absf(up.dot(e[2])) if e[3] else 0.0
	v -= smoothstep(0.60, 1.0, side) * 1.5                       # the sides of the fingers: the dark between them
	v -= smoothstep(-0.004, 0.012, at.z) * 1.2                    # greyer where the sleeve rubs
	var dirt: float = (n.call(19.0, 3.0) - 0.58) * 3.0
	var near := 9.0                                              # from the nearest joint, 1 = the edge of its grease
	for j: Array in joints:
		var d := at - (j[0] as Vector3)
		d.x = 0.0
		near = minf(near, d.length() / float(j[1]))
	dirt = maxf(dirt, (1.25 - near + (n.call(6.0, 4.0) - 0.5) * 1.3) * back)
	var tip := smoothstep(-0.150, -0.172, at.z - absf(at.y) * 0.45)
	dirt = maxf(dirt, ((n.call(14.0, 5.0) - 0.5) * 2.4 + tip * 0.6) * (1.0 - back))
	dirt = maxf(dirt, smoothstep(0.8, 1.0, side) * 0.35)
	dirt = clampf(dirt, 0.0, 1.0)
	if back > 0.5:
		for cut: Array in CUTS:
			var flat := Vector2(at.y, at.z)
			if flat.distance_to(Geometry2D.get_closest_point_to_segment(flat, cut[0], cut[1])) < 0.0006:
				return cut[2]
	if dirt > 0.45 and line < -0.012 or dirt > 0.8 and n.call(3.6, 6.0) > 0.68:
		return Arms.GRIME[1 + rng.randi() % 3]
	var red: float = (1.9 - near) * back + (n.call(9.0, 7.0) - 0.5) * 1.1
	if near < 2.2 and red > 0.55 and dirt < 0.75 and (px.x + px.y) % 2 == 0 and v > 2.4:   # cold red round the knuckles, dithered into the skin
		return COLD[clampi(roundi(v) - 2, 0, 2)]
	return Arms._tone(Arms.SKIN, v - dirt * 1.7)

# x: from the root (0) to the free edge (1), y: across (-1..1). Cut short with a knife, black under the edge and round the sides, one corner chipped.
static func _nail(p: Vector2, n: Callable, rng: RandomNumberGenerator) -> Color:
	var chewed: float = n.call(2.5, 9.0)
	if absf(p.y) > 0.80 or p.x < 0.10:
		return Palette.MUD if chewed > 0.35 else Palette.SOOT
	if p.x > 0.86 - chewed * 0.22 - (0.18 if p.y > 0.35 and chewed > 0.45 else 0.0):
		return Palette.MUD if chewed < 0.7 else Palette.SOOT
	if p.y < -0.2 and p.x > 0.3 and chewed > 0.4:
		return Palette.EYE_SKIN
	return Palette.GUARD_SKIN_DRIED if rng.randf() < 0.7 else Palette.CONCRETE_DARK
