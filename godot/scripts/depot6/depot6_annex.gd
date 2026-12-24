# Depot 6 workshops' annex (przybudowka, #945): partitions cut the long empty hall into a guard's den, the gate room, heating,
# water, gas and a store. Numbers: data/depot6/halls/warsztaty/buildings.json "ANNEX". The stairs down in the store are
# levels.json UNDER (zejPiw, piwnica); the door at their foot is shut for good until there is a cellar behind it.
# Everything goes into the zone of the hall cell. The leaves in the gaps are hung by depot6_doors.gd.
class_name Depot6Annex
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")

# outside = {roof, forge}: the zones the gas pipe runs on through. Returns {gaps: [Rect2], rooms: [{id, rect}], cellar_door: SwingDoor,
# heat: see Depot6AnnexProps.build, furniture: [piece name]}.
static func build(parent: Node3D, zone: Depot6Zone, bld: Dictionary, cfg: Dictionary, outside := {}) -> Dictionary:
	var d: Dictionary = bld["ANNEX"]
	var r := Rect2()
	for it in bld["ITEMS"]:
		if it["id"] == d["host"]:
			r = Depot6Levels.rect(it["rect"])
	var wt := float(cfg["wallT"])
	var t := float(cfg["innerT"])
	var z0 := r.position.y + wt / 2.0  # the wall shared with the workshops stands on the border
	var z1 := r.end.y - wt
	var h := float(cfg["height"][d["host"]])
	var info := {"gaps": [], "rooms": [], "partitions": []}  # partitions: for the photo brick (Depot6BrickRooms), as in Depot6Strip
	for p in d["part"]:
		var x := float(p[0])
		zone.wall("z", z0, z1, x - t / 2.0, x + t / 2.0, h, String(d["color"]), [{"a": float(p[1]), "b": float(p[2]), "top": float(d["doorTop"])}])
		var gap := Rect2(x - t / 2.0, float(p[1]), t, float(p[2]) - float(p[1]))
		info["gaps"].append(gap)
		info["partitions"].append({"aabb": AABB(Vector3(x - t / 2.0, 0.0, z0), Vector3(t, h, z1 - z0)), "doors": [gap], "doorTop": float(d["doorTop"]), "windows": [], "color": String(d["color"]), "host": String(d["host"]), "zone": zone})
	for room in d["rooms"]:
		var a := float(room["x"][0])
		var b := float(room["x"][1])
		var x0 := a + (wt if is_equal_approx(a, r.position.x) else t / 2.0)
		var x1 := b - (wt if is_equal_approx(b, r.end.x) else t / 2.0)
		info["rooms"].append({"id": String(room["id"]), "rect": Rect2(x0, z0, x1 - x0, z1 - z0)})
	info["heat"] = Depot6AnnexProps.build(zone, d["heat"])
	info["furniture"] = Depot6AnnexProps.furnish(outside.merged({"": zone, "floor": d["heat"]["floor"]}), (d["furniture"]["items"] as Array) + (d["gas"]["items"] as Array))
	info["cellar_door"] = _cellar_door(parent, d["cellarDoor"])
	return info

# A steel leaf nobody can open: it is not one of the doors depot6_doors.gd looks after, so its `asked` goes nowhere.
static func _cellar_door(parent: Node3D, c: Dictionary) -> SwingDoor:
	var door := SwingDoor.new()
	door.name = "CellarDoor"
	door.setup("z", float(c["z0"]), float(c["z1"]), float(c["x"]), float(c["y"]), float(c["top"]), "steel", false, float(GameData.load_data("doors")["DOORS"]["drawIndoor"]))
	parent.add_child(door)
	door.interactable.prompt_text = String(c["text"])
	return door
