# Headless test of the first-person torch hand (#837): how much of the view it takes, how far out it is, nothing of the hand inside the torch
# and nothing of the torch under the skin, every finger on it, the beam starts at the lens (in the open and against a wall), the glass glows only
# while the light is on, and both pictures equal a fresh bake (tools/make_arms_texture.gd, tools/bake_torch.gd).
#   godot --headless --path godot --fixed-fps 60 -s res://test/torch_hand_test.gd
# Prints the numbers, then "TORCH HAND OK" (exit 0) or "TORCH HAND FAIL: <reason>" (exit 1). How it looks is not tested.
extends SceneTree

const PlayerScene := preload("res://scenes/player.tscn")
const Paint := preload("res://tools/make_arms_texture.gd")
const PaintTorch := preload("res://tools/bake_torch.gd")
const Grip := preload("res://tools/torch_hand_grip.gd")
const Grips := preload("res://tools/left_hand_grips.gd")
const INSIDE := 0.0005           # metres the skin may be inside the tin, or the tin under the skin
const TOUCH := 0.003             # a finger this near holds it
const MAX_HEIGHT := 0.21        # share of the view's height from the top of the hand and torch to the bottom edge (it was 0.32)
const NEAREST := 0.45           # metres from the eyes to the fist (it was 0.38)

var _player: Node3D
var _hands: Node3D

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	_run()

func _run() -> void:
	_player = PlayerScene.instantiate()
	root.add_child(_player)
	_player.set_physics_process(false)   # there is no floor
	for i in 10:
		await process_frame
	_hands = _player.get("_hands")
	var skel: Skeleton3D = _hands.get("_skel")
	var to_eyes: Transform3D = (_player.get("_camera") as Node3D).global_transform.affine_inverse() * skel.global_transform
	var half := tan(deg_to_rad((_player.get("_hands_cam") as Camera3D).fov) * 0.5)
	var top := -1.0
	var axis: Array = _hands.get("_torch_axis")
	var hand: PackedVector3Array = _hands.call("_hand_vertices")
	for v in hand:
		var p := to_eyes * v
		if p.z < -0.05 and p.x > 0.0:
			top = maxf(top, p.y / -p.z / half)
	for m: MeshInstance3D in (_hands.get("_torch") as Node).find_children("*", "MeshInstance3D", true, false):
		for v in m.mesh.get_faces():
			var p := (_player.get("_camera") as Node3D).global_transform.affine_inverse() * m.global_transform * v
			top = maxf(top, p.y / -p.z / half)
	var share := (top + 1.0) * 0.5
	var fist := (to_eyes * (axis[0] as Vector3)).length()
	print("TORCH HAND takes %.1f%% of the height, fist %.3f m from the eyes" % [share * 100.0, fist])
	if share > MAX_HEIGHT or share < 0.1:
		return _fail("it takes %.1f%% of the height" % (share * 100.0))
	if fist < NEAREST:
		return _fail("the fist is %.2f m from the eyes" % fist)
	# the skin's triangles against the tin's shape, and the tin's real surface (dents, switch, cord) against the closed skin
	var torch: Node3D = _hands.get("_torch")
	var to_torch := torch.global_transform.affine_inverse() * skel.global_transform
	var all := Grip.faces(skel, _hands.call("_skin"))
	var tin := torch.find_child("Tin", true, false) as MeshInstance3D
	var deep := Grip.gap(all, to_torch)
	var points := PackedVector3Array()
	for p in Grips.surface(tin.mesh, Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.03))):   # what lies within 14 cm of the grip
		points.append(to_torch.affine_inverse() * (p + Vector3(0, 0, 0.03)))
	var into := Grip.under_skin(all, points)
	print("TORCH HAND skin to the tin %.2f mm, the tin under the skin %.2f mm (%d points), %d triangles" % [deep * 1000.0, into * 1000.0, points.size(), torch.find_children("*", "MeshInstance3D", true, false).reduce(func(n: int, m: MeshInstance3D) -> int: return n + m.mesh.get_faces().size() / 3, 0)])
	if Grip.under_skin(all, PackedVector3Array([skel.get_bone_global_pose(skel.find_bone("f_middle.02.R")).origin])) == 0.0:
		return _fail("the measure misses a point in the middle of a finger")
	if deep < -INSIDE or into > INSIDE:
		return _fail("skin %.2f mm inside the torch, torch %.2f mm under the skin" % [-deep * 1000.0, into * 1000.0])
	for f: String in Grip.FINGERS + ["thumb"]:
		if Grip.gap(all, to_torch, f) > TOUCH:
			return _fail("%s does not touch the torch" % f)
	var glass := torch.find_child("Lens", true, false) as MeshInstance3D
	for on: bool in [false, true]:
		_hands.call("set_torch", on)
		if ((glass.material_override as StandardMaterial3D).emission_energy_multiplier > 0.0) != on:
			return _fail("the glass glows with the light off, or not with it on")
	for pull: float in [0.0, 1.0]:
		_hands.call("set_pullback", pull)
		for i in 3:
			await process_frame
		var off := _beam_off()
		print("TORCH HAND pulled back %.0f: the beam starts %.1f mm from the lens" % [pull, off * 1000.0])
		if off > 0.005:
			return _fail("the beam starts %.1f mm from the lens" % (off * 1000.0))
	for job: Array in [[Paint.ARMS, Paint.arms()], [PaintTorch.TorchMesh.SHEET, PaintTorch.torch()]]:
		var saved := Image.load_from_file(ProjectSettings.globalize_path(job[0]))
		saved.convert((job[1] as Image).get_format())
		var n: int = Paint.colours(saved)
		print("TORCH HAND %s: %d px, %d colours" % [job[0], saved.get_height(), n])
		if n > 24 or saved.get_height() > 512:
			return _fail("%s is too rich" % job[0])
		if saved.get_data() != (job[1] as Image).get_data():
			return _fail("%s is not a fresh bake: run tools/make_arms_texture.gd or tools/bake_torch.gd, then --import" % job[0])
	print("TORCH HAND OK")
	quit(0)

# Sideways and up; ahead the light stays at the eyes on purpose (player.gd).
func _beam_off() -> float:
	var lens: Vector3 = (_player.get("_camera") as Node3D).to_local(_hands.call("lens_position"))
	var beam: Vector3 = (_player.get("_flashlight") as Node3D).position
	return Vector2(lens.x - beam.x, lens.y - beam.y).length()

func _fail(why: String) -> void:
	print("TORCH HAND FAIL: ", why)
	quit(1)
