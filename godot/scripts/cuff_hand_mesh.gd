# One of your own arms, frozen in a pose, as a plain mesh (#955): the hands of fp_arms.gd (same rig, skin picture and jacket sleeve) for
# close-ups that move a whole hand as one piece. No skeleton runs: the rig is posed once, its skin is worked out here, and kept.
# The mesh stands at the wrist: +y towards the fingers, +z out of the back of the hand. Vertex colour red = how near a finger tip it is
# (shaders/hand_flush.gdshader reddens those when you force something). Used by cuff_hands_view.gd. Test: test/cuff_hands_test.gd.
extends RefCounted

const FpArms := preload("res://scripts/fp_arms.gd")
const Sleeve := preload("res://scripts/fp_sleeve.gd")
const SHADER := preload("res://shaders/hand_flush.gdshader")
const FINGERS := ["index", "middle", "ring", "pinky"]
const FLUSH_M := 0.034       # the red reaches this far from the last joint of a finger

static var _made := {}

## `pose`: {"clip", "at" seconds, "curl": {finger: [degrees per joint]}, "thumb": [Vector3 degrees per joint], "bare" metres the sleeve is pushed up}
static func mesh(side: String, pose: Dictionary) -> ArrayMesh:
	var key := side + str(pose)
	if not _made.has(key):
		_made[key] = _build(side, pose)
	return _made[key]

static func skin() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("sheet", load(FpArms.TEXTURE))
	m.set_shader_parameter("flush", Palette.EYE_LID_RIM)
	m.set_shader_parameter("flush_deep", Palette.EYE_VEIN)
	return m

static func _build(side: String, pose: Dictionary) -> ArrayMesh:
	var rig := (load(FpArms.MODEL) as PackedScene).instantiate() as Node3D
	var skel := rig.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var ap := rig.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	_pose_bones(skel, ap, pose)
	for i in FINGERS.size():
		var turns: Array = (pose.get("curl", {}) as Dictionary).get(FINGERS[i], [])
		for j in turns.size():
			_turn(skel, "f_%s.%02d.%s" % [FINGERS[i], j + 1, side], Quaternion(Vector3.RIGHT, deg_to_rad(turns[j])))
	var thumb: Array = pose.get("thumb", [])
	for j in thumb.size():
		var d: Vector3 = thumb[j]
		_turn(skel, "thumb.%02d.%s" % [j + 1, side], Quaternion.from_euler(d * PI / 180.0))
	var at := func(n: String) -> Vector3: return _place_of(skel, skel.find_bone(n + "." + side)).origin
	var y: Vector3 = (at.call("hand") - at.call("forearm")).normalized()
	var across: Vector3 = (at.call("f_pinky.01") - at.call("f_index.01")).slide(y).normalized()
	var z := across.cross(y)
	if z.dot(at.call("f_middle.03") - at.call("f_middle.01")) > 0.0:   # the fingers close towards the palm, the back is the other way
		z = -z
	var home := Transform3D(Basis(y.cross(z), y, z), at.call("hand")).affine_inverse()
	var out := ArrayMesh.new()
	_add_arm(out, rig, skel, side, home)
	var cloth: Array = (Sleeve._mesh(skel, side) as ArrayMesh).surface_get_arrays(0)
	var to: Transform3D = Transform3D(Basis.IDENTITY, Vector3.DOWN * float(pose.get("bare", 0.0))) * home * _place_of(skel, skel.find_bone("forearm." + side))
	var v: PackedVector3Array = cloth[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = cloth[Mesh.ARRAY_NORMAL]
	var none := PackedColorArray()
	for i in v.size():
		v[i] = to * v[i]
		n[i] = to.basis * n[i]
		none.append(Color(Palette.NEAR_BLACK, 0.0))
	cloth[Mesh.ARRAY_VERTEX] = v
	cloth[Mesh.ARRAY_NORMAL] = n
	cloth[Mesh.ARRAY_COLOR] = none
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, cloth)
	rig.free()
	return _one_surface(out)

# Worked out by hand: a skeleton outside the scene tree keeps the first answer it gave.
static func _place_of(skel: Skeleton3D, b: int) -> Transform3D:
	var t := Transform3D.IDENTITY
	while b >= 0:
		t = skel.get_bone_pose(b) * t
		b = skel.get_bone_parent(b)
	return t

static func _turn(skel: Skeleton3D, bone: String, q: Quaternion) -> void:
	var b := skel.find_bone(bone)
	skel.set_bone_pose_rotation(b, skel.get_bone_pose_rotation(b) * q)

# The clip's bones set by hand: an AnimationPlayer needs the scene tree.
static func _pose_bones(skel: Skeleton3D, ap: AnimationPlayer, pose: Dictionary) -> void:
	var an := ap.get_animation(String(pose["clip"]))
	for t in an.get_track_count():
		var b := skel.find_bone(String(an.track_get_path(t).get_concatenated_subnames()))
		if b < 0:
			continue
		match an.track_get_type(t):
			Animation.TYPE_POSITION_3D: skel.set_bone_pose_position(b, an.position_track_interpolate(t, float(pose["at"])))
			Animation.TYPE_ROTATION_3D: skel.set_bone_pose_rotation(b, an.rotation_track_interpolate(t, float(pose["at"])))
			Animation.TYPE_SCALE_3D: skel.set_bone_pose_scale(b, an.scale_track_interpolate(t, float(pose["at"])))

# The pack's skin as posed now, only the triangles of this side.
static func _add_arm(out: ArrayMesh, rig: Node3D, skel: Skeleton3D, side: String, home: Transform3D) -> void:
	var mi := rig.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var src := mi.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = src[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = src[Mesh.ARRAY_NORMAL]
	var bones: PackedInt32Array = src[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = src[Mesh.ARRAY_WEIGHTS]
	var mats: Array[Transform3D] = []
	var mine: Array[bool] = []
	for i in mi.skin.get_bind_count():
		var b := mi.skin.get_bind_bone(i)
		if b < 0:
			b = skel.find_bone(mi.skin.get_bind_name(i))
		mats.append(home * _place_of(skel, b) * mi.skin.get_bind_pose(i))
		var bone := skel.get_bone_name(b)   # from the elbow down: the rest is out of the picture
		mine.append(bone.ends_with("." + side) and not bone.begins_with("upper_arm") and not bone.begins_with("shoulder"))
	var tips: Array[Vector3] = []
	for f in ["f_index", "f_middle", "thumb"]:
		var a: Vector3 = home * _place_of(skel, skel.find_bone("%s.02.%s" % [f, side])).origin
		var c: Vector3 = home * _place_of(skel, skel.find_bone("%s.03.%s" % [f, side])).origin
		tips.append(c + (c - a).normalized() * 0.015)
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var red := PackedColorArray()
	var ours: Array[bool] = []
	var stride := bones.size() / verts.size()
	for i in verts.size():
		var p := Vector3.ZERO
		var q := Vector3.ZERO
		var share := 0.0
		for k in stride:
			var w := weights[i * stride + k]
			if w <= 0.0:
				continue
			var m := bones[i * stride + k]
			p += mats[m] * verts[i] * w
			q += mats[m].basis * normals[i] * w
			if mine[m]:
				share += w
		v.append(p)
		n.append(q.normalized())
		ours.append(share > 0.5)
		var near := 1.0
		for t in tips:
			near = minf(near, p.distance_to(t) / FLUSH_M)
		red.append(Color(1.0 - near, 0.0, 0.0))
	var uv: PackedVector2Array = src[Mesh.ARRAY_TEX_UV]
	var all: PackedInt32Array = src[Mesh.ARRAY_INDEX]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(0, all.size(), 3):
		if ours[all[i]] and ours[all[i + 1]] and ours[all[i + 2]]:
			for k in 3:
				var c := all[i + k]
				st.set_normal(n[c])
				st.set_uv(uv[c])
				st.set_color(red[c])
				st.add_vertex(v[c])
	st.commit(out)

# Arm and sleeve share the picture, so they are one draw call.
static func _one_surface(m: ArrayMesh) -> ArrayMesh:
	var st := SurfaceTool.new()
	for s in m.get_surface_count():
		st.append_from(m, s, Transform3D.IDENTITY)
	return st.commit()
