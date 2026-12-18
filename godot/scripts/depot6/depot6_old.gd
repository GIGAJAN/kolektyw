# Depot 6: what the old depot (depot2) already had, as plain grey boxes: the station, signal box, water tower, guards' hut
# and the wagon graveyard. All tracks (old and new) are drawn by depot6_tracks.gd; the footbridge and its stairs are stage 5.
class_name Depot6Old
extends RefCounted

# Station, platform, signal box, water tower, guards' hut: footprints from buildings.json ITEMS, heights from shells.json.
static func station(zone: Depot6Zone, items: Array, cfg: Dictionary) -> void:
	var op: Dictionary = cfg["oldParts"]
	var roof_t := float(op["roofT"])
	for it in items:
		var spec: Variant = (op["items"] as Dictionary).get(it["id"])
		if spec == null:
			continue
		var h := float(spec["h"])
		var parts: Array = it.get("parts", [it["rect"]])
		for p in parts:
			if spec.get("round", false):
				var rad: float = (p["x1"] - p["x0"]) / 2.0
				Depot6Props.cylinder(zone, (p["x0"] + p["x1"]) / 2.0, h / 2.0, (p["z0"] + p["z1"]) / 2.0, rad, h, "y", spec["color"])
				continue
			zone.box(p["x0"], p["x1"], 0.0, h, p["z0"], p["z1"], spec["color"])
			if spec.has("roofColor"):
				Depot6Roofs.aim(zone, p["x0"] - 0.15, p["z0"] - 0.15, p["x1"] + 0.15, p["z1"] + 0.15, h, h + roof_t)
				zone.box(p["x0"] - 0.15, p["x1"] + 0.15, h, h + roof_t, p["z0"] - 0.15, p["z1"] + 0.15, Depot6Roofs.key(zone, spec["roofColor"]), false)
