# Measures what merging depot 6's real-shaped props per zone does (#809): 70 copies of one shape in one zone over
# 60 x 40 m, drawn one by one (the old way, rebuilt here) against merged per cell for several cell sizes.
#   godot --headless --path godot -s res://tools/depot6_shapes_perf.gd     (proxy numbers: meshes in range and view)
#   xvfb-run -a godot --path godot --rendering-driver vulkan -s res://tools/depot6_shapes_perf.gd  (adds renderer numbers)
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const COPIES := 70
const PIECE := "car_a"
const RUNS := 7  # build time: median
const CELLS := [0.0, 40.0, 20.0, 16.0, 12.0]  # -1 = one by one, added first
# name, x, z, yaw degrees (0 looks -z, 90 looks -x, -90 looks +x). The copies fill x 0..60, z 0..40.
const VIEWS := [
	["corner, looking across", -4.0, -4.0, -123.0],
	["by a corner, looking out", 6.0, 5.0, 57.0],
	["middle", 30.0, 20.0, -90.0],
	["60 m off the side", -55.0, 20.0, -90.0],
]

var _range := 0.0
var _margin := 0.0

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	_run()

func _run() -> void:
	var st: Dictionary = GameData.load_data("depot6/shells")["streaming"]
	_range = float(st["range"])
	_margin = float(st["margin"])
	Depot6Shapes.place(Depot6Zone.new("warm", {}, 0.0), "cars", PIECE, _frame(0))  # load the set outside the timing
	await process_frame
	var real := DisplayServer.get_name() != "headless"
	if root.has_node("Menu"):  # the title screen's own draws would swamp the renderer counters
		root.get_node("Places").set("autostart", false)
		root.get_node("Menu").queue_free()
	var cam := Camera3D.new()
	cam.fov = 75.0
	root.add_child(cam)
	cam.make_current()
	print("%d copies of %s, range %.0f m. Per view: meshes drawn / triangles (proxy)%s" % [COPIES, PIECE, _range, " [renderer draws / primitives]" if real else ""])
	for cell in [-1.0] + CELLS:
		var times: Array[float] = []
		var holder: Node3D
		for r in RUNS:
			if holder != null:
				holder.free()
			holder = Node3D.new()
			root.add_child(holder)
			var t0 := Time.get_ticks_usec()
			_build(holder, cell)
			times.append((Time.get_ticks_usec() - t0) / 1000.0)
		times.sort()
		var meshes := holder.find_children("*", "MeshInstance3D", true, false)
		var row := "%-10s | %2d meshes | build %6.1f ms (%.1f..%.1f)" % ["one by one" if cell < 0.0 else "cell %.0f" % cell, meshes.size(), times[RUNS / 2], times[0], times[-1]]
		for vw in VIEWS:
			cam.global_position = Vector3(vw[1], 1.6, vw[2])
			cam.rotation = Vector3(0, deg_to_rad(float(vw[3])), 0)
			for i in 3:
				await process_frame
			var planes := cam.get_frustum()
			var draws := 0
			var tris := 0
			for n in meshes:
				var mi := n as MeshInstance3D
				if cam.global_position.distance_to(mi.global_position) > mi.visibility_range_end:
					continue
				var box := mi.global_transform * mi.get_aabb()
				if planes.any(func(p: Plane) -> bool: return p.distance_to(box.get_support(-p.normal)) > 0.0):
					continue
				draws += 1
				tris += (mi.mesh as ArrayMesh).surface_get_array_index_len(0) / 3
			row += " | %s: %d / %d" % [vw[0], draws, tris]
			if real:
				row += " [%d / %d]" % [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
					RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)]
		print(row)
		holder.free()
	quit(0)

# 10 x 7 places, each at its own yaw.
func _frame(i: int) -> Dictionary:
	var yaw := i * 0.7
	return {"o": Vector2(3.0 + (i % 10) * 6.0, 2.0 + (i / 10) * 6.0), "uv": Vector2(cos(yaw), -sin(yaw)), "vv": Vector2(sin(yaw), cos(yaw)), "fy": 0.0}

func _build(holder: Node3D, cell: float) -> void:
	var zone := Depot6Zone.new("probe", {"streaming": {"shapeCell": maxf(cell, 0.0)}}, 0.0)
	for i in COPIES:
		Depot6Shapes.place(zone, "cars", PIECE, _frame(i))
	if cell >= 0.0:
		zone.finish(holder, _range, _margin)
		return
	var shared := {}  # the old way: one mesh resource per piece layer, one node per placement
	for p in zone.shapes:
		var m: Dictionary = p["layer"]
		if not shared.has(m["layer"]):
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = m["pos"]
			arrays[Mesh.ARRAY_NORMAL] = m["nrm"]
			arrays[Mesh.ARRAY_TEX_UV] = m["uv"]
			arrays[Mesh.ARRAY_INDEX] = m["idx"]
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			mesh.surface_set_material(0, m["material"])
			shared[m["layer"]] = mesh
		var mi := MeshInstance3D.new()
		mi.mesh = shared[m["layer"]]
		mi.position = p["pos"]
		mi.rotation.y = p["yaw"]
		mi.visibility_range_end = _range + float(m["radius"])
		mi.visibility_range_end_margin = _margin
		holder.add_child(mi)
