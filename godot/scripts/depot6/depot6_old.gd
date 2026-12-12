# Depot 6: what the old depot (depot2) already had, as plain grey boxes: old tracks (ballast + two thin rails, no
# sleepers), the station, signal box, water tower, guards' hut and the wagon graveyard. The new works tracks, the
# transfer table, the footbridge and its stairs are stages 4-5 and are NOT built here.
class_name Depot6Old
extends RefCounted

# Old tracks only (tracks.json TRACKS with old: true). Straight runs are merged into one strip, curves keep their segments.
static func tracks(zone: Depot6Zone, track_list: Array, cfg: Dictionary) -> int:
	var tc: Dictionary = cfg["tracks"]
	var runs := 0
	for tr in track_list:
		if not tr.get("old", false):
			continue
		var pts: Array = tr["pts"]
		var start := Vector2(pts[0]["x"], pts[0]["z"])
		var dir := (Vector2(pts[1]["x"], pts[1]["z"]) - start).normalized()
		for i in range(2, pts.size()):
			var cur := Vector2(pts[i - 1]["x"], pts[i - 1]["z"])
			var nxt := (Vector2(pts[i]["x"], pts[i]["z"]) - cur).normalized()
			if absf(dir.cross(nxt)) > float(tc["collinearEps"]) or dir.dot(nxt) < 0.0:
				_run(zone, start, cur, tc)
				runs += 1
				start = cur
				dir = nxt
		_run(zone, start, Vector2(pts[-1]["x"], pts[-1]["z"]), tc)
		runs += 1
	return runs

static func _run(zone: Depot6Zone, a: Vector2, b: Vector2, tc: Dictionary) -> void:
	zone.strip(a.x, a.y, b.x, b.y, float(tc["ballastW"]), 0.0, float(tc["ballastTop"]), "ballast")
	var side := (b - a).orthogonal().normalized() * (float(tc["gauge"]) / 2.0)
	for s in [1.0, -1.0]:
		zone.strip(a.x + side.x * s, a.y + side.y * s, b.x + side.x * s, b.y + side.y * s, float(tc["railW"]), float(tc["ballastTop"]), float(tc["railTop"]), "rail")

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
				zone.box(p["x0"] - 0.15, p["x1"] + 0.15, h, h + roof_t, p["z0"] - 0.15, p["z1"] + 0.15, spec["roofColor"], false)

# The wagon graveyard (depot2.json GRAVEYARD): every wagon a box, the loco a bigger one.
static func graveyard(zone: Depot6Zone, gy: Dictionary, cfg: Dictionary) -> void:
	var g: Dictionary = cfg["oldParts"]["graveyard"]
	for w in gy["wagons"]:
		var kind: Dictionary = (g["kinds"] as Dictionary).get(w["kind"], g["default"])
		var half_l := float(g["len"]) / 2.0
		var half_w := float(g["w"]) / 2.0
		var ry := float(w.get("ry", 0.0))
		if absf(sin(ry)) < 0.01:  # turned by pi is the same box
			zone.box(w["x"] - half_l, w["x"] + half_l, 0.0, kind["h"], w["z"] - half_w, w["z"] + half_w, kind["color"])
		else:
			zone.turned_box(w["x"], w["z"], half_l, half_w, 0.0, float(kind["h"]), ry, kind["color"])
	var lo: Dictionary = gy["loco"]
	var lc: Dictionary = g["loco"]
	var hw := float(lc["w"]) / 2.0
	zone.box(lo["x0"], lo["x1"], 0.0, lc["h"], lo["z"] - hw, lo["z"] + hw, lc["color"])
