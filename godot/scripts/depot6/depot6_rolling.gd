# Depot 6 wagons and the shunter (#456), from godot/data/depot6/rolling.json. Every part is a visual box; each wagon has ONE
# collider (len x w, from the ground up to the roof). A wagon lies on the chord between its two bogie centres, so it follows
# curves. Wagons on a hall's tracks go into that hall's interior zone, the others into zone "rolling".
class_name Depot6Rolling
extends RefCounted

# Where a wagon of `kind` stands when its centre is s metres along the track: {c: centre, d: unit direction, yaw}.
static func place(pts: PackedVector2Array, s: float, bogie_at: float) -> Dictionary:
	var p1: Vector2 = Depot6Tracks.at(pts, s - bogie_at)[0]
	var p2: Vector2 = Depot6Tracks.at(pts, s + bogie_at)[0]
	var d := (p2 - p1).normalized()
	return {"c": (p1 + p2) * 0.5, "d": d, "yaw": atan2(-d.y, d.x)}

# Builds all placements. `zone_for(host)` returns the zone for a track host (the hall interior zone or the rolling zone).
static func build(zone_for: Callable, track_list: Array, rolling: Dictionary, cfg: Dictionary) -> int:
	var n := 0
	for pl in rolling["placements"]:
		var tr: Variant = Depot6Tracks.find(track_list, String(pl["track"]))
		if tr == null:
			push_error("depot6 rolling: no track %s" % pl["track"])
			continue
		var kind: Dictionary = rolling["kinds"][pl["kind"]]
		var pts := Depot6Tracks.vec_pts(tr["pts"])
		var at := place(pts, float(pl["s"]), float(kind["bogieAt"]))
		var zone: Depot6Zone = zone_for.call(tr.get("host"))
		_wagon(zone, at["c"], at["d"], at["yaw"], kind, rolling["common"], cfg)
		n += 1
	return n

static func _wagon(zone: Depot6Zone, c: Vector2, d: Vector2, yaw: float, k: Dictionary, cm: Dictionary, cfg: Dictionary) -> void:
	var rt := float(cfg["tracks"]["railTop"])
	var len := float(k["len"])
	var w := float(k["w"])
	var colour := String(k["color"])
	# The detail lives in depot6_rolling_parts.gd (#493); this file keeps placement and the ONE collider.
	var p := Depot6RollingParts.new(zone, c, d, rt)
	p.bogies(k)
	p.ends(k, cm, k["type"] == "loco")
	match String(k["type"]):
		"closed":
			if colour == "locoGreen":
				p.coach(k, colour)
			else:
				p.covered(k, colour)
		"open":
			p.open_wagon(k, colour)
		"loco":
			p.loco(k, cm, colour)
	zone.collider(c.x - len / 2.0, c.x + len / 2.0, 0.0, rt + float(k["h"]), c.y - w / 2.0, c.y + w / 2.0, yaw)
