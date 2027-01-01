# Does the night frame of a raid only darken the picture (#1215)? Loads one place once, stops time at each camera and takes the same
# moment four times: none = no frame, before = the old frame (painted over in FOG_DEPOT), after = the game's frame, again = none once more
# (how much the picture changes by itself: must be 0). The HUD is hidden. Needs a window and the real renderer:
#   python godot/tools/quiet.py --rendering-driver vulkan --resolution 1280x720 --fixed-fps 60 -s res://tools/night_frame_shots.gd --
#     out=<absolute folder> place=depot6 [only=hall,rails] [edge=0.6]      edge: another nightEdge, to compare strengths
# Brightness is luma 0-255: corners = mean of the four 10 % x 10 % boxes, sides = the left and right 10 %, middle = the 20 % x 20 % box;
# brighter = share of pixels where any channel is more than 1 of 255 above "none".
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const Palette := preload("res://scripts/palette.gd")
# feet x y z, yaw, pitch, clock in minutes, torch on
const CAMERAS := {
	"depot6": {"wagons": [-45, 0.05, 46.5, 60, 5, 1260, false], "graveyard": [34, 0.05, 112, -90, 0, 1260, true],
		"yard": [-19, 0.05, 17, 165, -8, 1260, true], "rails": [-14, 0.05, 118, 205, 0, 1260, true]},
	"carpark": {"row_on": [43, 0.05, -14.6, -92, 0, 1380, true], "row_off": [43, 0.05, -14.6, -92, 0, 1380, false]},
	"pgr": {"yard_on": [33, 0.05, -75, 180, 0, 1380, true], "road_off": [48, 0.05, -40, 90, 0, 1380, false]},
	"cellar": {"room": [5.5, 0.05, 5.2, 90, 0, 1260, true]},
}

var _player: CharacterBody3D

func _initialize() -> void:
	_run()

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _run() -> void:
	var opt := {"out": "", "place": "depot6", "only": "", "edge": ""}
	for a in OS.get_cmdline_user_args():
		opt[a.get_slice("=", 0)] = a.get_slice("=", 1)
	var cameras: Dictionary = CAMERAS[opt["place"]]
	var only: Array = cameras.keys() if opt["only"] == "" else Array((opt["only"] as String).split(","))
	if opt["edge"] != "":
		GameData.load_data("raid")["RAID"]["nightEdge"] = float(opt["edge"])
	await process_frame
	root.get_node("Places").set("autostart", false)
	root.get_node("Menu").queue_free()
	root.get_node("WorldClock").set_process(false)
	var gs: Node = root.get_node("GameState")
	gs.state["minutes"] = float(cameras[only[0]][5])
	seed(1215)
	var place := (load("res://scenes/places/%s.tscn" % opt["place"]) as PackedScene).instantiate()
	root.add_child(place)
	current_scene = place
	_player = place.get_node("Player")
	_player.set_process_input(false)
	await _frames(20)
	if place.has_node("Guards"):   # nobody walks through the picture with a torch of his own
		place.get_node("Guards").free()
	var run: Node = place.get_node_or_null("RaidRun")   # the cellar has none, so no frame either
	var frame: Control = run.get("_edge") if run != null else null
	var old := _old_frame() if frame != null else null
	if frame != null:
		frame.get_parent().add_child(old)   # the same layer, so the same place in the drawing order
	for id: String in only:
		var c: Array = cameras[id]
		gs.state["minutes"] = float(c[5])
		_stand(Vector3(c[0], c[1], c[2]), c[3], c[4])
		(_player.get("_flashlight") as Node3D).visible = c[6]
		(_player.get("_hands") as Node).call("set_torch", c[6])
		await _frames(40)
		Engine.time_scale = 0.0   # also stops TIME in the shaders: every variant is the same moment
		_hide_hud(root)
		if run != null:
			run.call("_update_edge")
			old.modulate.a = float((frame.material as ShaderMaterial).get_shader_parameter("strength"))
		var none: Image
		for v: String in ["none", "before", "after", "again"]:
			if frame != null:
				frame.visible = v == "after"
				old.visible = v == "before"
			await _frames(4)
			var img := root.get_texture().get_image()
			img.convert(Image.FORMAT_RGB8)
			if v == "none":
				none = img
			if v != "again":
				img.save_png("%s/%s_%s_%s.png" % [opt["out"], opt["place"], id, v])
			print("%-8s %-10s %-7s %s" % [opt["place"], id, v, _read(img, none)])
		Engine.time_scale = 1.0
	quit(0)

# The frame as it was until #1215, kept here only to compare.
func _old_frame() -> TextureRect:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	g.colors = PackedColorArray([Color(Palette.FOG_DEPOT, 0.0), Color(Palette.FOG_DEPOT, 0.0), Palette.FOG_DEPOT])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 128
	tex.height = 128
	var rect := TextureRect.new()
	rect.texture = tex
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	return rect

func _hide_hud(n: Node) -> void:
	if n is CanvasLayer and (n as CanvasLayer).layer >= 2:
		(n as CanvasLayer).visible = false
	for c in n.get_children():
		_hide_hud(c)

func _stand(at: Vector3, yaw: float, pitch: float) -> void:
	_player.position = at
	_player.rotation.y = deg_to_rad(yaw)
	(_player.get_node("Head") as Node3D).rotation.x = deg_to_rad(pitch)
	for k in ["_prev_body", "_tick_body"]:
		_player.set(k, _player.global_position)
	_player.reset_physics_interpolation()

func _read(img: Image, none: Image) -> String:
	var w := img.get_width()
	var h := img.get_height()
	var a := img.get_data()
	var b := none.get_data()
	var sum := [0.0, 0.0, 0.0]   # corners, sides, middle
	var count := [0, 0, 0]
	var brighter := 0
	for y in h:
		var in_corner_row := y < h / 10 or y >= h - h / 10
		var in_mid_row := absi(y - h / 2) < h / 10
		for x in w:
			var i := (y * w + x) * 3
			if a[i] > b[i] + 1 or a[i + 1] > b[i + 1] + 1 or a[i + 2] > b[i + 2] + 1:
				brighter += 1
			var side := x < w / 10 or x >= w - w / 10
			var mid := in_mid_row and absi(x - w / 2) < w / 10
			if not side and not mid:
				continue
			var l := 0.2126 * a[i] + 0.7152 * a[i + 1] + 0.0722 * a[i + 2]
			for k in [[0, side and in_corner_row], [1, side], [2, mid]]:
				if k[1]:
					sum[k[0]] += l
					count[k[0]] += 1
	return "corners %6.2f  sides %6.2f  middle %6.2f  brighter %6.2f %%" % [
		sum[0] / count[0], sum[1] / count[1], sum[2] / count[2], 100.0 * brighter / (w * h)]
