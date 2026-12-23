# What stands and hangs in the workshops' annex (#945): electric boilers and the pipes along the outer wall. The shapes are baked
# (tools/bake_depot_props.py, set "heat") from the same numbers read here: buildings.json "ANNEX" -> "heat". One more boiler or
# one more room of pipes = one more line there (see tools/depot_heat_shapes.py) and a new bake.
class_name Depot6AnnexProps
extends RefCounted

const SET := "heat"

# Returns {boilers: [AABB], runs: [piece name]}: the solid box of every boiler, the pieces of pipe hung.
static func build(zone: Depot6Zone, d: Dictionary) -> Dictionary:
	var out := {"boilers": [], "runs": []}
	var wall := float(d["wallZ"])
	var s: Array = d["solid"]
	for b in d["boilers"]:
		var x := float(b["x"])
		_hang(zone, String(b["piece"]), x, wall, float(d["floor"]))
		zone.collider(x + float(s[0]), x + float(s[1]), float(s[2]), float(s[3]), float(s[4]), float(s[5]))
		out["boilers"].append(AABB(Vector3(x + float(s[0]), float(s[2]), float(s[4])), Vector3(float(s[1]) - float(s[0]), float(s[3]) - float(s[2]), float(s[5]) - float(s[4]))))
	for r in d["runs"]:
		_hang(zone, String(r["piece"]), float(r["x"][1]), wall, float(d["floor"]))
		out["runs"].append(String(r["piece"]))
	return out

# The pieces back on to the outer (north) wall and look south, so their +x runs west.
static func _hang(zone: Depot6Zone, piece: String, x: float, z: float, y: float) -> void:
	Depot6Shapes.place(zone, SET, piece, {"o": Vector2(x, z), "vv": Vector2(0, -1), "fy": y})
