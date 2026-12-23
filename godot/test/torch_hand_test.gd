# Headless test of the first-person torch hand (#837): how much of the view it takes, how far out it is, nothing of the hand inside the torch,
# the beam starts at the lens (in the open and against a wall), and both pictures equal a fresh bake (tools/make_arms_texture.gd).
#   godot --headless --path godot --fixed-fps 60 -s res://test/torch_hand_test.gd
# Prints the numbers, then "TORCH HAND OK" (exit 0) or "TORCH HAND FAIL: <reason>" (exit 1). How it looks is not tested.
extends SceneTree

const PlayerScene := preload("res://scenes/player.tscn")
const Paint := preload("res://tools/make_arms_texture.gd")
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
	var inmost := 9.0
	var axis: Array = _hands.get("_torch_axis")
	var ends: Vector2 = _hands.get("_torch").call("extent_from_grip")
	var hand: PackedVector3Array = _hands.call("_hand_vertices")
	for v in hand:
		var p := to_eyes * v
		if p.z < -0.05 and p.x > 0.0:
			top = maxf(top, p.y / -p.z / half)
		var off := v - (axis[0] as Vector3)
		var along := off.dot(axis[1])
		if along > ends.x and along < ends.y:
			inmost = minf(inmost, (off - (axis[1] as Vector3) * along).length() - float(axis[2]))
	for m: MeshInstance3D in (_hands.get("_torch") as Node).find_children("*", "MeshInstance3D", true, false):
		for v in m.mesh.get_faces():
			var p := (_player.get("_camera") as Node3D).global_transform.affine_inverse() * m.global_transform * v
			top = maxf(top, p.y / -p.z / half)
	var share := (top + 1.0) * 0.5
	var fist := (to_eyes * (axis[0] as Vector3)).length()
	print("TORCH HAND takes %.1f%% of the height, fist %.3f m from the eyes, nearest skin to the barrel %.1f mm" % [share * 100.0, fist, inmost * 1000.0])
	if share > MAX_HEIGHT or share < 0.1:
		return _fail("it takes %.1f%% of the height" % (share * 100.0))
	if fist < NEAREST:
		return _fail("the fist is %.2f m from the eyes" % fist)
	if inmost < 0.0:
		return _fail("the hand is %.1f mm inside the torch" % (-inmost * 1000.0))
	for pull: float in [0.0, 1.0]:
		_hands.call("set_pullback", pull)
		for i in 3:
			await process_frame
		var off := _beam_off()
		print("TORCH HAND pulled back %.0f: the beam starts %.1f mm from the lens" % [pull, off * 1000.0])
		if off > 0.005:
			return _fail("the beam starts %.1f mm from the lens" % (off * 1000.0))
	for job: Array in [[Paint.ARMS, Paint.arms()], [Paint.TorchMesh.SHEET, Paint.torch()]]:
		var saved := Image.load_from_file(ProjectSettings.globalize_path(job[0]))
		saved.convert(Image.FORMAT_RGB8)
		var n: int = Paint.colours(saved)
		print("TORCH HAND %s: %d px, %d colours" % [job[0], saved.get_height(), n])
		if n > 24 or saved.get_height() > 512:
			return _fail("%s is too rich" % job[0])
		if saved.get_data() != (job[1] as Image).get_data():
			return _fail("%s is not a fresh bake: run tools/make_arms_texture.gd, then --import" % job[0])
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
