# Screenshots of the new first-person hands and torch (#837, look sample) beside the old ones. Needs a window (not --headless).
#   python godot/tools/quiet.py --fixed-fps 60 --resolution 1280x720 -s res://tools/fp_hands_new_shot.gd -- <folder> <old|new> <place> [at=x,y,z,yaw,pitch] [retro=off]
#   ... -- <folder> turn      each new model from four sides on a neutral background, in full resolution
# In a place: the torch hand alone, the left hand with the bandage at two moments, empty just after a throw, and with the grips still old.
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const HandNew := preload("res://scripts/fp_hand_new.gd")
const HandMesh := preload("res://scripts/fp_hand_mesh.gd")
const TorchNew := preload("res://scripts/fp_torch_new.gd")
const Fit := preload("res://tools/fp_hands_fit.gd")
const LeftHand := preload("res://scripts/fp_left_hand.gd")
const SackItems := preload("res://scripts/bag_sack_items.gd")
var _a: PackedStringArray

func _initialize() -> void:
	root.get_node("Places").set("autostart", false)
	root.get_node("Menu").queue_free()
	_a = OS.get_cmdline_user_args()
	if _a[1] == "turn":
		_turn()
	else:
		_place()

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _snap(what: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_a[0], what])
	print("SHOT ", what)

func _place() -> void:
	GameData.load_data("player")["HANDS"]["model"] = _a[1]
	var gs := root.get_node("GameState")
	gs.state["minutes"] = 1320.0
	await process_frame
	Engine.set_meta("retro_on", not "retro=off" in _a)
	var scene := (load("res://scenes/places/%s.tscn" % _a[2]) as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	if scene.has_node("Guards"):
		scene.get_node("Guards").queue_free()
	var player := scene.get_node("Player") as Node3D
	player.set_process_input(false)   # the real mouse must not turn the camera
	for arg in _a:
		if arg.begins_with("at="):
			var n := arg.substr(3).split_floats(",")
			player.position = Vector3(n[0], n[1], n[2])
			player.rotation.y = deg_to_rad(n[3])
			(player.get_node("Head") as Node3D).rotation.x = deg_to_rad(n[4])
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var pre := "%s_%s_" % [_a[2], _a[1]]
	await _frames(60)
	await _snap(pre + "torch")
	var view: SubViewport = player.get("_hands_view")
	print("SHOT hands draw ", view.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME), " calls, ",
		view.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME), " triangles")
	var health := player.get_node("Health")
	gs.state["health"] = {"legs": 10.0, "arms": 40.0}
	gs.state["bag"].clear()
	gs.bag_add("bandage")
	health.start_use("bandage")
	await _frames(24)
	await _snap(pre + "bandage0")
	await _frames(42)
	await _snap(pre + "bandage1")
	health.cancel_use()
	await _frames(40)
	gs.state["bag"].clear()
	gs.bag_add("stone")
	gs.state["throwKind"] = "stone"
	Input.action_press("throw")
	await _frames(16)
	await _snap(pre + "stone")
	await _frames(30)
	Input.action_release("throw")
	await _frames(10)
	await _snap(pre + "empty")
	quit()

func _turn() -> void:
	Engine.set_meta("retro_on", false)
	var world := Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Palette.FELT_GREY
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Palette.ALUMINIUM_LIGHT
	env.environment.ambient_light_energy = 0.45
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, -35, 0)
	sun.light_energy = 1.3
	world.add_child(sun)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.position = Vector3(0, 0, 2)
	world.add_child(cam)
	cam.make_current()
	for id: String in ["torch", "open", "bandage", "only_torch"]:
		var shown := []
		for i in 4:
			var h := Node3D.new()
			world.add_child(h)
			shown.append(h)
			var at := Vector3((i - 1.5) * 0.145, -0.005, 0)
			if id == "only_torch":
				h.add_child(TorchNew.new())
				h.rotation_degrees = [Vector3(0, 90, 0), Vector3(18, 205, 0), Vector3(25, 25, 0), Vector3(60, -70, 0)][i]
				h.position = [Vector3(-0.11, 0.075, 0), Vector3(0.15, 0.05, 0), Vector3(0.05, -0.06, 0), Vector3(-0.14, -0.05, 0)][i]
				continue
			var pose := HandNew.pose(id)
			var mirror := Transform3D(Basis.from_scale(Vector3(-1, 1, 1)), Vector3.ZERO) if id == "torch" else Transform3D.IDENTITY
			var m := MeshInstance3D.new()
			m.mesh = HandMesh.mesh(pose, mirror)
			m.material_override = HandNew.skin("right" if id == "torch" else "left")
			h.add_child(m)
			if id == "torch":
				var t := TorchNew.new()
				h.add_child(t)
				var lies := mirror * Fit.torch_in_hand(pose)
				var z := lies.basis.z
				var x := Vector3.DOWN.cross(z).normalized()   # turned about its own axis so that it is not mirrored
				t.transform = Transform3D(Basis(x, z.cross(x), z), lies.origin)
			elif id == "bandage":
				var t := MeshInstance3D.new()
				t.mesh = LeftHand.mesh_of(id)
				t.material_override = SackItems.material()
				t.transform = HandMesh.held(pose)
				h.add_child(t)
			# fingers up; the back, the palm, the thumb's side, from the wrist
			var turn: Basis = [Basis.IDENTITY, Basis(Vector3.UP, PI), Basis(Vector3.UP, (-1.0 if id == "torch" else 1.0) * PI * 0.5), Basis(Vector3.RIGHT, deg_to_rad(-52)) * Basis(Vector3.UP, deg_to_rad(25))][i]
			h.transform = Transform3D(turn * Basis(Vector3.LEFT, Vector3.FORWARD, Vector3.UP), at)
		cam.size = 0.30
		await _frames(4)
		await _snap("turn_" + id)
		for n: Node in shown:
			n.queue_free()
	quit()
