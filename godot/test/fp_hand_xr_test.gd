# Headless test of the external torch hand (#837, look sample) with the real player and HANDS.rightModel "xr": nothing of the posed skin inside
# the torch, nothing of the torch under the skin, every finger touches it, no joint bent backwards, how much of the view it takes, the light
# starts where today's does, the paint equals a fresh bake (tools/make_xr_hand_texture.gd). And with "old": nothing of it exists.
#   godot --headless --path godot --fixed-fps 60 -s res://test/fp_hand_xr_test.gd
# Prints the numbers, then "FP HAND XR OK" (exit 0) or "FP HAND XR FAIL: <reason>" (exit 1). How it looks is not tested.
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const HandXr := preload("res://scripts/fp_hand_xr.gd")
const TorchMesh := preload("res://scripts/fp_torch_mesh.gd")
const Paint := preload("res://tools/make_xr_hand_texture.gd")
const Arms := preload("res://tools/make_arms_texture.gd")
const INSIDE := 0.0005           # metres
const PAD_GAP := 0.003
const HEIGHT := [0.18, 0.22]     # share of the view's height
const LENS_MOVED := 0.001
const HANDS_LAYER := 1 << 19

var _fails: Array[String] = []

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	_run()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _player(model: String) -> Node3D:
	GameData.load_data("player")["HANDS"]["rightModel"] = model
	var p := (load("res://scenes/player.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(p)
	p.set_physics_process(false)   # there is no floor
	for i in 10:
		await process_frame
	return p

func _lens(p: Node3D) -> Vector3:
	return (p.get("_camera") as Node3D).to_local(p.get("_hands").call("lens_position"))

func _run() -> void:
	var p := await _player("old")
	_check(p.find_children("HandXr", "", true, false).is_empty(), "\"old\" shows the new hand")
	var lens := _lens(p)
	p.free()
	p = await _player("xr")
	var arms: Node3D = p.get("_hands")
	var hand := p.find_children("HandXr", "", true, false)[0] as HandXr
	var torch: Node3D = arms.get("_torch")
	var mi := hand.skin
	# the skin as it is posed now, in the torch's space
	var to_torch := torch.global_transform.affine_inverse() * hand.skel.global_transform
	var verts := _posed(mi, hand.skel)
	for v in verts.size():
		verts[v] = to_torch * verts[v]
	var tris: PackedInt32Array = mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX]
	var inmost := 9.0
	var gaps := {}               # finger -> the nearest its last joint comes to the torch
	var owner := _owners(mi, hand.skel)
	var faces := PackedVector3Array()
	for i in range(0, tris.size(), 3):
		var a := verts[tris[i]]
		var b := verts[tris[i + 1]]
		var c := verts[tris[i + 2]]
		faces.append_array([a, b, c])
		var near := 9.0
		for u in 5:              # not only the corners: a flat side can cut into a round barrel
			for w in 5 - u:
				near = minf(near, TorchMesh.off((a * u + b * w + c * (4 - u - w)) / 4.0))
		inmost = minf(inmost, near)
		if "_Distal" in owner[tris[i]]:
			var f: String = owner[tris[i]].get_slice("_", 0)
			gaps[f] = minf(gaps.get(f, 9.0), near)
	var widest := 0.0
	for f: String in gaps:
		widest = maxf(widest, gaps[f])
		print("XR HAND %s: pad %.2f mm from the torch" % [f, gaps[f] * 1000.0])
	print("XR HAND nearest skin to the torch %.2f mm, widest pad gap %.2f mm" % [inmost * 1000.0, widest * 1000.0])
	_check(gaps.size() == 5 and widest < PAD_GAP, "a finger hovers %.1f mm off the torch" % (widest * 1000.0))
	_check(inmost > -INSIDE, "the skin is %.1f mm inside the torch" % (-inmost * 1000.0))
	# the torch, switch plate and cord too, under the skin
	var solid := TriangleMesh.new()
	solid.create_from_faces(faces)
	var tin := 0
	var under := 0
	var box := AABB(verts[0], Vector3.ZERO)
	for v in verts:
		box = box.expand(v)
	for m: MeshInstance3D in torch.find_children("*", "MeshInstance3D", true, false):
		tin += m.mesh.get_faces().size() / 3
		var to := torch.global_transform.affine_inverse() * m.global_transform
		var t := m.mesh.get_faces()
		for i in range(0, t.size(), 3):
			for u in 9:
				for w in 9 - u:
					var q := to * ((t[i] * u + t[i + 1] * w + t[i + 2] * (8 - u - w)) / 8.0)
					if box.has_point(q) and _inside(q, solid, faces):
						under += 1
	_check(_inside(torch.to_local(hand.to_global(Vector3(0.002, 0.0, -0.03))), solid, faces), "the measure misses a point in the middle of the palm")
	print("XR HAND points of the torch under the skin: ", under)
	_check(under == 0, "%d points of the torch are under the skin" % under)
	_bends(hand.skel)
	# in view
	var eyes := (p.get("_camera") as Node3D).global_transform.affine_inverse()
	var half := tan(deg_to_rad((p.get("_hands_cam") as Camera3D).fov) * 0.5)
	var top := -1.0
	for v in verts:
		var q := eyes * torch.global_transform * v
		top = maxf(top, q.y / -q.z / half)
	var fist := top
	for m: MeshInstance3D in torch.find_children("*", "MeshInstance3D", true, false):
		for v in m.mesh.get_faces():
			var q := eyes * m.global_transform * v
			top = maxf(top, q.y / -q.z / half)
	var share := (top + 1.0) * 0.5
	print("XR HAND takes %.1f%% of the height with the torch, the fist alone %.1f%%" % [share * 100.0, (fist + 1.0) * 50.0])
	_check(share > HEIGHT[0] and share < HEIGHT[1], "it takes %.1f%% of the height" % (share * 100.0))
	var moved := lens.distance_to(_lens(p))
	print("XR HAND lens %.2f mm from today's" % (moved * 1000.0))
	_check(moved < LENS_MOVED, "the lens moved %.1f mm" % (moved * 1000.0))
	for m: MeshInstance3D in hand.find_children("*", "MeshInstance3D", true, false):
		_check(m.layers == HANDS_LAYER, "%s is not only on the hands' layer" % m.name)
	_check(not (arms.get("_skel").get_node("SleeveR") as Node3D).visible, "two right sleeves")
	var sleeve := hand.get_node("SleeveXr") as MeshInstance3D
	print("XR HAND triangles: hand %d, sleeve %d, torch %d" % [tris.size() / 3, sleeve.mesh.get_faces().size() / 3, tin])
	# the paint
	var saved := Image.load_from_file(ProjectSettings.globalize_path(Paint.SHEET))
	saved.convert(Image.FORMAT_RGB8)
	var n: int = Arms.colours(saved)
	print("XR HAND sheet: %d px, %d colours" % [saved.get_height(), n])
	_check(n <= 24 and saved.get_height() <= 512, "the sheet is too rich")
	_check(saved.get_data() == Paint.sheet().get_data(), "the sheet is not a fresh bake: run tools/make_xr_hand_texture.gd, then --import")
	if _fails.is_empty():
		print("FP HAND XR OK")
	else:
		print("FP HAND XR FAIL: ", "; ".join(_fails))
	quit(0 if _fails.is_empty() else 1)

# How far each finger joint is really bent, from the bones: never backwards, never further than a hand can.
func _bends(skel: Skeleton3D) -> void:
	for f: String in HandXr.FINGERS:
		var real := []
		var before := "Metacarpal"
		for j: String in HandXr.JOINTS:
			var a := skel.get_bone_global_pose(skel.find_bone("%s_%s_R" % [f, before])).basis.orthonormalized()
			var b := skel.get_bone_global_pose(skel.find_bone("%s_%s_R" % [f, j])).basis.orthonormalized()
			var y := a.inverse() * b.y
			real.append(rad_to_deg(atan2(-y.x, y.y)))
			before = j
		var sum: float = real[0] + real[1] + real[2]
		print("XR HAND %s bends %.0f %.0f %.0f degrees (%.0f / %.0f / %.0f %%)" % ([f] + real + real.map(func(r: float) -> float: return 100.0 * r / sum)))
		_check(real.min() > 0.0 and real[0] < 90.0 and real[1] < 105.0 and real[2] < 75.0, "%s bends like no finger does" % f)

# The skin as the bones hold it now, in the skeleton's space (Godot skins on the graphics card, which a headless run has not got).
func _posed(mi: MeshInstance3D, skel: Skeleton3D) -> PackedVector3Array:
	var arr := mi.mesh.surface_get_arrays(0)
	var at: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
	var n := bones.size() / at.size()
	var moves: Array[Transform3D] = []
	for i in mi.skin.get_bind_count():
		var b := mi.skin.get_bind_bone(i)
		moves.append(skel.get_bone_global_pose(b if b >= 0 else skel.find_bone(mi.skin.get_bind_name(i))) * mi.skin.get_bind_pose(i))
	var out := PackedVector3Array()
	for v in at.size():
		var q := Vector3.ZERO
		for k in n:
			q += moves[bones[v * n + k]] * at[v] * weights[v * n + k]
		out.append(q)
	return out

# vertex -> the name of the bone that moves it most
func _owners(mi: MeshInstance3D, skel: Skeleton3D) -> Array[String]:
	var arr := mi.mesh.surface_get_arrays(0)
	var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
	var n := bones.size() / (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var out: Array[String] = []
	for v in bones.size() / n:
		var most := 0
		for k in n:
			if weights[v * n + k] > weights[v * n + most]:
				most = k
		var b := mi.skin.get_bind_bone(bones[v * n + most])
		out.append(String(skel.get_bone_name(b) if b >= 0 else mi.skin.get_bind_name(bones[v * n + most])))
	return out

# The first skin a ray meets, seen from its back = the ray started inside. Three rays, the majority wins: the model has tiny slits at the nails.
func _inside(q: Vector3, solid: TriangleMesh, faces: PackedVector3Array) -> bool:
	var votes := 0
	for d: Vector3 in [Vector3(0.31, 0.87, 0.21), Vector3(-0.77, 0.12, 0.43), Vector3(0.13, -0.35, -0.91)]:
		var hit := solid.intersect_ray(q, d.normalized())
		if not hit.is_empty():
			var i: int = hit["face_index"] * 3
			if (faces[i + 2] - faces[i]).cross(faces[i + 1] - faces[i]).dot(d) > 0.0:   # the front face runs clockwise
				votes += 1
	return votes >= 2
