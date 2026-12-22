# Bakes the cable-stripping bench (#684). Re-runnable, deterministic.
#   godot --headless --path godot -s res://tools/bake_strip_bench.gd [-- name ...]
# Writes materials/strip/*.png and hand.res; afterwards run `--import`, then test/strip_test.gd.
# hand.res = the player's own right hand (fp_arms.gd, the fist it closes round the torch), frozen into a plain mesh in "grip space":
# the grip at the origin, what it holds along z, pointing to -z, palm down, and the wrist bent so the forearm comes from the player. So the bench needs no skeleton and no fitting.
extends SceneTree

const Art := preload("res://scripts/strip_bench_art.gd")
const Arms := preload("res://scripts/fp_arms.gd")
const HAND_ROLL := 62.0                    # degrees: from the torch grip (thumb on top) to palm down, thumb along the back of the blade
const FOREARM := Vector3(0.42, 0.16, 1.0)  # where the elbow is, seen from the wrist

var _arms: Node3D
var _frames := 0

func _initialize() -> void:
	root.get_node("Places").autostart = false
	var only := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(Art.DIR))
	for n: String in Art.names():
		if only.is_empty() or only.has(n):
			Art.paint(n).save_png(ProjectSettings.globalize_path(Art.DIR + n + ".png"))
	if only.is_empty() or only.has("hand"):
		_arms = Arms.new()
		root.add_child(_arms)
	else:
		quit()

func _process(_d: float) -> bool:
	_frames += 1
	if _frames < 8:
		return false
	_hand()
	print("BAKE_STRIP_BENCH OK")
	return true

func _hand() -> void:
	var skel: Skeleton3D = _arms.get("_skel")
	var mi := (_arms.get("_model") as Node3D).find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var torch: Node3D = _arms.get("_torch")
	var into := (torch.global_transform * Transform3D(Basis.IDENTITY, torch.call("grip_position"))).affine_inverse() * skel.global_transform
	into = Transform3D(Basis(Vector3.BACK, deg_to_rad(HAND_ROLL)), Vector3.ZERO) * into
	var wrist := into * skel.get_bone_global_pose(skel.find_bone("hand.R")).origin
	var elbow := into * skel.get_bone_global_pose(skel.find_bone("forearm.R")).origin
	var turn := Basis(Quaternion((elbow - wrist).normalized(), FOREARM.normalized()))
	var bend := Transform3D(turn, wrist - turn * wrist)
	print("WRIST %s bent by %.0f degrees" % [wrist, rad_to_deg((elbow - wrist).angle_to(FOREARM))])
	var arr := mi.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var uvs: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
	var mats: Array[Transform3D] = []
	var right: Array[bool] = []
	for i in mi.skin.get_bind_count():
		var b := mi.skin.get_bind_bone(i)
		if b < 0:
			b = skel.find_bone(mi.skin.get_bind_name(i))
		var arm := skel.get_bone_name(b)
		mats.append((bend if arm.begins_with("forearm") or arm.begins_with("upper_arm") else Transform3D.IDENTITY) * into * skel.get_bone_global_pose(b) * mi.skin.get_bind_pose(i))
		right.append(arm.ends_with(".R") and not arm.begins_with("upper_arm") and not arm.begins_with("shoulder"))
	var along := FOREARM.normalized()
	var per := bones.size() / verts.size()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tris := 0
	for t in range(0, idx.size(), 3):
		var ok := true
		for k in 3:
			ok = ok and right[bones[idx[t + k] * per]]
		if not ok:
			continue
		tris += 1
		for k in 3:
			var v := idx[t + k]
			var p := Vector3.ZERO
			var n := Vector3.ZERO
			for q in per:
				var w := weights[v * per + q]
				if w > 0.0:
					p += (mats[bones[v * per + q]] * verts[v]) * w
					n += (mats[bones[v * per + q]].basis * norms[v]) * w
			p += along * maxf(0.0, (p - wrist).dot(along) - 0.12) * 0.9  # the sleeve must leave the picture, its shadow too
			st.set_normal(n.normalized())
			st.set_uv(uvs[v])
			st.add_vertex(p)
	st.index()
	var m := st.commit()
	ResourceSaver.save(m, Art.DIR + "hand.res", ResourceSaver.FLAG_COMPRESS)
	print("HAND %d triangles, box %s, held thing radius %s" % [tris, m.get_aabb(), torch.get("barrel_radius")])
