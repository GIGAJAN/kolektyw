# Depot 6: the walkable mesh for the guards (#535). Baked AT RUNTIME (not a saved file) from the static colliders of the
# built map, so it can never be older than the map the other PRs keep changing. Steps: parse the colliders on the main
# thread, bake on a worker thread, then keep only what the main gate can reach (no roofs, wall tops, tank tops or
# ladder-only walkways) and drop the inspection pits. A guard waits for `nav_ready`, which is sent only once the navigation
# map really answers with routes (#1060). F10 draws the mesh (debug).
# Numbers: shells.json "nav". Test: test/depot6_nav_test.gd.
class_name Depot6Nav
extends Node3D

signal nav_ready

const READY_LIMIT := 20.0  # game seconds for the map to take the baked mesh in before it is baked again (normally 2 frames)

var ready_ok := false
var parse_ms := 0.0
var bake_ms := 0.0
var region: NavigationRegion3D
var nav_mesh: NavigationMesh
var stats := {}  # polygon counts per step, read by the test and the report
var _cfg := {}
var _t_start := 0
var _retried := false
var _source: NavigationMeshSourceGeometryData3D
var _gate := Vector2.ZERO
var _pits: Array = []
var _debug: MeshInstance3D

# `root` is the depot6 builder (colliders are its descendants); call right after its _build().
func start(root: Node3D, gate: Vector2) -> void:
	root.add_child(self)
	name = "Nav"
	_cfg = (root.get("cfg") as Dictionary)["nav"]
	_gate = gate
	_pits = (root.get("levels") as Dictionary).get("pits", [])
	var map := get_world_3d().navigation_map
	NavigationServer3D.map_set_cell_size(map, float(_cfg["cellSize"]))  # before the region joins: no cell-size mismatch
	NavigationServer3D.map_set_cell_height(map, float(_cfg["cellHeight"]))
	var m: Dictionary = (root.get("info") as Dictionary)["map"]
	var nm := NavigationMesh.new()
	nm.cell_size = float(_cfg["cellSize"])
	nm.cell_height = float(_cfg["cellHeight"])
	nm.agent_radius = float(_cfg["agentRadius"])
	nm.agent_height = float(_cfg["agentHeight"])
	nm.agent_max_climb = float(_cfg["maxClimb"])
	nm.agent_max_slope = float(_cfg["maxSlope"])
	nm.detail_sample_distance = float(_cfg["detailDistance"])  # how closely the mesh follows uneven ground (the pond)
	nm.detail_sample_max_error = float(_cfg["detailError"])
	# Monotone: with the default (watershed) a staircase that turns back over itself joins with the floor above it, and the way up is cut or
	# leads straight through the ceiling (#1163: 27 such pieces, none with this).
	nm.sample_partition_type = NavigationMesh.SAMPLE_PARTITION_MONOTONE
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_collision_mask = WorldLayers.BODY
	nm.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_ROOT_NODE_CHILDREN
	var y0 := float(_cfg["bakeY0"])
	var y1 := float(_cfg["bakeY1"])
	nm.filter_baking_aabb = AABB(Vector3(float(m["minX"]), y0, float(m["minZ"])), Vector3(float(m["maxX"]) - float(m["minX"]), y1 - y0, float(m["maxZ"]) - float(m["minZ"])))
	region = NavigationRegion3D.new()
	region.name = "NavRegion"
	# The map updates in step with the game (project.godot, navigation): with the threaded update the mesh could get lost. Never
	# switch that here: a threaded build in flight at that moment is stranded and the map never changes again (#1060).
	add_child(region)
	nav_mesh = nm
	_platform_links()
	# Parse before any hall cell is switched (update_cells() runs after this): hidden interiors still have their colliders.
	var t0 := Time.get_ticks_usec()
	_source = NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(nm, _source, root)
	parse_ms = (Time.get_ticks_usec() - t0) / 1000.0
	_bake()

# Links over the platform's edge (#724). The footbridge made the platform part of the walkable mesh, and without these the bridge
# would be the only way onto it: a guard next to you would run round by its far stairs. Over a link he hops up or steps down
# (guard_patrol.gd). `edges` = [x, z of the edge, which way in z the tracks or the ground lie].
func _platform_links() -> void:
	var hop: Dictionary = _cfg["platformHop"]
	for e: Array in hop["edges"]:
		var l := NavigationLink3D.new()
		l.start_position = Vector3(float(e[0]), 0.0, float(e[1]) + float(e[2]) * float(hop["off"]))
		l.end_position = Vector3(float(e[0]), float(hop["y"]), float(e[1]) - float(e[2]) * float(hop["off"]))
		add_child(l)

func _bake() -> void:
	_t_start = Time.get_ticks_usec()
	NavigationServer3D.bake_from_source_geometry_data_async(nav_mesh, _source, _on_baked)

func _on_baked() -> void:
	bake_ms = (Time.get_ticks_usec() - _t_start) / 1000.0
	var raw := nav_mesh.get_polygon_count()
	var kept := _filter()
	print("DEPOT6 NAV baked in %.0f ms (parse %.0f ms): %d polygons (raw %d, filter %.0f ms)" % [bake_ms, parse_ms, kept, raw, stats["filter_ms"]])
	var map := region.get_navigation_map()
	var before := NavigationServer3D.map_get_iteration_id(map)
	region.navigation_mesh = null
	region.navigation_mesh = nav_mesh
	if _debug == null:
		_build_debug()
	# The server takes the region in on a following physics frame; paths asked before that come back empty. Game time, not a
	# frame count: a loaded computer must not give up early.
	var frames := 0
	var waited := 0.0
	var ok := false
	while kept > 0 and waited < READY_LIMIT:
		ok = _routes(map, before)
		if ok:
			break
		await get_tree().physics_frame
		waited += get_physics_process_delta_time()
		frames += 1
	stats["sync_frames"] = frames
	if not ok and not _retried:
		_retried = true
		push_error("Depot6Nav: no routes on the walkable mesh (%d polygons, %d frames waited), baking it again" % [kept, frames])
		_bake()
		return
	ready_ok = ok
	nav_ready.emit()

# Has the map taken the mesh in: it changed since the mesh was handed over and leads from one end of the mesh to the other
# (all kept polygons are connected). Asking an unsynchronised map (iteration 0) is an engine ERROR, hence the first test.
func _routes(map: RID, before: int) -> bool:
	if NavigationServer3D.map_get_iteration_id(map) == before:
		return false
	var to := _centre(nav_mesh.get_polygon_count() - 1)
	var p := path_on(map, _centre(0), to)
	return not p.is_empty() and p[p.size() - 1].distance_to(to) < 1.0

func _centre(i: int) -> Vector3:
	var verts := nav_mesh.get_vertices()
	var p := nav_mesh.get_polygon(i)
	var c := Vector3.ZERO
	for vi in p:
		c += verts[vi]
	return c / float(p.size())

# A path over the mesh (optimised: corners only). Empty when there is none.
func path(from: Vector3, to: Vector3) -> PackedVector3Array:
	return path_on(region.get_navigation_map(), from, to)

static func path_on(map: RID, from: Vector3, to: Vector3) -> PackedVector3Array:
	var q := NavigationPathQueryParameters3D.new()
	q.map = map
	q.start_position = from
	q.target_position = to
	q.path_search_max_polygons = 0  # no limit: the default (4096) gives up short of the far corners of this map (#724)
	var out := NavigationPathQueryResult3D.new()
	NavigationServer3D.query_path(q, out)
	return out.path

func _filter() -> int:
	var t0 := Time.get_ticks_usec()
	var verts := nav_mesh.get_vertices()
	var polys := []
	var centres := PackedVector3Array()
	for i in nav_mesh.get_polygon_count():
		var p := nav_mesh.get_polygon(i)
		polys.append(p)
		var c := Vector3.ZERO
		for vi in p:
			c += verts[vi]
		centres.append(c / float(p.size()))
	stats["raw"] = polys.size()
	var uniq := {}
	for v in verts:
		uniq[Vector3i((v * 100.0).round())] = true
	stats["verts"] = verts.size()
	stats["uniq_verts"] = uniq.size()
	var adj := _adjacency(polys)
	# 1. everything reachable from the polygon nearest the gate (on the ground, y near 0)
	var start := -1
	var best := INF
	for i in centres.size():
		var c := centres[i]
		var d := Vector2(c.x, c.z).distance_squared_to(_gate) + absf(c.y) * 4.0
		if d < best:
			best = d
			start = i
	stats["start_dist"] = sqrt(best)
	var alive := _flood(adj, [start], PackedByteArray())
	stats["reachable"] = _count(alive)
	stats["unreachable_dropped"] = polys.size() - int(stats["reachable"])
	# 2. inspection pits: the polygons inside a pit rectangle and below pitBelowY go; what only they connected goes too
	var below := float(_cfg["pitBelowY"])
	var in_pit := PackedByteArray()
	in_pit.resize(polys.size())
	var pit_n := 0
	for i in polys.size():
		var c := centres[i]
		if alive[i] == 1 and c.y < below:
			for r in _pits:
				if (r as Rect2).has_point(Vector2(c.x, c.z)):
					in_pit[i] = 1
					pit_n += 1
					break
	var seeds := []
	if in_pit[start] == 0:
		seeds.append(start)
	var pre := alive
	var mask := PackedByteArray()
	mask.resize(polys.size())
	for i in polys.size():
		mask[i] = 1 if (pre[i] == 1 and in_pit[i] == 0) else 0
	alive = _flood(adj, seeds, mask)
	stats["pit_dropped"] = pit_n
	stats["orphans_dropped"] = int(stats["reachable"]) - pit_n - _count(alive)
	# rebuild the navmesh from what is left, with only the vertices still used
	var remap := {}
	var nv := PackedVector3Array()
	var out := []
	for i in polys.size():
		if alive[i] == 0:
			continue
		var np := PackedInt32Array()
		for vi in polys[i]:
			if not remap.has(vi):
				remap[vi] = nv.size()
				nv.append(verts[vi])
			np.append(remap[vi])
		out.append(np)
	nav_mesh.clear()
	nav_mesh.set_vertices(nv)
	for np in out:
		nav_mesh.add_polygon(np)
	stats["final"] = out.size()
	var bands := {"below -2": 0, "-2..-0.3": 0, "-0.3..0.5": 0, "0.5..2.2": 0, "above 2.2": 0}  # where the polygons are, for the report
	var max_y := -INF
	for i in polys.size():
		if alive[i] == 1:
			var y := centres[i].y
			max_y = maxf(max_y, y)
			bands[("below -2" if y < -2.0 else "-2..-0.3" if y < -0.3 else "-0.3..0.5" if y < 0.5 else "0.5..2.2" if y < 2.2 else "above 2.2")] += 1
	stats["bands"] = bands
	stats["max_y"] = max_y
	stats["filter_ms"] = (Time.get_ticks_usec() - t0) / 1000.0
	return out.size()

# Neighbours per polygon: two polygons that share an edge (the same two vertex indices; Recast welds the vertices).
func _adjacency(polys: Array) -> Array:
	var first := {}
	var adj := []
	adj.resize(polys.size())
	for i in polys.size():
		adj[i] = []  # plain Arrays: a packed array inside an Array is copied on access, appends would be lost
	for i in polys.size():
		var p: PackedInt32Array = polys[i]
		for k in p.size():
			var a := p[k]
			var b := p[(k + 1) % p.size()]
			var key := (mini(a, b) << 32) | maxi(a, b)
			if first.has(key):
				var j: int = first[key]
				adj[i].append(j)
				adj[j].append(i)
			else:
				first[key] = i
	return adj

# 1 for every polygon reached from `seeds` (only through polygons with mask 1 when a mask is given).
func _flood(adj: Array, seeds: Array, mask: PackedByteArray) -> PackedByteArray:
	var seen := PackedByteArray()
	seen.resize(adj.size())
	var stack: Array = seeds.duplicate()
	for s in seeds:
		seen[s] = 1
	while not stack.is_empty():
		var i: int = stack.pop_back()
		for j in adj[i]:
			if seen[j] == 0 and (mask.is_empty() or mask[j] == 1):
				seen[j] = 1
				stack.append(j)
	return seen

func _count(flags: PackedByteArray) -> int:
	var n := 0
	for f in flags:
		n += f
	return n

# F10: the final polygons as a see-through sheet, 5 cm above the floor (so it does not flicker with it).
func _build_debug() -> void:
	var verts := nav_mesh.get_vertices()
	var lift := Vector3(0, float(_cfg["debugLift"]), 0)
	var pts := PackedVector3Array()
	for i in nav_mesh.get_polygon_count():
		var p := nav_mesh.get_polygon(i)
		for k in range(1, p.size() - 1):
			pts.append(verts[p[0]] + lift)
			pts.append(verts[p[k]] + lift)
			pts.append(verts[p[k + 1]] + lift)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = pts
	var mesh := ArrayMesh.new()
	if not pts.is_empty():
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var col := Palette.MERCURY_LAMP
	col.a = float(_cfg["debugAlpha"])
	mat.albedo_color = col
	_debug = MeshInstance3D.new()
	_debug.name = "NavDebug"
	_debug.mesh = mesh
	_debug.material_override = mat
	_debug.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_debug.visible = false
	add_child(_debug)

func _input(event: InputEvent) -> void:
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo and k.physical_keycode == KEY_F10 and _debug != null:
			_debug.visible = not _debug.visible
