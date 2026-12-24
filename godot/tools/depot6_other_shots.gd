# Depot 6 garages, sheds, warehouse and office from outside (#714): pictures and a list of outer surfaces (pictures need a real window):
#   godot --path godot --resolution 1920x1080 -s res://tools/depot6_other_shots.gd -- shots=<folder>/<prefix> [only=<view,view>] [day] [frames=8]
#   godot --headless --path godot -s res://tools/depot6_other_shots.gd -- list      m2 of every material on the map, by zone
# Pictures: <prefix>_<view>.png with the picture settings of the game and the hand torch on; views in DARK also as <view>_off.
#   godot --path godot --resolution 1280x720 -s res://tools/depot6_other_shots.gd -- perf      draw calls at the viewpoints of test/depot6_perf.gd,
#   mean and worst of 60 frames after the picture has settled (that test reads one early frame)
# "day" = extra white light, only for checking joins and repeats.
extends SceneTree

# name -> [eye position, yaw, pitch]
const VIEWS := {
	"silicate_8m": [Vector3(9.5, 1.7, 86.5), -90.0, 8.0],
	"silicate_2m": [Vector3(16.0, 1.7, 90.6), -90.0, 0.0],
	"silicate_corner": [Vector3(31.0, 1.7, 77.0), 40.0, 4.0],
	"canteen": [Vector3(11.0, 1.7, 65.0), -90.0, 6.0],
	"ware_15m": [Vector3(62.0, 1.7, 53.0), -58.0, 5.0],
	"ware_ramp": [Vector3(76.0, 1.7, 24.4), 205.0, 7.0],
	"ware_corner": [Vector3(58.5, 1.7, 40.0), -90.0, 8.0],
	"ware_day": [Vector3(76.0, 4.0, 18.0), 190.0, 0.0],
	"ware_gate": [Vector3(82.0, 2.9, 28.1), 180.0, 12.0],
	"tower_e": [Vector3(-43.0, 2.7, -14.0), 60.0, 0.0],
	"tower_n": [Vector3(-54.0, 2.7, -8.0), -30.0, 0.0],
	"tower_w": [Vector3(-57.0, 2.7, -19.0), -110.0, 0.0],
	"tower_s": [Vector3(-48.0, 2.7, -25.5), 165.0, 0.0],
	"ware_near": [Vector3(75.0, 1.7, 47.5), 0.0, 8.0],
	"garage_row": [Vector3(39.0, 1.7, 69.6), -62.0, 0.0],
	"garage_door": [Vector3(50.5, 1.7, 65.3), 0.0, -8.0],
	"garage_back": [Vector3(48.0, 1.7, 53.5), 160.0, 2.0],
	"brick_garages": [Vector3(78.0, 1.7, 67.0), -90.0, 0.0],
	"works_garage": [Vector3(-12.0, 1.7, 132.0), 10.0, 5.0],
	"shed_paint": [Vector3(-72.0, 1.7, 24.5), -50.0, 3.0],
	"office": [Vector3(-79.0, 1.7, 126.5), 180.0, 12.0],
	"office_day": [Vector3(-80.0, 6.0, 130.0), 180.0, 0.0],
	"office_moon": [Vector3(-76.0, 1.7, 170.0), 20.0, 8.0],
	"office_near": [Vector3(-73.0, 1.7, 137.6), 180.0, 12.0],
	"gatehouse": [Vector3(16.5, 1.7, 45.5), -40.0, 0.0],
	"roof_garages": [Vector3(56.0, 9.0, 82.0), 8.0, -32.0],
	"roof_canteen": [Vector3(31.0, 11.0, 76.5), 22.0, -32.0],
	"roof_ware": [Vector3(81.0, 15.0, 60.0), 0.0, -30.0],
	"door_bricked": [Vector3(-32.0, 1.7, 14.0), 0.0, 0.0],
	"win_magmat_out": [Vector3(13.6, 1.7, 82.6), -90.0, 15.0],
	"win_magmat_close": [Vector3(16.6, 1.7, 91.9), -90.0, 1.0],
	"win_magmat_in": [Vector3(23.6, 1.7, 92.9), 78.0, 14.0],
	"win_magmat_in2": [Vector3(23.6, 4.7, 83.2), 90.0, -14.0],
	"win_magmat_east": [Vector3(29.6, 1.7, 89.6), 82.0, 14.0],
	"win_magmat_south": [Vector3(21.5, 1.7, 73.6), 180.0, 13.0],
	"win_issue_in": [Vector3(24.0, 1.7, 94.7), 118.0, 10.0],
	"win_garaz_out": [Vector3(-22.0, 1.7, 119.6), -96.0, -2.0],
	"win_garaz_in": [Vector3(-17.6, 1.7, 120.4), 82.0, -2.0],
	"win_loco_out": [Vector3(60.4, 1.7, -30.2), 174.0, -2.0],
	"win_loco_in": [Vector3(60.4, 1.7, -25.4), 8.0, -2.0],
	"win_medkit": [Vector3(63.8, 1.7, -25.0), 0.0, -3.0],
	"win_foundry_out": [Vector3(-54.0, 1.7, 122.6), -79.0, 31.0],
	"win_foundry_close": [Vector3(-48.0, 1.7, 121.0), -90.0, 32.0],
	"win_foundry_high": [Vector3(-47.6, 3.9, 121.2), -88.0, -22.0],  # from above the sill, which is over your head: down onto the sand beds
	"win_foundry_in": [Vector3(-38.0, 1.7, 121.0), 90.0, 28.0],
	"win_foundry_up": [Vector3(-48.3, 1.7, 122.0), -76.0, 56.0],  # from the ground, up through the glass at the walkway
	"win_foundry_moon": [Vector3(-37.0, 1.7, 111.5), 160.0, -4.0],  # the hall floor behind the window
	"fdy_south": [Vector3(-33.0, 1.7, 102.5), 158.0, 50.0],
	"fdy_annex": [Vector3(-19.4, 1.7, 109.6), 160.0, 14.0],
	"fdy_west": [Vector3(-61.0, 1.7, 127.0), -88.0, 14.0],
	"fdy_in_west": [Vector3(-31.5, 1.7, 124.0), 90.0, 20.0],
	"fdy_in_south": [Vector3(-38.0, 1.7, 127.0), 0.0, 32.0],
	"fdy_in_roof": [Vector3(-42.0, 9.0, 122.0), -140.0, 38.0],
	"fdy_eave": [Vector3(-43.8, 10.5, 124.0), 115.0, 50.0],
	"fdy_moon": [Vector3(-44.5, 8.7, 112.0), 215.0, -32.0],
	"fdy_moon_floor": [Vector3(-31.0, 1.7, 111.0), 150.0, -8.0],
	"fdy_moon_east": [Vector3(-42.0, 1.7, 113.0), 230.0, 5.0],
	"fdy_in_east": [Vector3(-43.0, 1.7, 119.0), -90.0, 25.0],
	"fdy_in_annex": [Vector3(-28.5, 1.7, 122.0), -90.0, 14.0],
	"fdy_north": [Vector3(-39.5, 1.7, 151.0), -4.0, 32.0],
	"fdy_east": [Vector3(-18.8, 1.7, 118.0), 122.0, 20.0],
	"fdy_east_high": [Vector3(-14.0, 13.0, 119.0), 90.0, -4.0],
	"fdy_close_n": [Vector3(-32.9, 1.7, 142.6), 10.0, 40.0],
	"fdy_in_north": [Vector3(-36.0, 1.7, 122.0), 178.0, 28.0],
	"fdy_oculus_n": [Vector3(-40.8, 9.5, 133.0), 203.0, 38.0],
	"fdy_oculus_s": [Vector3(-40.8, 9.5, 116.0), -23.0, 38.0],
	"fdy_oculus_out": [Vector3(-38.0, 15.0, 146.0), 0.0, 8.0],
	"hut_out": [Vector3(65.3, 1.7, 27.75), 176.0, -6.0],
	"hut_side": [Vector3(66.6, 1.7, 27.6), 135.0, -4.0],
	"hut_in": [Vector3(64.6, 1.7, 32.2), 0.0, -4.0],
	"tower_door": [Vector3(-50.0, 1.7, -9.0), 0.0, 0.0],
}
const PLACES := preload("res://test/depot6_perf.gd")
const DARK := ["silicate_8m", "ware_15m", "garage_row", "office", "win_magmat_out", "win_magmat_close", "win_magmat_in", "win_magmat_in2", "win_garaz_out", "win_garaz_in", "win_loco_out", "win_loco_in", "win_foundry_out", "win_foundry_close", "win_foundry_high", "win_foundry_up", "win_foundry_in", "win_foundry_moon", "fdy_south", "fdy_west", "fdy_in_west", "fdy_in_south", "fdy_in_east", "fdy_north", "fdy_in_north", "fdy_oculus_n", "fdy_oculus_s", "hut_out"]

var _scene: Node3D

func _initialize() -> void:
	_run()

func _run() -> void:
	root.get_node("Places").set("autostart", false)
	root.get_node("Menu").queue_free()
	_scene = (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(_scene)
	var args := OS.get_cmdline_user_args()
	if args.has("list"):
		await process_frame
		_list()
		quit(0)
		return
	var player := _scene.get_node("Player")
	player.set_process_input(false)
	player.set_physics_process(false)
	var wait := 40  # frames per picture; fewer (frames=8) for a slow software renderer
	for a in args:
		if a.begins_with("frames="):
			wait = int(a.substr(7))
	for i in wait + 20:
		await process_frame
	for n in get_nodes_in_group("guard") + get_nodes_in_group("dog"):  # a patrol walked into the picture and arrested the camera
		n.queue_free()
	for n in root.find_children("*", "CanvasLayer", true, false):
		if not n.is_in_group("retro_pass"):
			(n as CanvasLayer).visible = false
	if args.has("perf"):
		await _perf()
		quit(0)
		return
	var out := ""
	var only: PackedStringArray = []
	for a in args:
		if a.begins_with("shots="):
			out = a.substr(6)
		elif a.begins_with("only="):
			only = a.substr(5).split(",")
	if args.has("day"):
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-40, 25, 0)
		sun.light_energy = 1.2
		root.add_child(sun)
		var back := sun.duplicate() as DirectionalLight3D
		back.rotation_degrees = Vector3(-40, 205, 0)
		root.add_child(back)
	for id: String in VIEWS:
		if not only.is_empty() and not id in only:
			continue
		for torch: bool in ([true, false] if id in DARK else [true]):
			_aim(VIEWS[id], torch)
			for i in wait:
				await process_frame
			root.get_texture().get_image().save_png("%s_%s%s.png" % [out, id, "" if torch else "_off"])
			print("SHOT %s%s: %d draws, %d tris" % [id, "" if torch else "_off", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])
	print("DEPOT6 OTHER SHOTS OK")
	quit(0)

func _aim(v: Array, torch: bool) -> void:
	var player := _scene.get_node("Player") as Node3D
	player.set_physics_process(false)  # the start of the place switches it on again: a high camera would fall to the ground
	player.global_position = v[0] - Vector3(0, 1.7, 0)
	player.rotation = Vector3(0, deg_to_rad(v[1]), 0)
	var head := player.get_node("Head") as Node3D
	head.position = Vector3(0, 1.7, 0)
	head.rotation = Vector3(deg_to_rad(v[2]), 0, 0)
	(head.get_node("Camera3D/Flashlight") as Node3D).visible = torch
	_scene.call("update_cells")

# Outer walls of the built houses by building and colour, then every material with its area (m2) per zone node.
func _list() -> void:
	for r: Dictionary in Depot6Facade.records:
		print("WALL %-14s %s %-9s %4.0f m2" % [r["id"], r["side"], r["color"], (float(r["a1"]) - float(r["a0"])) * float(r["h"])])
	var sum := {}
	for n in _scene.find_children("*", "MeshInstance3D", true, false):
		var m := n as MeshInstance3D
		for s in (m.mesh.get_surface_count() if m.mesh is ArrayMesh else 0):
			var mat := m.get_active_material(s)
			var name := "none"
			if mat is ShaderMaterial:
				name = (mat as ShaderMaterial).shader.resource_path.get_file()
				if mat.resource_path != "":
					name += " " + mat.resource_path.get_file()
			elif mat is StandardMaterial3D:
				var t := (mat as StandardMaterial3D).albedo_texture
				name = "std " + (t.resource_path.get_file() if t != null else (mat as StandardMaterial3D).albedo_color.to_html(false))
			var a := m.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
			var area := 0.0
			for i in range(0, idx.size(), 3):
				area += (v[idx[i + 1]] - v[idx[i]]).cross(v[idx[i + 2]] - v[idx[i]]).length() * 0.5
			var key := "%s | %s" % [m.get_parent().name, name]
			sum[key] = float(sum.get(key, 0.0)) + area
	var keys := sum.keys()
	keys.sort_custom(func(p, q): return sum[p] > sum[q])
	for k: String in keys:
		if sum[k] > 15.0:
			print("AREA %6.0f m2  %s" % [sum[k], k])

func _perf() -> void:
	print("%-32s | %5s | %5s | %7s" % ["viewpoint", "mean", "worst", "tris"])
	for vp: Array in PLACES.VIEWPOINTS:
		if vp.size() > 4:  # the same place with two guards more
			continue
		_aim([Vector3(vp[1], 1.7, vp[2]), vp[3], 0.0], false)
		for i in 40:
			await process_frame
		var sum := 0.0
		var worst := 0
		for i in 60:
			await process_frame
			var d := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
			sum += d
			worst = maxi(worst, d)
		print("PERF %-27s | %5.0f | %5d | %7d" % [vp[0], sum / 60.0, worst, Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])
