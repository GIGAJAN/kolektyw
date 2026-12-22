# Screenshots of everything that stays on the screen in a raid (#677), in depot 6, one after another in one run:
#   python godot/tools/quiet.py --resolution 1280x720 -s res://tools/raid_hud_shot.gd -- <folder> [retro=off] [only=prompt,exits]
# prompt: at a thing to pick up (prompt_bright: the same in glaring light); hold: E half held at the bike; exits: X held, the way out marked; quiet / loud: the two bars low and
# past the guard's ticks, with the dog; full: "Torba pełna" with a nearly full bag; note: a long note; travel: the trip card.
# The bars get their numbers from a stand-in (Src), so the pictures are the same every time. Needs a window (not --headless).
extends SceneTree

const Travel := preload("res://scripts/travel.gd")
const NIGHT := 1320.0

class Src extends Node:
	var noise := 0.1
	var visibility := 0.1
	var stance := "crouch"
	var beam := 0.0
	var move := "still"
	var torch_on := true

var _dir := ""
var _retro := true
var _only: PackedStringArray = []
var _scene: Node
var _player: Node3D
var _src := Src.new()

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "retro=off":
			_retro = false
		elif a.begins_with("only="):
			_only = a.substr(5).split(",")
		else:
			_dir = a
	root.get_node("Places").set("autostart", false)
	root.get_node("Menu").queue_free()
	_run()

func _run() -> void:
	var gs := root.get_node("GameState")
	gs.state["minutes"] = NIGHT
	await process_frame
	Engine.set_meta("retro_on", _retro)  # after the Menu has put the saved settings in
	_scene = (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(_scene)
	current_scene = _scene
	_player = _scene.get_node("Player")
	_player.set_process_input(false)  # the real mouse must not turn the camera
	root.add_child(_src)
	for i in 30:
		await process_frame
	for bar: String in ["NoiseBar", "VisibilityBar", "StealthEye"]:
		_player.get_node(bar).call("setup", _src)
	for id: String in ["extension_cord", "telephone_cable"]:
		gs.bag_add(id)
	if _wanted("prompt"):
		await _at_pickup()
		await _shot("prompt")
		var env: Environment = _scene.find_children("*", "WorldEnvironment", true, false)[0].environment
		var was := [env.ambient_light_source, env.ambient_light_color, env.ambient_light_energy]
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Palette.TEXT_PAPER
		env.ambient_light_energy = 6.0
		await _shot("prompt_bright")
		env.ambient_light_source = was[0]
		env.ambient_light_color = was[1]
		env.ambient_light_energy = was[2]
	_stand(Vector3(35, 0.02, 33.6), PI, -0.35)
	if _wanted("hold"):
		await _wait(20)
		Input.action_press("interact")
		var inter: Node = _player.get("interactor")
		inter.set_physics_process(false)
		inter.set_process(false)
		inter.set("progress", 0.6)
		await _shot("hold")
		Input.action_release("interact")
		inter.set("progress", 0.0)
		inter.set_physics_process(true)
		inter.set_process(true)
	if _wanted("exits"):
		_stand(Vector3(33, 0.02, 24.0), PI - 0.15, 0.0)
		Input.action_press("exit_markers")
		await _shot("exits")
		Input.action_release("exit_markers")
	_stand(Vector3(33, 0.02, 24.0), PI - 0.15, 0.0)
	if _wanted("quiet"):
		_bars(0.12, 0.2, {"noise": 90.0, "smell": false, "hear": false})
		await _shot("quiet")
	if _wanted("loud"):
		_bars(0.8, 0.9, {"noise": 40.0, "smell": true, "hear": true})
		await _shot("loud")
	_src.stance = "stand"
	_src.noise = 0.35
	_src.visibility = 0.5
	_player.get_node("StealthEye").call("set_tick", {})
	if _wanted("full"):
		while gs.bag_weight() + 1.0 < gs.bag_capacity() and gs.bag_add("medal" if gs.bag_weight() > 18.5 else "extension_cord"):
			pass
		await _wait(40)
		gs.emit_signal("bag_refused", "motor_winding")
		await _shot("full", 12)
	if _wanted("note"):
		root.get_node("Places").call("show_note", "Czas minął. Zgubiłeś po drodze: 2× medal, przedłużacz, 3× kabel miedziany, żarówka, stary zegarek", 60.0)
		await _shot("note")
	if _wanted("travel"):
		Travel.go(_scene, {"name": "Budynek testowy", "km": 1.2, "scene": "depot6"}, 0.1, 60.0)
		await _shot("travel", 60)
	quit(0)

func _wanted(id: String) -> bool:
	return _only.is_empty() or id in _only

func _bars(noise: float, vis: float, dog: Dictionary) -> void:
	_src.stance = "crouch"
	_src.noise = noise
	_src.visibility = vis
	_player.set("_crouch_toggle", true)
	_player.get_node("StealthEye").call("set_tick", {"vis": 55.0, "noise": 65.0})
	_player.get_node("NoiseBar").call("set_dog", 1, 5.0, dog)
	_dog = dog

var _dog := {}

func _stand(at: Vector3, yaw: float, pitch: float) -> void:
	_player.global_position = at
	_player.rotation.y = yaw
	(_player.get_node("Head") as Node3D).rotation.x = pitch
	_player.reset_physics_interpolation()

# In front of the first thing on the ground that can really be looked at from 1.4 m away.
func _at_pickup() -> void:
	for it: Node in _scene.get_node("Loot").find_children("*", "Area3D", true, false):
		if not it is Interactable or not it.enabled:
			continue
		var p: Vector3 = it.global_position + Vector3(0, 0.15, 0)
		for i in 4:
			var yaw := i * PI / 2.0
			var from := p + Vector3(sin(yaw), 0, cos(yaw)) * 1.3
			_stand(Vector3(from.x, maxf(0.02, p.y - 1.2), from.z), yaw, 0.0)
			await _wait(6)
			var eye := (_player.get_node("Head/Camera3D") as Camera3D).global_position
			(_player.get_node("Head") as Node3D).rotation.x = -atan2(eye.y - p.y, Vector2(eye.x - p.x, eye.z - p.z).length())
			await _wait(8)
			if _player.get("aimed") == it:
				print("AT ", it.prompt_text, " ", p)
				return
	print("no pickup can be looked at")

func _wait(n: int) -> void:
	for i in n:
		if not _dog.is_empty():
			_player.get_node("NoiseBar").call("set_dog", 1, 5.0, _dog)
		await process_frame

func _shot(id: String, wait := 40) -> void:
	await _wait(wait)
	var path := _dir.path_join("%s.png" % id)
	root.get_texture().get_image().save_png(path)
	print("SHOT ", path, " ", root.size)
