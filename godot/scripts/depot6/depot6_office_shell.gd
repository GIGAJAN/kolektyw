# Depot 6 office: its 1950s front, after the administration buildings of the Nowa Huta steelworks. Grey brick with a banded ground
# floor, tall pilasters, framed windows with hoods, a plain great cornice with dentils and nothing above it; portals with pediments at the
# three outer doors, balustrades on the two annexes. Also the wooden frames of the inner doors and the name board.
# Brick and cast concrete are the photo pictures of the grey walls (#714): one shared material, a piece only names its row (WallPhoto).
# Numbers: office.json "exterior". Everything is visual; only the outer door leaves have colliders.
class_name Depot6OfficeShell
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const CAST := 1000.0  # a cast concrete foot this high: the whole piece is concrete

static func build(z: Depot6Zone, d: Dictionary, info: Dictionary) -> void:
	var e: Dictionary = d["exterior"]
	var was := z.merge.wall_data
	for s in e["sides"]:
		_side(z, s, e)
	_roof(z, e)
	for x in e["annexes"]:
		_annex(z, x, e["annex"])
	for en in e["entrances"]:
		_entrance(z, en, e["portal"], e["leaf"])
	z.merge.wall_data = was
	for p in info["partitions"]:
		for g in p["gaps"]:
			_frame(z, p, g, float(d["doorTop"]), e["frame"])
	_sign(z, e["sign"])

# A wall face the pieces stand on: side, c, and its two rows in the photo table (brick and cast concrete).
static func _face(side: String, c: float, a0: float, a1: float, y0: float, top: float, holes: Array = []) -> Dictionary:
	var along_z := side in ["W", "E"]
	var turn := (a1 if side == "E" else a0) + c if side in ["E", "S"] else -1000.0  # like WallPhoto._turn: the courses run round the corners
	var care := float((GameData.load_data("wall_photo")["tidy"] as Dictionary).get("biuro", 0.0))
	return {"side": side, "c": c, "brick": WallPhoto.add_row(WallPhoto.GREY, along_z, a0, a1, y0, top, turn, holes, Vector2.ZERO, 0.0, care),
		"cast": WallPhoto.add_row(WallPhoto.GREY, along_z, a0, a1, y0, top, turn, holes, Vector2.ZERO, CAST, 2.0 + care)}

# A box of a face: a0..a1 along it, o0..o1 out from it (negative = into the building). what = "brick", "cast" or a colour key.
static func _b(z: Depot6Zone, f: Dictionary, a0: float, a1: float, y0: float, y1: float, o0: float, o1: float, what := "cast", solid := false) -> void:
	var od := -1.0 if f["side"] in ["W", "S"] else 1.0
	var u0 := minf(f["c"] + od * o0, f["c"] + od * o1)
	var u1 := maxf(f["c"] + od * o0, f["c"] + od * o1)
	var col := what
	if f.has(what):
		col = WallPhoto.SHARED
		z.merge.wall_data = Vector2(float(f[what]), 0.0)
	if f["side"] in ["W", "E"]:
		z.box(u0, u1, y0, y1, a0, a1, col, solid)
	else:
		z.box(a0, a1, y0, y1, u0, u1, col, solid)

# A low triangle (pediment) over a0..a1, `out` deep.
static func _gable(z: Depot6Zone, f: Dictionary, a0: float, a1: float, y: float, rise: float, out: float) -> void:
	z.merge.wall_data = Vector2(float(f["cast"]), 0.0)
	var od := -1.0 if f["side"] in ["W", "S"] else 1.0
	var c := float(f["c"])
	z.merge.extrude(PackedVector2Array([Vector2(a0, y), Vector2(a1, y), Vector2((a0 + a1) * 0.5, y + rise)]), "x" if f["side"] in ["W", "E"] else "z",
		minf(c, c + od * out), maxf(c, c + od * out), WallPhoto.SHARED)

# ---- one side of the tall part ----
static func _side(z: Depot6Zone, s: Dictionary, e: Dictionary) -> void:
	var a0 := float(s["a"][0])
	var a1 := float(s["a"][1])
	var c := float(s["c"])
	var wins: Array = []
	for r in Depot6Facade.records:
		if r["id"] == "biuro" and r["side"] == s["side"] and absf(float(r["c"]) - c) < 0.01:
			wins.append_array(r["windows"])
	var f := _face(s["side"], c, a0, a1, 0.0, float(e["top"]), wins.map(func(w): return Vector4(w["a0"], w["a1"], w["y0"], w["y1"])))
	var wrap := 1.0 if s["side"] in ["S", "N"] else 0.0  # the long sides close the corners
	# the ground floor in bands
	var R: Dictionary = e["rustic"]
	for l in s["low"]:
		var b0 := float(l[0])
		var b1 := float(l[1])
		var k: Array = R["plinthCap"]
		_b(z, f, b0 - wrap * float(k[2]), b1 + wrap * float(k[2]), k[0], k[1], 0.0, k[2])
		for i in int(R["rows"]):
			var y := float(R["y0"]) + i * (float(R["h"]) + float(R["gap"]))
			var o := float(R["out"])
			var cuts := wins.filter(func(w): return float(w["y0"]) - 0.12 < y + float(R["h"]) and float(w["y1"]) + 0.2 > y)
			for q in Depot6Facade._free(b0 - wrap * o, b1 + wrap * o, cuts.map(func(w): return {"a": w["a0"], "b": w["a1"]}), 0.12):
				_b(z, f, q[0], q[1], y, y + float(R["h"]), 0.0, o, "brick")
		for st in e["cordon"]:
			_b(z, f, b0 - wrap * float(st[2]), b1 + wrap * float(st[2]), st[0], st[1], 0.0, st[2])
	# pilasters over two floors, wider ones at the corners
	var P: Dictionary = e["pilaster"]
	var hw := float(P["w"]) * 0.5
	var cw := float(P["cornerW"])
	var spans: Array = [[a0 - wrap * float(P["out"]), a0 + cw], [a1 - cw, a1 + wrap * float(P["out"])]]
	for p in s["pilasters"]:
		spans.append([float(p) - hw, float(p) + hw])
	var py0 := float(P["y"][0])
	var py1 := float(P["y"][1])
	var po := float(P["out"])
	var m := float(P["more"])
	for q in spans:
		_b(z, f, q[0], q[1], py0 + float(P["base"]), py1 - float(P["cap"]), 0.0, po, "brick")
		_b(z, f, q[0] - m, q[1] + m, py0, py0 + float(P["base"]), 0.0, po + m)
		_b(z, f, q[0] - m * 0.4, q[1] + m * 0.4, py1 - float(P["cap"]), py1 - float(P["cap"]) + 0.05, 0.0, po + m * 0.6)
		_b(z, f, q[0], q[1], py1 - float(P["cap"]) + 0.05, py1 - 0.12, 0.0, po)
		_b(z, f, q[0] - m, q[1] + m, py1 - 0.12, py1, 0.0, po + m)
	# windows, and blind ones on the end walls
	var W: Dictionary = e["window"]
	for w in wins:
		var fl := 0 if float(w["y0"]) < 3.0 else (1 if float(w["y0"]) < 6.0 else 2)
		_window(z, f, float(w["a0"]), float(w["a1"]), float(w["y0"]), float(w["y1"]), fl, W, _odd(float(w["a0"])))
	for b in s.get("blind", []):
		var h := float(W["blindW"]) * 0.5
		_window(z, f, float(b) - h, float(b) + h, 4.3, 5.8, 1, W, true)
		_window(z, f, float(b) - h, float(b) + h, 7.6, 9.1, 2, W, true)
	# the great cornice: frieze, dentils, two steps
	var C: Dictionary = e["cornice"]
	for st in C["steps"]:
		_b(z, f, a0 - wrap * float(st[2]), a1 + wrap * float(st[2]), st[0], st[1], 0.0, st[2])
	var D: Array = C["dentils"]
	_b(z, f, a0, a1, D[0], D[1], 0.0, 0.14)
	var n := roundi((a1 - a0) / float(D[4]))
	for i in n + 1:
		var x := lerpf(a0 + float(D[3]) * 0.5, a1 - float(D[3]) * 0.5, float(i) / n)
		_b(z, f, x - float(D[3]) * 0.5, x + float(D[3]) * 0.5, D[0], D[1], 0.14, D[2])
	for p in s.get("pipes", []):  # rain pipes beside the corners, over the mouldings
		_b(z, f, float(p) - 0.06, float(p) + 0.06, 0.15, float(C["steps"][0][0]), 0.1, 0.26, "fence")

static func _odd(a: float) -> bool:
	return roundi((a + 100.0) / 3.12) % 2 == 1

# A cast frame round a window; ground floor: a keystone, first floor: a hood or a small pediment, both upper floors a panel below.
static func _window(z: Depot6Zone, f: Dictionary, a0: float, a1: float, y0: float, y1: float, fl: int, W: Dictionary, plain: bool) -> void:
	var w := float(W["w"])
	var o := float(W["out"])
	_b(z, f, a0 - w, a0, y0, y1, 0.0, o)
	_b(z, f, a1, a1 + w, y0, y1, 0.0, o)
	_b(z, f, a0 - w, a1 + w, y1, y1 + w, 0.0, o)
	_b(z, f, a0 - float(W["sill"][2]), a1 + float(W["sill"][2]), y0 - float(W["sill"][0]), y0, 0.0, W["sill"][1])
	var mid := (a0 + a1) * 0.5
	if fl == 0:
		var K: Array = W["keystone"]
		_b(z, f, mid - float(K[0]) * 0.5, mid + float(K[0]) * 0.5, y1, y1 + float(K[1]), 0.0, K[2])
		return
	var py: Array = W["panelY"][fl - 1]
	_b(z, f, mid - float(W["panel"][0]), mid + float(W["panel"][0]), py[0], py[1], 0.0, W["panel"][1])
	if fl == 1:
		var H: Array = W["hood"]
		var yh := y1 + float(H[0])
		_b(z, f, a0 - w, a1 + w, y1 + w, yh, 0.0, o * 0.6)
		_b(z, f, a0 - float(H[3]), a1 + float(H[3]), yh, yh + float(H[1]), 0.0, H[2])
		if not plain:
			_gable(z, f, a0 - float(H[3]), a1 + float(H[3]), yh + float(H[1]), float(W["pedimentH"]), float(H[2]) * 0.8)

static func _roof(z: Depot6Zone, e: Dictionary) -> void:
	var v: Dictionary = e["vents"]
	var y0 := float(v["y"])
	var o := float(v["over"])
	for r in v["rects"]:
		var f := _face("S", float(r[2]), float(r[0]), float(r[1]), y0, y0 + float(v["h"]))
		var deep := float(r[3]) - float(r[2])
		_b(z, f, r[0], r[1], y0, y0 + float(v["h"]), 0.0, -deep, "brick")
		_b(z, f, float(r[0]) - o, float(r[1]) + o, y0 + float(v["h"]), y0 + float(v["h"]) + float(v["cap"]), o, -deep - o)

# ---- lobby and gatehouse: corner pilasters, a cornice and a balustrade on the three free sides ----
static func _annex(z: Depot6Zone, x: Dictionary, A: Dictionary) -> void:
	var q: Array = x["rect"]
	var h := float(x["h"])
	var west: bool = x["front"] == "W"
	var L: Dictionary = A["rail"]
	for side in [x["front"], "S", "N"]:
		var front: bool = side == x["front"]
		var a0 := float(q[2] if front else q[0])
		var a1 := float(q[3] if front else q[1])
		var c := float({"W": q[0], "E": q[1], "S": q[2], "N": q[3]}[side])
		var f := _face(side, c, a0, a1, 0.0, h + 0.3)
		var w0 := 1.0 if front else 0.0  # the front closes both corners
		for st in A["steps"]:
			_b(z, f, a0 - w0 * float(st[2]), a1 + w0 * float(st[2]), h + float(st[0]), h + float(st[1]), 0.0, st[2])
		var pw := float(A["pilW"])
		var po := float(A["pilOut"])
		var ps: Array = [[a0 - po, a0 + pw], [a1 - pw, a1 + po]] if front else ([[a0, a0 + pw]] if west else [[a1 - pw, a1]])
		for p in ps:
			_b(z, f, p[0], p[1], 0.6, h + float(A["steps"][0][0]), 0.0, po, "brick")
			_b(z, f, p[0], p[1], h + float(A["steps"][0][0]) - 0.14, h + float(A["steps"][0][0]), po, po + 0.04)
		# balustrade
		var y0 := h + float(L["y"])
		var y1 := y0 + float(L["h"])
		var o := -float(L["in"])
		var pt := float(L["post"])
		var mid := o - pt * 0.5
		var lo := a0 if front else (a0 + pt + float(L["in"]) if west else a0)
		var hi := a1 if front else (a1 if west else a1 - pt - float(L["in"]))
		if front:
			for p in [a0 + float(L["in"]), a1 - float(L["in"]) - pt]:
				_b(z, f, p, p + pt, y0, y1 + float(L["top"]) + 0.06, o, o - pt)
			lo = a0 + float(L["in"]) + pt
			hi = a1 - float(L["in"]) - pt
		_b(z, f, lo, hi, y1, y1 + float(L["top"]), mid + 0.12, mid - 0.12)
		var n := maxi(1, roundi((hi - lo) / float(L["every"])))
		var hw := float(L["w"]) * 0.5
		for i in n:
			var a := lerpf(lo, hi, (i + 0.5) / n)
			_b(z, f, a - hw, a + hw, y0, y1, mid + hw, mid - hw)

# Portal: two pilasters, a beam and a pediment; a step and the door leaf standing open.
static func _entrance(z: Depot6Zone, en: Dictionary, p: Dictionary, lf: Dictionary) -> void:
	var a0 := float(en["a"][0])
	var a1 := float(en["a"][1])
	var f := _face(en["side"], float(en["c"]), a0 - 1.0, a1 + 1.0, 0.0, 4.0)
	var g := float(p["gap"])
	var w := float(p["w"])
	var out := float(p["out"])
	var y0 := float(p["y"][0])
	for q in [[a0 - g - w, a0 - g], [a1 + g, a1 + g + w]]:
		_b(z, f, q[0], q[1], 0.0, y0, 0.0, out)
		_b(z, f, q[0] - 0.04, q[1] + 0.04, 0.0, 0.3, 0.0, out + 0.04)
		_b(z, f, q[0] - 0.04, q[1] + 0.04, y0 - 0.12, y0, 0.0, out + 0.04)
	var m := g + w + float(p["more"])
	_b(z, f, a0 - m, a1 + m, y0, p["y"][1], 0.0, p["entOut"])
	_gable(z, f, a0 - m, a1 + m, float(p["y"][1]), float(p["rise"]), float(p["entOut"]))
	_b(z, f, a0 - float(p["stepMore"]), a1 + float(p["stepMore"]), 0.0, p["stepH"], -0.4, p["stepOut"])
	var h := float(en["leaf"])
	var t := float(lf["t"]) * (1.0 if h > a0 else -1.0)  # opened inwards, just past the jamb
	_b(z, f, minf(h, h + t), maxf(h, h + t), 0.1, float(lf["top"]), -0.4, -0.4 - (a1 - a0), String(lf["colour"]), true)

# Casing on both faces of a partition door and a thin lining in the gap.
static func _frame(z: Depot6Zone, p: Dictionary, g: Array, top: float, f: Dictionary) -> void:
	var bb: AABB = p["aabb"]
	var along_x: bool = p["axis"] == "x"
	var c0 := (bb.position.z if along_x else bb.position.x) - float(f["out"])
	var c1 := (bb.end.z if along_x else bb.end.x) + float(f["out"])
	var y0 := bb.position.y
	var y1 := y0 + top
	var w := float(f["w"])
	var n := float(f["lining"])
	var a0 := float(g[0])
	var a1 := float(g[1])
	var col := String(f["colour"])
	for q in [[a0 - w, a0 + n, y0, y1 - n], [a1 - n, a1 + w, y0, y1 - n], [a0 - w, a1 + w, y1 - n, y1 + w]]:
		if along_x:
			z.box(q[0], q[1], q[2], q[3], c0, c1, col, false)
		else:
			z.box(c0, c1, q[2], q[3], q[0], q[1], col, false)

static func _sign(z: Depot6Zone, s: Dictionary) -> void:
	var side := String(s["side"])
	var c := float(s["c"])
	var a0 := float(s["a"][0])
	var a1 := float(s["a"][1])
	var y0 := float(s["y"][0])
	var y1 := float(s["y"][1])
	var f := {"side": side, "c": c}
	_b(z, f, a0 - 0.04, a1 + 0.04, y0 - 0.04, y1 + 0.04, 0.0, 0.04, "steel")
	_b(z, f, a0, a1, y0, y1, 0.0, 0.06, "signPlate")
	var labels := Depot6WallDetails.labels
	if not labels.has(z.zone_name):
		labels[z.zone_name] = []
	labels[z.zone_name].append({"pos": Vector3(c + 0.065, (y0 + y1) * 0.5, (a0 + a1) * 0.5), "yaw": PI * 0.5, "text": String(s["text"]), "size": s["size"], "pixel": s["pixel"]})
