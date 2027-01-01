# Does the night frame of a raid only darken the picture (#1215)? Loads one place once, stops time at each camera and takes the same
# moment four times: none = no frame, before = the old frame (painted over in FOG_DEPOT, at its old strength 0.7), after = the game's frame at
# nightEdge of data/raid.json, again = none once more (how much the picture changes by itself: must be 0). The HUD is hidden. Needs a window and the real renderer:
#   python godot/tools/quiet.py --rendering-driver vulkan --resolution 1280x720 --fixed-fps 60 -s res://tools/night_frame_shots.gd --
#     out=<absolute folder> place=depot6 [only=hall,rails] [edge=0.4,0.5]      edge: other strengths, pictures after_0.4 ...
# Brightness is luma 0-255: corners = mean of the four 10 % x 10 % boxes, sides = the left and right 10 %, middle = the 20 % x 20 % box;
# brighter = share of pixels where any channel is more than 1 of 255 above "none".
# The guard cameras put the game's own guard (Kaban, mid-stride, his torch on) at the edge of the screen and say how he stands out
# (guard_edge: he walks away in front of a wall in moonlight; guard_dark: he crosses a yard in full shadow, only his lens and its pool show):
# guard = his mean luma, around = the 24 pixels round him, outline = mean step in luma across his outline (10 pixels out against 10 in).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const Palette := preload("res://scripts/palette.gd")
const NightGate := preload("res://scripts/night_gate.gd")
const OLD_STRENGTH := 0.7
# feet x y z, yaw, pitch, clock in minutes, torch on, [the guard's x, z and the yaw he walks in]
const CAMERAS := {
	"depot6": {"wagons": [-45, 0.05, 46.5, 60, 5, 1260, false], "graveyard": [34, 0.05, 112, -90, 0, 1260, true],
		"yard": [-19, 0.05, 17, 165, -8, 1260, true], "rails": [-14, 0.05, 118, 205, 0, 1260, true],
		"guard_dark": [24, 0.05, 45, 110, 0, 1260, false, [13, 41, 180]], "guard_edge": [-94, 0.05, 82, 26, 0, 1260, false, [-91, 70, 0]]},
	"carpark": {"row_on": [43, 0.05, -14.6, -92, 0, 1380, true], "row_off": [43, 0.05, -14.6, -92, 0, 1380, false]},
	"pgr": {"yard_on": [33, 0.05, -75, 180, 0, 1380, true], "road_off": [48, 0.05, -40, 90, 0, 1380, false]},
	"cellar": {"room": [5.5, 0.05, 5.2, 90, 0, 1260, true]},
}

var _player: CharacterBody3D
var _guard: GuardPatrol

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
	var rules: Dictionary = GameData.load_data("raid")["RAID"]
	var night_edge: float = rules["nightEdge"]
	var after := {"after": night_edge}
	if opt["edge"] != "":
		after = {}
		for e in (opt["edge"] as String).split(","):
			after["after_" + e] = float(e)
	GameData.load_data("depot6/guards")["brain"] = false   # he only stands for his picture, he does not look for the player
	Depot6Guards.dog_chance_override = 0.0
	Depot6Guards.roll_places = false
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
	if opt["place"] == "depot6":
		while not place.get_node("Guards").done:
			await process_frame
		_guard = place.get_node("Guards").guards[0]
		_guard.drive_enabled = false
		_guard.reparent(place)
		_guard.visible = false
	if place.has_node("Guards"):   # nobody else walks through the picture with a torch of his own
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
		if _guard != null:
			_guard.visible = c.size() > 7
		if c.size() > 7:
			_stand_guard(c[7])
		await _frames(40)
		Engine.time_scale = 0.0   # also stops TIME in the shaders: every variant is the same moment
		_hide_hud(root)
		if run != null:
			old.modulate.a = OLD_STRENGTH * (1.0 - NightGate.daylight(int(gs.state["day"]), gs.state["minutes"]))
			frame.visible = false
			old.visible = false
		var mask := PackedByteArray()
		if c.size() > 7:
			mask = await _guard_mask()
		var none: Image
		for v: String in ["none", "before"] + after.keys() + ["again"]:
			if frame != null:
				rules["nightEdge"] = after.get(v, night_edge)
				run.call("_update_edge")
				frame.visible = after.has(v)
				old.visible = v == "before"
			await _frames(4)
			var img := root.get_texture().get_image()
			img.convert(Image.FORMAT_RGB8)
			if v == "none":
				none = img
			if v != "again":
				img.save_png("%s/%s_%s_%s.png" % [opt["out"], opt["place"], id, v])
			print("%-8s %-10s %-7s %s" % [opt["place"], id, v, _read(img, none) + ("" if mask.is_empty() else _read_guard(img, mask))])
		Engine.time_scale = 1.0
	quit(0)

func _stand_guard(at: Array) -> void:
	var from := Vector3(at[0], 1.5, at[1])
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 4.0, GuardPatrol.WORLD_MASK)
	var hit := _guard.get_world_3d().direct_space_state.intersect_ray(q)
	_guard.stop()
	_guard.global_position = hit["position"] if not hit.is_empty() else Vector3(at[0], 0.0, at[1])
	_guard.rotation.y = deg_to_rad(at[2])
	_guard.reset_physics_interpolation()
	_guard.model.play("walk")
	print("guard at %s, %.1f m from the player" % [_guard.global_position, _guard.global_position.distance_to(_player.global_position)])

# 1 for every picture pixel that is the guard: he is drawn once in a flat loud colour.
func _guard_mask() -> PackedByteArray:
	var loud := StandardMaterial3D.new()
	loud.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	loud.albedo_color = Color.MAGENTA
	loud.disable_fog = true
	var skins := _guard.find_children("*", "GeometryInstance3D", true, false)
	var own: Array = skins.map(func(g: GeometryInstance3D) -> Material: return g.material_override)
	for g: GeometryInstance3D in skins:
		g.material_override = loud
	await _frames(4)
	var img := root.get_texture().get_image()
	for i in skins.size():
		(skins[i] as GeometryInstance3D).material_override = own[i]
	img.convert(Image.FORMAT_RGB8)
	var d := img.get_data()
	var mask := PackedByteArray()
	mask.resize(img.get_width() * img.get_height())
	for i in mask.size():
		mask[i] = int(d[i * 3] > 150 and d[i * 3 + 2] > 150 and d[i * 3 + 1] < 60)
	return mask

func _read_guard(img: Image, mask: PackedByteArray) -> String:
	var w := img.get_width()
	var d := img.get_data()
	var luma := func(i: int) -> float: return 0.2126 * d[i * 3] + 0.7152 * d[i * 3 + 1] + 0.0722 * d[i * 3 + 2]
	var box := Rect2i()
	var him := 0.0
	var count := 0
	for i in mask.size():
		if mask[i]:
			var px := Rect2i(i % w, i / w, 1, 1)
			box = px if count == 0 else box.merge(px)
			him += luma.call(i)
			count += 1
	if count == 0:
		return "  guard not in the picture"
	var around := 0.0
	var around_count := 0
	var step := 0.0
	var steps := 0
	var big := box.grow(24).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	for y in range(big.position.y, big.end.y):
		for x in range(big.position.x, big.end.x):
			var i := y * w + x
			if not mask[i]:
				around += luma.call(i)
				around_count += 1
			elif x > 10 and x < w - 11:
				for side: int in [-1, 1]:
					if not mask[i + side]:   # his outline: the mean of 10 pixels out against 10 in, so the dither does not count
						var out_in := [0.0, 0.0]
						for k in 10:
							out_in[0] += luma.call(i + side * (k + 1))
							out_in[1] += luma.call(i - side * k)
						step += absf(out_in[0] - out_in[1]) / 10.0
						steps += 1
	return "  guard %5.2f  around %5.2f  outline %5.2f  (%d px, %.0f %% of the half width from the middle)" % [
		him / count, around / around_count, step / maxi(steps, 1), count, 100.0 * absf(box.get_center().x - w / 2.0) / (w / 2.0)]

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
