# Depot 6 wagons and the shunter (#456), from godot/data/depot6/rolling.json. Every part is a visual box; each wagon has ONE
# collider (len x w, from the ground up to the roof). A wagon lies on the chord between its two bogie centres, so it follows
# curves. Wagons on a hall's tracks go into that hall's interior zone, the others into zone "rolling".
class_name Depot6Rolling
extends RefCounted

# Palette names of rolling stock paint -> "roll:" materials (rolling_wear shader, triplanar). Glass and coal keep their own.
const ROLL_REMAP := {
	"STEEL_DARK": "roll:STEEL_DARK", "OXIDE_RED": "roll:OXIDE_RED", "RUST": "roll:RUST", "LOCO_GREEN": "roll:LOCO_GREEN",
	"WOOD_DARK": "roll:WOOD_DARK", "SAFETY_YELLOW_FADED": "roll:SAFETY_YELLOW_FADED", "WARNING_BLACK": "roll:WARNING_BLACK",
}

# Where a wagon of `kind` stands when its centre is s metres along the track: {c: centre, d: unit direction, yaw}.
static func place(pts: PackedVector2Array, s: float, bogie_at: float) -> Dictionary:
	var p1: Vector2 = Depot6Tracks.at(pts, s - bogie_at)[0]
	var p2: Vector2 = Depot6Tracks.at(pts, s + bogie_at)[0]
	var d := (p2 - p1).normalized()
	return {"c": (p1 + p2) * 0.5, "d": d, "yaw": atan2(-d.y, d.x)}

# Builds all placements. `zone_for(host)` returns the zone for a track host (the hall interior zone or the rolling zone).
static func build(zone_for: Callable, track_list: Array, rolling: Dictionary, cfg: Dictionary) -> int:
	var n := 0
	var per_kind := {}  # kind -> how many placements of it were built (picks the model variant of neighbours differently)
	for pl in rolling["placements"]:
		var tr: Variant = Depot6Tracks.find(track_list, String(pl["track"]))
		if tr == null:
			push_error("depot6 rolling: no track %s" % pl["track"])
			continue
		var kind: Dictionary = rolling["kinds"][pl["kind"]]
		var pts := Depot6Tracks.vec_pts(tr["pts"])
		var at := place(pts, float(pl["s"]), float(kind["bogieAt"]))
		var zone: Depot6Zone = zone_for.call(tr.get("host"))
		var nth := int(per_kind.get(pl["kind"], 0))
		per_kind[pl["kind"]] = nth + 1
		var variant := int(pl.get("model", nth))  # index into the kind's "models" (wrapped), default = nth wagon of this kind
		_wagon(zone, at["c"], at["d"], at["yaw"], kind, rolling["common"], cfg, variant, bool(pl.get("flip", false)))
		n += 1
	return n

static func _wagon(zone: Depot6Zone, c: Vector2, d: Vector2, yaw: float, k: Dictionary, cm: Dictionary, cfg: Dictionary, variant: int = 0, flip: bool = false) -> void:
	var rt := float(cfg["tracks"]["railTop"])
	var len := float(k["len"])
	var w := float(k["w"])
	var colour := String(k["color"])
	var mpath := ""
	var mname := "Shunter"
	if k.has("model"):
		mpath = String(k["model"])
	elif k.has("models"):  # covered wagons (#565): one of the JS box wagon variants
		var list: Array = k["models"]
		mpath = String(list[posmod(variant, list.size())])
		mname = "BoxWagon"
	if mpath != "":  # a ready-made JS model (#562), it runs along its local +z, so +90 degrees turns it onto the track; flip turns it end for end
		var sh := Depot6Shunter.model(mpath, rt)
		if not sh.is_empty():
			zone.custom_meshes.append({"mesh": sh["mesh"], "pos": Vector3(c.x, rt, c.y), "yaw": yaw + PI / 2.0 + (PI if flip else 0.0), "radius": sh["radius"], "tris": sh["tris"], "frame": AABB(sh["lo"], sh["hi"] - sh["lo"]), "name": "%s_%d_%d" % [mname, roundi(c.x), roundi(c.y)]})  # unique: Godot renames duplicate names to @MeshInstance3D@n
	else:
		# The detail lives in depot6_rolling_parts.gd (#493); this file keeps placement and the ONE collider.
		# While it is built its colours go to rolling_wear materials ("roll:..."); rails, halls and roofs keep theirs.
		var keep: Dictionary = zone.merge.remap
		zone.merge.remap = ROLL_REMAP
		var hl := len / 2.0 + 0.5  # AABB of the turned wagon: one object for body, bogies, ends and detail (#616)
		var hw := w / 2.0 + 0.3
		var ex := absf(d.x) * hl + absf(d.y) * hw
		var ez := absf(d.y) * hl + absf(d.x) * hw
		zone.merge.begin_object(Vector3(c.x - ex, 0.0, c.y - ez), Vector3(c.x + ex, rt + float(k["h"]), c.y + ez), Depot6Merge.frame_seed(Vector3(c.x, 0.0, c.y)))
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
		zone.merge.end_object()
		zone.merge.remap = keep
	zone.collider(c.x - len / 2.0, c.x + len / 2.0, 0.0, rt + float(k["h"]), c.y - w / 2.0, c.y + w / 2.0, yaw)
