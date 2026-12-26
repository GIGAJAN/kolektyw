# Depot 6 lamps (#693): frame cost and pictures of the wall lamps and the gatehouse (needs a real window, NOT --headless):
#   godot --path godot --resolution 1920x1080 -s res://tools/depot6_lamp_shots.gd -- shots=<folder>/<prefix> [only=<view,view>]
#   godot --path godot --resolution 1280x720 -s res://tools/depot6_lamp_shots.gd     (cost, two rounds per view)
# Cost: draw calls and triangles standing still (Godot keeps a lamp's shadow picture until something in its light moves), "worst" = the
# draws of a frame in which every lamp redraws its shadows, GPU ms, and how many lamps light the view (how many of them with shadows).
# waking=<asleep|strike|mid|lit> (both): the lamps that light up when the depot wakes (#1131), held at that moment; asleep if not given.
# Stuttering lamps are held lit and the torch is off.
extends SceneTree

# name -> [eye position, yaw, pitch]
const PERF := {
	"station": [Vector3(0, 2.36, -3.3), 0.0, 0.0],
	"platform": [Vector3(20, 2.36, -3.3), 90.0, 0.0],
	"east_gate": [Vector3(31.5, 1.6, 33.0), 90.0, 0.0],
	"wagon_hall": [Vector3(-37.0, 1.8, 42.0), 90.0, 0.0],
	"west_gables": [Vector3(-96.6, 1.7, 24.2), 205.0, 3.0],
	"strip": [Vector3(9.0, 1.7, 57.0), 180.0, 2.0],
	"gatehouse": [Vector3(31.0, 1.7, 29.5), 135.0, 0.0],
	"waking_east": [Vector3(-26.0, 1.7, 56.0), 135.0, 4.0],
	"waking_garage": [Vector3(3.0, 1.7, 106.5), 130.0, 4.0],
}
const SHOTS := {
	"gate_12m": [Vector3(31.5, 1.7, 30.5), 131.0, 1.0],
	"gate_5m": [Vector3(25.0, 1.7, 33.4), 149.0, 0.0],
	"gate_close": [Vector3(26.6, 1.7, 36.2), 118.0, -6.0],
	"gate_west": [Vector3(12.0, 1.7, 35.0), -115.0, 0.0],
	"gate_window": [Vector3(25.0, 1.7, 41.6), 14.0, -26.0],
	"wide": [Vector3(9.0, 1.7, 57.0), 180.0, 2.0],
	"canteen": [Vector3(12.0, 1.7, 64.5), 212.0, 0.0],
	"loco_shed": [Vector3(47.0, 1.7, -9.0), -52.0, 2.0],
	"wag_east": [Vector3(-26.0, 1.7, 47.0), 38.0, 2.0],
	"foundry": [Vector3(-55.0, 1.7, 132.0), -48.0, 2.0],
	"platform": [Vector3(21.5, 1.7, 0.4), 72.0, 2.0],
	"waking_east": [Vector3(-26.0, 1.7, 56.0), 135.0, 4.0],
	"waking_east_close": [Vector3(-31.6, 1.7, 61.5), 135.0, 38.0],
	"waking_west": [Vector3(-96.0, 1.7, 60.0), 225.0, 4.0],
	"waking_garage": [Vector3(3.0, 1.7, 106.5), 130.0, 4.0],
}
const FRAMES := 200

var _scene: Node3D

func _initialize() -> void:
	_run()

func _run() -> void:
	root.get_node("Places").set("autostart", false)
	root.get_node("Menu").queue_free()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	_scene = (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(_scene)
	var player := _scene.get_node("Player")
	player.set_process_input(false)
	player.set_physics_process(false)
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	for i in 60:
		await process_frame
	for n in root.find_children("*", "CanvasLayer", true, false):
		if not n.is_in_group("retro_pass"):
			(n as CanvasLayer).visible = false
	var out := ""
	var waking := "asleep"
	var only: PackedStringArray = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shots="):
			out = a.substr(6)
		elif a.begins_with("only="):
			only = a.substr(5).split(",")
		elif a.begins_with("waking="):
			waking = a.substr(7)
	for l in _scene.find_children("*", "", true, false):
		if l is Depot6LampFlicker:
			if l.is_in_group("waking_lamps"):
				_hold(l, waking)
			else:
				l.call("_set_on", true)
			l.set_process(false)
	for l: Light3D in _lamps():
		print("LAMP %s energy %.1f range %.1f shadow %s" % [l.global_position, l.light_energy, _reach(l), l.shadow_enabled])
	paused = true  # people stand still, so before and after can be compared
	if out == "":
		await _perf(only)
	else:
		for id: String in SHOTS:
			if only.is_empty() or id in only:
				_aim(SHOTS[id])
				for i in 40:
					await process_frame
				root.get_texture().get_image().save_png("%s_%s.png" % [out, id])
	print("DEPOT6 LAMP SHOTS OK")
	quit(0)

# Puts a waking lamp at one moment of its show.
func _hold(l: Node, at: String) -> void:
	if at == "asleep":
		return
	l.wake(3, at == "lit")
	if at == "strike":
		while not l.light().visible:
			l._process(0.02)
	elif at == "mid":
		while l.get("_state") != "warm":
			l._process(0.02)
		l._process(4.5)

func _aim(v: Array) -> void:
	var player := _scene.get_node("Player") as Node3D
	player.global_position = v[0] - Vector3(0, 1.7, 0)
	player.rotation = Vector3(0, deg_to_rad(v[1]), 0)
	var head := player.get_node("Head") as Node3D
	head.position = Vector3(0, 1.7, 0)
	head.rotation = Vector3(deg_to_rad(v[2]), 0, 0)
	(head.get_node("Camera3D/Flashlight") as Node3D).visible = false
	_scene.call("update_cells")

# The lights of the place itself: wall lamps, platform lamp, lit windows (not torches).
func _lamps() -> Array:
	return _scene.find_children("*", "Light3D", true, false).filter(func(l): return ["cobra", "platform_lamp", "station_window", "gatehouse"].any(func(t): return l.has_meta(t)))

static func _reach(l: Light3D) -> float:
	return (l as SpotLight3D).spot_range if l is SpotLight3D else (l as OmniLight3D).omni_range

# Lamps whose light can touch the picture: on, not faded out, and their ball of light is in view. x = all, y = those casting shadows.
func _lighting() -> Vector2i:
	var cam := root.get_camera_3d()
	var n := Vector2i.ZERO
	for l: Light3D in _lamps():
		var d := cam.global_position.distance_to(l.global_position)
		if not l.is_visible_in_tree() or (l.distance_fade_enabled and d > l.distance_fade_begin + l.distance_fade_length):
			continue
		if cam.get_frustum().any(func(p: Plane): return p.distance_to(l.global_position) > _reach(l)):
			continue
		n.x += 1
		if l.shadow_enabled and not (l.distance_fade_enabled and d > l.distance_fade_shadow + l.distance_fade_length):
			n.y += 1
	return n

func _perf(only: PackedStringArray) -> void:
	print("%-11s | %5s | %5s | %8s | %8s | %6s | %s" % ["view", "draws", "worst", "tris", "frame ms", "gpu ms", "lamps (with shadows)"])
	for turn in 2:
		for id: String in PERF:
			if not only.is_empty() and id not in only:
				continue
			_aim(PERF[id])
			for i in 40:
				await process_frame
			var gpu := 0.0
			var t0 := Time.get_ticks_usec()
			for i in FRAMES:
				await process_frame
				gpu += RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())
			var ms := (Time.get_ticks_usec() - t0) / 1000.0 / FRAMES
			var draws := Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
			var tris := Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
			var worst := 0.0
			for i in 6:
				for l: Light3D in _lamps():
					l.position.y += 0.001 if i % 2 == 0 else -0.001
				await process_frame
				worst = maxf(worst, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
			var n := _lighting()
			print("%-11s | %5d | %5d | %8d | %8.2f | %6.2f | %d (%d)" % [id, draws, worst, tris, ms, gpu / FRAMES, n.x, n.y])
