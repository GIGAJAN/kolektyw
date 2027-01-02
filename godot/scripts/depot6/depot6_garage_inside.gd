# The inside of the lorry garages of depot 6 (#1279): the dead lorry of bay 2 with a weak lamp in its cab, things along the east wall, oil on the
# floor and the painted walls of the whole hall. The lorry is a model of its own because nothing ready fits: the set "cars" (#801) has only
# passenger cars and the lorries of depot6_works_yard.gd are flat boxes. Shelves and drums come from Depot6HallParts, tyres and the canister
# from Depot6GarageParts. Places and numbers: data/depot6/garage_inside.json. Call before the zone is finished.
class_name Depot6GarageInside
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const Pal := preload("res://scripts/palette.gd")
const GP := preload("res://scripts/depot6/depot6_garage_parts.gd")
const SET := "garage_in"
const RUBBER := "prop:hose"

# Returns {boxes: [[centre, size], ...] of the colliders of everything placed here}.
static func build(zone: Depot6Zone, cfg: Dictionary) -> Dictionary:
	var d := GameData.load_data("depot6/garage_inside")
	var inter := GameData.load_data("depot6/interiors")
	var fl := float(cfg["floorH"])
	var first := zone.boxes.size()
	for s: Dictionary in d["shapes"]:
		Depot6Shapes.place(zone, SET, String(s["piece"]), {"o": Vector2(s["at"][0], s["at"][1]), "vv": Vector2(s["face"][0], s["face"][1]), "fy": fl})
	for q: Array in d["solids"]:
		zone.collider(float(q[0]), float(q[1]), float(q[2]), fl + float(q[3]), float(q[4]), float(q[5]))
	var was: Dictionary = zone.merge.remap
	zone.merge.remap = (inter["ps1"] as Dictionary).merged(Depot6PropPhoto.cfg()["remap"], true)  # the same painted steel and wood as in the halls
	for p: Dictionary in d["props"]:
		zone.merge.prop_pt = Vector2(float(p["x"]), float(p["z"]))
		Depot6HallParts.make(zone, p, inter["defs"], fl)
	zone.merge.remap = zone.merge.remap.merged({"COAL": RUBBER}, true)
	for t: Dictionary in d["tyres"]:
		var w := float(t["size"])
		zone.merge.prop_pt = Vector2(t["at"][0], t["at"][1])
		GP.tyres(_frame(zone, t["at"], fl), w, w, int(t["n"]))
	for k: Dictionary in d["canisters"]:
		zone.merge.prop_pt = Vector2(k["at"][0], k["at"][1])
		GP.canister(_frame(zone, k["at"], fl), float(k["size"][0]), float(k["size"][1]), String(k["col"]))
	zone.merge.prop_pt = Vector2(INF, INF)
	zone.merge.remap = was
	_lamp(zone, d["lamp"], fl)
	return {"boxes": zone.boxes.slice(first)}

static func _frame(zone: Depot6Zone, at: Array, fl: float) -> Dictionary:
	return GP.with_axis({"z": zone, "o": Vector2(at[0], at[1]), "uv": Vector2(1, 0), "vv": Vector2(0, 1), "fy": fl, "cols": []})

# The bulb in the baked cage and its light.
static func _lamp(zone: Depot6Zone, l: Dictionary, fl: float) -> void:
	var at := Vector3(l["bulb"][0], fl + float(l["bulb"][1]), l["bulb"][2])
	var r := float(l["r"])
	Depot6HallParts.cyl(zone, at.x, at.z, at.y - r * 1.5, at.y + r * 1.3, r, "TORCH_BULB@glow", 6)
	var light: Dictionary = (l["light"] as Dictionary).duplicate()
	light.merge({"color": Pal.TORCH_BULB, "wall": Vector2(light["aim"][0], light["aim"][1]).normalized(), "tag": "garage_lamp"})
	# Under the cage, or the cage would shade it; its shadows keep the glow inside the cab.
	zone.lights.append({"pos": at + Vector3(0, -0.11, 0), "cfg": light})
