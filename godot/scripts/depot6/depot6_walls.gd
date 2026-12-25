# Depot 6 walls: every building is a list of rectangles. Where two rectangles touch there is ONE shared wall
# (the taller one's height; parts of one building are open to each other up to the lower roof); the rest are outer
# walls standing inside the rectangle. Doors are gaps with a lintel above. Port of the JS walls6.js (PR #377).
class_name Depot6Walls
extends RefCounted

const EPS := 0.02
const SIDES := [["W", "z", false], ["E", "z", true], ["S", "x", false], ["N", "x", true]]  # name, axis of the wall, is-max-side

# Look an id up in a map whose keys may end in '*' (prefix match). Returns null when nothing matches.
static func lookup(map: Dictionary, id: String) -> Variant:
	if map.has(id):
		return map[id]
	for k in map:
		var ks := String(k)
		if ks.ends_with("*") and id.begins_with(ks.substr(0, ks.length() - 1)):
			return map[k]
	return null

# Rectangles of one wall-building: { id, idx, item, x0..z1, h, color, T }.
static func rects_of(item: Dictionary, cfg: Dictionary) -> Array:
	var id := String(item["id"])
	var parts: Array = item.get("parts", [item["rect"]])
	var ckey: Variant = lookup(cfg["wallColor"], id)
	var color: String = String(ckey) if ckey != null else String(cfg["wallColorDefault"])
	var part_h: Dictionary = (cfg["partHeight"] as Dictionary).get(id, {})
	var out := []
	for idx in parts.size():
		var p: Dictionary = parts[idx]
		var h: Variant = part_h.get(str(idx))
		if h == null:
			h = lookup(cfg["height"], id)
		if h == null:
			h = cfg["heightDefault"]
		out.append({
			"id": id, "idx": idx, "item": item, "color": color, "h": float(h),
			"x0": float(p["x0"]), "x1": float(p["x1"]), "z0": float(p["z0"]), "z1": float(p["z1"]),
			"T": float(cfg["garageDoor"]["thick"]) if color == "rust" else float(cfg["wallT"]),  # thin sheet walls: a 2.4 m gap fits a 3 m garage
		})
	return out

static func _c(n: String, r: Dictionary) -> float:
	match n:
		"W": return r["x0"]
		"E": return r["x1"]
		"S": return r["z0"]
		_: return r["z1"]

static func _opp(n: String, o: Dictionary) -> float:
	match n:
		"W": return o["x1"]
		"E": return o["x0"]
		"S": return o["z1"]
		_: return o["z0"]

static func _span(axis: String, o: Dictionary) -> Vector2:
	return Vector2(o["z0"], o["z1"]) if axis == "z" else Vector2(o["x0"], o["x1"])

# Cut every rectangle side into segments: 'outer' (stands inside its rect), 'shared' (two buildings touch: one wall
# on the line) or 'step' (two parts of one building: only the part above the lower roof).
static func layout(rects: Array) -> Array:
	var segs := []
	for i in rects.size():
		var r: Dictionary = rects[i]
		for s in SIDES:
			var n: String = s[0]
			var axis: String = s[1]
			var is_max: bool = s[2]
			var c := _c(n, r)
			var sp := _span(axis, r)
			var cover := []
			for j in rects.size():
				if i == j:
					continue
				var o: Dictionary = rects[j]
				if absf(_opp(n, o) - c) > EPS:
					continue
				var os := _span(axis, o)
				var a := maxf(sp.x, os.x)
				var b := minf(sp.y, os.y)
				if b - a < EPS:
					continue
				cover.append([a, b])
				if not is_max:
					continue  # the max side of a pair builds the shared wall once
				var same: bool = o["id"] == r["id"]
				var tall: Dictionary = r if r["h"] >= o["h"] else o
				if same and absf(r["h"] - o["h"]) < 0.01:
					continue
				segs.append({
					"kind": "step" if same else "shared", "axis": axis, "c": c, "a0": a, "a1": b, "r": r, "other": o,
					"base": minf(r["h"], o["h"]) if same else 0.0, "h": tall["h"], "color": tall["color"], "T": r["T"], "owner": r,
				})
			cover.sort_custom(func(p, q): return p[0] < q[0])
			var from := sp.x
			cover.append([sp.y, sp.y])
			for cv in cover:
				if cv[0] - from > EPS:
					segs.append({"kind": "outer", "axis": axis, "c": c, "a0": from, "a1": cv[0], "r": r, "side": n,
						"base": 0.0, "h": r["h"], "color": r["color"], "T": r["T"], "owner": r})
				from = maxf(from, cv[1])
	return segs

# A data door [x0, z0, x1, z1, 'gate' | metres?] -> { axis, c, a, b, top, x, z }.
static func norm_door(d: Array, wall_h: float, cfg: Dictionary) -> Dictionary:
	var dc: Dictionary = cfg["door"]
	var axis := "z" if absf(float(d[0]) - float(d[2])) < 1e-6 else "x"
	var top: float
	var kind: Variant = d[4] if d.size() > 4 else null
	if kind is float or kind is int:
		top = float(kind)
	elif kind == "gate":
		top = float(dc["gateTopLow"]) if wall_h < float(dc["lowWall"]) else float(dc["gateTop"])
	else:
		top = float(dc["top"])
	var a := minf(float(d[1]), float(d[3])) if axis == "z" else minf(float(d[0]), float(d[2]))
	var b := maxf(float(d[1]), float(d[3])) if axis == "z" else maxf(float(d[0]), float(d[2]))
	var c := float(d[0]) if axis == "z" else float(d[1])
	return {"axis": axis, "c": c, "a": a, "b": b, "top": top, "x": c if axis == "z" else (a + b) * 0.5, "z": (a + b) * 0.5 if axis == "z" else c}

static func _road_dist(x: float, z: float, roads: Array) -> float:
	var best := INF
	for r in roads:
		var d := INF
		if r.has("rect"):
			var q: Dictionary = r["rect"]
			d = Vector2(maxf(maxf(q["x0"] - x, 0.0), x - q["x1"]), maxf(maxf(q["z0"] - z, 0.0), z - q["z1"])).length()
		else:
			var pts: Array = r["pts"]
			for i in range(pts.size() - 1):
				var ax: float = pts[i][0]
				var az: float = pts[i][1]
				var dx: float = pts[i + 1][0] - ax
				var dz: float = pts[i + 1][1] - az
				var t := clampf(((x - ax) * dx + (z - az) * dz) / (dx * dx + dz * dz), 0.0, 1.0)
				d = minf(d, Vector2(x - ax - t * dx, z - az - t * dz).length() - float(r["w"]) / 2.0)
		best = minf(best, d)
	return best

# All doors: from the data (item.doors), the loco shed's track gaps, garage gaps, and one 1.2 m door in the wall facing
# the nearest road for every building that has none.
static func make_doors(items: Array, segs: Array, cfg: Dictionary, roads: Array) -> Array:
	var doors := []
	var gd: Dictionary = cfg["garageDoor"]
	var dc: Dictionary = cfg["door"]
	for it in items:
		var id := String(it["id"])
		var hv: Variant = lookup(cfg["height"], id)
		var h := float(hv) if hv != null else float(cfg["heightDefault"])
		var raw: Array = (it.get("doors", []) as Array).duplicate()
		raw.append_array((cfg["extraDoors"] as Dictionary).get(id, []))
		if not raw.is_empty():
			for d in raw:
				doors.append(norm_door(d, h, cfg))
			continue
		var gkey := ""
		for k in gd["side"]:
			if id.begins_with(k):
				gkey = k
		if gkey != "":  # a 2.4 m gap in the wall facing the alley
			var side: String = gd["side"][gkey]
			var r: Dictionary = rects_of(it, cfg)[0]
			var x: float = (r["x0"] + r["x1"]) * 0.5
			var w: float = float(gd["width"]) / 2.0
			var cz: float = r["z1"] if side == "N" else r["z0"]
			doors.append({"axis": "x", "c": cz, "a": x - w, "b": x + w, "top": float(gd["top"]), "x": x, "z": cz})
			continue
		var best := {}
		for s in segs:
			if s["kind"] != "outer" or s["r"]["id"] != id or s["a1"] - s["a0"] < float(dc["autoWidth"]) + 0.8:
				continue
			var m := _mid(s)
			var dist := _road_dist(m.x, m.y, roads)
			var len: float = s["a1"] - s["a0"]
			if best.is_empty() or dist < best["d"] - 0.01 or (absf(dist - best["d"]) <= 0.01 and len > best["len"]):
				best = {"s": s, "d": dist, "m": m, "len": len}
		if best.is_empty():
			push_warning("depot6: no wall for a door on " + id)
			continue
		var sg: Dictionary = best["s"]
		var hw := float(dc["autoWidth"]) / 2.0
		var mid_a: float = (sg["a0"] + sg["a1"]) * 0.5
		var mm: Vector2 = best["m"]
		doors.append({"axis": sg["axis"], "c": sg["c"], "a": mid_a - hw, "b": mid_a + hw, "top": float(dc["top"]), "x": mm.x, "z": mm.y})
	return doors

static func _mid(s: Dictionary) -> Vector2:
	var m: float = (s["a0"] + s["a1"]) * 0.5
	return Vector2(s["c"], m) if s["axis"] == "z" else Vector2(m, s["c"])

# Build the wall boxes (with colliders) of every segment; zone_of(rect) -> Depot6Zone.
# The openWalls entry for a shared segment between two of its ids, or {}.
static func open_wall(s: Dictionary, cfg: Dictionary) -> Dictionary:
	if s["kind"] != "shared":
		return {}
	for ow in cfg.get("openWalls", []):
		var ids: Array = ow["ids"]
		if ids.has(s["r"]["id"]) and ids.has(s["other"]["id"]) and s["r"]["id"] != s["other"]["id"]:
			return ow
	return {}

# shells.json "flushSteps" {id: base}: the wall of a tall part above a lower annex stands inside the tall part like its outer
# walls, from `base` up, and gets the same facade. Without it the wall sits on the line and juts out of the facade by half its width.
static func _flush_step(s: Dictionary, cfg: Dictionary) -> Dictionary:
	var fs: Dictionary = cfg.get("flushSteps", {})
	if s["kind"] != "step" or not fs.has(s["r"]["id"]):
		return s
	var out := s.duplicate()
	var r_tall: bool = s["r"]["h"] >= s["other"]["h"]  # r is always the west / south rect of the pair
	out["kind"] = "outer"
	out["side"] = ("E" if r_tall else "W") if s["axis"] == "z" else ("N" if r_tall else "S")
	out["base"] = float(fs[s["r"]["id"]])
	out["r"] = s["r"] if r_tall else s["other"]
	return out

static func emit_walls(segs: Array, doors: Array, zone_of: Callable, cfg: Dictionary) -> void:
	var P: Dictionary = cfg["pilaster"]
	Depot6Facade.reset()
	WallPhoto.reset()
	var touched: Array = []  # zones whose wall_data must be reset when done
	var col_lines := {}  # "axis|c" -> {axis, c, a0, a1, h, zone}: open walls become one row of columns per line
	for s in segs:
		if s["base"] > 0.0 and s["h"] <= s["base"]:
			continue
		s = _flush_step(s, cfg)
		var zone: Depot6Zone = zone_of.call(s["owner"])
		var ow := open_wall(s, cfg)
		if not ow.is_empty():
			var key := "%s|%.2f" % [s["axis"], s["c"]]
			var ln: Dictionary = col_lines.get(key, {"axis": s["axis"], "c": s["c"], "a0": s["a0"], "a1": s["a1"], "h": s["h"], "zone": zone})
			ln["a0"] = minf(ln["a0"], s["a0"])
			ln["a1"] = maxf(ln["a1"], s["a1"])
			col_lines[key] = ln
			if float(ow["wallH"]) <= 0.0:
				continue
			s = s.duplicate()
			s["h"] = float(ow["wallH"])  # low wall (zaplecze rooms) under the open part
		var ops := []
		if s["kind"] != "step":
			for d in doors:
				if d["axis"] == s["axis"] and absf(d["c"] - s["c"]) < 0.05 and minf(d["b"], s["a1"]) - maxf(d["a"], s["a0"]) > 0.05:
					ops.append({"a": maxf(d["a"], s["a0"]), "b": minf(d["b"], s["a1"]), "top": minf(d["top"], s["h"] - 0.3)})
			for w in (cfg.get("windows", {}) as Dictionary).get(s["owner"]["id"], []):  # real see-through windows (#507)
				var wd := norm_door(w, s["h"], cfg)
				if wd["axis"] == s["axis"] and absf(wd["c"] - s["c"]) < 0.05 and minf(wd["b"], s["a1"]) - maxf(wd["a"], s["a0"]) > 0.05:
					ops.append({"a": maxf(wd["a"], s["a0"]), "b": minf(wd["b"], s["a1"]), "top": minf(wd["top"], s["h"] - 0.3), "bottom": float(w[5]), "broken": w.size() > 6})
			ops.sort_custom(func(p, q): return p["a"] < q["a"])
		var c0: float
		var c1: float
		if s["kind"] == "outer":
			if s["side"] == "W" or s["side"] == "S":
				c0 = s["c"]
				c1 = s["c"] + s["T"]
			else:
				c0 = s["c"] - s["T"]
				c1 = s["c"]
		else:
			c0 = s["c"] - s["T"] / 2.0
			c1 = s["c"] + s["T"] / 2.0
		touched.append(zone)
		zone.merge.wall_data = Vector2(INF, 0.5)
		var wseed := float(hash(str(s["owner"]["id"])) % 1000) / 1000.0  # one tone per building (#501)
		zone.wall_seed = wseed
		var wcol: String = s["color"]
		if wcol == "rust":  # garage sheet walls: own wear shader, rect + top + door side per garage (#555)
			var gr: Dictionary = s["r"]
			Depot6Sheds.aim(zone, gr["x0"], gr["z0"], gr["x1"], gr["z1"], s["h"], Depot6Sheds.door_side(String(gr["id"]), cfg))
			wcol = Depot6Sheds.key("sheet")
		var wins: Array = Depot6Facade.plan_windows(s, ops, cfg)  # windows are planned first: steel ones are real holes in the wall mesh (#579)
		s["wins"] = wins
		var wall_key := WallPhoto.key_for(s, ops, wins, cfg, segs)  # brick wall from our own photos (#660, #691): bricks and ALL its dirt come from one shader
		var photo := ""
		if wall_key != "":
			wcol = wall_key
			photo = WallPhoto.skin_of(wall_key)
			if photo != "":
				s["photo"] = photo
		if Depot6Skins.cuts(s, cfg):  # the outside is a baked shape (#804): same collider, only the inner strip drawn
			if wall_key != "":
				WallPhoto.walls[int(wall_key.trim_prefix(WallPhoto.PREFIX))]["behind"] = true
			var k := Depot6Skins.inner(Depot6Skins.as_outer(s), segs.map(func(q): return q["r"]), cfg)
			zone.wall(s["axis"], k["a0"], k["a1"], k["c0"], k["c1"], s["h"] - s["base"], wcol, ops, false, s["base"], wins.filter(func(w: Dictionary) -> bool: return w.has("foundry")))  # of the shapes only the foundry's have real glass
			for q: Array in Depot6Skins.laps(s, k, segs, cfg):
				zone.wall(s["axis"], q[0], q[1], q[2], q[3], s["h"] - s["base"], WallPhoto.walls[int(wall_key.trim_prefix(WallPhoto.PREFIX))]["inside"] if wall_key != "" else wcol, [], false, s["base"])
			zone.wall_collider(s["axis"], s["a0"], s["a1"], c0, c1, s["h"] - s["base"], ops, s["base"])
		elif s["color"] == "rust" and s["axis"] == "z":
			# Side wall of a sheet garage: drawn only between the front and back walls, which run the full width. Its ends used to lie in the
			# plane of the facade, painted for another garage, and flickered through it at every joint. The collider stays whole.
			zone.wall(s["axis"], s["a0"] + s["T"], s["a1"] - s["T"], c0, c1, s["h"] - s["base"], wcol, ops, false, s["base"])
			zone.wall_collider(s["axis"], s["a0"], s["a1"], c0, c1, s["h"] - s["base"], ops, s["base"])
		else:
			var step: bool = s["kind"] == "step"
			var foot := float(s["base"]) + (0.02 if step else 0.0)  # its underside level with the lower roof's would flicker in the ceiling
			zone.wall(s["axis"], s["a0"], s["a1"], c0, c1, s["h"] - foot, wcol, ops, not step, foot, Depot6Facade.holes_of(wins))
			if step:
				zone.wall_collider(s["axis"], s["a0"], s["a1"], c0, c1, s["h"] - s["base"], ops, s["base"])
		if s["kind"] == "outer":
			var post: String = WallPhoto.walls[int(wall_key.trim_prefix(WallPhoto.PREFIX))]["inside"] if wall_key != "" else wcol  # it is only seen from the room
			for q: Array in Depot6Skins.plugs(s, segs.map(func(g): return g["r"])):
				zone.wall(s["axis"], q[0], q[1], q[2], q[3], s["h"] - s["base"], post, [], true, s["base"])
		zone.wall_seed = 0.5
		zone.merge.wall_data = WallPhoto.corner_data(wall_key, Vector2(s["h"], wseed))  # facade and pilaster pieces share the wall's top and building seed (#501)
		if s["kind"] == "outer" and s["color"] == "brick" and photo == "" and cfg["wear"].get("strips", true):  # off: the wear-layer shader draws grime and streaks (#481)
			_wear_strips(zone, s, ops, cfg["wear"])
		if s["kind"] == "outer":
			Depot6Facade.emit(zone, s, ops, cfg)  # plinth, cornice, windows, lintels, panels (#477)
		# darker pilasters on the long outer faces of tall brick buildings
		if s["kind"] != "outer" or s["color"] != "brick" or s["h"] < float(P["minH"]) or s["a1"] - s["a0"] < 2.0 * float(P["every"]):
			continue
		var own := Depot6Skins.drawn(String(s["r"]["id"]), cfg, s["side"], s["c"])  # a building can draw its own pilasters on a side (foundry gables), a baked shape has them
		for np in cfg.get("noPilasters", []):
			if np[0] == s["r"]["id"] and np[1] == s["side"]:
				own = true
		if own:
			continue
		var out_dir := -1.0 if (s["side"] == "W" or s["side"] == "S") else 1.0
		var along := float(P["along"])
		var pil_col: String = Depot6Facade.wall_or(String(P.get("color", "wall")), "brick" if photo == "" else photo)
		var a: float = s["a0"] + float(P["every"]) / 2.0
		while a < s["a1"] - along:
			var blocked := false
			for o in ops:
				if a > o["a"] - along - 0.3 and a < o["b"] + along + 0.3:
					blocked = true
			if not blocked:
				var f: float = s["c"] + (0.0 if out_dir > 0.0 else -float(P["out"]))
				var g: float = s["c"] + (float(P["out"]) if out_dir > 0.0 else 0.0)
				if s["axis"] == "z":
					zone.box(f, g, 0.0, s["h"], a - along / 2.0, a + along / 2.0, pil_col, false)
				else:
					zone.box(a - along / 2.0, a + along / 2.0, 0.0, s["h"], f, g, pil_col, false)
			a += float(P["every"])
	for z in touched:
		(z as Depot6Zone).merge.wall_data = Vector2(INF, 0.5)
		Depot6SteelWindows.flush(z)  # one glass mesh per zone (#579)
	_columns(col_lines.values(), cfg)

# Soot and damp anchored to the wall (not stamped in the tile): a damp band at the foot with a ragged top, soot streaks
# running down from the eaves and from above each gate/door. Thin flat boxes just in front of the outer face.
static func _wear_strips(zone: Depot6Zone, s: Dictionary, ops: Array, W: Dictionary) -> void:
	var out_dir := -1.0 if (s["side"] == "W" or s["side"] == "S") else 1.0
	var f0: float = s["c"] if out_dir > 0.0 else s["c"] - float(W["lift"])
	var f1: float = s["c"] + float(W["lift"]) if out_dir > 0.0 else s["c"]
	var h: float = s["h"]
	var base: float = s["base"]
	var seed_v := int(absf(s["c"]) * 7.0 + s["a0"] * 3.0 + h * 11.0)
	var step := float(W["dampStep"])
	var a: float = s["a0"]
	while a < s["a1"] - 0.01:
		var b := minf(a + step, s["a1"])
		var r := _hash01(seed_v + int(a / step))
		var dh := lerpf(float(W["dampMin"]), float(W["dampMax"]), r)
		_strip(zone, s["axis"], a, b, base, base + dh, f0, f1, "damp")
		a = b
	# streaks from the roof edge, thinner and sparser with distance from the corners, plus above openings
	var tops: Array = []
	var x: float = s["a0"] + float(W["streakEvery"]) * 0.5
	var i := 0
	while x < s["a1"] - 0.3:
		if _hash01(seed_v * 3 + i) < float(W["streakShare"]):
			tops.append([x, h, 0.0])
		x += float(W["streakEvery"])
		i += 1
	for o in ops:
		tops.append([(o["a"] + o["b"]) * 0.5, base + float(o["top"]), (o["b"] - o["a"]) * 0.5])
	for t in tops:
		var r2 := _hash01(seed_v + int(t[0] * 13.0))
		var w: float = lerpf(float(W["streakWMin"]), float(W["streakWMax"]), r2) + t[2] * 0.5
		var ln: float = lerpf(float(W["streakLenMin"]), float(W["streakLenMax"]), _hash01(seed_v + int(t[0] * 29.0)))
		# tapering: three stacked pieces, each narrower and shorter-lived than the last
		for k in 3:
			var wk: float = w * (1.0 - 0.3 * k)
			var yk1: float = t[1] - ln * k / 3.0
			var yk0: float = t[1] - ln * (k + 1) / 3.0
			var cut := ops.any(func(o): return t[0] > o["a"] and t[0] < o["b"] and yk0 < base + float(o["top"]))
			if yk0 > base and not cut:
				_strip(zone, s["axis"], t[0] - wk / 2.0, t[0] + wk / 2.0, yk0, yk1, 0.0, 0.0, "soot", f0, f1)

static func _strip(zone: Depot6Zone, axis: String, a0: float, a1: float, y0: float, y1: float, g0: float, g1: float, col: String, f0 := 0.0, f1 := 0.0) -> void:
	var u0 := f0 if col == "soot" else g0
	var u1 := f1 if col == "soot" else g1
	if col == "damp":
		u0 = g0
		u1 = g1
	if axis == "z":
		zone.box(u0, u1, y0, y1, a0, a1, col, false)
	else:
		zone.box(a0, a1, y0, y1, u0, u1, col, false)

static func _hash01(n: int) -> float:
	return float(posmod(n * 1103515245 + 12345, 65536)) / 65536.0

# A row of columns (solid) under a steel beam along each opened wall line; no column at the two ends (outer walls).
static func _columns(lines: Array, cfg: Dictionary) -> void:
	var cc: Dictionary = cfg["columns"]
	var hs := float(cc["size"]) / 2.0
	var bw := float(cc["beamW"]) / 2.0
	for ln in lines:
		var zone: Depot6Zone = ln["zone"]
		var len: float = ln["a1"] - ln["a0"]
		var n := maxi(1, roundi(len / float(cc["every"])))
		var c: float = ln["c"]
		var h: float = ln["h"]
		for i in range(1, n):
			var a: float = ln["a0"] + len * i / n
			if ln["axis"] == "z":
				zone.box(c - hs, c + hs, 0.0, h, a - hs, a + hs, cc["color"])
			else:
				zone.box(a - hs, a + hs, 0.0, h, c - hs, c + hs, cc["color"])
		var y0 := h - float(cc["beamH"])
		if ln["axis"] == "z":
			zone.box(c - bw, c + bw, y0, h, ln["a0"], ln["a1"], cc["beamColor"], false)
		else:
			zone.box(ln["a0"], ln["a1"], y0, h, c - bw, c + bw, cc["beamColor"], false)
