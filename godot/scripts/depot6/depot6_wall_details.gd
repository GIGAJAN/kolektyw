# Depot 6 wall details (#477 stage B): gutters + downpipes, sliding gate leaves, signs, cables and junk at the wall feet.
# Reads Depot6Facade.records (one entry per decorated outer wall segment), so it must run right after Depot6Walls.emit_walls.
# Numbers: shells.json "wallDetails". Everything is visual except gate leaves, crates, barrels and tyre piles (box colliders);
# all choices come from a hash of the segment, so the map is the same on every build.
class_name Depot6WallDetails
extends RefCounted

static var labels := {}  # zone name -> [{pos, yaw, text, size}] for Label3D signs, attached by attach_labels() after zone.finish()
static var stats := {"pipes": 0, "leaves": 0, "signs": 0, "cables": 0, "junk": 0}
static var leaves: Array = []  # [{id, a0, a1}] for the test: where the gate leaves stand

static func build(zone_of: Callable, cfg: Dictionary) -> void:
	var W: Dictionary = cfg["wallDetails"]
	labels = {}
	leaves = []
	stats = {"pipes": 0, "leaves": 0, "signs": 0, "cables": 0, "junk": 0}
	var signs_left := int(W["sign"]["max"])
	var per_id := {}
	var cands: Array = []
	for r in Depot6Facade.records:
		if (W["skipIds"] as Array).has(r["id"]):
			continue
		var zone: Depot6Zone = zone_of.call(r["id"])
		var seed_v := int(absf(r["c"]) * 3.0 + r["a0"] * 11.0 + r["h"] * 5.0) + 17
		r["leaves"] = []
		if float(r.get("base", 0.0)) > 0.0:  # a wall above an annex: no pipes or junk hanging in the air
			continue
		if not r.get("skin", false):  # a baked shape brings its own (#804)
			_gutter(zone, r, W["gutter"], seed_v, cfg)
			_gates(zone, r, W["gate"], seed_v)
			_cable(zone, r, W["cable"], seed_v)
		_junk(zone, r, W["junk"], seed_v)
		for o in ([] if r.get("skin", false) else r["openings"]):
			cands.append({"r": r, "o": o, "zone": zone, "k": _hash01(seed_v + int(o["a"] * 9.0))})
	# signs: the luckiest few, at most `perId` per building so they spread over the map
	cands.sort_custom(func(x, y): return x["k"] < y["k"])
	for c in cands:
		if signs_left <= 0:
			break
		var id := String(c["r"]["id"])
		if (W["sign"].get("skipIds", []) as Array).has(id) or int(per_id.get(id, 0)) >= int(W["sign"]["perId"]):
			continue
		if _sign(c["zone"], c["r"], c["o"], W["sign"], int(c["k"] * 65536.0)):
			signs_left -= 1
			per_id[id] = int(per_id.get(id, 0)) + 1

static func attach_labels(zone: Depot6Zone, node: Node3D, range_end: float) -> void:
	for l in labels.get(zone.zone_name, []):
		var t := Label3D.new()
		t.text = l["text"]
		t.font_size = int(l["size"])
		t.pixel_size = float(l["pixel"])
		t.modulate = Palette.STEEL_DARK
		t.outline_size = 0
		t.shaded = true
		t.double_sided = false
		t.position = l["pos"]
		t.rotation.y = l["yaw"]
		t.visibility_range_end = range_end  # same distance switch as the meshes
		node.add_child(t)

# ---- helpers -------------------------------------------------------------------------------------------------------------

# A box on the wall face of record r (o0..o1 = distance out from the face), optional collider.
static func _box(zone: Depot6Zone, r: Dictionary, a0: float, a1: float, y0: float, y1: float, o0: float, o1: float, col: String, solid := false) -> void:
	var od: float = float(r["out"])
	var u0: float = r["c"] + od * o0
	var u1: float = r["c"] + od * o1
	if r["axis"] == "z":
		zone.box(minf(u0, u1), maxf(u0, u1), y0, y1, a0, a1, col, solid)
	else:
		zone.box(a0, a1, y0, y1, minf(u0, u1), maxf(u0, u1), col, solid)

# World (x, z) of a point `a` along the wall and `o` out from it.
static func _xz(r: Dictionary, a: float, o: float) -> Vector2:
	var u: float = r["c"] + float(r["out"]) * o
	return Vector2(u, a) if r["axis"] == "z" else Vector2(a, u)

# True when [a, b] along the wall touches no opening (grown by mo), window (grown by mw) or, with pil, pilaster.
static func _clear(r: Dictionary, a: float, b: float, mo: float, mw: float, pil: bool, cfg_along := 0.6) -> bool:
	if a < r["a0"] + 0.3 or b > r["a1"] - 0.3:
		return false
	for o in r["openings"]:
		if b > o["a"] - mo and a < o["b"] + mo:
			return false
	for w in r["windows"]:
		if b > w["a0"] - mw and a < w["a1"] + mw:
			return false
	if pil:
		for p in r["pilasters"]:
			if b > p - cfg_along * 0.5 - 0.1 and a < p + cfg_along * 0.5 + 0.1:
				return false
	return true

static func _hash01(n: int) -> float:
	return float(posmod(n * 1103515245 + 12345, 65536)) / 65536.0

# ---- 1. gutters and downpipes -------------------------------------------------------------------------------------------

static func _gutter(zone: Depot6Zone, r: Dictionary, G: Dictionary, sv: int, cfg: Dictionary) -> void:
	var len: float = r["a1"] - r["a0"]
	if r["h"] < float(G["minH"]) or len < float(G["minLen"]) or (G.get("skipIds", []) as Array).has(r["id"]):  # the office has its own cornice and pipes
		return
	var h: float = r["h"]
	var col := "rust" if Depot6Facade.building_roll(String(r["id"]), "gutter") < float(G["rustShare"]) else "fence"  # one per building
	_box(zone, r, r["a0"] + 0.1, r["a1"] - 0.1, h - float(G["y0"]), h - float(G["y1"]), 0.06, float(G["out"]), col)
	var every := float(G["pipeEvery"])
	var n := maxi(1, roundi(len / every))
	var pw := float(G["pipeW"])
	var along := float(cfg["pilaster"]["along"])
	for i in n:
		var a0c: float = r["a0"] + len * (float(i) + 0.5) / n
		for k in 8:  # nudge along the wall until the pipe clears doors, windows and pilasters
			var a: float = a0c + (k / 2 + 1) * 0.4 * (1.0 if k % 2 == 0 else -1.0) if k > 0 else a0c
			if _clear(r, a - pw * 0.5 - 0.2, a + pw * 0.5 + 0.2, 0.5, 0.25, true, along):
				_box(zone, r, a - pw * 0.5, a + pw * 0.5, 0.15, h - float(G["y1"]), 0.05, float(G["pipeOut"]), col)
				_box(zone, r, a - pw * 0.5, a + pw * 0.5, 0.15, 0.35, 0.05, float(G["footOut"]), col)  # bent foot
				_box(zone, r, a - pw * 0.5 - 0.03, a + pw * 0.5 + 0.03, h - float(G["y0"]) - 0.1, h - float(G["y0"]) + 0.05, 0.05, float(G["pipeOut"]) + 0.03, col)  # collar under the gutter
				stats["pipes"] += 1
				break

# ---- 2. sliding gate leaves ---------------------------------------------------------------------------------------------

static func _gates(zone: Depot6Zone, r: Dictionary, G: Dictionary, sv: int) -> void:
	var low := float(G["minTop"])
	var oi := 0
	for o in r["openings"]:
		oi += 1
		var top: float = o["top"]
		if top < low or r["h"] < top + float(G["needH"]):
			continue
		var width: float = o["b"] - o["a"]
		var lw := minf(width * float(G["share"]), float(G["maxW"]))
		var sides: Array = []
		var first := 1 if _hash01(sv + oi * 7) < 0.5 else -1
		for side in [first, -first]:
			var a0: float = o["b"] + 0.05 if side > 0 else o["a"] - 0.05 - lw
			var a1: float = a0 + lw
			# leaf must not stand in front of another door, a window or a pilaster-free zone it can't fit
			var ok := _clear_leaf(r, a0, a1, o)
			if ok:
				sides.append([a0, a1, side])
		if sides.is_empty():
			continue
		var two: bool = sides.size() > 1 and width >= float(G["twoMinW"]) and _hash01(sv + oi * 13) < float(G["twoShare"])
		var use: Array = sides if two else [sides[0]]
		var rail0: float = o["a"] - 0.3
		var rail1: float = o["b"] + 0.3
		for u in use:
			rail0 = minf(rail0, u[0])
			rail1 = maxf(rail1, u[1])
			var col: String = String((G.get("color", {}) as Dictionary).get(String(r["id"]), ""))  # one leaf colour per building
			if col == "":
				col = "rust" if Depot6Facade.building_roll(String(r["id"]), "gate") < float(G.get("rustShare", 0.5)) else "steel"
			var yb := 0.12
			var yt: float = top - 0.15
			_box(zone, r, u[0], u[1], yb, yt, float(G["out0"]), float(G["out1"]), col, true)
			# frame ribs: top, middle, bottom, and an end post
			for yy in [yb, (yb + yt) * 0.5 - 0.06, yt - 0.14]:
				_box(zone, r, u[0], u[1], yy, yy + 0.14, float(G["out1"]), float(G["out1"]) + 0.05, "steel")
			var pa: float = u[1] - 0.12 if u[2] > 0 else u[0]
			_box(zone, r, pa, pa + 0.12, yb, yt, float(G["out1"]), float(G["out1"]) + 0.05, "steel")
			leaves.append({"id": r["id"], "a0": u[0], "a1": u[1], "col": col})
			(r["leaves"] as Array).append([u[0], u[1]])
			stats["leaves"] += 1
		# rail beam above the opening, carrying the leaves
		_box(zone, r, rail0, rail1, top + 0.4, top + 0.58, float(G["out0"]) - 0.04, float(G["out0"]) + 0.1, "steel")

static func _clear_leaf(r: Dictionary, a0: float, a1: float, own: Dictionary) -> bool:
	if a0 < r["a0"] + 0.3 or a1 > r["a1"] - 0.3:
		return false
	for o in r["openings"]:
		if o == own:
			continue
		if a1 > o["a"] - 1.2 and a0 < o["b"] + 1.2:
			return false
	for w in r["windows"]:
		if a1 > w["a0"] - 0.2 and a0 < w["a1"] + 0.2:
			return false
	for l in r["leaves"]:
		if a1 > l[0] - 0.1 and a0 < l[1] + 0.1:
			return false
	return true

# ---- 3. signs -----------------------------------------------------------------------------------------------------------

static func _sign(zone: Depot6Zone, r: Dictionary, o: Dictionary, S: Dictionary, sv: int) -> bool:
	var gate: bool = o["top"] >= 4.0
	var texts: Array = S["gateTexts"] if gate else S["doorTexts"]
	var text := String(texts[sv % texts.size()])
	var w := float(S["w"])
	var hh := float(S["h"])
	var y0 := float(S["gateY"]) if gate else float(S["doorY"])
	for side in [1, -1] if sv % 2 == 0 else [-1, 1]:
		var a0: float = o["b"] + 0.4 if side > 0 else o["a"] - 0.4 - w
		var a1: float = a0 + w
		if not _clear(r, a0, a1, 0.3, 0.3, true):
			continue
		var blocked := false
		for l in r["leaves"]:
			if a1 > l[0] - 0.1 and a0 < l[1] + 0.1:
				blocked = true
		for sp in (r["signs"] if r.has("signs") else []):  # two gates close together must not share one plate spot
			if a1 > sp[0] - 0.2 and a0 < sp[1] + 0.2:
				blocked = true
		if blocked:
			continue
		if not r.has("signs"):
			r["signs"] = []
		(r["signs"] as Array).append([a0, a1])
		_box(zone, r, a0 - 0.04, a1 + 0.04, y0 - 0.04, y0 + hh + 0.04, 0.0, 0.04, "steel")
		_box(zone, r, a0, a1, y0, y0 + hh, 0.0, 0.06, "signPlate")
		var p := _xz(r, (a0 + a1) * 0.5, 0.065)
		var yaw: float = {"N": 0.0, "S": PI, "E": PI * 0.5, "W": -PI * 0.5}[r["side"]]
		if not labels.has(zone.zone_name):
			labels[zone.zone_name] = []
		labels[zone.zone_name].append({"pos": Vector3(p.x, y0 + hh * 0.5, p.y), "yaw": yaw, "text": text, "size": S["fontSize"], "pixel": S["pixel"]})
		stats["signs"] += 1
		return true
	return false

# ---- 4. cables ----------------------------------------------------------------------------------------------------------

static func _cable(zone: Depot6Zone, r: Dictionary, C: Dictionary, sv: int) -> void:
	var len: float = r["a1"] - r["a0"]
	var y := float(C["y"])
	if r["h"] < float(C["minH"]) or len < float(C["minLen"]) or _hash01(sv * 5) >= float(C["share"]):
		return
	var span := lerpf(float(C["spanMin"]), float(C["spanMax"]), _hash01(sv * 7))
	span = minf(span, len - 1.5)
	if span < 2.0:
		return
	for k in 6:  # try a few start points, the end must land on clear wall for the junction box
		var a_s: float = r["a0"] + 0.6 + (len - 1.2 - span) * _hash01(sv * 11 + k * 17)
		var a_e := a_s + span
		if not _clear(r, a_e - 0.25, a_e + 0.25, 0.3, 0.1 if (r["windows"] as Array).any(func(w: Dictionary) -> bool: return w.has("slot")) else 0.3, true):  # narrow piers between the big glass-block windows
			continue
		_box(zone, r, a_s, a_e, y, y + 0.04, 0.06, 0.1, "coal")
		_box(zone, r, a_s, a_e, y - 0.09, y - 0.05, 0.06, 0.1, "coal")  # second run, a hand lower
		_box(zone, r, a_e - 0.02, a_e + 0.02, float(C["boxY"]) + 0.3, y + 0.04, 0.06, 0.1, "coal")  # drop to the box
		_box(zone, r, a_e - 0.2, a_e + 0.2, float(C["boxY"]), float(C["boxY"]) + 0.3, 0.0, 0.12, "steel")
		_box(zone, r, a_e - 0.04, a_e + 0.04, float(C["boxY"]) + 0.18, float(C["boxY"]) + 0.24, 0.12, 0.45, "steel")  # lamp bracket arm
		stats["cables"] += 1
		return

# ---- 5. junk at the wall feet -------------------------------------------------------------------------------------------

static func _junk(zone: Depot6Zone, r: Dictionary, J: Dictionary, sv: int) -> void:
	var len: float = r["a1"] - r["a0"]
	if len < float(J["minLen"]):
		return
	var roll := _hash01(sv * 19)
	var n := 2 if roll < float(J["two"]) else (1 if roll < float(J["one"]) else 0)
	var kinds := 5
	# low junk may stand under a big glass-block window (they leave no other room along the wall), only not across its middle
	var spots := r.merged({"windows": (r["windows"] as Array).map(func(w: Dictionary) -> Dictionary: return {"a0": float(w["slot"]) - 0.45, "a1": float(w["slot"]) + 0.45} if w.has("slot") else w)}, true)
	for i in n:
		var kind := int(_hash01(sv * 23 + i * 5) * kinds)
		for k in 6:
			var a: float = r["a0"] + 1.0 + (len - 2.0) * _hash01(sv * 29 + i * 41 + k * 13)
			if not _clear(spots, a - 0.9, a + 0.9, float(J["doorGap"]), 0.0, true):
				continue
			var taken := false
			for p in (r["junkAt"] if r.has("junkAt") else []):
				if absf(p - a) < 2.2:
					taken = true
			if taken:
				continue
			if not r.has("junkAt"):
				r["junkAt"] = []
			(r["junkAt"] as Array).append(a)
			_pile(zone, r, kind, a, sv + i)
			stats["junk"] += 1
			break

static func _pile(zone: Depot6Zone, r: Dictionary, kind: int, a: float, sv: int) -> void:
	match kind:
		0:  # two crates and a small one on top
			_box(zone, r, a - 0.7, a, 0.0, 0.7, 0.1, 0.8, "wood", true)
			_box(zone, r, a + 0.05, a + 0.65, 0.0, 0.6, 0.12, 0.72, "woodDark", true)
			_box(zone, r, a - 0.6, a - 0.15, 0.7, 1.1, 0.15, 0.6, "woodDark")
		1:  # barrels (12-sided, collider square)
			for j in 2:
				var p := _xz(r, a + (j - 0.5) * 0.7, 0.4 + 0.15 * j)
				Depot6Props.cylinder(zone, p.x, 0.45, p.y, 0.3, 0.9, "y", "rust" if Depot6Facade.building_roll(String(r["id"]), "junk") < 0.6 else "steel")
		2:  # tyre pile: three flat rings, a bit off-centre each
			var p2 := _xz(r, a, 0.5)
			for j in 3:
				var off := (_hash01(sv * 3 + j) - 0.5) * 0.12
				var c := Vector2(p2.x + off, p2.y - off)
				var pts := PackedVector2Array()
				for q in 12:
					pts.append(c + Vector2(cos(TAU * q / 12.0), sin(TAU * q / 12.0)) * 0.42)
				zone.merge.prism(pts, j * 0.24, j * 0.24 + 0.22, zone.palette_name("coal"))
			zone.collider(p2.x - 0.42, p2.x + 0.42, 0.0, 0.7, p2.y - 0.42, p2.y + 0.42)
		3:  # rusty sheet leaning on the wall (a slanted slab, profile in (distance out, y))
			var od: float = float(r["out"])
			var prof := PackedVector2Array()
			for pt in [Vector2(0.75, 0.0), Vector2(0.8, 0.0), Vector2(0.14, 1.6), Vector2(0.09, 1.6)]:
				prof.append(Vector2(r["c"] + od * pt.x, pt.y))
			zone.merge.extrude(prof, "x" if r["axis"] == "x" else "z", a - 0.6, a + 0.6, zone.palette_name("rust"))
		_:  # brick pile
			_box(zone, r, a - 0.45, a + 0.45, 0.0, 0.3, 0.1, 0.6, "brick")
			_box(zone, r, a - 0.35, a + 0.3, 0.3, 0.55, 0.12, 0.5, "brickDark")
