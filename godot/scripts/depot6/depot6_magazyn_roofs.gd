# The roofs and the lift shaft's head of the warehouse sklad2 as baked shapes (#1272, tools/depot_magazyn_roofs_shapes.py, looks in
# data/depot6/works_roofs.json "sklad2"; the shaft's four walls stand there as skins, shells.json "skins"). Here: what shows from inside, the ceilings
# and the inner strip of the shaft's walls with its real window. The colliders come from the plain blocks, built into a spare zone that is never
# drawn: what you bump into cannot differ from them.
class_name Depot6MagazynRoofs
extends RefCounted

static func build(z: Depot6Zone, b: Dictionary, r: Dictionary, d: Dictionary, cfg: Dictionary, info: Dictionary) -> void:
	var q: Array = r["rect"]
	var y := float(r["y"])
	var t := float(d["roofT"])
	var roof := Depot6Works._col(d, "roof")
	var baked := Depot6WorksRoofs.look(b["id"])
	var spare := Depot6Zone.new(z.zone_name, z.cfg, z.merge.cell)
	if r == b["roofs"][0]:   # all the shapes at once
		Depot6WorksRoofs._shapes(z, baked)
	if r["kind"] == "flat":
		spare.box_cut(q[0], q[1], y, y + t, q[2], q[3], roof, Depot6Works._holes(r))
		z.boxes.append_array(spare.boxes)
		var west := 0.0 if r != b["roofs"][0] else Depot6WorksRoofs.INSET   # a wing's ceiling runs up to the taller house
		var over := 0.3 + Depot6WorksRoofs.INSET                            # inside the faces of the walls, under the shape's paper
		z.box_cut(q[0] + (west if west == 0.0 else over), q[1] - over, y, y + float(baked["inner"]), q[2] + over, q[3] - over, roof, Depot6Works._holes(r), false)
		return
	var plain := b.duplicate()
	plain["id"] = "sklad2_plain"   # an id without shapes
	Depot6WorksRoofs._shaft(spare, plain, r, t, d, cfg, info)
	var n := z.boxes.size()
	var tower := b.duplicate()
	tower["walls"] = Depot6WorksRoofs.shaft_walls(r, t)
	for w: Dictionary in tower["walls"]:
		Depot6Works._outer_wall(z, tower, w, d, cfg, {"gaps": [], "windows": 0, "gates": []})
	z.boxes.resize(n)
	z.boxes.append_array(spare.boxes)
	var i := Depot6WorksRoofs.INSET
	z.box(q[0] + i, q[1] - i, float(r["to"]) - t, float(r["to"]) - t + float(baked["inner"]), q[2] + i, q[3] - i, roof, false)
