# Depot 6 facade (#477): plinth, cornice, window rows, lintels, wall panels and repair patches on every OUTER wall segment.
# Everything is visual only (no colliders) and sits just proud of the wall face, so the wall collider is untouched.
# Numbers: shells.json "facade". Stage B (signs, gutters, gate leaves, cables, junk) reads `records`: one entry per
# decorated outer segment {id, side, axis, c, out, a0, a1, h, color, openings, windows, pilasters}, see emit().
class_name Depot6Facade
extends RefCounted

static var records: Array = []  # rebuilt on every map build (Depot6Walls.emit_walls calls reset())

static func reset() -> void:
	records = []

# The pilaster centres Depot6Walls draws on this segment (same rule), or [] when it has none.
static func pilaster_grid(s: Dictionary, cfg: Dictionary) -> Array:
	var P: Dictionary = cfg["pilaster"]
	var out: Array = []
	if s["color"] != "brick" or s["h"] < float(P["minH"]) or s["a1"] - s["a0"] < 2.0 * float(P["every"]):
		return out
	for np in cfg.get("noPilasters", []):
		if np[0] == s["r"]["id"] and np[1] == s["side"]:
			return out
	var a: float = s["a0"] + float(P["every"]) / 2.0
	while a < s["a1"] - float(P["along"]):
		out.append(a)
		a += float(P["every"])
	return out

# A box standing on the wall face: o0..o1 is the distance out from the face (negative = into the wall).
static func _b(zone: Depot6Zone, s: Dictionary, a0: float, a1: float, y0: float, y1: float, o0: float, o1: float, col: String) -> void:
	var od := -1.0 if (s["side"] == "W" or s["side"] == "S") else 1.0
	var u0: float = s["c"] + od * o0
	var u1: float = s["c"] + od * o1
	if s["axis"] == "z":
		zone.box(minf(u0, u1), maxf(u0, u1), y0, y1, a0, a1, col, false)
	else:
		zone.box(a0, a1, y0, y1, minf(u0, u1), maxf(u0, u1), col, false)

# [a, b] minus the openings (grown by `m`): the pieces that fit between the doors.
static func _free(a: float, b: float, ops: Array, m: float) -> Array:
	var res: Array = []
	var from := a
	for o in ops:
		if o["b"] + m <= from or o["a"] - m >= b:
			continue
		if o["a"] - m > from:
			res.append([from, o["a"] - m])
		from = maxf(from, o["b"] + m)
	if from < b:
		res.append([from, b])
	return res

static func emit(zone: Depot6Zone, s: Dictionary, ops: Array, cfg: Dictionary) -> void:
	var F: Dictionary = cfg["facade"]
	var id := String(s["r"]["id"])
	if (F["skipIds"] as Array).has(id):
		return
	var col: String = s["color"]
	var h: float = s["h"]
	var a0: float = s["a0"]
	var a1: float = s["a1"]
	var masonry := col == "brick" or col == "silicate"
	var seed_v := int(absf(s["c"]) * 5.0 + a0 * 7.0 + h * 13.0)
	var rec := {"id": id, "side": s["side"], "axis": s["axis"], "c": s["c"], "out": (-1.0 if (s["side"] == "W" or s["side"] == "S") else 1.0),
		"a0": a0, "a1": a1, "h": h, "color": col, "base": float(s.get("base", 0.0)), "openings": ops.filter(func(o): return not o.has("bottom")), "windows": [], "pilasters": []}  # real windows (#507) get no signs or gate leaves
	if Depot6Skins.drawn(id, cfg, s["side"], s["c"]):  # the baked shape has all of this (#804); the record still places junk and tells the tests where the windows are
		rec["windows"] = s["wins"] if s.has("wins") else _windows(s, ops, F, cfg, rec)
		rec["skin"] = true
		records.append(rec)
		return
	var dark: String = wall_or(String(F.get("lintelColor", "wall")), s.get("photo", col)) if masonry else "concrete"
	var light: String = "brickLight" if col == "brick" else "silicateLight"
	# plinth: concrete foot, two shades by piece, broken at doors
	if masonry and rec["base"] <= 0.0:  # a wall above an annex has no foot
		var ph := float(F["plinthH"])
		var k := 0
		# one plinth colour per building: data map by id, else a hash of the id against plinthDarkShare
		var pcol: String = String((F.get("plinthColor", {}) as Dictionary).get(id, ""))
		if pcol == "":
			pcol = "darkConcrete" if building_roll(id, "plinth") < float(F["plinthDarkShare"]) else "concrete"
		if s.get("photo", "") == WallPhoto.SHARED:
			pcol = WallPhoto.SHARED  # cast concrete from photos (#714)
		for sp in _free(a0, a1, ops, 0.0):
			var n := maxi(1, ceili((sp[1] - sp[0]) / float(F["plinthPiece"])))
			for i in n:
				_b(zone, s, lerpf(sp[0], sp[1], float(i) / n), lerpf(sp[0], sp[1], float(i + 1) / n), 0.0, ph, 0.0, float(F["plinthOut"]), pcol)
			k += 1
		rec["plinthH"] = ph
	# cornice under the roof edge
	if masonry and h >= float(F["corniceMinH"]):
		_b(zone, s, a0, a1, h - float(F["corniceH"]), h, 0.0, float(F["corniceOut"]), dark)
	# lintels over every door / gate
	for o in ops:
		if o.get("broken", false):  # a hole knocked through (#1103): nobody laid a lintel over it
			continue
		var ext := float(F["lintelExtra"])
		_b(zone, s, maxf(a0, o["a"] - ext), minf(a1, o["b"] + ext), o["top"], o["top"] + float(F["lintelH"]), 0.0, float(F["lintelOut"]), dark)
		if col == "brick" and not s.has("photo") and float(F["gateSootH"]) > float(F["lintelH"]):  # soot above the gate (off at 0: no flat box on the brick, #501)
			_b(zone, s, maxf(a0, o["a"] - 0.2), minf(a1, o["b"] + 0.2), o["top"] + float(F["lintelH"]), o["top"] + float(F["gateSootH"]), 0.0, 0.02, "brickSoot")
	# windows
	var wins: Array = s["wins"] if s.has("wins") else _windows(s, ops, F, cfg, rec)  # emit_walls plans them first, so the wall hole matches (#579)
	wins = wins.filter(func(w): return w["kind"] != "own")  # only the hole is cut here
	for w in wins:
		if w.get("kind", "flat") == "flat":
			_window(zone, s, w, F, dark)
		else:
			Depot6SteelWindows.emit(zone, s, w, cfg)
	rec["windows"] = wins
	# wall panels between pilasters (the wall reads as recessed) + repair patches
	if masonry:
		var grid := pilaster_grid(s, cfg)
		rec["pilasters"] = grid
		var ph2 := float(F["plinthH"])
		var along := float(cfg["pilaster"]["along"])
		for i in range(grid.size() - 1):
			var pa: float = grid[i] + along * 0.5 + float(F["panelInset"])
			var pb: float = grid[i + 1] - along * 0.5 - float(F["panelInset"])
			var r := _hash01(seed_v * 7 + i)
			if float(F["panelLightShare"]) + float(F["panelSootShare"]) <= 0.0:
				r = 1.0
			var pc := ""
			if r < float(F["panelLightShare"]):
				pc = light
			elif r < float(F["panelLightShare"]) + float(F["panelSootShare"]):
				pc = "brickSoot" if col == "brick" else dark
			for sp in _free(pa, pb, ops, 0.2):
				if sp[1] - sp[0] < 0.6:
					continue
				if pc != "" and not s.has("photo"):  # the photo recipe paints its own dirt (#660)
					_b(zone, s, sp[0], sp[1], ph2, h - float(F["corniceH"]), 0.0, 0.02, pc)
				# a darker lip along the top of the bay: the panel looks set back
				_b(zone, s, sp[0], sp[1], h - float(F["corniceH"]) - float(F["lipH"]), h - float(F["corniceH"]), 0.0, float(F["lipOut"]), dark)
		var np := int((a1 - a0) / float(F["patchEvery"])) if not s.has("photo") else 0
		for i in np:
			var pa2: float = a0 + (float(i) + 0.15 + 0.7 * _hash01(seed_v + i * 17)) * float(F["patchEvery"])
			var pw := lerpf(float(F["patchWMin"]), float(F["patchWMax"]), _hash01(seed_v + i * 29))
			var py := lerpf(float(F["patchYMin"]), float(F["patchYMax"]), _hash01(seed_v + i * 43))
			var ph3 := lerpf(float(F["patchHMin"]), float(F["patchHMax"]), _hash01(seed_v + i * 59))
			if pa2 + pw > a1 - 0.2 or py + ph3 > h - 0.6 or _hash01(seed_v + i * 71) > float(F["patchShare"]):
				continue
			if ops.any(func(o): return pa2 < o["b"] + 0.3 and pa2 + pw > o["a"] - 0.3):
				continue
			if wins.any(func(w): return pa2 < w["a1"] + 0.2 and pa2 + pw > w["a0"] - 0.2 and py < w["y1"] + 0.5 and py + ph3 > w["y0"] - 0.5):
				continue
			var patch_col: String = ("repair" if _hash01(seed_v + i * 83) < 0.5 else "plaster") if col == "brick" else ("plaster" if _hash01(seed_v + i * 83) < 0.5 else "silicateLight")
			_b(zone, s, pa2, pa2 + pw, py, py + ph3, 0.0, 0.025, patch_col)
	records.append(rec)

# The windows of an outer segment, planned BEFORE the wall is built (#579): the steel / glass-block ones are cut out of the wall.
static func plan_windows(s: Dictionary, ops: Array, cfg: Dictionary) -> Array:
	var own := Depot6FoundryGlass.plan(s, cfg)  # the foundry draws its own windows; the see-through ones still need their hole
	own.append_array(Depot6Yard.hut_hole(s))  # the weigher's hut as well
	if not own.is_empty():
		return own
	if s["kind"] != "outer" or (cfg["facade"]["skipIds"] as Array).has(String(s["r"]["id"])):
		return []
	return _windows(s, ops, cfg["facade"], cfg, {})

# The rects the wall mesh is cut around: every window that is not a flat sticker.
static func holes_of(wins: Array) -> Array:
	return wins.filter(func(w): return w.get("kind", "flat") != "flat")

# Window spans [{a0, a1, y0, y1, kind}] for this segment: a tall row under the eaves, or a low row of small windows.
static func _windows(s: Dictionary, ops: Array, F: Dictionary, cfg: Dictionary, rec: Dictionary) -> Array:
	var res: Array = []
	var rows: Dictionary = (cfg.get("windowRows", {}) as Dictionary).get(String(s["r"]["id"]), {})
	if not rows.is_empty():
		return _row_windows(s, rows)  # hand-placed rows, one window per floor (#618)
	var placed: Dictionary = (cfg.get("blockWindows", {}) as Dictionary).get(String(s["r"]["id"]), {})
	if not placed.is_empty():  # glass-block windows put by hand (#1103)
		for w: Array in placed.get(String(s["side"]), []):
			res.append({"a0": float(w[0]), "a1": float(w[1]), "y0": float(w[2]), "y1": float(w[3]), "kind": "luksfer"})
		return res
	var col: String = s["color"]
	var h: float = s["h"]
	var a0: float = s["a0"]
	var a1: float = s["a1"]
	if col == "rust" or a1 - a0 < 2.0 or (cfg["blindWalls"] as Array).has("%s:%s" % [s["r"]["id"], s["side"]]):
		return res
	var tall := h >= float(F["tallMinH"])
	if not tall and h < float(F["lowMinH"]):
		return res
	var ww: float = float(F["tallW"]) if tall else float(F["lowW"])
	var y1: float = h - float(F["tallTopGap"]) if tall else float(F["lowY1"])
	var y0: float = y1 - (float(F["tallH"]) if tall else (float(F["lowY1"]) - float(F["lowY0"])))
	if not tall:
		y0 = float(F["lowY0"])
	# steel hall windows on tall brick / silicate walls, glass-block bands on the back rooms and annexes (#579),
	# the small steel window on low walls; a baked skin (stolowka) draws its own, its records stay "flat"
	var kind := "flat"
	var SW: Dictionary = cfg["steelWindow"]
	if (SW["blockOf"] as Dictionary).has(String(s["r"]["id"])) and not tall:
		return _block_row(s, ops, Depot6SteelWindows.block_cfg(SW, String(s["r"]["id"])), float(F["lowEvery"]))
	if (SW["luksferIds"] as Array).has(String(s["r"]["id"])):
		var B: Dictionary = SW["block"]
		var g := float(B["grid"])
		kind = "luksfer"
		ww = snappedf(float(SW["w"]) if tall else float(F["lowW"]), g)
		ww = minf(ww, floorf((a1 - a0 - 1.05) / g) * g)  # short back-room walls get a narrower band
		if ww < 5.0 * g:
			return res
		if tall:
			y1 = h - float(SW["topGap"])
			y0 = y1 - float(B["tallH"])
		else:
			y0 = float(B["lowY0"])
			y1 = y0 + float(B["lowH"])
	elif tall and (col == "brick" or col == "silicate"):
		kind = "steel"
		ww = float(SW["w"])
		y1 = h - float(SW["topGap"])
		var ph := float(SW["paneH"])
		var np := roundi(float(SW["h"]) / ph)
		if y1 - np * ph < float(SW["minSill"]):  # never a sill below 1.2 m: fewer panes
			np = floori((y1 - float(SW["minSill"])) / ph + 0.0001)
		if np < int(SW["minPanes"]):
			return res
		y0 = y1 - np * ph
	elif not tall and not Depot6Skins.drawn(String(s["r"]["id"]), cfg, s["side"], s["c"]):
		kind = "steel"
	var wide := kind == "steel" and tall
	if not tall and ops.any(func(o): return o["b"] - o["a"] > float(F["gateWidth"])):
		return res  # garage-door side
	var centres: Array = []
	var grid := pilaster_grid(s, cfg)
	if grid.size() >= 2 and tall:
		for i in range(grid.size() - 1):
			centres.append((grid[i] + grid[i + 1]) * 0.5)
	else:
		var sp: float = float(F["tallEvery"]) if tall else float(F["lowEvery"])
		var n := maxi(1, roundi((a1 - a0 - 1.0) / sp))
		for i in n:
			centres.append(a0 + 0.5 + (a1 - a0 - 1.0) * (float(i) + 0.5) / n)
	for c0 in centres:
		var c: float = c0
		if wide:  # wide windows slide along the bay to clear a door (#579)
			c = _fit(c0, ww, a0, a1, ops, grid, cfg)
			if is_nan(c):
				continue
		if c - ww * 0.5 < a0 + 0.5 or c + ww * 0.5 > a1 - 0.5:
			continue
		if not wide and ops.any(func(o): return c + ww * 0.5 + 0.6 > o["a"] and c - ww * 0.5 - 0.6 < o["b"]):
			continue
		if not wide and grid.any(func(g): return absf(g - c) < float(cfg["pilaster"]["along"]) * 0.5 + ww * 0.5 + 0.1):
			continue
		var win := {"a0": c - ww * 0.5, "a1": c + ww * 0.5, "y0": y0, "y1": y1, "kind": kind}
		if kind == "steel" and not tall:
			win["low"] = true  # shells.json steelWindow "low": never boarded or painted shut
		res.append(win)
	return res

# A row of big glass-block windows on a low wall (shells.json steelWindow.blockOf): one per slot, each slides inside its slot to clear the
# doors, and only when that is not enough gets narrower, block by block. `pier` = the brick left between two windows. As many whole blocks
# high as fit under the cornice (`wallTopGap`), so a lower wall gets a lower window.
static func _block_row(s: Dictionary, ops: Array, B: Dictionary, every: float) -> Array:
	var res: Array = []
	var g := float(B["grid"])
	var y0 := float(B["lowY0"])
	var y1 := y0 + floorf((float(s["h"]) - float(B["wallTopGap"]) - y0) / g + 0.001) * g
	var from: float = float(s["a0"]) + 0.5
	var to: float = float(s["a1"]) - 0.5
	var n := maxi(1, roundi((to - from) / every))
	for i in n:
		var c := lerpf(from, to, (i + 0.5) / n)
		var lo := lerpf(from, to, float(i) / n) + (float(B["pier"]) * 0.5 if i > 0 else 0.0)
		var hi := lerpf(from, to, float(i + 1) / n) - (float(B["pier"]) * 0.5 if i < n - 1 else 0.0)
		var best: Array = [0.0, 0.0]
		for sp: Array in _free(lo, hi, ops, float(B["doorGap"])):
			var ww := minf(float(B["w"]), floorf((sp[1] - sp[0]) / g + 0.001) * g)
			if ww > best[1] + 0.001:
				best = [clampf(c - ww * 0.5, sp[0], sp[1] - ww), ww]
		if best[1] > float(B["minW"]) - 0.001:
			res.append({"a0": best[0], "a1": best[0] + best[1], "y0": y0, "y1": y1, "kind": "luksfer", "slot": c})
	return res

# shells.json "windowRows": the listed x centres of this side, one steel window per floor band (never across a slab). Wall pieces
# that do not reach a listed centre (the low gatehouse walls) get none.
static func _row_windows(s: Dictionary, rows: Dictionary) -> Array:
	var res: Array = []
	var half := float(rows["w"]) * 0.5
	for e in rows.get(String(s["side"]), []):
		var c := float(e["x"]) if e is Dictionary else float(e)
		if c - half < float(s["a0"]) + 0.4 or c + half > float(s["a1"]) - 0.4:
			continue
		var bands: Array = rows["bands"]
		for fi in bands.size():
			if e is Dictionary and e.has("floors") and not (e["floors"] as Array).any(func(v): return int(v) == fi):  # JSON floats: has(int) fails
				continue
			if float(bands[fi][1]) > float(s["h"]) - 0.3:
				continue
			res.append({"a0": c - half, "a1": c + half, "y0": float(bands[fi][0]), "y1": float(bands[fi][1]), "kind": "steel",
				"style": rows.get("style", {})})
	return res

# Recessed look, cheaply: dark frame, glass set 2 cm proud of it, one cross of mullions, sill and brick lintel, damp streak below.
static func _window(zone: Depot6Zone, s: Dictionary, w: Dictionary, F: Dictionary, lintel: String) -> void:
	var fr := float(F["frame"])
	var a0: float = w["a0"]
	var a1: float = w["a1"]
	var y0: float = w["y0"]
	var y1: float = w["y1"]
	var cx := (a0 + a1) * 0.5
	var cy := (y0 + y1) * 0.5
	_b(zone, s, a0 - fr, a1 + fr, y0 - fr, y1 + fr, 0.0, 0.05, "darkConcrete")
	_b(zone, s, a0, a1, y0, y1, 0.0, 0.07, "glass")
	_b(zone, s, cx - 0.03, cx + 0.03, y0, y1, 0.0, 0.1, "darkConcrete")
	_b(zone, s, a0, a1, cy - 0.03, cy + 0.03, 0.0, 0.1, "darkConcrete")
	_b(zone, s, a0 - fr - 0.1, a1 + fr + 0.1, y0 - fr - 0.1, y0 - fr, 0.0, float(F["sillOut"]), "concrete")
	_b(zone, s, a0 - fr - 0.15, a1 + fr + 0.15, y1 + fr, y1 + fr + float(F["lintelH"]), 0.0, 0.06, lintel)
	# damp streak under the sill, tapering
	var ln := float(F["streakLen"])
	_b(zone, s, cx - 0.25, cx + 0.25, y0 - fr - 0.1 - ln * 0.5, y0 - fr - 0.1, 0.0, 0.03, "damp")
	_b(zone, s, cx - 0.15, cx + 0.15, y0 - fr - 0.1 - ln, y0 - fr - 0.1 - ln * 0.5, 0.0, 0.03, "damp")

# The centre nearest to `c` (slid by up to 1.5 m, 10 cm steps) where a window of width ww clears the wall ends, doors (0.3 m) and pilasters; NAN if none.
static func _fit(c: float, ww: float, a0: float, a1: float, ops: Array, grid: Array, cfg: Dictionary) -> float:
	var along := float(cfg["pilaster"]["along"])
	for k in range(0, 31):
		for sg in [1.0, -1.0]:
			var c2: float = c + sg * k * 0.1
			if c2 - ww * 0.5 < a0 + 0.5 or c2 + ww * 0.5 > a1 - 0.5:
				continue
			if ops.any(func(o): return c2 + ww * 0.5 + 0.3 > o["a"] and c2 - ww * 0.5 - 0.3 < o["b"]):
				continue
			if grid.any(func(g): return absf(g - c2) < along * 0.5 + ww * 0.5 + 0.05):
				continue
			return c2
	return NAN

# One roll per building (stable hash of its id + a salt), so every piece of one hall matches (#492c).
static func building_roll(id: String, salt: String) -> float:
	return _hash01(absi((id + salt).hash()))

# A colour key from data: "wall" = the wall's own colour, anything else is used as given.
static func wall_or(key: String, col: String) -> String:
	return col if key == "wall" else key

static func _hash01(n: int) -> float:
	return float(posmod(n * 1103515245 + 12345, 65536)) / 65536.0
