# Headless test of the new first-person hands and torch (#837, look sample) with the real player and HANDS.model "new": nothing of the hand
# inside the torch or the bandage and nothing of them under the skin, the lens and the beam where they were, how much of the view they take,
# only on the hands' own render layer, triangles, sheets equal to a fresh bake (tools/bake_fp_hands.gd). And with "old": nothing new exists.
#   godot --headless --path godot --fixed-fps 60 -s res://test/fp_hands_new_test.gd
# Prints the numbers, then "FP HANDS NEW OK" (exit 0) or "FP HANDS NEW FAIL: <reason>" (exit 1). How it looks is not tested.
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const HandNew := preload("res://scripts/fp_hand_new.gd")
const HandMesh := preload("res://scripts/fp_hand_mesh.gd")
const TorchNew := preload("res://scripts/fp_torch_new.gd")
const Fit := preload("res://tools/fp_hands_fit.gd")
const Grips := preload("res://tools/left_hand_grips.gd")
const Bake := preload("res://tools/bake_fp_hands.gd")
const INSIDE := 0.0005           # metres
const HANDS_LAYER := 1 << 19
const HEIGHT := {"torch": 0.21, "bandage": 0.36}   # share of the view's height at most
const CLEAR := 0.1               # nothing nearer to the crosshair than this share of the height

var _fails: Array[String] = []
var _hands: Dictionary

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	_run()

func _check(ok: bool, why: String) -> void:
	if not ok and not why in _fails:
		_fails.append(why)

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _player() -> Node3D:
	var p := (load("res://scenes/player.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(p)
	p.set_physics_process(false)   # there is no floor
	return p

func _new_parts(p: Node) -> Array:
	return p.find_children("NewHand*", "", true, false) + p.find_children("TorchNew", "", true, false)

func _run() -> void:
	_hands = GameData.load_data("player")["HANDS"]
	_check(_hands.get("model") in ["old", "new"], "HANDS.model is \"%s\"" % _hands.get("model"))
	_hands["model"] = "old"
	var p := _player()
	await _frames(10)
	_check(_new_parts(p).is_empty(), "the old model shows something new")
	p.free()
	_hands["model"] = "new"
	p = _player()
	await _frames(10)
	var arms: Node3D = p.get("_hands")
	var eyes := (p.get("_camera") as Node3D).global_transform.affine_inverse()
	var half := tan(deg_to_rad((p.get("_hands_cam") as Camera3D).fov) * 0.5)

	# the torch hand
	var skel: Skeleton3D = arms.get("_skel")
	var right := skel.get_node("NewHandRight") as MeshInstance3D
	var torch := p.find_children("TorchNew", "", true, false)[0] as Node3D
	var tin := torch.get_node("Tin") as MeshInstance3D
	var axis: Array = arms.get("_torch_axis")
	var from: Vector3 = Basis(Vector3.UP, PI).inverse() * arms.get("FOREARM_FROM")
	var at := HandNew.right_at(axis[0], axis[1], from)
	var pose := HandNew.pose("torch")
	var faces := HandMesh.faces(pose)
	var inv := torch.global_transform.affine_inverse() * skel.global_transform * at
	var deep := Fit.gap(faces, range(8), func(q: Vector3) -> float: return TorchNew.off(inv * q))
	var into := Fit.under_skin(faces, Grips.surface(tin.mesh, inv.affine_inverse()))
	_check(Fit.under_skin(faces, PackedVector3Array([Vector3(0, 0, -0.06)])) > 0.005, "the measure misses a point in the middle of the palm")
	_report("torch", right.mesh, deep, into, _view([right, tin], eyes, half))
	var lens := torch.to_global(Vector3(0, 0, TorchNew.LENS_Z)).distance_to(arms.call("lens_position"))
	print("HANDS NEW lens %.2f mm from the old one; torch %d triangles" % [lens * 1000.0, (tin.mesh.get_faces().size() + TorchNew.lens().get_faces().size()) / 3])
	_check(lens < 0.002, "the lens moved %.1f mm" % (lens * 1000.0))
	_check((tin.mesh.get_faces().size() + TorchNew.lens().get_faces().size()) / 3 <= 310, "the torch has too many triangles")
	_check(not (skel.get_node("SleeveR") as Node3D).visible, "two right sleeves")

	# the second hand, really using the bandage
	var health := p.get_node("Health")
	var gs := root.get_node("GameState")
	gs.state["bag"].clear()
	gs.state["health"] = {"legs": 10.0, "arms": 40.0}
	gs.bag_add("bandage")
	_check(health.start_use("bandage"), "cannot use the bandage")
	await _frames(40)
	var left: Node3D = arms.get("_left")
	var sk: Skeleton3D = left.call("skeleton")
	var hand := (left.get("_new") as HandNew).get("_hands")["bandage"] as MeshInstance3D
	_check(hand.is_visible_in_tree() and sk.find_children("*", "MeshInstance3D", true, false).filter(func(m: Node) -> bool: return (m as MeshInstance3D).is_visible_in_tree()).size() == 1, "not exactly one left hand")
	var roll: MeshInstance3D = arms.get("_medicine")
	pose = HandNew.pose("bandage")
	faces = HandMesh.faces(pose)
	var lies := hand.global_transform.affine_inverse() * roll.global_transform
	deep = Fit.gap(faces, range(8), Fit.bandage_off(lies))
	into = Fit.under_skin(faces, Grips.surface(roll.mesh, lies))
	eyes = (p.get("_camera") as Node3D).global_transform.affine_inverse()
	_report("bandage", hand.mesh, deep, into, _view([hand, roll], eyes, half))
	var open := (left.get("_new") as HandNew).get("_hands")["open"] as MeshInstance3D
	left.call("grip", "stone", 1.0)
	_check(open.visible and not hand.visible, "the empty hand does not show after a throw")
	left.call("grip", "stone")
	_check(not open.visible and not hand.visible, "the grips that are still old show a new hand")
	health.cancel_use()
	for m: Node in _new_parts(p) + torch.get_children():
		if m is MeshInstance3D:
			_check((m as MeshInstance3D).layers == HANDS_LAYER, "%s is not on the hands' layer" % m.name)

	for job: Array in Bake.jobs():
		var saved := Image.load_from_file(ProjectSettings.globalize_path(Bake.OUT + job[0]))
		saved.convert(Image.FORMAT_RGBA8)
		var n := Bake.colours(saved)
		print("HANDS NEW %s: %d x %d, %d colours" % [job[0], saved.get_width(), saved.get_height(), n])
		_check(n <= 24 and maxi(saved.get_width(), saved.get_height()) <= 512, "%s is too rich" % job[0])
		_check(saved.get_data() == ((job[1] as Callable).call() as Image).get_data(), "%s is not a fresh bake: run tools/bake_fp_hands.gd, then --import" % job[0])
	if _fails.is_empty():
		print("FP HANDS NEW OK")
	for f in _fails:
		print("FP HANDS NEW FAIL: ", f)
	quit(0 if _fails.is_empty() else 1)

# [share of the height taken, distance from the crosshair as a share of it]
func _view(what: Array, eyes: Transform3D, half: float) -> Vector2:
	var top := -1.0
	var middle := 9.0
	for m: MeshInstance3D in what:
		for v in m.mesh.get_faces():
			var q := eyes * m.global_transform * v
			if q.z < -0.02:
				top = maxf(top, q.y / -q.z / half)
				middle = minf(middle, Vector2(q.x, q.y).length() / -q.z / half * 0.5)
	return Vector2((top + 1.0) * 0.5, middle)

func _report(id: String, mesh: Mesh, deep: float, into: float, view: Vector2) -> void:
	var tris := mesh.get_faces().size() / 3
	print("HANDS NEW %s: skin to it %.2f mm, it under the skin %.2f mm, %d triangles, %.1f%% of the height, %.0f%% from the crosshair" % [id, deep * 1000.0, into * 1000.0, tris, view.x * 100.0, view.y * 100.0])
	_check(deep > -INSIDE, "%s: the hand is %.2f mm inside it" % [id, -deep * 1000.0])
	_check(into < INSIDE, "%s: it is %.2f mm under the skin" % [id, into * 1000.0])
	_check(tris >= 400 and tris <= 700, "%s: the hand has %d triangles" % [id, tris])
	_check(view.x < float(HEIGHT[id]) and view.x > 0.1, "%s: %.1f%% of the height" % [id, view.x * 100.0])
	_check(view.y > CLEAR, "%s: %.0f%% from the crosshair" % [id, view.y * 100.0])
