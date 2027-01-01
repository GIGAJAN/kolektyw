# The overgrown yard of depot 6 (#1275): the old boiler in the grass, by "day" (bright ambient, no fog: to judge the surfaces) and as in
# the game at night with the torch. Needs a real window:
#   python godot/tools/quiet.py --resolution 1280x720 -s res://tools/depot6_yard_overgrown_shots.gd -- out=<absolute folder> [only=boiler,side] [day] [night]
# Writes <out>/<view>_dzien.jpg and <out>/<view>_latarka.jpg and prints draws and triangles, also without the boiler and the grass.
extends SceneTree

# name -> eye, looked-at point
const VIEWS := {
	"boiler": [Vector3(-18.45, 1.7, 92.75), Vector3(-16.05, 1.0, 89.2)],
	"side": [Vector3(-20.3, 1.7, 88.0), Vector3(-15.75, 1.0, 88.6)],
	"close": [Vector3(-17.9, 1.7, 90.2), Vector3(-16.6, 1.25, 89.4)],
	"mouth": [Vector3(-15.9, 1.7, 93.4), Vector3(-15.75, 0.9, 88.0)],
	"far": [Vector3(-20.6, 1.7, 76.0), Vector3(-16.5, 1.0, 88.0)],
	"top": [Vector3(-19.5, 4.6, 92.5), Vector3(-15.75, 0.8, 89.0)],
}
const BRIGHT := 7.0

func _initialize() -> void:
	_run()

func _run() -> void:
	var out := ""
	var only: PackedStringArray = []
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("out="):
			out = a.substr(4)
		elif a.begins_with("only="):
			only = a.substr(5).split(",")
	root.get_node("Places").set("autostart", false)
	root.get_node("Menu").queue_free()
	var place := (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(place)
	var player := place.get_node("Player") as Node3D
	player.set_process_input(false)
	player.set_physics_process(false)
	for i in 30:
		await process_frame
	for n in get_nodes_in_group("guard") + get_nodes_in_group("dog"):
		n.queue_free()
	for n in root.find_children("*", "CanvasLayer", true, false):
		if not n.is_in_group("retro_pass"):
			(n as CanvasLayer).visible = false
	var env := (place.find_children("*", "WorldEnvironment", true, false)[0] as WorldEnvironment).environment
	var night := [env.ambient_light_energy, env.fog_enabled, env.volumetric_fog_enabled]
	var mine := place.find_children("*", "MeshInstance3D", true, false).filter(func(m: Node) -> bool: return String(m.name).begins_with("shapes_yardgrown") or String(m.name) == "yard_grass")
	for m: Node in mine:
		print("MESH %s: %d triangles" % [m.name, m.get_meta("tris")])
	for id: String in VIEWS:
		if not only.is_empty() and not id in only:
			continue
		for day: bool in [true, false]:
			if args.has("night" if day else "day") and not args.has("day" if day else "night"):
				continue
			env.ambient_light_energy = BRIGHT if day else night[0]
			env.fog_enabled = false if day else night[1]
			env.volumetric_fog_enabled = false if day else night[2]
			_aim(place, VIEWS[id][0], VIEWS[id][1], not day)
			for i in 10:
				await process_frame
			root.get_texture().get_image().save_jpg("%s/%s_%s.jpg" % [out, id, "dzien" if day else "latarka"], 0.9)
			var with_it := _cost()
			for m: MeshInstance3D in mine:
				m.visible = false
			for i in 3:
				await process_frame
			print("SHOT %s %s: %s draws, tris; without the boiler and grass %s" % [id, "day" if day else "torch", with_it, _cost()])
			for m: MeshInstance3D in mine:
				m.visible = true
	print("YARD SHOTS OK")
	quit(0)

func _cost() -> Array:
	return [int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)), int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))]

func _aim(place: Node3D, eye: Vector3, at: Vector3, torch: bool) -> void:
	var player := place.get_node("Player") as Node3D
	player.set_physics_process(false)  # the start of the place switches it on again
	var d := (at - eye).normalized()
	player.global_position = eye - Vector3(0, 1.7, 0)
	player.rotation = Vector3(0, atan2(-d.x, -d.z), 0)
	var head := player.get_node("Head") as Node3D
	head.position = Vector3(0, 1.7, 0)
	head.rotation = Vector3(asin(d.y), 0, 0)
	(head.get_node("Camera3D/Flashlight") as Node3D).visible = torch
	place.call("update_cells")
