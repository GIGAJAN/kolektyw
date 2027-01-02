# What stands in the rooms of the power buildings (#1276), first the control room over the power station's yard (nastElek). Static: reads
# data/depot6/power_rooms.json, stands the baked pieces (tools/bake_depot_props.py, sets "power_room" and "annex") in the building's zone
# and gives them their boxes. One more room or building = one more entry there, no code.
class_name Depot6PowerRooms
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")

static func rooms() -> Array:
	return GameData.load_data("depot6/power_rooms")["ROOMS"]

# The pieces that move (depot6_power_live.gd): not in the zone's mesh, each drawn by itself.
static func movers() -> Array:
	return GameData.load_data("depot6/power_rooms").get("MOVERS", [])

static func sounds() -> Array:
	return GameData.load_data("depot6/power_rooms").get("SOUNDS", [])

# zone_of: Callable(building id) -> Depot6Zone. Returns {pieces: [name], solids: [AABB]}.
static func build(zone_of: Callable) -> Dictionary:
	var out := {"pieces": [], "solids": []}
	for room: Dictionary in rooms():
		var zone: Depot6Zone = zone_of.call(String(room["building"]))
		for it: Dictionary in room["items"]:
			Depot6Shapes.place(zone, String(it["set"]), String(it["piece"]), frame(room, it))
			out["pieces"].append(String(it["piece"]))
			for q: Array in it.get("solids", []):
				zone.collider(float(q[0]), float(q[1]), float(q[2]), float(q[3]), float(q[4]), float(q[5]))
				out["solids"].append(box_of(q))
	return out

# Where a piece stands, as Depot6Shapes.place wants it.
static func frame(room: Dictionary, it: Dictionary) -> Dictionary:
	var face: Vector2 = Depot6AnnexProps.FACES[it["face"]]
	return {"o": Vector2(float(it["at"][0]), float(it["at"][1])), "vv": face.rotated(deg_to_rad(float(it.get("angle", 0.0)))), "fy": float(room["floor"])}

static func box_of(q: Array) -> AABB:
	return AABB(Vector3(float(q[0]), float(q[2]), float(q[4])), Vector3(float(q[1]) - float(q[0]), float(q[3]) - float(q[2]), float(q[5]) - float(q[4])))
