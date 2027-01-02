# The courtyard of the warehouse sklad2 as baked shapes (#1272, tools/depot_magazyn_yard_shapes.py, looks in data/depot6/magazyn_yard.json): the ramp
# with its steps, the grated gate, the hoist, the canopy. Depot6Works still builds the plain blocks, but into a spare zone that is never drawn: only
# their colliders go into the map, so what you bump into and stand on cannot differ from the blocks. The leaves of the hatches: works_gates.json.
class_name Depot6MagazynYard
extends RefCounted

const SET := "magazyn_yard"
const PIECES := ["ramp", "gate", "hoist", "canopy"]

# Where Depot6Works puts this building's plain blocks: the building's own zone, or the spare one if the shapes stand in for them.
static func blocks(z: Depot6Zone, b: Dictionary) -> Depot6Zone:
	return Depot6Zone.new(z.zone_name, z.cfg, z.merge.cell) if b["id"] == "sklad2" else z

static func finish(z: Depot6Zone, b: Dictionary, plain: Depot6Zone) -> void:
	if plain == z:
		return
	z.boxes.append_array(plain.boxes)
	var r: Array = b["ramp"]["rect"]
	for piece: String in PIECES:   # all modelled from one point: the foot of the wall in the middle of the yard
		Depot6Shapes.place(z, SET, piece, {"o": Vector2(r[0], (r[2] + r[3]) / 2.0), "vv": Vector2(0, 1), "fy": 0.0})
