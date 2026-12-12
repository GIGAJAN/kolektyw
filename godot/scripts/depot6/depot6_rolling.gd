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
	var bat := float(k["bogieAt"])
	var bl := float(k["bogieLen"]) / 2.0
	var bw := float(cm["bogieW"]) / 2.0
	for sg in [1.0, -1.0]:
		zone.obox(c, d, sg * bat - bl, sg * bat + bl, -bw, bw, rt, rt + float(cm["bogieTop"]), String(cm["bogieColor"]))
	var fw := float(cm["frameW"]) / 2.0
	var hw := w / 2.0
	match String(k["type"]):
		"closed", "open":
			var body := float(k["body"]) / 2.0
			var fl := rt + float(k["floor"])
			var top := rt + float(k["h"])
			zone.obox(c, d, -body, body, -fw, fw, rt + float(cm["bogieTop"]), fl, String(cm["frameColor"]))
			if k["type"] == "closed":
				var roof_t := float(cm["roofT"])
				zone.obox(c, d, -body, body, -hw, hw, fl, top - roof_t, colour)
				var rw := hw - float(cm["roofInset"]) / 2.0
				zone.obox(c, d, -body, body, -rw, rw, top - roof_t, top, String(cm["roofColor"]))
			else:  # open top: a floor and four thin walls
				var t := float(cm["wall"])
				zone.obox(c, d, -body, body, -hw, hw, fl, fl + float(cm["floorT"]), colour)
				for sg in [1.0, -1.0]:
					zone.obox(c, d, -body, body, sg * hw - (t if sg > 0.0 else 0.0), sg * hw + (0.0 if sg > 0.0 else t), fl, top, colour)
					zone.obox(c, d, sg * body - (t if sg > 0.0 else 0.0), sg * body + (0.0 if sg > 0.0 else t), -hw, hw, fl, top, colour)
		"loco":
			var half := len / 2.0
			zone.obox(c, d, -half, half, -hw, hw, rt + float(k["frameY0"]), rt + float(k["frameY1"]), String(cm["frameColor"]))
			var hood := float(k["hoodLen"]) / 2.0
			var hhw := float(k["hoodW"]) / 2.0
			zone.obox(c, d, -hood, hood, -hhw, hhw, rt + float(k["frameY1"]), rt + float(k["hoodTop"]), colour)
			var cab := float(k["cabLen"]) / 2.0
			var cat := float(k["cabAt"])
			var chw := float(k["cabW"]) / 2.0
			var roof_t := float(cm["roofT"]) * 0.6
			zone.obox(c, d, cat - cab, cat + cab, -chw, chw, rt + float(k["frameY1"]), rt + float(k["h"]) - roof_t, colour)
			zone.obox(c, d, cat - cab - 0.1, cat + cab + 0.1, -chw - 0.1, chw + 0.1, rt + float(k["h"]) - roof_t, rt + float(k["h"]), String(cm["roofColor"]))
	# four buffers: two at each end, sticking out of the end faces
	var bs := float(cm["buf"]) / 2.0
	var by := rt + float(cm["bufY"])
	for sg in [1.0, -1.0]:
		for ac in [1.0, -1.0]:
			var a_in := len / 2.0 - float(cm["bufOut"])
			zone.obox(c, d, minf(sg * a_in, sg * len / 2.0), maxf(sg * a_in, sg * len / 2.0), ac * float(cm["bufAcross"]) - bs, ac * float(cm["bufAcross"]) + bs, by - float(cm["bufHalf"]), by + float(cm["bufHalf"]), String(cm["bufColor"]))
	zone.collider(c.x - len / 2.0, c.x + len / 2.0, 0.0, rt + float(k["h"]), c.y - w / 2.0, c.y + w / 2.0, yaw)
