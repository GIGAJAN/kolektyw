# Depot 6 hall interiors (#466, DEPOT6_BUILD.md stage 6a): places the props of data/depot6/interiors.json in the cell zones
# of the wagon hall, the loco hall and the paint shop. A prop that would block a track corridor, a pit, stairs, a ladder foot,
# a walkway post, a door or gate opening, or that does not fit under a walkway, is DROPPED (counted in "skipped"), so
# the data can never close a way. Call before Depot6Cells.finish(). Parts: depot6_hall_parts.gd, depot6_hall_overhead.gd.
class_name Depot6Halls
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")

# Where nothing solid may stand in `hall` (the data gives its rectangle): Array of Rect2.
static func keep_outs(id: String, hall: Dictionary, tracks: Array, lv: Dictionary, lh: Dictionary, doors: Array, cfg: Dictionary, k: Dictionary) -> Array:
	var out: Array = []
	var area := Rect2(float(hall["rect"][0]), float(hall["rect"][2]), float(hall["rect"][1]) - float(hall["rect"][0]), float(hall["rect"][3]) - float(hall["rect"][2])).grow(0.2)
	for tr in tracks:  # the gauge corridor along the track (a bit past the buffer stop)
		if str(tr.get("host", "")) != id:
			continue
		var pts: Array = tr["pts"]
		for i in pts.size() - 1:
			var a := Vector2(float(pts[i]["x"]), float(pts[i]["z"]))
			var b := Vector2(float(pts[i + 1]["x"]), float(pts[i + 1]["z"]))
			var r := Rect2(a, Vector2.ZERO).expand(b)
			out.append(Rect2(r.position.x - 0.3, r.position.y - float(k["corridor"]), r.size.x + 0.6, r.size.y + 2.0 * float(k["corridor"])))
	for h in lh["open"]:
		out.append((h as Rect2).grow(float(k["pitMargin"])))
	for s in lv["STAIRS_UP"]:
		if s.get("host", "") == id:
			out.append(Depot6Levels.rect(s["rect"]).grow(float(k["stairFoot"])))
	for l in lv["LADDERS"]:
		if l.get("host", "") == id and float(l.get("from", 0.0)) < 2.5:  # one that starts up on a walkway leaves the floor free (#612)
			out.append(Depot6Levels.rect(l["rect"]).grow(float(k["ladderFoot"])))
	for d in doors:
		var c := float(d["c"])
		var a := float(d["a"]) - 0.3
		var w := float(d["b"]) - float(d["a"]) + 0.6
		var f := float(k["doorFront"])
		var r := Rect2(c - f, a, 2.0 * f, w) if d["axis"] == "z" else Rect2(a, c - f, w, 2.0 * f)
		if area.intersects(r):
			out.append(r)
	for w in walkways(hall, lv, cfg):  # walkway posts (same positions as depot6_levels.gd _slab)
		var r: Rect2 = w["rect"]
		if float(w["h"]) > float(cfg["levels"]["postMaxH"]):
			continue
		var ps := float(cfg["levels"]["post"])
		var along_x := r.size.x >= r.size.y
		var length := r.size.x if along_x else r.size.y
		var n := maxi(1, ceili(length / float(cfg["levels"]["postStep"])))
		for i in n + 1:
			var a := (r.position.x if along_x else r.position.y) + ps * 0.5 + (length - ps) * float(i) / float(n)
			for side in [0, 1]:
				var p := Vector2(a, r.position.y + ps * 0.5 if side == 0 else r.end.y - ps * 0.5) if along_x else Vector2(r.position.x + ps * 0.5 if side == 0 else r.end.x - ps * 0.5, a)
				out.append(Rect2(p, Vector2.ZERO).grow(float(k["postMargin"])))
	return out

# Walkways (ELEVATED) whose rectangle lies in the hall: [{rect, h}].
static func walkways(hall: Dictionary, lv: Dictionary, cfg: Dictionary) -> Array:
	var area := Rect2(float(hall["rect"][0]), float(hall["rect"][2]), float(hall["rect"][1]) - float(hall["rect"][0]), float(hall["rect"][3]) - float(hall["rect"][2]))
	var out := []
	for e in lv["ELEVATED"]:
		var r := Depot6Levels.rect(e["rect"])
		if area.encloses(r):
			out.append({"rect": r, "h": float(e["h"])})
	return out

# Builds all three interiors. Returns {boxes: {hall: [[centre, size]...]}, props: {hall: n}, skipped: {hall: [text]}}.
static func build(cells: Depot6Cells, tracks: Array, lv: Dictionary, lh: Dictionary, doors: Array, cfg: Dictionary) -> Dictionary:
	var data := GameData.load_data("depot6/interiors")
	var defs: Dictionary = data["defs"]
	var fl := float(cfg["floorH"])
	var res := {"boxes": {}, "props": {}, "skipped": {}, "lamps": {}}
	Depot6HallSkin.interior(cells.zone_of("halaWag"), tracks)  # photo floors and pits of the halls (#698, #648), before the props come in
	for id in data["halls"]:
		var hall: Dictionary = data["halls"][id]
		var zone: Depot6Zone = cells.zone_of(String(id))
		if zone == null:
			push_warning("depot6 halls: no cell zone for %s" % id)
			continue
		var first := zone.boxes.size()
		zone.merge.remap = data.get("ps1", {})  # PS1 textures on prop surfaces only (#472)
		var outs := keep_outs(String(id), hall, tracks, lv, lh, doors, cfg, data["keepOut"])
		var walks := walkways(hall, lv, cfg)
		var inset := float(data["inset"])
		var inner := Rect2(float(hall["rect"][0]), float(hall["rect"][2]), float(hall["rect"][1]) - float(hall["rect"][0]), float(hall["rect"][3]) - float(hall["rect"][2])).grow(-inset)
		var placed: Array[Rect2] = []
		var skipped: Array = []
		var pits := Depot6Levels.machine_pits(lv)
		var count := 0
		for p0 in hall["props"]:
			for p in expand(p0):
				var base := fl
				var ways := outs
				if p.get("inPit", false):  # stands on the floor of the machine pit round it (#609): that pit alone does not turn it away
					for q: Rect2 in pits:
						if q.encloses((Depot6HallParts.footprint(p, defs, fl)[0] as Rect2)):
							base = -float(cfg["levels"]["pit"]["depth"])
							var own := q.grow(float(data["keepOut"]["pitMargin"]))
							ways = outs.filter(func(o: Rect2) -> bool: return not o.is_equal_approx(own))
				var fp := Depot6HallParts.footprint(p, defs, base)
				var r: Rect2 = fp[0]
				if r.size != Vector2.ZERO:
					var why := why_not(r, float(fp[1]), inner, ways, walks, placed, float(data["headroom"]), data["keepOut"])
					if why != "":
						skipped.append("%s at %.1f,%.1f: %s" % [p["k"], p["x"], p["z"], why])
						continue
					placed.append(r)
				zone.merge.prop_pt = Vector2(float(p["x"]), float(p["z"]))
				Depot6HallParts.make(zone, p, defs, base)
				zone.merge.prop_pt = Vector2(INF, INF)
				count += 1
		if (Depot6PropPhoto.cfg()["photoHalls"] as Array).has(id):  # lamps, cranes, ties and ducts wear photos too (#648)
			zone.merge.remap = (data.get("ps1", {}) as Dictionary).merged(Depot6PropPhoto.cfg()["remap"], true)
		if hall.has("mercury"):
			var recs := Depot6HallLamps.build(zone, hall, data["mercury"], fl, String(id))
			res["lamps"][id] = recs
			count += recs.size()
		for c in hall.get("cranes", []):
			Depot6HallOverhead.crane(zone, c)
			count += 1
		if hall.has("ties"):
			Depot6HallOverhead.ties(zone, hall["ties"])
			count += 1
		if hall.has("duct"):
			Depot6HallOverhead.duct(zone, hall["duct"])
			count += 1
		for s in hall.get("booths", []):
			Depot6HallOverhead.booth(zone, s)
			count += 1
		for m in hall.get("masking", []):
			Depot6HallOverhead.masking(zone, m)
			count += 1
		zone.merge.remap = {}
		var bx := []
		for i in range(first, zone.boxes.size()):
			bx.append([zone.boxes[i][0], zone.boxes[i][1]])
		res["boxes"][id] = bx
		res["props"][id] = count
		res["skipped"][id] = skipped
	return res

# Repeats: {"rep": n, "step": m} lays n copies along the prop's own axis (x or z).
static func expand(p: Dictionary) -> Array:
	var n := int(p.get("rep", 1))
	if n <= 1:
		return [p]
	var out := []
	for i in n:
		var q := p.duplicate()
		var off := float(p.get("step", 1.0)) * float(i)
		if p.get("ax", "x") == "z":
			q["z"] = float(p["z"]) + off
		else:
			q["x"] = float(p["x"]) + off
		out.append(q)
	return out

static func why_not(r: Rect2, top: float, inner: Rect2, outs: Array, walks: Array, placed: Array[Rect2], headroom: float, k: Dictionary) -> String:
	if not inner.encloses(r):
		return "outside the hall"
	for o in outs:
		if (o as Rect2).intersects(r):
			return "blocks a way (%s)" % str(o)
	for w in walks:
		if (w["rect"] as Rect2).intersects(r) and top > float(w["h"]) - headroom:
			return "too tall under a walkway"
	for q in placed:
		if q.grow(float(k["gap"])).intersects(r):
			return "overlaps another prop"
	return ""
