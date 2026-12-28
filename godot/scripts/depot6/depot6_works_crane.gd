# The standing bridge crane of the bogie hall (#1177): runway beams along both walls, two bridge girders with the trolley, the
# hook and the empty driver's cabin, and the hangers of the walkway under it. Plain blocks for now; the colliders are meant to stay
# when the look comes. The walkway and its ladders are ordinary entries of halls/works/levels.json (wozSuw, drSuwW, drSuwE).
# Data: works.json "crane" of a building: {part id: {"col": colour, "solid": bool, "boxes": [[x0, x1, y0, y1, z0, z1], ...]}}.
extends RefCounted

static func build(z: Depot6Zone, crane: Dictionary) -> void:
	for id: String in crane:
		var p: Dictionary = crane[id]
		for b: Array in p["boxes"]:
			z.box(b[0], b[1], b[2], b[3], b[4], b[5], String(p["col"]), bool(p["solid"]))
