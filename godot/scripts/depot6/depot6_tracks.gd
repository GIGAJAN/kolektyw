# Depot 6 track profile (#456): ONE routine for every track, old and new, so they look alike.
#   ballasted: ballast strip + sleepers + two rails      flush: concrete bed + two rails (halls, loco shed floor)
# railTop is the same everywhere (shells.json tracks.railTop) so wagons can stand on any track. No colliders except the
# buffer stops and the two lever stands. Tracks that run into a hall: the part INSIDE goes into that hall's interior zone
# (drawn only near the hall), the apron and everything else into zone "tracks".
# Ballast, sleepers and rails look like photos (#699): depot6_track_mesh.gd keeps where each point lies on its track.
class_name Depot6Tracks
extends RefCounted

static func vec_pts(pts: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in pts:
		out.append(Vector2(float(p["x"]), float(p["z"])))
	return out

static func length_of(pts: PackedVector2Array) -> float:
	var l := 0.0
	for i in range(1, pts.size()):
		l += pts[i - 1].distance_to(pts[i])
	return l

# Point and unit direction at distance s from the first point (clamped to the ends): [pos, dir].
static func at(pts: PackedVector2Array, s: float) -> Array:
	var run := 0.0
	var last_dir := Vector2.RIGHT
	for i in range(1, pts.size()):
		var seg := pts[i] - pts[i - 1]
		var l := seg.length()
		if l < 1e-9:
			continue
		last_dir = seg / l
		if s <= run + l:
			return [pts[i - 1] + last_dir * maxf(0.0, s - run), last_dir]
		run += l
	return [pts[-1], last_dir]

static func find(track_list: Array, id: String) -> Variant:
	for tr in track_list:
		if tr["id"] == id:
			return tr
	return null

# Splits a polyline where it crosses the edges of `rects` (Array of Rect2): [{pts, ri}] with ri = index of the rect the
# piece lies in, or -1 outside every rect. Consecutive pieces share their end point.
static func split(pts: PackedVector2Array, rects: Array) -> Array:
	if rects.is_empty():
		return [{"pts": pts, "ri": -1}]
	var out := []
	var cur := PackedVector2Array()
	var cur_ri := -2
	for i in range(1, pts.size()):
		var a := pts[i - 1]
		var b := pts[i]
		var ts: Array = [0.0, 1.0]
		for r in rects:
			for x in [(r as Rect2).position.x, (r as Rect2).end.x]:
				if absf(b.x - a.x) > 1e-9:
					var t: float = (x - a.x) / (b.x - a.x)
					if t > 1e-6 and t < 1.0 - 1e-6:
						ts.append(t)
			for z in [(r as Rect2).position.y, (r as Rect2).end.y]:
				if absf(b.y - a.y) > 1e-9:
					var t: float = (z - a.y) / (b.y - a.y)
					if t > 1e-6 and t < 1.0 - 1e-6:
						ts.append(t)
		ts.sort()
		for k in range(ts.size() - 1):
			var p := a.lerp(b, ts[k])
			var q := a.lerp(b, ts[k + 1])
			if p.distance_to(q) < 1e-6:
				continue
			var ri := -1
			for j in rects.size():
				if (rects[j] as Rect2).has_point((p + q) * 0.5):
					ri = j
					break
			if ri != cur_ri:
				if cur.size() >= 2:
					out.append({"pts": cur, "ri": cur_ri})
				cur = PackedVector2Array([p])
				cur_ri = ri
			cur.append(q)
	if cur.size() >= 2:
		out.append({"pts": cur, "ri": cur_ri})
	return out

# Builds every track. `cells` gives the hall interior zones (not finished yet), rects_by_id the wall rectangles of the
# buildings, items = buildings.json ITEMS (a building with `through` lists the tracks that run through it).
# Returns {"runs": straight runs emitted, "stops": [{track, pos, dir, zone}]}.
static func build(zone: Depot6Zone, cells: Depot6Cells, rects_by_id: Dictionary, track_list: Array, items: Array, cfg: Dictionary) -> Dictionary:
	var tc: Dictionary = cfg["tracks"]
	Depot6TrackMesh.start()
	var runs := 0
	var stops := []
	for tr in track_list:
		var pts := vec_pts(tr["pts"])
		var host: Variant = tr.get("host")
		var rects: Array = []
		var zones: Array = []  # zone of each rect: a hall interior (flush) or the tracks zone (loco shed floor, flush)
		var hc: Variant = cells.cell_of_member(String(host)) if host is String else null
		if hc != null:
			for m in hc["members"]:
				for r in rects_by_id.get(m, []):
					rects.append(Rect2(r["x0"], r["z0"], r["x1"] - r["x0"], r["z1"] - r["z0"]))
					zones.append(cells.zone_of(String(host)))
		for it in items:
			if (it.get("through", []) as Array).has(tr["id"]):
				var r: Dictionary = it["rect"]
				rects.append(Rect2(r["x0"], r["z0"], r["x1"] - r["x0"], r["z1"] - r["z0"]))
				zones.append(zone)
		var no_bed := -1  # rect index of a "flushX" stretch (the wagon weighbridge plate, #508): flush rails, no bed (the plate is drawn instead)
		if tr.has("flushX"):
			var fx: Array = tr["flushX"]
			rects.append(Rect2(float(fx[0]), pts[0].y - 3.0, float(fx[1]) - float(fx[0]), 6.0))
			zones.append(zone)
			no_bed = rects.size() - 1
		var pit: Variant = null  # an inspection pit under a track in the loco shed: the bed must not cover it
		if tr.has("pit") and host == null:
			var pd: Dictionary = tr["pit"]
			pit = Rect2(float(pd["x0"]), pts[0].y - float(pd["half"]), float(pd["x1"]) - float(pd["x0"]), 2.0 * float(pd["half"]))
		var flush_all := host != null
		var narrow: bool = tr.get("narrow", false)
		Depot6TrackMesh.begin_track(String(tr["id"]))
		for piece in split(pts, rects):
			var ri: int = piece["ri"]
			var z: Depot6Zone = zone if ri < 0 else zones[ri]
			var flush := flush_all or ri >= 0
			runs += _piece(z, piece["pts"], flush, z == zone and ri != no_bed, narrow, tc, pit)
		if tr.has("stop"):
			var end_pt: Vector2 = pts[-1] if tr["stop"] == "end" else pts[0]
			var next_pt: Vector2 = pts[-2] if tr["stop"] == "end" else pts[1]
			var dir := (end_pt - next_pt).normalized()
			var sz := zone
			for j in rects.size():
				if (rects[j] as Rect2).has_point(end_pt - dir * 0.5):
					sz = zones[j]
			buffer_stop(sz, end_pt, dir, tc)
			stops.append({"track": tr["id"], "pos": end_pt, "dir": dir})
	Depot6TrackMesh.finish()
	return {"runs": runs, "stops": stops}

# One piece of a polyline: straight runs are merged, curves keep their segments. Returns the runs emitted.
static func _piece(zone: Depot6Zone, pts: PackedVector2Array, flush: bool, with_bed: bool, narrow: bool, tc: Dictionary, pit: Variant = null) -> int:
	var runs := 0
	var start := pts[0]
	var dir := (pts[1] - pts[0]).normalized()
	for i in range(2, pts.size()):
		var cur := pts[i - 1]
		var nxt := (pts[i] - cur).normalized()
		if absf(dir.cross(nxt)) > float(tc["collinearEps"]) or dir.dot(nxt) < 0.0:
			_run(zone, start, cur, flush, with_bed, narrow, tc, pit)
			runs += 1
			start = cur
			dir = nxt
	_run(zone, start, pts[-1], flush, with_bed, narrow, tc, pit)
	if not flush:
		_sleepers(zone, pts, tc)
	return runs + 1

static func _run(zone: Depot6Zone, a: Vector2, b: Vector2, flush: bool, with_bed: bool, narrow: bool, tc: Dictionary, pit: Variant = null) -> void:
	var y0: float
	if flush:
		y0 = float(tc["flushRailY0"])
		if with_bed:  # inside a hall the bed would sit under the floor (0.10): not drawn there
			_bed(zone, a, b, float(tc["bedWNarrow"] if narrow else tc["bedW"]), float(tc["bedTop"]), pit)
	else:
		y0 = float(tc["railY0"])
		Depot6TrackMesh.of(zone).ballast(a, b, float(tc["ballastW"]), float(tc["ballastTop"]))
	for sg in [1.0, -1.0]:
		Depot6TrackMesh.of(zone).rail(a, b, sg * float(tc["gauge"]) / 2.0, float(tc["railW"]), y0, float(tc["railTop"]))

# The concrete bed of a flush track; over a pit (Rect2, the track runs along x) it is two strips either side of the opening.
static func _bed(zone: Depot6Zone, a: Vector2, b: Vector2, w: float, top: float, pit: Variant) -> void:
	if pit == null or absf(a.y - b.y) > 1e-6:
		zone.strip(a.x, a.y, b.x, b.y, w, 0.0, top, "concrete")
		return
	var p: Rect2 = pit
	var lo := minf(a.x, b.x)
	var hi := maxf(a.x, b.x)
	var in0 := clampf(p.position.x, lo, hi)
	var in1 := clampf(p.end.x, lo, hi)
	if in1 - in0 < 1e-6:
		zone.strip(a.x, a.y, b.x, b.y, w, 0.0, top, "concrete")
		return
	for seg in [[lo, in0], [in1, hi]]:
		if seg[1] - seg[0] > 1e-6:
			zone.strip(seg[0], a.y, seg[1], a.y, w, 0.0, top, "concrete")
	var half := p.size.y * 0.5
	var side_w := w * 0.5 - half
	if side_w > 0.0:
		for sg in [-1.0, 1.0]:
			zone.strip(in0, a.y + sg * (half + side_w * 0.5), in1, a.y + sg * (half + side_w * 0.5), side_w, 0.0, top, "concrete")

# Sleepers every sleeperStep metres along the polyline, turned across the local direction.
static func _sleepers(zone: Depot6Zone, pts: PackedVector2Array, tc: Dictionary) -> void:
	var step := float(tc["sleeperStep"])
	var half_l := float(tc["sleeperT"]) / 2.0
	var half_w := float(tc["sleeperL"]) / 2.0
	var next_s := step * 0.5
	var run := 0.0
	for i in range(1, pts.size()):
		var seg := pts[i] - pts[i - 1]
		var l := seg.length()
		if l < 1e-9:
			continue
		var d := seg / l
		while next_s < run + l:
			var p := pts[i - 1] + d * (next_s - run)
			Depot6TrackMesh.of(zone).sleeper(p, d, half_l, half_w, float(tc["sleeperY0"]), float(tc["sleeperY1"]))
			next_s += step
		run += l

# Buffer stop at track end E, d = unit vector pointing AWAY from the track. Two posts on the rail lines, a beam across,
# two buffers sticking towards the track; one collider 0.6 deep behind E. Worn steel from photos (#899): the parts
# "stop_*" of data/obj_sheets.json; every piece of every stop has its own seed, taken from where the stop stands.
static func buffer_stop(zone: Depot6Zone, e: Vector2, d: Vector2, tc: Dictionary) -> void:
	var st: Dictionary = tc["stop"]
	var rt := float(tc["railTop"])
	var half_g := float(tc["gauge"]) / 2.0
	var post := float(st["post"])
	var deep := float(st["beamDeep"])
	var mg := zone.merge
	mg.prop_seed = fposmod(sin(e.x * 12.9898 + e.y * 78.233) * 43758.5453, 1.0)
	mg.prop_floor = rt
	var blen := float(st["beamLen"])
	zone.obox(e, d, 0.0, deep, -blen / 2.0, blen / 2.0, rt + float(st["beamY0"]), rt + float(st["postH"]), "prop:stop_beam")
	for sg in [1.0, -1.0]:
		# a post ends under the beam: inside it nobody sees it, and its front would flicker through the beam's (same plane)
		mg.prop_seed = fposmod(mg.prop_seed + 0.381, 1.0)
		zone.obox(e, d, 0.0, post, sg * half_g - post / 2.0, sg * half_g + post / 2.0, rt, rt + float(st["beamY0"]), "prop:stop_post")
		var ba: float = float(st["bufAcross"]) * sg
		var by := rt + float(st["bufY"])
		var bh := float(st["bufHalf"])
		mg.prop_seed = fposmod(mg.prop_seed + 0.381, 1.0)
		zone.obox(e, d, -float(st["bufOut"]), 0.0, ba - float(st["buf"]) / 2.0, ba + float(st["buf"]) / 2.0, by - bh, by + bh, "prop:stop_buffer")
	mg.prop_seed = -1.0
	mg.prop_floor = INF
	var cd := float(st["colDeep"])
	var cw := float(st["colAcross"])
	var mid := e + d * (cd / 2.0)
	zone.collider(mid.x - cd / 2.0, mid.x + cd / 2.0, 0.0, rt + float(st["colH"]), mid.y - cw / 2.0, mid.y + cw / 2.0, atan2(-d.y, d.x))

# A points lever stand 2 m south of the track at x: steel box, a leaning lever, a pale counterweight; the box is solid.
static func lever_stand(zone: Depot6Zone, x: float, track_z: float, tc: Dictionary) -> void:
	var lv: Dictionary = tc["lever"]
	var bx := float(lv["box"]) / 2.0
	var cz := track_z - float(lv["side"])
	var h := float(lv["boxH"])
	zone.box(x - bx, x + bx, 0.0, h, cz - bx, cz + bx, "steel")
	var t := float(lv["leverT"]) / 2.0
	var top := h + float(lv["leverH"])
	var lean := float(lv["lean"])  # the lever leans towards the track (+z)
	zone.merge.extrude(PackedVector2Array([Vector2(cz - t, h), Vector2(cz + t, h), Vector2(cz + t + lean, top), Vector2(cz - t + lean, top)]), "x", x - t, x + t, zone.palette_name("rail"))
	var w := float(lv["weight"]) / 2.0
	zone.box(x - w, x + w, top, top + w * 2.0, cz + lean - w, cz + lean + w, "plaster", false)

# Z5 lever stand at the toe of the siding, and the derailer wedge with its own stand on the siding.
static func furniture(zone: Depot6Zone, trk: Dictionary, cfg: Dictionary) -> void:
	var tc: Dictionary = cfg["tracks"]
	for to in trk["TURNOUTS"]:
		if to["id"] == tc["leverTurnout"]:
			lever_stand(zone, float(to["x"]), float(to["z"]), tc)
	var sid: Variant = find(trk["TRACKS"], String(tc["sidingId"]))
	if sid == null:
		return
	var pts := vec_pts(sid["pts"])
	var der: Dictionary = trk["DERAILER"]
	var p := Vector2(float(der["x"]), float(der["z"]))
	var best := 0
	for i in pts.size():  # direction from the siding polyline itself, not from `head`
		if pts[i].distance_to(p) < pts[best].distance_to(p):
			best = i
	var d := (pts[mini(best + 1, pts.size() - 1)] - pts[maxi(best - 1, 0)]).normalized()
	var dr: Dictionary = tc["derailer"]
	var rail_c := float(tc["gauge"]) / 2.0 * (1.0 if d.x > 0.0 else -1.0)  # the rail on the +z (north) side
	var w := float(dr["w"]) / 2.0
	zone.obox(p, d, -float(dr["len"]) / 2.0, float(dr["len"]) / 2.0, rail_c - w, rail_c + w, float(tc["railTop"]), float(tc["railTop"]) + float(dr["h"]), "rust")
	lever_stand(zone, p.x, p.y, tc)
