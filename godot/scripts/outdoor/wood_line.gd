# The whole edge of a closed wood as one loop (#1189): edge.line and, where the data has edge.more, the road that runs on into the wood, cut out of it.
# edge.more: path = the middle of the road [[x, z], ...], starting well inside edge.line; by = metres from it to the trees on both sides;
# rooms = [[x, z, radius], ...], wider places on it; arms = more such paths, the ways on from the fork, each starting in the middle of a room. The invisible wall (scripts/plots/plots_wood_wall.gd) and the trees (dark_edge_clear.gd) both
# use this loop, and tools/plots_site_ground.py wood_depth() reads the same numbers, so what stops you, what you see and the ground always agree.
extends RefCounted

static func loop(edge: Dictionary) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in (edge["line"] as Array).size() - 1:  # the last point of the data is the first one again
		out.append(Vector2(edge["line"][i][0], edge["line"][i][1]))
	if not edge.has("more"):
		return out
	var cuts: Array[PackedVector2Array] = [_cut(edge["more"]["path"], edge["more"])]
	for r: Array in edge["more"].get("rooms", []):
		var ring := PackedVector2Array()
		for k in 12:
			ring.append(Vector2(r[0], r[1]) + Vector2.RIGHT.rotated(TAU * k / 12.0) * float(r[2]))
		cuts.append(ring)
	for path: Array in edge["more"].get("arms", []):  # after the rooms: an arm begins inside one
		cuts.append(_cut(path, edge["more"]))
	for c in cuts:
		var all := Geometry2D.merge_polygons(out, c)
		assert(all.size() == 1, "a piece of edge.more does not touch the open ground, or closes round an island of wood")
		out = all[0]
	return out

# The same edge as far as it is seen: every way on from the fork goes on past its end (more.seen), out of sight behind the trees. For trees, never for walls.
static func seen(edge: Dictionary) -> Dictionary:
	if not edge.get("more", {}).has("seen"):
		return edge
	var out := edge.duplicate()
	out["more"] = (edge["more"] as Dictionary).duplicate()
	out["more"]["arms"] = []
	for i in (edge["more"]["arms"] as Array).size():
		out["more"]["arms"].append(edge["more"]["arms"][i] + edge["more"]["seen"][i])
	return out

static func _cut(path: Array, more: Dictionary) -> PackedVector2Array:
	var way := PackedVector2Array()
	for p: Array in path:
		way.append(Vector2(p[0], p[1]))
	var out := Geometry2D.offset_polyline(way, float(more["by"]), Geometry2D.JOIN_MITER, Geometry2D.END_BUTT)
	assert(out.size() == 1, "the road of edge.more crosses itself")
	return out[0]

# Metres from the stretch a-b to the edge of that road; below 0 = it reaches on to it.
static func to_road(a: Vector2, b: Vector2, more: Dictionary) -> float:
	var near := INF
	for path: Array in [more["path"]] + more.get("arms", []):
		for i in path.size() - 1:
			var c := Geometry2D.get_closest_points_between_segments(a, b, Vector2(path[i][0], path[i][1]), Vector2(path[i + 1][0], path[i + 1][1]))
			near = minf(near, c[0].distance_to(c[1]) - float(more["by"]))
	for r: Array in more.get("rooms", []):
		var mid := Vector2(r[0], r[1])
		near = minf(near, mid.distance_to(Geometry2D.get_closest_point_to_segment(mid, a, b)) - float(r[2]))
	return near

# The edge of the wood along that road: the part of loop() that is not edge.line, as [[x, z], ...] with the wood on the left, the way dark_edge.gd
# wants it. It begins and ends where the road leaves the open ground.
static func along_road(edge: Dictionary) -> Array:
	var all := loop(edge)
	var old: Array = edge["line"]
	var is_new := func(p: Vector2) -> bool:
		for i in old.size() - 1:
			if p.distance_to(Geometry2D.get_closest_point_to_segment(p, Vector2(old[i][0], old[i][1]), Vector2(old[i + 1][0], old[i + 1][1]))) < 0.02:
				return false
		return true
	var first := 0
	while is_new.call(all[first]) or not is_new.call((all[first] + all[(first + 1) % all.size()]) * 0.5):
		first += 1
	var out := [[all[first].x, all[first].y]]
	for i in range(1, all.size()):
		var p := all[(first + i) % all.size()]
		out.append([p.x, p.y])
		if not is_new.call(p):
			break
	var a := Vector2(out[0][0], out[0][1])
	var b := Vector2(out[1][0], out[1][1])
	if Geometry2D.is_point_in_polygon((a + b) * 0.5 + Vector2((b - a).y, -(b - a).x).normalized() * 0.3, all):
		out.reverse()
	return out

# From how far a piece beside the road edge.more is still drawn, in metres from its middle (Godot counts so); 0 = always. wood = edge.more.wood.
# Only for what lies low: the trees close the sky over the road far ahead, without them pale holes open between the trunks.
static func seen_to(wood: Dictionary, box: AABB) -> float:
	var mid := box.get_center()
	var part := 0
	for z: float in wood["parts"]:
		part += int(mid.z > z)
	var from: Array
	if part > 0:
		from = wood["seen_from"][part - 1]
	elif mid.z < 26.0:  # the garden
		from = wood["garden_from"]
	else:
		return 0.0
	return Vector3(mid.x, mid.y - 1.7, mid.z).distance_to(Vector3(from[0], 0.0, from[1]))
