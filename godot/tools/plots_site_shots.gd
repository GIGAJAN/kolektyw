# Pictures of the whole allotment garden (#828) with their cost (needs a real window):
#   python godot/tools/quiet.py --resolution 1280x720 -s res://tools/plots_site_shots.gd -- out=<absolute folder> [only=gate,well] [bright]
# bright = the same picture with strong even light and no fog, to judge the surfaces (file name ends in _brightened).
# brightness = mean of the grey picture, 0..255 (#949).
# "above" is always bright: the layout seen from straight above, no player ever sees it.
# hour=3,6,13 = the game clock at those hours, one after the other (#979; file name ends in _h03, _h06...); without it 23:00, as these pictures always were.
# burn = the stove in its shed at work (#832).
# open=Phone,MapBoard,Radio = after the views, what you see when you have pressed E at that thing (#833; files use_phone_h13...).
# hide=Guardhouse,Phone = without these things, to see what they cost.
# sheds=electronics = with these sheds paid for (#834; file name ends in _built). say=board = also what E says there with too little.
# stage=0,3,6 = those stages of the space elevator, one after the other (file name ends in _s3).
extends SceneTree

# name -> eye position, yaw, pitch, torch on
const VIEWS := {
	"gate_looking_in": [Vector3(2.0, 1.7, 21.0), 4.0, -3.0, false],
	"gate_looking_in_torch": [Vector3(2.0, 1.7, 21.0), 4.0, -5.0, true],
	"mid_path": [Vector3(1.7, 1.7, 9.6), 12.0, -4.0, true],
	"mid_path_no_torch": [Vector3(1.7, 1.7, 9.6), 12.0, -4.0, false],
	"far_end_looking_back": [Vector3(1.5, 1.7, -19.6), 176.0, 0.0, false],
	"elevator_plot": [Vector3(3.4, 1.7, 4.9), -52.0, -13.0, true],
	"well": [Vector3(-1.5, 1.7, 5.0), 43.0, -19.0, true],
	"fence_to_forest": [Vector3(28.6, 1.7, 14.5), -14.0, 2.0, true],
	"fence_hole": [Vector3(28.0, 1.7, 6.9), -78.0, -14.0, true],
	"gate_from_inside": [Vector3(1.6, 1.7, 18.6), 185.0, 5.0, false],
	"tinshed": [Vector3(22.4, 1.7, 12.7), 205.0, -4.0, true],
	"ruin": [Vector3(-20.2, 1.7, 1.2), 52.0, -9.0, true],
	"privy": [Vector3(-24.2, 1.7, -14.9), 22.0, -5.0, true],
	"greenhouse": [Vector3(6.0, 1.7, -11.9), -42.0, -13.0, true],
	"sample_corner": [Vector3(-6.2, 1.7, 20.5), 13.0, -9.0, false],
	"chimney": [Vector3(3.0, 1.7, 12.0), 27.0, 9.0, false],
	"pylons": [Vector3(-8.0, 1.7, 7.0), -42.0, 9.0, false],
	"middle_scarecrow": [Vector3(2.4, 1.7, 3.7), -58.0, -30.0, true],
	"middle_barrow": [Vector3(2.7, 1.7, -4.0), -57.0, -32.0, true],
	"middle_bench": [Vector3(-6.0, 1.7, 7.3), -8.0, -26.0, true],
	"middle_roll": [Vector3(-6.0, 1.7, 7.6), 48.0, -34.0, true],
	"middle_trunk": [Vector3(0.6, 1.7, 1.7), 50.0, -24.0, true],
	"middle_fence": [Vector3(1.5, 1.7, -1.4), 60.0, -22.0, true],
	"middle_foil": [Vector3(5.4, 1.7, -11.6), -28.0, -22.0, true],
	"middle_tyres": [Vector3(1.9, 1.7, 8.8), -57.0, -32.0, true],
	"middle_bricks": [Vector3(2.8, 1.7, 13.4), -68.0, -32.0, true],
	"middle_cabbage": [Vector3(-1.4, 1.7, -9.6), 47.0, -26.0, true],
	"middle_east": [Vector3(15.6, 1.7, 7.4), -62.0, -6.0, false],
	"middle_west": [Vector3(-9.0, 1.7, 7.4), 62.0, -6.0, false],
	"shelter_from_gate": [Vector3(2.0, 1.7, 20.2), -54.0, -3.0, false],  # the lean-to (#830)
	"shelter_4m": [Vector3(6.56, 1.7, 18.48), -46.5, -6.0, true],
	"shelter_inside": [Vector3(8.01, 1.7, 14.87), -78.3, -15.0, true],
	"shelter_bed": [Vector3(10.05, 1.7, 15.53), 2.7, -24.0, false],
	"shelter_wardrobe": [Vector3(8.90, 1.7, 14.23), -121.0, -8.0, true],
	"shelter_hearth": [Vector3(9.03, 1.7, 17.71), -56.6, -34.0, true],
	"shelter_back": [Vector3(10.35, 1.7, 9.12), -174.6, -5.0, true],
	"shelter_line": [Vector3(3.23, 1.7, 14.24), -85.5, -3.0, true],
	"elevator_20m": [Vector3(2.2, 1.7, 18.3), -21.4, 18.0, false],  # the space elevator (#831), with stage=
	"elevator_20m_torch": [Vector3(2.2, 1.7, 18.3), -21.4, 18.0, true],
	"elevator_gate": [Vector3(2.0, 1.7, 21.0), -14.0, 14.0, false],
	"elevator_far_end": [Vector3(1.5, 1.7, -19.6), -157.0, 16.0, false],
	"elevator_shelter": [Vector3(6.4, 1.7, 14.8), -11.6, 22.0, false],
	"elevator_station": [Vector3(4.55, 1.7, 1.45), -62.0, -13.0, true],
	"elevator_foot": [Vector3(4.6, 1.7, 5.9), -40.0, 6.0, true],
	"elevator_up": [Vector3(7.2, 1.7, 3.2), -33.0, 62.0, true],
	"shed_stove": [Vector3(2.0, 1.7, 15.2), 113.0, -3.0, true],  # the two working sheds (#832); burn = the stove at work
	"shed_stove_gate": [Vector3(1.1, 1.7, 20.6), 36.0, 2.0, true],
	"shed_stove_near": [Vector3(-1.1, 1.7, 19.4), 24.0, 0.0, true],
	"shed_stove_inside": [Vector3(0.15, 1.7, 17.45), 72.0, -14.0, true],
	"shed_stove_corner": [Vector3(-0.9, 1.7, 17.1), 330.0, -28.0, true],
	"shed_stove_glow": [Vector3(-3.0, 1.7, 21.0), -30.0, 5.0, false],
	"shed_stove_dark": [Vector3(2.9, 1.7, 18.6), 62.0, 5.0, false],
	"shed_bench": [Vector3(20.4, 1.7, 8.1), 4.0, -3.0, true],
	"shed_bench_side": [Vector3(16.2, 1.7, 6.6), -56.0, -2.0, true],
	"shed_bench_east": [Vector3(25.0, 1.7, 5.4), 72.0, -2.0, true],
	"shed_bench_inside": [Vector3(20.55, 1.7, 4.9), 9.0, -14.0, true],
	"shed_all": [Vector3(20.2, 1.8, 20.4), 40.0, 4.0, false],
	"hut_gate": [Vector3(2.3, 1.7, 21.9), -61.0, 0.0, false],  # the watchman's hut (#833)
	"hut_path": [Vector3(2.0, 1.7, 17.6), -112.0, 1.0, false],
	"hut_close": [Vector3(3.9, 1.7, 19.0), -108.0, -2.0, true],
	"hut_corner": [Vector3(5.0, 1.7, 22.1), -48.0, -4.0, true],
	"hut_door": [Vector3(5.35, 1.7, 19.5), -98.0, -10.0, false],
	"hut_door_torch": [Vector3(5.35, 1.7, 19.5), -98.0, -10.0, true],
	"hut_inside_left": [Vector3(6.9, 1.7, 20.3), -20.0, -12.0, true],
	"hut_inside_out": [Vector3(7.9, 1.7, 19.6), 105.0, -10.0, false],
	"hut_back": [Vector3(11.2, 1.7, 17.6), 118.0, 0.0, true],
	"hut_both": [Vector3(2.4, 1.7, 12.4), 192.0, 0.0, false],  # the gate from inside: the hut left, the stove shed right
	"hut_radio": [Vector3(9.6, 1.7, 15.5), -72.0, -16.0, true],
	"build_front": [Vector3(-7.15, 1.7, -5.7), 0.0, -6.0, true],  # the ruin with a price, or with sheds= the shed that stands there then (#834)
	"build_board": [Vector3(-6.09, 1.7, -7.32), 2.0, -11.0, true],
	"build_path": [Vector3(1.2, 1.7, -5.6), 56.0, -1.0, false],
	"build_near": [Vector3(-2.6, 1.7, -7.6), 51.0, -1.0, true],
	"build_near_dark": [Vector3(-2.6, 1.7, -7.6), 51.0, -1.0, false],
	"build_back": [Vector3(-11.4, 1.7, -14.9), -130.0, 2.0, true],
	"build_door": [Vector3(-7.55, 1.7, -9.68), -19.0, -14.0, true],
	"build_door_dark": [Vector3(-7.55, 1.7, -9.68), -19.0, -14.0, false],
	"build_shelf": [Vector3(-6.76, 1.7, -10.46), 27.0, -13.0, true],
	"build_table": [Vector3(-7.13, 1.7, -11.53), -81.0, -32.0, true],
	"edge_close": [Vector3(29.0, 1.7, 5.0), -88.0, 6.0, false],  # the wood from the fence, by daylight (#979)
	"west_sky": [Vector3(3.0, 1.7, 9.0), 80.0, 8.0, false],
	"above": [Vector3(0, 80, 0), 0.0, -90.0, false],
}
const BRIGHT := 7.0

func _initialize() -> void:
	_run()

func _run() -> void:
	var out := ""
	var only: PackedStringArray = []
	var bright := false
	var burn := false
	var sheds: PackedStringArray = []
	var say := false
	var stages: Array = [-1]
	var hours: Array = [23.0]
	var by_hour := false
	var open: PackedStringArray = []
	var hide: PackedStringArray = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
		elif a.begins_with("only="):
			only = a.substr(5).split(",")
		elif a.begins_with("stage="):
			stages = Array(a.substr(6).split(",")).map(func(t: String) -> int: return int(t))
		elif a.begins_with("hour="):
			hours = Array(a.substr(5).split(",")).map(func(t: String) -> float: return float(t))
			by_hour = true
		elif a.begins_with("hide="):
			hide = a.substr(5).split(",")
		elif a.begins_with("sheds="):
			sheds = a.substr(6).split(",")
		elif a.begins_with("open="):
			open = a.substr(5).split(",")
		bright = bright or a == "bright"
		burn = burn or a == "burn"
		say = say or a == "say=board"
	root.get_node("WorldClock").set_process(false)
	root.get_node("Places").set("autostart", false)
	root.get_node("Menu").queue_free()
	for id in sheds:
		root.get_node("GameState").state["sheds"][id] = 1
	var place := (load("res://scenes/places/plots.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(place)
	var player := place.get_node("Player") as Node3D
	player.set_process_input(false)
	player.set_physics_process(false)
	for i in 40:
		await process_frame
	for n in root.find_children("*", "CanvasLayer", true, false):
		if not n.is_in_group("retro_pass"):
			(n as CanvasLayer).visible = false
	for title in hide:
		place.get_node(title).process_mode = Node.PROCESS_MODE_DISABLED
		(place.get_node(title) as Node3D).visible = false
	if bright:
		_light(place)
	if burn:  # the stove in its shed held at half its work, and as much smoke as it makes by then (#832)
		place.get_node("Stove").get("fire").call("hold", 0.5, false)
		var smoke := place.get_node("Sheds").get("smoke") as CPUParticles3D
		smoke.preprocess = 4.5
		place.get_node("Sheds").set("_smoke_left", 1000.0)
		for i in 20:
			await process_frame
	paused = true  # the player's hands would drag the torch behind when the camera jumps
	var head := player.get_node("Head") as Node3D
	var torch := player.get_node("Head/Camera3D/Flashlight") as Node3D
	for v: String in VIEWS:
		if not only.is_empty() and not only.has(v) or v == "above" and only.is_empty() and not bright:
			continue
		var s := VIEWS[v] as Array
		player.position = s[0] - Vector3(0, 1.7, 0)
		player.rotation.y = deg_to_rad(s[1])
		head.position.y = 1.7
		head.rotation = Vector3(deg_to_rad(s[2]), 0, 0)
		torch.visible = s[3]
		if v == "above":
			_light(place)
			var cam := Camera3D.new()
			cam.projection = Camera3D.PROJECTION_ORTHOGONAL
			cam.size = 54.0
			cam.position = s[0]
			cam.rotation_degrees.x = -90.0
			place.add_child(cam)
			cam.make_current()
		paused = false  # what goes by how near you are (lamps, small things) looks where the camera is now
		for i in 3:
			await process_frame
		paused = true
		for h: float in hours:
			for st: int in stages:
				root.get_node("GameState").state["minutes"] = h * 60.0
				if st >= 0:
					place.get_node("ElevatorSite").call("set_stage", st)
				for i in 12:
					await process_frame
				var img := root.get_texture().get_image()
				img.save_png("%s/%s%s%s%s%s%s.png" % [out, v, "_built" if not sheds.is_empty() else "", "_s%d" % st if st >= 0 else "", "_h%02d" % int(h) if by_hour else "", "_burn" if burn else "", "_brightened" if bright or v == "above" else ""])
				img.convert(Image.FORMAT_L8)
				var sum := 0.0
				for b in img.get_data():
					sum += b
				print("SHOT %s stage=%d hour=%.2f brightness=%.2f draw_calls=%d primitives=%d" % [v, st, h, sum / (img.get_width() * img.get_height()), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])
	paused = false
	if say and sheds.is_empty():  # 370 roubles and 11 kg of steel: the line under the crosshair and the answer to E
		root.get_node("GameState").state["money"] = 370
		root.get_node("GameState").state["metals"]["steel"] = 11.0
		player.position = VIEWS["build_board"][0] - Vector3(0, 1.7, 0)
		player.rotation.y = deg_to_rad(VIEWS["build_board"][1])
		head.rotation.x = deg_to_rad(VIEWS["build_board"][2])
		torch.visible = true
		for n in root.find_children("*", "CanvasLayer", true, false):
			(n as CanvasLayer).visible = true
		for h: float in hours:
			root.get_node("GameState").state["minutes"] = h * 60.0
			for i in 20:
				await process_frame
			place.get_node("Build/Electronics/Offer").emit_signal("used")
			for i in 10:
				await process_frame
			root.get_texture().get_image().save_png("%s/build_missing_h%02d.png" % [out, int(h)])
	for title in open:
		for h: float in hours:
			root.get_node("GameState").state["minutes"] = h * 60.0
			var it := place.get_node(title) as Node3D
			player.global_position = it.global_transform * {"Phone": Vector3(0.2, 0.0, -0.45), "MapBoard": Vector3(-0.1, -1.53, 1.1), "Radio": Vector3(1.0, 0.0, 0.0), "Build/Electronics/BenchPlace/ElectronicsBench": Vector3(-0.75, 0.0, 0.0)}[title]
			if title.ends_with("ElectronicsBench"):
				root.get_node("GameState").state["bag"] = ["old_radio", "circuit_board"]
				it.call("_on_used")
			else:
				it.call("open", true)
			for i in 90:
				await process_frame
			root.get_texture().get_image().save_png("%s/use_%s_h%02d.png" % [out, title.get_file().to_lower(), int(h)])
			match title:
				"Phone": it.get("view").call("hang_up", true)
				"MapBoard": it.call("_close", true)
				"Radio": it.call("close", true)
				_: it.get("_game").call("cancel")
			for i in 5:
				await process_frame
	quit(0)

func _light(place: Node) -> void:
	var env := (place.get_node("WorldEnvironment") as WorldEnvironment).environment
	env.ambient_light_energy = BRIGHT
	env.ambient_light_color = preload("res://scripts/palette.gd").BALLAST
	env.fog_enabled = false
