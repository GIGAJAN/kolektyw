# Contact strips of how the first-person hands move (#837): eight pictures over two steps (left and right) for walking, running, crouching
# and stepping sideways, and six walking up to a wall and away again. With the real keys, in one place at night.
#   python godot/tools/quiet.py --fixed-fps 60 --resolution 1280x720 -s res://tools/fp_sway_shot.gd -- <folder> <place> at=x,y,z,yaw,pitch [wall=x,y,z,yaw,pitch] [only=walk,run,crouch,strafe,wall,push] [hold=stone] [name=m_]
# `wall`: where to start walking at a wall from. `hold`: something thrown, kept in the left hand. Needs a window (not --headless).
extends SceneTree

const KEYS := {"walk": ["move_forward"], "run": ["move_forward", "sprint"], "crouch": ["move_forward", "crouch_hold"], "strafe": ["move_right"]}
const STEPS := {"walk": [1.5, 4.0], "run": [1.95, 6.5], "crouch": [1.5, 2.9], "strafe": [1.5, 4.0]}   # metres a step, metres a second
const SMALL := Vector2i(640, 360)
var _a: PackedStringArray
var _player: CharacterBody3D
var _name := "m_"

func _initialize() -> void:
	root.get_node("Places").set("autostart", false)
	root.get_node("Menu").queue_free()
	_run()

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _arg(key: String, other := "") -> String:
	for s in _a:
		if s.begins_with(key + "="):
			return s.substr(key.length() + 1)
	return other

func _put(at: String) -> void:
	var n := at.split_floats(",")
	_player.position = Vector3(n[0], n[1], n[2])
	_player.velocity = Vector3.ZERO
	_player.rotation.y = deg_to_rad(n[3])
	(_player.get_node("Head") as Node3D).rotation.x = deg_to_rad(n[4])

func _picture() -> Image:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.resize(SMALL.x, SMALL.y, Image.INTERPOLATE_NEAREST)
	img.convert(Image.FORMAT_RGB8)
	# a cross where the fist is when you stand: how far it has gone
	var cam: Camera3D = _player.get("_hands_cam")
	var rest: Vector3 = (_player.get("_hands") as Node3D).get("FIST")
	var half := tan(deg_to_rad(cam.fov) * 0.5)
	var at := Vector2i(roundi(SMALL.x * 0.5 + rest.x / -rest.z / half * SMALL.y * 0.5), roundi(SMALL.y * 0.5 - rest.y / -rest.z / half * SMALL.y * 0.5))
	for i in range(-14, 15):
		img.set_pixelv(at + Vector2i(i, 0), Color.WHITE)
		img.set_pixelv(at + Vector2i(0, i), Color.WHITE)
	return img

func _strip(what: String, all: Array, across: int) -> void:
	var out := Image.create(SMALL.x * across, SMALL.y * ceili(float(all.size()) / across), false, Image.FORMAT_RGB8)
	for i in all.size():
		out.blit_rect(all[i], Rect2i(Vector2i.ZERO, SMALL), Vector2i(i % across, i / across) * SMALL)
	out.save_png("%s/%s%s.png" % [_a[0], _name, what])
	print("STRIP ", what)

func _run() -> void:
	_a = OS.get_cmdline_user_args()
	_name = _arg("name", "m_")
	var gs := root.get_node("GameState")
	gs.state["minutes"] = 1320.0
	await process_frame
	var scene := (load("res://scenes/places/%s.tscn" % _a[1]) as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	if scene.has_node("Guards"):
		scene.get_node("Guards").queue_free()
	_player = scene.get_node("Player")
	_player.set_process_input(false)   # the real mouse must not turn the camera
	var only := _arg("only", "walk,run,crouch,strafe").split(",")
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_put(_arg("at"))
	await _frames(60)
	if _arg("hold") != "":
		gs.bag_add(_arg("hold"))
		gs.state["throwKind"] = _arg("hold")
		Input.action_press("throw")
		await _frames(20)
	for what in only:
		var all := []
		if KEYS.has(what):
			_put(_arg("at"))
			await _frames(30)
			for k: String in KEYS[what]:
				Input.action_press(k)
			await _frames(36)
			var apart: float = float(STEPS[what][0]) * 2.0 / float(STEPS[what][1]) * 60.0 / 8.0
			var gone := 0
			for i in 8:
				await _frames(roundi(apart * i) - gone)
				gone = roundi(apart * i)
				all.append(await _picture())
			for k: String in KEYS[what]:
				Input.action_release(k)
			_strip(what, all, 4)
		elif what == "wall":
			_put(_arg("wall"))
			await _frames(40)
			for i in 6:   # three there, three back
				Input.action_press("move_forward" if i < 3 else "move_back")
				await _frames(1)
				var from := _player.position
				var n := 0
				while _player.position.distance_to(from) < 0.45 and n < 20:
					await _frames(1)
					n += 1
				Input.action_release("move_forward")
				Input.action_release("move_back")
				await _frames(3)
				all.append(await _picture())
				print("WALL frame %d, moved %.2f m, pull %.2f" % [i, _player.position.distance_to(from), _player.get("_pull")])
			_strip(what, all, 3)
		elif what == "push":
			_put(_arg("wall"))
			Input.action_press("move_forward")
			await _frames(60)
			Input.action_release("move_forward")
			await _frames(20)
			_player.call("hand_door_push")
			for i in 6:
				all.append(await _picture())
				await _frames(7)
			_strip(what, all, 3)
	Input.action_release("throw")
	quit()
