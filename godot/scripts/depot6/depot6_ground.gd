# Depot 6 ground: the grass plane, ground areas, roads, paths, fences with gates and a few simple trees.
# Port of the JS ground6.js (PR #377). Heights: patches sit at 0.05, roads 0.07, paths 0.09 so they never z-fight.
# Everything is visual only (the floor collider is one box under the whole map, see the builder), except fences and tree trunks.
class_name Depot6Ground
extends RefCounted

const GROUND := "ground:map"  # one material for every flat ground piece: its look comes from the ground map (#559)

# The big grass plane under everything, a little wider than the map so the track ends do not hang over nothing.
# `holes` (Array of Rect2: pits, tunnels) are cut out of every ground box here and out of the floor collider (builder).
static func base(zone: Depot6Zone, map: Dictionary, cfg: Dictionary, holes: Array = []) -> void:
	var m := float(cfg["ground"]["margin"])
	zone.merge.begin_object(Vector3(map["minX"] - m, -1.0, map["minZ"] - m), Vector3(map["maxX"] + m, 0.0, map["maxZ"] + m), 0.5)  # whole-object frame (#616)
	zone.box_cut(map["minX"] - m, map["maxX"] + m, -1.0, 0.0, map["minZ"] - m, map["maxZ"] + m, GROUND, holes, false)
	zone.merge.end_object()

# A polyline of axis-aligned runs as flat boxes (corners overlap by half a width).
static func _strip(zone: Depot6Zone, pts: Array, w: float, top: float, colour: String, holes: Array) -> void:
	var h := w / 2.0
	var lo := Vector2(INF, INF)  # one object per road / path: the whole polyline (#616)
	var hi := Vector2(-INF, -INF)
	for q in pts:
		lo = Vector2(minf(lo.x, q[0]), minf(lo.y, q[1]))
		hi = Vector2(maxf(hi.x, q[0]), maxf(hi.y, q[1]))
	zone.merge.begin_object(Vector3(lo.x - h, 0.0, lo.y - h), Vector3(hi.x + h, top, hi.y + h))
	for i in range(1, pts.size()):
		var a: Array = pts[i - 1]
		var b: Array = pts[i]
		zone.box_cut(minf(a[0], b[0]) - h, maxf(a[0], b[0]) + h, 0.0, top, minf(a[1], b[1]) - h, maxf(a[1], b[1]) + h, colour, holes, false)
	zone.merge.end_object()

# Returns the bushes as [Rect2] (x, z, w, d) for the tests. A bush is never put on a track: it keeps bushes.trackClear
# metres plus half its size from every track point (the siding and the warehouse siding run through thicket patches).
static func areas_and_roads(zone: Depot6Zone, areas: Dictionary, cfg: Dictionary, holes: Array = [], tracks: Array = []) -> Array:
	var g: Dictionary = cfg["ground"]
	var top: Dictionary = g["top"]
	var rng := RandomNumberGenerator.new()
	rng.seed = int(g["bushes"]["seed"])
	var bushes := []
	for a in areas["AREAS"]:
		var colour: Variant = (g["areaColor"] as Dictionary).get(a["kind"])
		if colour == null:
			continue
		if a["kind"] != "yardGround" and a["kind"] != "cemetery":  # concrete and gravel patches keep their own tile
			colour = GROUND
		var r: Dictionary = a["rect"]
		zone.merge.begin_object(Vector3(r["x0"], 0.0, r["z0"]), Vector3(r["x1"], top["area"], r["z1"]))  # one object per paved / ground area (#616)
		zone.box_cut(r["x0"], r["x1"], 0.0, top["area"], r["z0"], r["z1"], colour, holes, false)
		zone.merge.end_object()
		if a["kind"] == "thicket":  # a few low bushes so the patch is not a plain rectangle
			for i in int(g["bushes"]["count"]):
				var w := 1.2 + rng.randf() * 1.6
				var d := 1.2 + rng.randf() * 1.6
				var x := 0.0
				var z := 0.0
				var ok := false
				for attempt in int(g["bushes"]["tries"]):  # draw again while the spot is on a track
					x = r["x0"] + 2.0 + rng.randf() * (r["x1"] - r["x0"] - 4.0)
					z = r["z0"] + 1.5 + rng.randf() * (r["z1"] - r["z0"] - 3.0)
					ok = _clear_of_tracks(x, z, float(g["bushes"]["trackClear"]) + maxf(w, d) / 2.0, tracks)
					if ok:
						break
				if not ok:
					continue
				bushes.append(Rect2(x - w / 2.0, z - d / 2.0, w, d))
				zone.box(x - w / 2.0, x + w / 2.0, top["area"], top["area"] + 0.5 + rng.randf() * 0.4, z - d / 2.0, z + d / 2.0, "thicket", false)
	for rd in areas["ROADS"]:
		if rd.has("rect"):
			var q: Dictionary = rd["rect"]
			zone.merge.begin_object(Vector3(q["x0"], 0.0, q["z0"]), Vector3(q["x1"], top["road"], q["z1"]))
			zone.box_cut(q["x0"], q["x1"], 0.0, top["road"], q["z0"], q["z1"], GROUND, holes, false)
			zone.merge.end_object()
		else:
			_strip(zone, rd["pts"], rd["w"], top["road"], GROUND, holes)
	for p in areas["PATHS"]:
		_strip(zone, p["pts"], p["w"], top["path"], GROUND, holes)
	return bushes

static func _clear_of_tracks(x: float, z: float, clear: float, tracks: Array) -> bool:
	for t in tracks:
		for p in t["pts"]:
			if Vector2(x - float(p["x"]), z - float(p["z"])).length() < clear:
				return false
	return true

# Where the gates sit along one fence segment a -> b: [{g, from, to}] in metres from a.
static func _gaps_for(fence: Dictionary, a: Array, b: Array) -> Array:
	var len := Vector2(b[0] - a[0], b[1] - a[1]).length()
	var ux: float = (b[0] - a[0]) / len
	var uz: float = (b[1] - a[1]) / len
	var out := []
	for g in fence["gates"]:
		var f := 0.0
		var t := 0.0
		if g.has("span"):
			var s0: Array = g["span"][0]
			var s1: Array = g["span"][1]
			if _across(s0, a, ux, uz) < 0.05 and _across(s1, a, ux, uz) < 0.05:
				f = _along(s0, a, ux, uz)
				t = _along(s1, a, ux, uz)
			else:
				continue
		else:
			var at: Array = g["at"]
			var al := _along(at, a, ux, uz)
			if _across(at, a, ux, uz) < 0.05 and al > 0.0 and al < len:
				f = al - float(g["w"]) / 2.0
				t = al + float(g["w"]) / 2.0
			else:
				continue
		out.append({"g": g, "from": maxf(0.0, minf(f, t)), "to": minf(len, maxf(f, t))})
	return out

static func _along(p: Array, a: Array, ux: float, uz: float) -> float:
	return (p[0] - a[0]) * ux + (p[1] - a[1]) * uz

static func _across(p: Array, a: Array, ux: float, uz: float) -> float:
	return absf(-(p[0] - a[0]) * uz + (p[1] - a[1]) * ux)

# Fence panels and posts with gaps for the gates; a solid collider per piece, none in the gaps.
static func fence(zone: Depot6Zone, f: Dictionary, cfg: Dictionary) -> void:
	var fc: Dictionary = cfg["fence"]
	var rng := RandomNumberGenerator.new()
	rng.seed = String(f["id"]).length() * 7 + 5
	var pts: Array = f["pts"]
	for i in range(1, pts.size()):
		var a: Array = pts[i - 1]
		var b: Array = pts[i]
		var len := Vector2(b[0] - a[0], b[1] - a[1]).length()
		var ux: float = (b[0] - a[0]) / len
		var uz: float = (b[1] - a[1]) / len
		var gaps := _gaps_for(f, a, b)
		var fpad := float(fc["panelT"]) + 0.3  # one object per straight fence run: every panel, post and gate post of it (#616)
		zone.merge.begin_object(Vector3(minf(a[0], b[0]) - fpad, 0.0, minf(a[1], b[1]) - fpad), Vector3(maxf(a[0], b[0]) + fpad, float(fc["gatePostH"]), maxf(a[1], b[1]) + fpad), float(hash("%s|%d" % [f["id"], i]) % 1000) / 1000.0)
		gaps.sort_custom(func(p, q): return p["from"] < q["from"])
		var pieces := []
		var from := 0.0
		for gp in gaps:
			if gp["from"] > from:
				pieces.append([from, gp["from"]])
			from = gp["to"]
		if len > from:
			pieces.append([from, len])
		for pc in pieces:
			_fence_piece(zone, a, ux, uz, pc[0], pc[1], fc)
		for gp in gaps:
			if gp["g"].get("kind", "") == "hole":  # a back way in: no posts, broken panel bits on the ground
				for k in 4:
					var t: float = gp["from"] + (gp["to"] - gp["from"]) * rng.randf()
					var off := (rng.randf() - 0.5) * 1.6
					var w := 0.5 + rng.randf() * 0.6
					var cx: float = a[0] + ux * t - uz * off
					var cz: float = a[1] + uz * t + ux * off
					var y := 0.07 + rng.randf() * 0.05
					_aim(zone, cx - w / 2.0, cz - 0.3, cx + w / 2.0, cz + 0.3, 0.0, y + 0.12)
					zone.box(cx - w / 2.0, cx + w / 2.0, y, y + 0.12, cz - 0.3, cz + 0.3, Depot6Sheds.key("fence"), false)
			else:  # two gate posts just beside the opening, taller than the fence
				var gp_w := float(fc["gatePost"]) / 2.0
				for t in [gp["from"] - float(fc["gatePostGap"]), gp["to"] + float(fc["gatePostGap"])]:
					var px: float = a[0] + ux * t
					var pz: float = a[1] + uz * t
					_aim(zone, px - gp_w, pz - gp_w, px + gp_w, pz + gp_w, 0.0, float(fc["gatePostH"]))
					zone.box(px - gp_w, px + gp_w, 0.0, float(fc["gatePostH"]), pz - gp_w, pz + gp_w, Depot6Sheds.key("post"), false)
		zone.merge.end_object()

# Panel/post footprint for the shed shader: the bounding box of the run piece (+ pad), top y.
static func _aim(zone: Depot6Zone, x0: float, z0: float, x1: float, z1: float, pad: float, top: float) -> void:
	Depot6Sheds.aim(zone, minf(x0, x1) - pad * 0.5, minf(z0, z1) - pad * 0.5, maxf(x0, x1) + pad * 0.5, maxf(z0, z1) + pad * 0.5, top)

static func _fence_piece(zone: Depot6Zone, a: Array, ux: float, uz: float, t0: float, t1: float, fc: Dictionary) -> void:
	var n := maxi(1, roundi((t1 - t0) / float(fc["step"])))
	var step := (t1 - t0) / n
	for k in n:  # panels with a small gap between them
		var s0 := t0 + step * k + 0.06
		var s1 := t0 + step * (k + 1) - 0.06
		_aim(zone, a[0] + ux * s0, a[1] + uz * s0, a[0] + ux * s1, a[1] + uz * s1, float(fc["panelT"]) + 0.3, float(fc["panelY"]) + float(fc["panelH"]))
		zone.strip(a[0] + ux * s0, a[1] + uz * s0, a[0] + ux * s1, a[1] + uz * s1, float(fc["panelT"]), float(fc["panelY"]), float(fc["panelY"]) + float(fc["panelH"]), Depot6Sheds.key("fence"))
		_panel_relief(zone, a, ux, uz, s0, s1, fc)
	var ph := float(fc["post"]) / 2.0
	for k in n + 1:
		var px: float = a[0] + ux * (t0 + step * k)
		var pz: float = a[1] + uz * (t0 + step * k)
		_aim(zone, px - ph, pz - ph, px + ph, pz + ph, 0.0, float(fc["postH"]))
		zone.box(px - ph, px + ph, 0.0, float(fc["postH"]), pz - ph, pz + ph, Depot6Sheds.key("post"), false)
	var ax: float = a[0] + ux * t0
	var az: float = a[1] + uz * t0
	var bx: float = a[0] + ux * t1
	var bz: float = a[1] + uz * t1
	var ct := float(fc["colliderT"]) / 2.0
	zone.collider(minf(ax, bx) - ct, maxf(ax, bx) + ct, 0.0, float(fc["colliderH"]), minf(az, bz) - ct, maxf(az, bz) + ct)

# PO-2 relief on both faces of one panel (s0..s1 along the run): frame, plinth, and a field of square pyramids.
static func _panel_relief(zone: Depot6Zone, a: Array, ux: float, uz: float, s0: float, s1: float, fc: Dictionary) -> void:
	var col := Depot6Sheds.key("fence")  # the panel's rect/top were set by _fence_piece (#555)
	var y0 := float(fc["panelY"])
	var y1 := y0 + float(fc["panelH"])
	var t2 := float(fc["panelT"]) / 2.0
	var fo := float(fc["frameOut"])
	var fw := float(fc["frameW"])
	var po := float(fc["plinthOut"])
	var yf0 := y0 + float(fc["plinthH"])
	var yf1 := y1 - float(fc["railH"])
	var fx0 := s0 + fw
	var fx1 := s1 - fw
	var cols := maxi(1, roundi((fx1 - fx0) / float(fc["cellTarget"])))
	var rows := int(fc["cellRows"])
	var cw := (fx1 - fx0) / cols
	var chh := (yf1 - yf0) / rows
	var ha := cw / 2.0 - float(fc["pyrInset"])
	var hb := chh / 2.0 - float(fc["pyrInset"])
	var h := float(fc["pyrH"])
	var u := Vector3(ux, 0, uz)
	for side: float in [1.0, -1.0]:
		var nrm := Vector3(-uz, 0, ux) * side
		var o := t2 + fo / 2.0  # rims: strips centred this far from the axis
		var ox: float = a[0] + nrm.x * o
		var oz: float = a[1] + nrm.z * o
		var po_c := t2 + po / 2.0
		var px: float = a[0] + nrm.x * po_c
		var pz: float = a[1] + nrm.z * po_c
		zone.strip(ox + ux * s0, oz + uz * s0, ox + ux * s1, oz + uz * s1, fo, yf1, y1, col)  # top rail
		zone.strip(ox + ux * s0, oz + uz * s0, ox + ux * fx0, oz + uz * fx0, fo, yf0, yf1, col)  # left stile
		zone.strip(ox + ux * fx1, oz + uz * fx1, ox + ux * s1, oz + uz * s1, fo, yf0, yf1, col)  # right stile
		zone.strip(px + ux * s0, pz + uz * s0, px + ux * s1, pz + uz * s1, po, y0, yf0, col)  # plinth
		for i in cols:
			for j in rows:
				var c := Vector3(a[0] + ux * (fx0 + cw * (i + 0.5)), yf0 + chh * (j + 0.5), a[1] + uz * (fx0 + cw * (i + 0.5))) + nrm * t2
				var au := u * ha
				var by := Vector3.UP * hb
				var p1 := c - au - by
				var p2 := c + au - by
				var p3 := c + au + by
				var p4 := c - au + by
				var ap := c + nrm * h
				zone.tri(p1, p2, ap, (-h * Vector3.UP + hb * nrm).normalized(), col)
				zone.tri(p4, p3, ap, (h * Vector3.UP + hb * nrm).normalized(), col)
				zone.tri(p1, p4, ap, (-h * u + ha * nrm).normalized(), col)
				zone.tri(p2, p3, ap, (h * u + ha * nrm).normalized(), col)
