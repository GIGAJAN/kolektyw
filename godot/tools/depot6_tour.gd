# Depot 6 screenshot tour (#601): loads the place ONCE and takes a picture from every camera listed in tools/depot6_tour.json,
# so a texture seam, a grid of dark lines or a stain repeating at the tile period is easy to spot after any texture change.
# Needs a window (NOT --headless; no display: xvfb-run -a). Cameras are free (own Camera3D, no player/flashlight): the light is
# the sky plus an ambient boost so dark faces can be read.
#   godot --path godot -s res://tools/depot6_tour.gd -- <out_dir> [name-prefix-filter] [ambient=2.5]
# Each camera in the json: {"name","pos":[x,y,z],"yaw","pitch"} (yaw 0 looks to -z, positive turns left; degrees).
extends SceneTree

var _cams: Array = []
var _out := ""
var _i := 0
var _wait := 0
var _cam: Camera3D

func _initialize() -> void:
	var a := Array(OS.get_cmdline_user_args())
	_out = String(a[0])
	DirAccess.make_dir_recursive_absolute(_out)
	var filt := ""
	var ambient := 2.5
	for arg in a.slice(1):
		if String(arg).begins_with("ambient="):
			ambient = float(String(arg).substr(8))
		else:
			filt = String(arg)
	var all: Array = JSON.parse_string(FileAccess.get_file_as_string("res://tools/depot6_tour.json"))
	for c in all:
		if filt == "" or String(c["name"]).begins_with(filt):
			_cams.append(c)
	root.get_node("Places").set("autostart", false)
	root.get_node("Menu").queue_free()
	var scene := (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	_scene = scene
	for n in scene.find_children("*", "WorldEnvironment", true, false):
		var env := (n as WorldEnvironment).environment
		env.ambient_light_energy = ambient
		env.fog_enabled = false  # the night fog hides the far side of the map: the survey wants to see it
	var player := scene.get_node("Player") as Node3D
	player.set_process_input(false)
	player.set_physics_process(false)
	player.process_mode = Node.PROCESS_MODE_DISABLED
	var sun := DirectionalLight3D.new()  # a plain survey light so roofs and walls can be read at night
	sun.rotation_degrees = Vector3(-55, 30, 0)
	sun.light_energy = 1.3
	scene.add_child(sun)
	_cam = player.get_node("Head/Camera3D") as Camera3D  # the player's own camera is the one the game renders with: move it
	_cam.far = 400.0
	_cam.fov = 75.0
	if _cams.is_empty():
		quit(1)
		return
	_place()

var _scene: Node = null

func _place() -> void:
	_wait = 0
	_aim()

func _aim() -> void:
	var c: Dictionary = _cams[_i]
	var p: Array = c["pos"]
	# hall interiors (floors, inner walls) show only around the PLAYER; the body stays at spawn, so switch them by the camera (#616)
	if _scene != null and _scene.get("cells") != null:
		_scene.cells.update(float(p[0]), float(p[2]))
	_cam.global_transform = Transform3D(Basis.from_euler(Vector3(deg_to_rad(float(c["pitch"])), deg_to_rad(float(c["yaw"])), 0.0)), Vector3(p[0], p[1], p[2]))

func _process(_d: float) -> bool:
	_wait += 1
	for h in root.find_children("*", "CanvasLayer", true, false):
		(h as CanvasLayer).visible = false  # no HUD (it appears after the first frame)
	_aim()  # the player node may still move/turn the camera, so the pose is set again every frame
	if _wait < 6:
		return false
	var name: String = _cams[_i]["name"]
	root.get_texture().get_image().save_png("%s/%s.png" % [_out, name])
	print("TOUR ", name, " ", _cam.global_position)
	_i += 1
	if _i >= _cams.size():
		quit(0)
		return true
	_place()
	return false
