# Pictures and brightness numbers of the folding bike's dynamo lamp (#1182, scripts/bike_lamp.gd) on the allotments at
# night, from the saddle, the HUD as in the game. The bike STANDS at one spot and the lamp is fed the speeds by hand,
# so that nothing but the light differs between the pictures:
#   python godot/tools/quiet.py --rendering-method forward_plus --fixed-fps 60 --resolution 1280x720 -s res://tools/bike_lamp_shot.gd -- <folder, full path>
# Writes <folder>/bike_lamp_rest.png, _slow.png, _fast.png (hand torch off), _rest_torch.png, _slow_torch.png, _both.png
# (the same with the torch on), _slow_a.png, _b, _c (the darkest, the typical and the brightest of the slow samples: the flicker) and _model.png (the parked bike's
# dynamo and lamp close up from outside: a white lamp at the camera for this picture only, and the lamp made to glow
# as at full speed so that its glass can be judged). Prints the mean luminance (0..255) of PATCH in each, and the
# ratios the lamp was tuned by. Needs a window. The person's save is not written.
extends SceneTree

const START := Vector3(1.9, 0.02, 21.0)   # on the main path just inside the gate, looking north along it
const PATCH := Rect2i(540, 434, 200, 60)   # of a 1280 x 720 picture: the path about 3 m ahead of the front wheel
const SLOW := 2.5
const FAST := 5.5
const SLOW_SAMPLES := 15    # the light wavers when slow: one frame says little, so the mean of these counts
const SAMPLE_EVERY := 7     # frames

func _initialize() -> void:
	root.get_node("Places").set("autostart", false)
	root.get_node("Menu").queue_free()
	_run()

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _save(path: String, bike: Node) -> void:
	await RenderingServer.frame_post_draw
	if root.get_texture().get_image().save_png(path) != OK:
		print("SHOT FAIL: cannot write %s (give the folder as a full path)" % path)
		return
	var lamp := (bike.get("look") as Node3D).get_node("Look/Lamp")
	print("SHOT %s: %.2f m/s, lamp energy %.3f" % [path, bike.get("speed"), float(lamp.call("energy"))])

# Hold the lamp at a speed for some frames; the bike itself does not move.
func _feed(lamp: Node, speed: float, frames: int) -> void:
	for i in frames:
		lamp.call("tick", 1.0 / 60.0, speed, true)
		await process_frame

func _grab() -> Image:
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()

# Mean Rec.709 luma of PATCH, 0..255.
func _luma(img: Image) -> float:
	var sum := 0.0
	for y in range(PATCH.position.y, PATCH.end.y):
		for x in range(PATCH.position.x, PATCH.end.x):
			var c := img.get_pixel(x, y)
			sum += 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b
	return sum * 255.0 / PATCH.get_area()

func _row(what: String, energy: float, luma: float, lamp: Node) -> void:
	print("| %-22s | %6.3f | %7.2f | %s" % [what, energy, luma, _glass(lamp)])

# How much of the lit glass is filled in.
func _glass(lamp: Node) -> String:
	var glow := lamp.get_node("Glow") as MeshInstance3D
	if not glow.visible:
		return "glass dark"
	return "glass scissor %.2f" % (glow.material_override as StandardMaterial3D).alpha_scissor_threshold

# Rest, slow and fast with the torch as it is; [rest, slow, fast] patch luminance.
func _measure(folder: String, lamp: Node, torch_on: bool) -> Array:
	var tail := "_torch" if torch_on else ""
	var said := ", torch on" if torch_on else ", torch off"
	await _feed(lamp, 0.0, 30)
	var img := await _grab()
	img.save_png(folder + "/bike_lamp_rest%s.png" % tail)
	var rest := _luma(img)
	_row("rest" + said, float(lamp.call("energy")), rest, lamp)
	await _feed(lamp, SLOW, 30)
	var pics := []
	var lumas := []
	var mean := 0.0
	for i in SLOW_SAMPLES:
		await _feed(lamp, SLOW, SAMPLE_EVERY)
		img = await _grab()
		pics.append(img)
		lumas.append(_luma(img))
		mean += float(lumas[i]) / SLOW_SAMPLES
		_row("slow %d%s" % [i, said], float(lamp.call("energy")), lumas[i], lamp)
	var typical := 0
	for i in SLOW_SAMPLES:
		if absf(float(lumas[i]) - mean) < absf(float(lumas[typical]) - mean):
			typical = i
	(pics[typical] as Image).save_png(folder + "/bike_lamp_slow%s.png" % tail)
	if not torch_on:
		# the flicker's proof: the darkest, the typical and the brightest of the samples
		var picks := [lumas.find(lumas.min()), typical, lumas.find(lumas.max())]
		for i in 3:
			(pics[picks[i]] as Image).save_png(folder + "/bike_lamp_slow_%s.png" % ["a", "b", "c"][i])
	print("| slow%s: mean of %d = %.2f, from %.2f to %.2f; the picture is number %d" % [said, SLOW_SAMPLES, mean, lumas.min(), lumas.max(), typical])
	await _feed(lamp, FAST, 30)
	img = await _grab()
	img.save_png(folder + ("/bike_lamp_both.png" if torch_on else "/bike_lamp_fast.png"))
	var fast := _luma(img)
	_row("fast" + said, float(lamp.call("energy")), fast, lamp)
	await _feed(lamp, 0.0, 30)
	img = await _grab()
	_row("rest again" + said, float(lamp.call("energy")), _luma(img), lamp)   # how much the place itself changes meanwhile
	print("| lamp share%s: slow %.2f, fast %.2f, fast / slow %.2f; fast / rest patch %.2f" % [said, mean - rest, fast - rest,
			(fast - rest) / maxf(mean - rest, 0.001), fast / maxf(rest, 0.001)])
	return [rest, mean, fast]

func _run() -> void:
	var folder := OS.get_cmdline_user_args()[0]
	var gs := root.get_node("GameState")
	gs.save_path = "user://shot_save.json"
	gs.state["minutes"] = 1320.0   # 22:00
	await process_frame
	var scene := (load("res://scenes/places/plots.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	var player := scene.get_node("Player") as CharacterBody3D
	player.set_process_input(false)   # the real mouse must not turn the head
	await _frames(30)
	var torch := player.get_node("Head/Camera3D/Flashlight") as Light3D
	torch.visible = false
	var bike := scene.get_node("BikeRide")
	if not bike.call("mount", player):
		print("SHOT FAIL: could not get on")
		quit(1)
		return
	player.global_position = START
	player.rotation.y = 0.0
	bike.set("head_yaw", 0.0)
	bike.set("pitch", deg_to_rad(-8.0))
	await _frames(280)   # the note with the keys has gone
	var lamp := (bike.get("look") as Node3D).get_node("Look/Lamp")
	lamp.set_physics_process(false)
	await _feed(lamp, 0.0, 2)
	var from := (lamp as Node3D).global_position
	var ahead: Vector3 = bike.call("ahead")
	var spot := Vector3(from.x, START.y, from.z) + ahead.normalized() * 3.8   # the wheel stands about 0.8 m out
	print("renderer %s on %s; patch %s; 3 m ahead of the wheel is pixel %s" % [RenderingServer.get_current_rendering_method(),
			RenderingServer.get_video_adapter_name(), PATCH, root.get_camera_3d().unproject_position(spot)])
	print("| what                   | energy | patch luminance 0..255 | lit glass")
	await _measure(folder, lamp, false)
	torch.visible = true
	await _feed(lamp, 0.0, 6)
	await _measure(folder, lamp, true)
	torch.visible = false
	lamp.set_physics_process(true)
	bike.set("speed", 0.0)
	await _frames(20)
	if not bike.call("dismount"):
		print("SHOT FAIL: could not get off")
	await _frames(5)
	var model := (bike.get("look") as Node3D).get_node("Look") as Node3D
	lamp.set_physics_process(false)
	for i in 20:
		lamp.call("tick", 1.0 / 60.0, 4.5, true)
	if lamp.get("light") != null:
		(lamp.get("light") as Light3D).visible = false   # only the glass: the beam would wash the picture out
	var cam := Camera3D.new()
	cam.fov = 50.0
	cam.near = 0.03
	scene.add_child(cam)
	var front: Transform3D = model.global_transform * (lamp as Node3D).transform
	cam.global_position = front * Vector3(0.56, 0.50, 0.62)
	cam.look_at(front * Vector3(0.385, 0.57, 0.02))
	cam.make_current()
	var extra := OmniLight3D.new()
	extra.omni_range = 4.0
	extra.light_energy = 1.3
	cam.add_child(extra)
	for layer: CanvasLayer in root.find_children("*", "CanvasLayer", true, false):   # prompts and hands off; the retro pass stays
		var script := layer.get_script() as Script
		layer.visible = script != null and script.resource_path.ends_with("retro_pass.gd")
	await _frames(4)
	await _save(folder + "/bike_lamp_model.png", bike)
	quit(0)
