# What stands in the rooms of the warehouse sklad2 (#1278), first the pattern shop on its top floor. Static: reads
# data/depot6/store_inside.json, stands the baked pieces (tools/bake_depot_props.py, set "store_inside") in the building's zone and gives
# them their boxes. One more room = one more entry there, no code.
class_name Depot6StoreInside
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const MOON := "res://materials/depot6_props/store_inside_moon.tres"

static func rooms() -> Array:
	return GameData.load_data("depot6/store_inside")["ROOMS"]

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
		if room.has("props"):
			out["solids"].append_array(Depot6StoreProps.build(zone, room))
	# the painted moonlight: no lamp, so the player's visibility (Depot6MoonPatches.at) stays as it was. Set after the pieces: their set
	# keeps the material loaded
	var k := float(GameData.load_data("depot6/store_inside")["MOON"])
	var moon := Palette.DAYLIGHT_COLD.srgb_to_linear() * k
	(load(MOON) as StandardMaterial3D).albedo_color = Color(moon.r, moon.g, moon.b).linear_to_srgb()
	return out

# Where a piece stands, as Depot6Shapes.place wants it.
static func frame(room: Dictionary, it: Dictionary) -> Dictionary:
	var face: Vector2 = Depot6AnnexProps.FACES[it["face"]]
	return {"o": Vector2(float(it["at"][0]), float(it["at"][1])), "vv": face.rotated(deg_to_rad(float(it.get("angle", 0.0)))), "fy": float(room["floor"])}

static func box_of(q: Array) -> AABB:
	return AABB(Vector3(float(q[0]), float(q[2]), float(q[4])), Vector3(float(q[1]) - float(q[0]), float(q[3]) - float(q[2]), float(q[5]) - float(q[4])))
