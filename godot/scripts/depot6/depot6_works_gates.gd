# Gate leaves of the new works buildings (#1163, depot6_works.gd): plain steel boards, each with its own collider. A state per gate in
# works.json: shut, ajar (one leaf stands open), open. "fold": narrow leaves that stick out less than 0.95 m, so a lorry passes.
# A building in works_gates.json has baked leaves (#1177, tools/depot_works_gates_shapes.py) in place of the drawn boards, same colliders.
class_name Depot6WorksGates
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const FOLD := 0.9    # how far a folded leaf reaches out
const T := 0.06

# How the leaves of this building look as baked shapes; {} = none, the plain boards stay.
static func look(id: String) -> Dictionary:
	return GameData.load_data("depot6/works_gates").get(id, GameData.load_data("depot6/works_garage")["gates"].get(id, {}))  # the truck garages' folding leaves (#1273)

# side: +1 when the outside lies towards larger coordinates. c = the outer face of the wall, h = the hole [a0, a1, y0, y1]. baked: see look().
static func leaves(z: Depot6Zone, axis: String, side: float, c: float, h: Array, o: Dictionary, colour: String, baked := {}) -> void:
	var named: Dictionary = baked.get("leaves", {})   # by the opening's own name, where several stand one above another, or by its place
	var pieces: Array = named.get(o.get("id", ""), named.get("%d" % roundi(o["at"]), []))
	var mid: float = (h[0] + h[1]) / 2.0
	var y0: float = h[2] + 0.02
	var y1: float = h[3] - 0.02
	var in_wall := c - side * 0.2   # shut leaves stand in the middle of the wall
	var fold: bool = o.get("fold", false)
	for k in 2:
		var hinge: float = h[0] if k == 0 else h[1]
		var into := 1.0 if k == 0 else -1.0
		var shut: bool = o["state"] == "shut" or (o["state"] == "ajar" and k == 0)
		if shut:
			_board(z, axis, minf(hinge, mid), maxf(hinge, mid), y0, y1, in_wall - T / 2.0, in_wall + T / 2.0, colour, _piece(baked, pieces, k, _way(axis, side)))
		elif fold:  # two narrow boards folded onto each other, against the jamb
			for j in 2:
				var a := hinge - into * (0.1 * j + 0.03)
				_board(z, axis, a - T / 2.0, a + T / 2.0, y0, y1, minf(c, c + side * FOLD), maxf(c, c + side * FOLD), colour, _piece(baked, pieces, 2 * k + j, _way("x" if axis == "z" else "z", -into)))
		else:
			var a := hinge - into * T
			var out: float = absf(mid - hinge)
			if float(h[2]) > 3.0:  # a hatch up in the wall: short leaves
				out = minf(out, 1.1)
			_board(z, axis, a - T / 2.0, a + T / 2.0, y0, y1, minf(c, c + side * out), maxf(c, c + side * out), colour, _piece(baked, pieces, k, _way("x" if axis == "z" else "z", -into)))

# Which way the outer side of a leaf looks on the map (x, z): a shut one out of the wall, an open one along it, past its hinge.
static func _way(axis: String, sign: float) -> Vector2:
	return Vector2(sign, 0.0) if axis == "z" else Vector2(0.0, sign)

static func _piece(baked: Dictionary, pieces: Array, k: int, way: Vector2) -> Dictionary:
	return {} if pieces.is_empty() else {"set": baked["set"], "piece": pieces[k], "way": way}

# One board and its collider; with a baked piece only the collider is made here, the piece stands on the middle of its foot.
static func _board(z: Depot6Zone, axis: String, a0: float, a1: float, y0: float, y1: float, c0: float, c1: float, colour: String, piece := {}) -> void:
	if piece.is_empty():
		Depot6Works._box(z, axis, a0, a1, y0, y1, c0, c1, colour, true)
		return
	Depot6Works._box(z, axis, a0, a1, y0, y1, c0, c1, "", true)
	var mid := Vector2((c0 + c1) / 2.0, (a0 + a1) / 2.0)
	Depot6Shapes.place(z, piece["set"], piece["piece"], {"o": mid if axis == "z" else Vector2(mid.y, mid.x), "vv": piece["way"], "fy": y0})

# The lattice across the warehouse yard: fixed at both sides, two leaves standing open inwards. d: x, z [from, to], gap [from, to], h, leaf.
static func yard_gate(z: Depot6Zone, d: Dictionary, colour: String, post: String) -> void:
	var x := float(d["x"])
	var h := float(d["h"])
	var g0 := float(d["gap"][0])
	var g1 := float(d["gap"][1])
	for q: Array in [[float(d["z"][0]), g0 - 0.3], [g1 + 0.3, float(d["z"][1])]]:
		Depot6Works._bars(z, "z", q[0], q[1], 0.05, h, x - 0.22, colour)
		z.collider(x - 0.24, x - 0.16, 0.0, h, q[0], q[1])
	for q: float in [g0, g1]:
		var c := q - 0.15 if q == g0 else q + 0.15
		z.box(x - 0.35, x - 0.05, 0.0, h + 0.2, c - 0.15, c + 0.15, post)
		Depot6Works._bars(z, "x", x - 0.35 - float(d["leaf"]), x - 0.35, 0.05, h, c - 0.02, colour)
		z.collider(x - 0.35 - float(d["leaf"]), x - 0.35, 0.0, h, c - 0.03, c + 0.03)
