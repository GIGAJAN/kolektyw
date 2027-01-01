# The standing bridge crane of the bogie hall (#1177): runway beams along both walls, two bridge girders with the trolley, the
# hook and the empty driver's cabin, and the hangers of the walkway under it. What you see is a baked shape (tools/depot_crane_shapes.py);
# the boxes are its colliders and the places of its parts. The walkway and its ladders are ordinary entries of halls/works/levels.json
# (wozSuw, drSuwW, drSuwE).
# Data: works.json "crane" of a building: {part id: {"col": colour, "solid": bool, "boxes": [[x0, x1, y0, y1, z0, z1], ...]}}; its part "look"
# has no boxes, only "shape": [set, piece, x, z] and the numbers of the bake. Without "look" the boxes are drawn plain, in their "col".
extends RefCounted

static func build(z: Depot6Zone, crane: Dictionary) -> void:
	var s: Array = (crane.get("look", {}) as Dictionary).get("shape", [])
	if not s.is_empty():
		Depot6Shapes.place(z, s[0], s[1], {"o": Vector2(s[2], s[3]), "vv": Vector2(0, 1), "fy": 0.0})
	for id: String in crane:
		var p: Dictionary = crane[id]
		for b: Array in p["boxes"]:
			if s.is_empty():
				z.box(b[0], b[1], b[2], b[3], b[4], b[5], String(p["col"]), bool(p["solid"]))
			elif bool(p["solid"]):
				z.collider(b[0], b[1], b[2], b[3], b[4], b[5])
