# Several cameras of depot 6 in one start (needs a window: through quiet.py), for the looks of its buildings (#1175). In the cloud a frame is drawn
# by the processor and takes seconds, so one start with six frames per camera beats tools/shot.gd one by one.
#   python godot/tools/quiet.py -s res://tools/depot6_shots.gd --resolution 960x640 -- <file prefix> <name,x,y,z,yaw,pitch,torch 0|1[,sun]> ...
# y = eye height. sun = a light the game does not have, to judge a dark wall. Writes <prefix>_<name>.png; prints the build time and one PERF line each.
extends SceneTree
var cams := []
var pre := ""
var scene: Node
func _initialize() -> void:
	var a := Array(OS.get_cmdline_user_args())
	pre = a.pop_front()
	cams = a
	root.get_node("Places").set("autostart", false)
	root.get_node("Menu").queue_free()
	var t := Time.get_ticks_msec()
	scene = (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	print("BUILD ms ", Time.get_ticks_msec() - t)
	run()
func run() -> void:
	var p := scene.get_node("Player") as Node3D
	p.set_process_input(false)
	for i in 3:
		await process_frame
	scene.guards.process_mode = Node.PROCESS_MODE_DISABLED
	p.process_mode = Node.PROCESS_MODE_DISABLED
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 25, 0)
	sun.light_energy = 0.8
	root.add_child(sun)
	for c: String in cams:
		sun.visible = c.ends_with("sun")
		sun.rotation_degrees.y = float(c.split(",")[4]) + 25.0  # from behind the camera
		var q := c.split(",")
		p.position = Vector3(float(q[1]), float(q[2]) - 1.6, float(q[3]))
		p.rotation.y = deg_to_rad(float(q[4]))
		(p.get_node("Head") as Node3D).rotation.x = deg_to_rad(float(q[5]))
		(p.get_node("Head/Camera3D/Flashlight") as Node3D).visible = q[6] == "1"
		for i in 6:
			await RenderingServer.frame_post_draw
		print("PERF %s draws=%d prims=%d cam=%s" % [q[0], Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), root.get_camera_3d().global_position])
		root.get_texture().get_image().save_png("%s_%s.png" % [pre, q[0]])
	await create_timer(1.0).timeout
	OS.kill(OS.get_process_id())  # quit() waits for ever here, the scene is frozen
