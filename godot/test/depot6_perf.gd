# Performance table for depot 6 (DEPOT6_BUILD.md sections 1.5 / 2): puts a camera at the 10 viewpoints of
# section 2 (eye height 1.6 m, looking along the longest view) and prints ONE table.
#   godot --headless --path godot -s res://test/depot6_perf.gd [-- depot6]          (proxy numbers only)
#   xvfb-run -a godot --path godot --rendering-driver vulkan -s res://test/depot6_perf.gd  (adds the REAL numbers from the renderer)
# PROXY columns (work headless, which has no renderer): mesh surfaces ~ draw calls and triangles of the meshes that pass the
# distance switch (visibility_range_end, measured to the mesh centre like Godot does), interior hidden-or-shown, and the camera frustum.
# REAL columns (only with a window): RenderingServer total draw calls / primitives in the frame, shadow passes included.
# Budget (Godot limits, replaced the browser-era 300 / 300 k / 1.5 s; DEPOT6_BUILD.md section 2): <= 2000 draws (real and proxy), <= 1 M triangles at every viewpoint; building the map <= 10 s. Prints "PERF OK" or "PERF OVER BUDGET".
extends SceneTree

const BUDGET_DRAWS := 2000  # real renderer, shadow passes included; provisional until the weakest laptop is measured (#844)
const BUDGET_TRIS := 1000000
const BUDGET_BUILD_MS := 10000.0
# name, x, z, yaw degrees (0 looks -z, 90 looks -x, -90 looks +x, 180 looks +z). Coordinates come from the plan data.
const VIEWPOINTS := [
	["east gate", 31.5, 33.0, 90.0],
	["transfer table middle", -19.0, 43.0, 180.0],
	["wagon hall inside", -37.0, 42.0, 90.0],
	["loco hall (VL10)", -37.0, 62.0, 90.0],
	["back-rooms corridor", -36.0, 55.3, 90.0],
	["tunnel entrance", -40.8, 76.2, 0.0],
	["foundry", -58.0, 143.5, -90.0],
	["foundry inside", -38.0, 111.0, 0.0],
	["compressor house in", -52.5, 115.0, -90.0],
	["scrap yard to tanks", 2.0, 128.0, 180.0],
	["north office", -60.0, 108.0, 180.0],
	["garage alley", 36.0, 67.0, -90.0],
	["station platform", -30.0, -3.3, -90.0],
	["loco shed south", 24.0, -34.5, -90.0],
	["station building (#554)", 0.0, -3.3, 0.0],
	["platform at the station (#554)", 20.0, -3.3, 90.0],
	["water tower + signal box (#554)", -70.0, -3.0, 90.0],
	["warehouse (magazyn)", 81.0, 20.0, 180.0],
	["hall roof, north (#612)", -85.8, 24.5, 180.0, "", 10.9],
	["hall roof, south (#612)", -85.8, 94.0, 0.0, "", 12.1],
	["workshops hall (#606)", -65.0, 78.0, 180.0],
	["workshops strip in (#606)", -62.0, 91.5, 180.0],
	["wagon graveyard (#558)", 34.0, 112.0, -90.0],
	["graveyard from the south (#558)", 70.0, 135.0, 0.0],
	["bar from the road (#1123)", -18.0, -29.0, 180.0],
	["bar from the station road (#1123)", 6.0, -24.5, 78.0],
	["inside the bar (#1123)", -17.0, -18.6, -145.0],
	["two guards close (#594)", 31.5, 33.0, 90.0, "guards"],  # the east gate view with two guards 5 m ahead
]
const GUARD := preload("res://scenes/npc/railway_guard.tscn")
const SCENES := {"depot6": "res://scenes/places/depot6.tscn"}

var _over := false
var _rows: Array[String] = []

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	load("res://scripts/depot6/depot6_guards.gd").set("roll_places", false)  # the budget counts the same view every run (#1117)
	root.get_node("Places").set("autostart", false)
	root.get_node("Menu").queue_free()  # its title stairwell would be drawn behind the depot and counted
	_run()

func _run() -> void:
	var which: Array = ["depot6"]
	var args := OS.get_cmdline_user_args()
	if not args.is_empty() and SCENES.has(args[0]):
		which = [args[0]]
	var real := DisplayServer.get_name() != "headless"
	_rows.append("%-6s | %-22s | %6s | %9s | %7s | %9s | %8s" % ["scene", "viewpoint", "draws~", "tris~", "draws", "tris", "build ms"])
	_rows.append("-".repeat(86))
	for sc in which:
		await _measure(sc, real)
	print("")
	for r in _rows:
		print(r)
	print("(draws~/tris~ = proxy: surfaces and triangles in range and in view; draws/tris = real renderer incl. shadow passes, '-' = no window. Budget: <= %d draws, <= %d tris.)" % [BUDGET_DRAWS, BUDGET_TRIS])
	print("PERF OVER BUDGET" if _over else "PERF OK")
	quit(1 if _over else 0)

func _measure(sc: String, real: bool) -> void:
	var scene := (load(SCENES[sc]) as PackedScene).instantiate()
	root.add_child(scene)
	await process_frame
	var build_ms: Variant = scene.get("build_ms")
	var player := scene.get_node_or_null("Player") as Node3D
	var cam := Camera3D.new()
	cam.fov = 75.0
	cam.far = 1000.0
	root.add_child(cam)
	cam.make_current()
	for vp in VIEWPOINTS:
		var pos := Vector3(vp[1], float(vp[5]) if vp.size() > 5 else 1.6, vp[2])  # optional 6th: eye height (on the roof)
		cam.global_position = pos
		cam.rotation = Vector3(0, deg_to_rad(float(vp[3])), 0)
		if player != null:
			player.global_position = Vector3(pos.x, pos.y - 1.58, pos.z)
		if scene.has_method("update_cells"):
			scene.call("update_cells")
		# The scene's own guards walk their routes, so the close-up places two of its own, for this viewpoint only.
		var close: Array[Node] = []
		if vp.size() > 4 and vp[4] == "guards":
			for side in [-0.8, 0.8]:
				var g := GUARD.instantiate() as Node3D
				g.position = Vector3(pos.x, 0.0, pos.z) + cam.global_basis * Vector3(side, 0.0, -5.0)
				g.rotation.y = cam.rotation.y + PI   # facing the camera
				root.add_child(g)
				close.append(g)
		for i in 3:  # real frames: visibility ranges and the frustum are evaluated by the renderer
			await process_frame
		var proxy := _proxy(scene, cam)
		for g in close:  # they are not children of the scene: count them too
			var extra := _proxy(g, cam)
			proxy = [proxy[0] + extra[0], proxy[1] + extra[1]]
		var rd := "-"
		var rt := "-"
		if real:
			rd = str(int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)))
			rt = str(int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)))
		_rows.append("%-6s | %-22s | %6d | %9d | %7s | %9s | %8s" % [sc, vp[0], proxy[0], proxy[1], rd, rt, ("%.0f" % build_ms) if build_ms != null else "baked"])
		if sc == "depot6" and (proxy[0] > BUDGET_DRAWS or proxy[1] > BUDGET_TRIS):
			_over = true
		if real and sc == "depot6" and (int(rd) > BUDGET_DRAWS or int(rt) > BUDGET_TRIS):
			_over = true
		for g in close:
			g.queue_free()
	if build_ms != null and float(build_ms) > BUDGET_BUILD_MS:
		_over = true
	cam.queue_free()
	scene.queue_free()
	await process_frame

# Camera3D.get_frustum() planes point OUT of the frustum: the box is outside when its most "inside" corner is over a plane.
func _outside(box: AABB, planes: Array[Plane]) -> bool:
	for p in planes:
		if p.distance_to(box.get_support(-p.normal)) > 0.0:
			return true
	return false

# [surfaces, triangles] of every mesh that is visible, inside its distance range and inside the camera frustum.
func _proxy(scene: Node, cam: Camera3D) -> Array:
	var planes := cam.get_frustum()
	var surfaces := 0
	var tris := 0
	for n in scene.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or not mi.is_visible_in_tree():
			continue
		var end := mi.visibility_range_end
		if end > 0.0 and cam.global_position.distance_to(mi.global_position) > end:
			continue
		var box := mi.global_transform * mi.get_aabb()
		if _outside(box, planes):
			continue
		for s in mi.mesh.get_surface_count():
			surfaces += 1
			if mi.mesh is ArrayMesh:
				var am := mi.mesh as ArrayMesh
				var idx := am.surface_get_array_index_len(s)
				tris += (idx if idx > 0 else am.surface_get_array_len(s)) / 3
			else:  # a primitive mesh (box, cylinder): count its faces
				tris += mi.mesh.get_faces().size() / 3 / maxi(1, mi.mesh.get_surface_count())
	return [surfaces, tris]
