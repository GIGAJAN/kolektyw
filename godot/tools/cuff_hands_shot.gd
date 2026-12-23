# Screenshots of the two handcuff games as you see them: your own cuffed hands (#955), every state from one spot.
#   python godot/tools/quiet.py --resolution 1280x720 -s res://tools/cuff_hands_shot.gd -- <folder> <place> <name> [retro=off] [torch] [at=x,y,z,yaw,pitch] [only=pick_off,rub_in]
# Prints what the hands' own view draws in each. Needs a window (not --headless).
extends SceneTree

var _args: PackedStringArray
var _player: Node3D
var _only := PackedStringArray()

func _initialize() -> void:
	root.get_node("Places").set("autostart", false)
	root.get_node("Menu").queue_free()
	_run()

func _run() -> void:
	_args = OS.get_cmdline_user_args()
	root.get_node("GameState").state["minutes"] = 1320.0
	await process_frame
	Engine.set_meta("retro_on", not "retro=off" in _args)
	var scene := (load("res://scenes/places/%s.tscn" % _args[1]) as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	if scene.has_node("Guards"):
		scene.get_node("Guards").queue_free()
	_player = scene.get_node("Player")
	_player.set_process_input(false)
	for arg in _args:
		if arg.begins_with("at="):
			var n := arg.substr(3).split_floats(",")
			_player.position = Vector3(n[0], n[1], n[2])
			_player.rotation.y = deg_to_rad(n[3])
			(_player.get_node("Head") as Node3D).rotation.x = deg_to_rad(n[4])
		elif arg.begins_with("only="):
			_only = arg.substr(5).split(",")
	(_player.get("_flashlight") as Light3D).visible = "torch" in _args
	for i in 40:
		await process_frame
	var cuffs: Node = _player.get_node("Cuffs")
	cuffs.call("put_on")
	await _pick(cuffs)
	await _rub(cuffs)
	quit()

func _wants(what: String) -> bool:
	return _only.is_empty() or what in _only

func _pick(cuffs: Node) -> void:
	cuffs.call("take_wire")
	cuffs.call("start_pick")
	var pick: Node = cuffs.get("picking")
	pick.set_process(false)   # driven by hand: the real mouse is not here
	var view: Node3D = pick.get("_view")
	pick.set("target", 0.72)
	pick.set("pos", 0.30)
	_go(view, 30)
	await _shot("pick_off")
	pick.set("pos", 0.60)
	_go(view, 12)
	await _shot("pick_near")
	pick.set("pos", 0.72)
	for i in 80:
		pick.call("step", 1.0 / 60.0)
		_go(view, 1)
	await _shot("pick_in")
	pick.set("pos", 0.45)
	pick.call("step", 1.0 / 60.0)
	pick.set("strain", 0.08)
	_go(view, 12)
	await _shot("pick_forcing")
	pick.set("strain", 0.0)
	pick.set("speed", 0.0)
	pick.set("pos", 0.72)
	while not pick.get("done"):
		pick.call("step", 0.05)
		_go(view, 3)
	_go(view, 14)
	await _shot("pick_sprung")
	_go(view, 90)
	await process_frame
	await _shot("after")

func _rub(cuffs: Node) -> void:
	cuffs.call("put_on")
	var props := get_nodes_in_group("cuff_props")
	var stand_in := Node3D.new()   # a place with no stump of its own
	current_scene.add_child(stand_in)
	cuffs.call("start_rub", props[0].call("edge_node", 0) if not props.is_empty() and "edge" in _args else stand_in)
	var rub: Node = cuffs.get("rubbing")
	rub.set_process(false)
	var view: Node3D = rub.get("_view")
	_go(view, 30)
	var beat: float = rub.call("beat")
	rub.set("time", beat * 0.08)
	_go(view, 12)
	await _shot("rub_off")
	for n in 7:
		rub.set("time", beat * (n + 1.5))
		_go(view, 6)
		rub.call("press", -1 if n % 2 == 0 else 1)
		_go(view, 3)
	await _shot("rub_in")
	rub.set("time", beat * 8.95)
	_go(view, 12)
	await _shot("rub_off_7")
	for n in range(8, 13):
		rub.set("time", beat * (n + 1.5))
		_go(view, 6)
		rub.call("press", 1 if n % 2 == 0 else -1)
	_go(view, 14)
	await _shot("rub_parted")

# Runs the view on by so many sixtieths of a second (a slow machine gives the same pictures).
func _go(view: Node3D, ticks: int) -> void:
	for i in ticks:
		if is_instance_valid(view) and not view.is_queued_for_deletion():
			view.set_process(false)
			view.call("step", 1.0 / 60.0)

func _shot(what: String) -> void:
	if not _wants(what):
		return
	await process_frame
	await process_frame
	root.get_texture().get_image().save_png("%s/%s_%s.png" % [_args[0], _args[2], what])
	var view: SubViewport = _player.get("_hands_view")
	print("SHOT %s %s: hands %d draw calls %d triangles" % [_args[2], what,
		view.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME), view.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)])
