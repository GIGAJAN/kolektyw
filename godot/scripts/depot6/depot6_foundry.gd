# Depot 6 foundry (odlewnia) exterior in the style of the ZNTK Poznan brick halls: three roofs, brick gable ends with
# round windows, steel-framed windows with segmental tops, a cornice, a gate lintel and the cupola furnace shaft.
# All visual (no colliders); numbers are in shells.json "foundry". A wall drawn by a baked shape (shells.json "skins", #1018) gets
# none of these pieces: the shape has its own windows, trim and gable.
class_name Depot6Foundry
extends RefCounted

static func build(zone: Depot6Zone, cfg: Dictionary) -> void:
	var f: Dictionary = cfg["foundry"]
	var north := Depot6Skins.drawn("odlewnia", cfg, "N", float(f["hall"]["z1"]))
	_roofs(zone, f, north)
	_cornice(zone, f, north)
	if not north:
		_gate_lintel(zone, f)
		_belt(zone, f)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(f["brokenSeed"])
	for w in f["windows"]:
		_window(zone, f, w, rng, Depot6Skins.drawn("odlewnia", cfg, w[0], float(w[1])))
	for z in f["gables"]:
		if north and float(z[1]) > 0.0:
			continue
		_oculus(zone, f, float(z[0]), float(z[1]))
		_gable_trim(zone, f, float(z[0]), float(z[1]))
	var c: Array = f["cupola"]
	_prism(zone, float(c[0]), float(c[1]), float(c[2]), float(c[3]), float(c[4]), "steel")
	_prism(zone, float(c[0]), float(c[1]), float(c[5]), float(c[4]), float(c[4]) + float(c[6]), "steel")

static func _prism(zone: Depot6Zone, cx: float, cz: float, r: float, y0: float, y1: float, col: String) -> void:
	var pts := PackedVector2Array()
	for i in 12:
		pts.append(Vector2(cx + cos(TAU * i / 12.0) * r, cz + sin(TAU * i / 12.0) * r))
	zone.merge.prism(pts, y0, y1, zone.palette_name(col))

static func _roofs(zone: Depot6Zone, f: Dictionary, north: bool) -> void:
	var h: Dictionary = f["hall"]
	var ey := float(h["eave"])
	var cx := float(h["ridgeX"])
	var ov := float(h["overhang"])
	var x0 := float(h["x0"])
	var x1 := float(h["x1"])
	Depot6Roofs.aim(zone, x0 - ov, float(h["z0"]), x1 + ov, float(h["z1"]), ey, ey + float(h["rise"]))
	var tar := Depot6Roofs.key(zone, "tar")
	# Tar roof between the brick gable ends (the brick triangles stand at its two ends, see below).
	zone.merge.extrude(PackedVector2Array([Vector2(x0 - ov, ey), Vector2(x1 + ov, ey), Vector2(cx, ey + float(h["rise"]))]), "z",
		float(h["z0"]) + float(h["gableT"]), float(h["z1"]) - float(h["gableT"]), tar)
	var tri_pts := PackedVector2Array([Vector2(x0, ey), Vector2(x1, ey), Vector2(cx, ey + float(h["rise"]))])
	zone.merge.extrude(tri_pts, "z", float(h["z0"]) - 0.03, float(h["z0"]) + float(h["gableT"]), zone.palette_name(_brick("S", float(h["z0"]), cx, "brick")))
	if not north:
		zone.merge.extrude(tri_pts, "z", float(h["z1"]) - float(h["gableT"]), float(h["z1"]) + 0.03, zone.palette_name(_brick("N", float(h["z1"]), cx, "brick")))
	var l: Array = f["lantern"]  # x0, x1, y0, y1, z0, z1, capOut, capT
	zone.box(l[0], l[1], l[2], l[3], l[4], l[5], "glass", false)
	Depot6Roofs.aim(zone, l[0] - l[6], l[4] - l[6], l[1] + l[6], l[5] + l[6], l[3], l[3] + l[7])
	zone.box(l[0] - l[6], l[1] + l[6], l[3], l[3] + l[7], l[4] - l[6], l[5] + l[6], tar, false)
	var a: Dictionary = f["annex"]  # mono-pitch slab: high side to the hall, falls to the outer wall
	var t := float(cfg_t(f))
	var xo := float(a["x1"]) + ov
	Depot6Roofs.aim(zone, float(a["x0"]), float(a["z0"]), xo, float(a["z1"]), float(a["yLow"]), float(a["yHigh"]))
	zone.merge.extrude(PackedVector2Array([Vector2(xo, float(a["yLow"]) - 0.0), Vector2(float(a["x0"]), float(a["yHigh"])),
		Vector2(float(a["x0"]), float(a["yHigh"]) - t), Vector2(xo, float(a["yLow"]) - t)]), "z", float(a["z0"]), float(a["z1"]), tar)
	var tp: Array = f["topialnia"]  # x0, x1, z0, z1, y
	Depot6Roofs.aim(zone, tp[0], tp[2], tp[1], tp[3], tp[4], tp[4] + t)
	zone.box(tp[0], tp[1], tp[4], tp[4] + t, tp[2], tp[3], tar, false)

# The photo bricks of the wall behind a piece of trim (#691): cornice, sills, arches and gable trim are the wall's own brick.
static func _brick(side: String, face: float, along: float, other := "brickDark") -> String:
	return WallPhoto.skin_at("odlewnia", side, face, along, other)

static func cfg_t(f: Dictionary) -> float:
	return float(f["slabT"])

# A box placed relative to a wall face: u along the wall, d outward from the face (d0..d1).
static func _b(zone: Depot6Zone, w: Dictionary, u0: float, u1: float, y0: float, y1: float, d0: float, d1: float, col: String) -> void:
	var n := float(w["n"])
	var a := float(w["face"]) + n * d0
	var b := float(w["face"]) + n * d1
	if w["normal"] == "x":
		zone.box(minf(a, b), maxf(a, b), y0, y1, u0, u1, col, false)
	else:
		zone.box(u0, u1, y0, y1, minf(a, b), maxf(a, b), col, false)

static func _ext(zone: Depot6Zone, w: Dictionary, pts: PackedVector2Array, d0: float, d1: float, col: String) -> void:
	var n := float(w["n"])
	var a := float(w["face"]) + n * d0
	var b := float(w["face"]) + n * d1
	zone.merge.extrude(pts, String(w["normal"]), minf(a, b), maxf(a, b), zone.palette_name(col))

static func _frame(side: String, face: float) -> Dictionary:
	match side:
		"W": return {"normal": "x", "n": -1.0, "face": face}
		"E": return {"normal": "x", "n": 1.0, "face": face}
		"S": return {"normal": "z", "n": -1.0, "face": face}
		_: return {"normal": "z", "n": 1.0, "face": face}

static func _cornice(zone: Depot6Zone, f: Dictionary, north: bool) -> void:
	var h: Dictionary = f["hall"]
	var c: Dictionary = f["cornice"]
	var y0 := float(h["eave"]) - float(c["h"])
	var y1 := float(h["eave"])
	var out := float(c["out"])
	_b(zone, _frame("W", float(h["x0"])), float(h["z0"]), float(h["z1"]), y0, y1, 0.0, out, _brick("W", float(h["x0"]), float(h["z0"]) + 1.0))
	for side in ["S"] if north else ["S", "N"]:
		var w := _frame(side, float(h["z0"]) if side == "S" else float(h["z1"]))
		var gate: Array = f["gate"]
		if side == "N":
			_b(zone, w, float(h["x0"]), float(gate[0]), y0, y1, 0.0, out, _brick(side, float(w["face"]), float(h["x0"]) + 1.0))
			_b(zone, w, float(gate[1]), float(h["x1"]), y0, y1, 0.0, out, _brick(side, float(w["face"]), float(h["x0"]) + 1.0))
		else:
			_b(zone, w, float(h["x0"]), float(h["x1"]), y0, y1, 0.0, out, _brick(side, float(w["face"]), float(h["x0"]) + 1.0))

static func _gate_lintel(zone: Depot6Zone, f: Dictionary) -> void:
	var g: Array = f["gate"]  # x0, x1, top, beamH, proud
	_b(zone, _frame("N", float(f["hall"]["z1"])), g[0], g[1], g[2], g[2] + g[3], 0.0, g[4], "steel")

# w: [side, face, centre, halfWidth*2, y0, yTop, arch(0/1)]; u runs along the wall.
static func _window(zone: Depot6Zone, f: Dictionary, wd: Array, rng: RandomNumberGenerator, skinned: bool) -> void:
	var s: Dictionary = f["window"]
	var rows := maxi(1, roundi((float(wd[5]) - float(wd[4])) / float(s["barEvery"])))
	if skinned:  # the baked shape has its own window; its share of the dice is still thrown, so the holes in the other walls' windows stay put
		for i in rows * 3:
			rng.randf()
		return
	var fr := _frame(String(wd[0]), float(wd[1]))
	var u0: float = float(wd[2]) - float(wd[3]) * 0.5
	var u1: float = float(wd[2]) + float(wd[3]) * 0.5
	var um: float = float(wd[2])
	var y0: float = float(wd[4])
	var yt: float = float(wd[5])
	var arch: bool = int(wd[6]) == 1
	var rise := (float(wd[7]) if wd.size() > 7 else float(s["archRise"])) if arch else 0.0
	var brick := _brick(String(wd[0]), float(wd[1]), um)
	var gt := float(s["glassT"])
	var gs := float(s["glassOut"])
	var mw := float(s["mullion"])
	var sill := float(s["sillH"])
	_b(zone, fr, u0 - 0.1, u1 + 0.1, y0 - sill, y0, 0.0, float(s["sillOut"]), brick)
	var poly := PackedVector2Array([Vector2(u0, y0), Vector2(u1, y0), Vector2(u1, yt)])
	if arch:
		poly.append(Vector2(um, yt + rise))
	poly.append(Vector2(u0, yt))
	_ext(zone, fr, poly, gs, gs + gt, "glass")
	if arch:  # brick arch band over the segmental top, behind the glass
		var up := float(s["archBand"])
		_ext(zone, fr, PackedVector2Array([Vector2(u0, yt), Vector2(um, yt + rise), Vector2(u1, yt),
			Vector2(u1, yt + up), Vector2(um, yt + rise + up), Vector2(u0, yt + up)]), 0.0, gs, brick)
	var m0 := gs + gt
	var m1 := m0 + float(s["mullionOut"])
	for k in [1.0 / 3.0, 2.0 / 3.0]:
		var um2: float = u0 + (u1 - u0) * k
		_b(zone, fr, um2 - mw / 2.0, um2 + mw / 2.0, y0, yt + rise * (1.0 - absf(k - 0.5) * 2.0), m0, m1, "steel")
	for r in range(1, rows):
		var y: float = y0 + (yt - y0) * r / rows
		_b(zone, fr, u0, u1, y - mw / 2.0, y + mw / 2.0, m0, m1, "steel")
	# Broken panes: some of the 3 x rows cells are dark holes (stable: seeded).
	for r in rows:
		for c in 3:
			if rng.randf() < float(s["brokenShare"]):
				var cu0: float = u0 + (u1 - u0) * c / 3.0 + 0.04
				var cu1: float = u0 + (u1 - u0) * (c + 1) / 3.0 - 0.04
				var cy0: float = y0 + (yt - y0) * r / rows + 0.04
				var cy1: float = y0 + (yt - y0) * (r + 1) / rows - 0.04
				_b(zone, fr, cu0, cu1, cy0, cy1, gs + gt, gs + gt + 0.02, "coal")

static func _oculus(zone: Depot6Zone, f: Dictionary, z: float, n: float) -> void:
	var o: Dictionary = f["oculus"]
	var fr := _frame("N" if n > 0.0 else "S", z)
	var cx := float(o["x"])
	var cy := float(o["y"])
	var ring := PackedVector2Array()
	var glass := PackedVector2Array()
	for i in 8:
		var a := TAU * (i + 0.5) / 8.0
		ring.append(Vector2(cx + cos(a) * float(o["ringR"]), cy + sin(a) * float(o["ringR"])))
		glass.append(Vector2(cx + cos(a) * float(o["glassR"]), cy + sin(a) * float(o["glassR"])))
	# The gable face stands 0.03 proud of the wall line (see hall.z0 / z1 in the data).
	_ext(zone, fr, ring, 0.03, 0.06, _brick("N" if n > 0.0 else "S", z, cx))
	_ext(zone, fr, glass, 0.06, 0.1, "glass")

# Gable pilasters with pinnacle caps and the rake band along both slopes (both gables, so they match).
static func _gable_trim(zone: Depot6Zone, f: Dictionary, z: float, n: float) -> void:
	var h: Dictionary = f["hall"]
	var p: Dictionary = f["gablePilasters"]
	var fr := _frame("N" if n > 0.0 else "S", z)
	var brick := _brick("N" if n > 0.0 else "S", z, float(h["ridgeX"]))
	var ey := float(h["eave"])
	var half := (float(h["x1"]) - float(h["x0"])) * 0.5
	var hw := float(p["w"]) * 0.5
	var out := float(p["out"])
	var cap: Array = p["cap"]
	for i in (p["x"] as Array).size():
		var x := float(p["x"][i])
		var top := float(p["cornerTop"])
		if not bool(p["corner"][i]):  # stop at the slope's low edge so the box stays inside the gable
			top = ey + float(h["rise"]) * (1.0 - (absf(x - float(h["ridgeX"])) + hw) / half)
		_b(zone, fr, x - hw, x + hw, 0.0, top, 0.0, out, brick)
		var ch := float(cap[0]) * 0.5
		var c0 := top if bool(p["corner"][i]) else top - 0.1
		_b(zone, fr, x - ch, x + ch, c0, c0 + float(cap[1]), -0.15, 0.65, brick)
	var rk: Array = f["rake"]  # [width, proud]
	var s := float(h["rise"]) / half
	var drop := float(rk[0]) / cos(atan(s))
	var xr := float(h["ridgeX"])
	for sd in [-1.0, 1.0]:
		var xe: float = float(h["x0"]) if sd < 0.0 else float(h["x1"])
		var xb: float = xe - sd * drop / s
		_ext(zone, fr, PackedVector2Array([Vector2(xe, ey), Vector2(xr, ey + float(h["rise"])), Vector2(xr, ey + float(h["rise"]) - drop), Vector2(xb, ey)]),
			0.03, 0.03 + float(rk[1]), brick)

# Belt course across the front, broken where a window crosses it.
static func _belt(zone: Depot6Zone, f: Dictionary) -> void:
	var b: Array = f["belt"]
	var h: Dictionary = f["hall"]
	var gaps := []
	for w in f["windows"]:
		if w[0] == "N" and float(w[4]) <= float(b[1]) and float(w[5]) >= float(b[0]):
			gaps.append([float(w[2]) - float(w[3]) * 0.5, float(w[2]) + float(w[3]) * 0.5])
	gaps.sort_custom(func(a, c): return a[0] < c[0])
	var fr := _frame("N", float(h["z1"]))
	var from := float(h["x0"])
	var brick := _brick("N", float(h["z1"]), from + 1.0)
	for g in gaps:
		_b(zone, fr, from, g[0], b[0], b[1], 0.0, b[2], brick)
		from = g[1]
	_b(zone, fr, from, float(h["x1"]), b[0], b[1], 0.0, b[2], brick)
