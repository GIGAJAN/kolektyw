# Pictures of the manhole sample (#1128) on the car park (needs a real window, through quiet.py). It stands there only in this tool.
#   python godot/tools/quiet.py --resolution 1280x720 -s res://tools/manhole_shot.gd -- out=<absolute folder> [only=closed,down,...] [ambient=<n>]
# Also "bench": a lid worked on the anvil, in the cellar. The lid in the bag: tools/bag_shot.gd -- <png> manhole_lid,...
extends SceneTree

const Art := preload("res://scripts/manhole_art.gd")
const PickupScript := preload("res://scripts/pickup_item.gd")

const CLOSED := Vector3(16.0, 0, 2.9)
const OPEN := Vector3(7.0, 0, -22.4)
# name -> eye, the point it looks at
const VIEWS := {
	"closed": [Vector3(16.35, 1.7, 4.6), Vector3(16.0, 0, 2.95)],
	"down": [Vector3(7.0, 1.7, -22.02), Vector3(7.0, 0, -22.38)],
	"slant": [Vector3(8.35, 1.7, -20.35), Vector3(7.25, 0, -22.3)],
	"close": [Vector3(7.3, 0.95, -21.7), Vector3(7.0, -0.1, -22.45)],
	"scale": [Vector3(15.0, 1.7, 5.6), Vector3(17.0, 0.35, 0.0)],
	"far": [Vector3(8.5, 1.7, 3.4), Vector3(16.0, 0.0, 2.9)],
	"dropped": [Vector3(16.9, 1.7, 5.4), Vector3(17.3, 0, 4.1)],
}

func _initialize() -> void:
	_run()

func _run() -> void:
	var out := ""
	var only: PackedStringArray = []
	var ambient := -1.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
		elif a.begins_with("only="):
			only = a.substr(5).split(",")
		elif a.begins_with("ambient="):
			ambient = float(a.substr(8))
	root.get_node("Places").set("autostart", false)
	root.get_node("Menu").queue_free()
	if only == PackedStringArray(["bench"]):
		await _bench(out)
		quit(0)
		return
	var place := (load("res://scenes/places/carpark.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(place)
	var shut := Node3D.new()
	shut.position = CLOSED
	shut.rotation.y = 0.35
	place.add_child(shut)
	shut.add_child(Art.ring())
	var lid := Art.lid()
	lid.position.y = Art.lid_closed_y()
	shut.add_child(lid)
	var open := Node3D.new()
	open.position = OPEN
	open.rotation.y = 0.15
	place.add_child(open)
	open.add_child(Art.ring())
	open.add_child(Art.hole())
	var off := Art.lid()
	off.position = Vector3(0.83, 0.004, 0.24)
	off.rotation = Vector3(0, 0.9, 0)
	open.add_child(off)
	var thing := PickupScript.new()
	thing.item_id = "manhole_lid"
	thing.position = Vector3(17.3, 0, 4.1)
	place.add_child(thing)
	for m: Array in [["ring", Art.ring_mesh()], ["lid", Art.lid_mesh()], ["hole", Art.hole_mesh()]]:
		print("MANHOLE %s: %d triangles" % [m[0], (m[1] as Mesh).get_faces().size() / 3])
	var player := place.get_node("Player") as Node3D
	player.set_process_input(false)
	player.set_physics_process(false)
	for i in 40:
		await process_frame
	for n in root.find_children("*", "CanvasLayer", true, false):
		if not n.is_in_group("retro_pass"):
			(n as CanvasLayer).visible = false
	if ambient >= 0.0:
		(place.get_node("WorldEnvironment") as WorldEnvironment).environment.ambient_light_energy = ambient
	paused = true
	var head := player.get_node("Head") as Node3D
	(player.get_node("Head/Camera3D/Flashlight") as Node3D).visible = true
	for v: String in VIEWS:
		if not only.is_empty() and not only.has(v):
			continue
		var s := VIEWS[v] as Array
		var d: Vector3 = (s[1] as Vector3) - (s[0] as Vector3)
		player.position = (s[0] as Vector3) - Vector3(0, 1.7, 0)
		player.rotation.y = atan2(-d.x, -d.z)
		head.position.y = 1.7
		head.rotation = Vector3(atan2(d.y, Vector2(d.x, d.z).length()), 0, 0)
		await _shot("%s/%s.png" % [out, v])
	quit(0)

func _shot(path: String) -> void:
	for i in 6:
		await process_frame
	RenderingServer.force_draw()
	root.get_texture().get_image().save_png(path)
	print("SHOT %s draw_calls=%d primitives=%d" % [path, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])

func _bench(out: String) -> void:
	var gs := root.get_node("GameState")
	gs.save_path = "user://manhole_shot.json"
	gs.reset_state()
	var place := (load("res://scenes/places/cellar.tscn") as PackedScene).instantiate()
	root.add_child(place)
	current_scene = place
	for i in 10:
		await process_frame
	gs.state["bag"].clear()
	gs.add_item("manhole_lid", 1)
	gs.add_item("scrap_radiator", 1)
	gs.add_item("scrap_rim", 1)
	var station := place.get_node("ScrapStation")
	station.call("_on_used")
	for i in 90:
		await process_frame
	await _shot(out + "/bench_pick.png")
	var g: Node = station.get("_game")
	for i in g.options.size():
		if g.options[i]["item"] == "manhole_lid":
			g.press(i)
	for i in 25:
		await process_frame
	await _shot(out + "/bench.png")
