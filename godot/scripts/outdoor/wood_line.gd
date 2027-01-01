# The whole edge of a closed wood as one loop (#1189): edge.line and, where the data has edge.more, the road that runs on into the wood, cut out of it.
# edge.more: path = the middle of the road [[x, z], ...], starting well inside edge.line; by = metres from it to the trees on both sides;
# rooms = [[x, z, radius], ...], wider places on it. The invisible wall (scripts/plots/plots_wood_wall.gd) and the trees (dark_edge_clear.gd) both
# use this loop, and tools/plots_site_ground.py wood_depth() reads the same numbers, so what stops you, what you see and the ground always agree.
extends RefCounted

static func loop(edge: Dictionary) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in (edge["line"] as Array).size() - 1:  # the last point of the data is the first one again
		out.append(Vector2(edge["line"][i][0], edge["line"][i][1]))
	if not edge.has("more"):
		return out
	var way := PackedVector2Array()
	for p: Array in edge["more"]["path"]:
		way.append(Vector2(p[0], p[1]))
	var cuts := Geometry2D.offset_polyline(way, float(edge["more"]["by"]), Geometry2D.JOIN_MITER, Geometry2D.END_BUTT)
	assert(cuts.size() == 1, "the road of edge.more crosses itself")
	for r: Array in edge["more"].get("rooms", []):
		var ring := PackedVector2Array()
		for k in 12:
			ring.append(Vector2(r[0], r[1]) + Vector2.RIGHT.rotated(TAU * k / 12.0) * float(r[2]))
		cuts.append(ring)
	for c in cuts:
		var all := Geometry2D.merge_polygons(out, c)
		assert(all.size() == 1, "a piece of edge.more does not touch the open ground, or closes round an island of wood")
		out = all[0]
	return out
