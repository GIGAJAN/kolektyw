# The guard's smoke break (#1105) in one picture; needs a real window, NOT --headless:
#   python godot/tools/quiet.py --fixed-fps 60 --resolution 960x720 -s res://tools/guard_smoke_shot.gd -- <out.png> [side.png]
# Left to right: musor full figure (viewer), his face on the drag (viewer), and depot 6 at night from 12 m, on the drag.
# Prints one PERF line per state: what one guard costs idle and smoking.
extends SceneTree

const NIGHT := 1380.0
const FAR := 12.0
const PANEL := Vector2i(720, 720)

var _panels: Array[Image] = []

func _initialize() -> void:
	seed(1)
	_run()

func _frames(n: int) -> void:
	for i in n:
		await process_frame

# Waits for the given second of his smoking cycle.
func _until(g: RailwayGuard, at: float) -> void:
	for i in 900:
		await process_frame
		if absf(float(g._smoke._t) - at) < 0.012:
			return

func _grab() -> void:
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	_panels.append(img.get_region(Rect2i((img.get_size() - PANEL) / 2, PANEL)))

func _run() -> void:
	root.get_node("Places").set("autostart", false)
	root.get_node("Menu").queue_free()
	root.get_node("GameState").state["minutes"] = NIGHT
	await process_frame
	var viewer := (load("res://scenes/npc/guard_viewer.tscn") as PackedScene).instantiate()
	root.add_child(viewer)
	var g := viewer.guards["smoke"] as RailwayGuard
	for l in g.find_children("*", "Label3D", true, false):
		(l as Label3D).visible = false
	viewer.view("smoke")
	await _frames(200)
	await _until(g, 2.0)
	_grab()
	viewer.view("smoke_face")
	await _until(g, 0.7)
	_grab()
	viewer.view("smoke")
	for state in ["idle", "smoke"]:
		g.play(state)
		await _frames(200)
		print("PERF %s draw_calls=%d primitives=%d" % [state, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])
	if OS.get_cmdline_user_args().size() > 1:   # a side view as well, to check the pose
		viewer.view("side:smoke")
		await _until(g, 2.2)
		root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[1])
	viewer.free()

	var place := (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(place)
	current_scene = place
	var player := place.get_node("Player") as Node3D
	player.set_process_input(false)
	player.set_physics_process(false)
	var guard: Node3D
	while guard == null:   # the walkable mesh is baked first
		await process_frame
		guard = place.find_child("GuardA", true, false) as Node3D
	await _frames(10)
	guard.process_mode = Node.PROCESS_MODE_DISABLED
	var man: RailwayGuard = guard.model
	man.process_mode = Node.PROCESS_MODE_ALWAYS
	man.build("musor")
	man.play("smoke")
	guard.rotation.y += 1.6   # away from the lit guardhouse door
	(player.get_node("Head/Camera3D/Flashlight") as Light3D).visible = false
	player.global_position = guard.global_position - guard.global_basis.z.rotated(Vector3.UP, 0.25) * FAR
	player.look_at(guard.global_position)
	(player.get_node("Head") as Node3D).rotation.x = 0.0
	player.reset_physics_interpolation()
	place.call("update_cells")
	await _frames(120)
	await _until(man, 0.9)
	_grab()

	var out := Image.create(PANEL.x * 3 + 16, PANEL.y, false, Image.FORMAT_RGB8)
	for i in 3:
		out.blit_rect(_panels[i], Rect2i(Vector2i.ZERO, PANEL), Vector2i(i * (PANEL.x + 8), 0))
	out.save_png(OS.get_cmdline_user_args()[0])
	print("SHOT saved ", OS.get_cmdline_user_args()[0])
	quit(0)
