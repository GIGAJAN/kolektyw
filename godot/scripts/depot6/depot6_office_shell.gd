# Depot 6 office: the parts that make the biuro read as one industrial office block. Concrete belts at the floor levels, a parapet
# and vent shafts on the roof, canopies, steps and door leaves at the three outer doors, wooden frames in every inner door and the
# name board over the gatehouse. Numbers: office.json "exterior". Only the outer door leaves have colliders.
class_name Depot6OfficeShell
extends RefCounted

static func build(z: Depot6Zone, d: Dictionary, info: Dictionary) -> void:
	var e: Dictionary = d["exterior"]
	_belts(z, e["belts"])
	_roof(z, e["parapet"], e["vents"])
	for en in e["entrances"]:
		_entrance(z, en, e["canopy"], e["leaf"])
	for p in info["partitions"]:
		for g in p["gaps"]:
			_frame(z, p, g, float(d["doorTop"]), e["frame"])
	_sign(z, e["sign"])

# A box against an outside face: a0..a1 along it, o0..o1 out from it (negative = into the building).
static func _b(z: Depot6Zone, side: String, c: float, a0: float, a1: float, y0: float, y1: float, o0: float, o1: float, col: String, solid := false) -> void:
	var od := -1.0 if side in ["W", "S"] else 1.0
	var u0 := minf(c + od * o0, c + od * o1)
	var u1 := maxf(c + od * o0, c + od * o1)
	if side in ["W", "E"]:
		z.box(u0, u1, y0, y1, a0, a1, col, solid)
	else:
		z.box(a0, a1, y0, y1, u0, u1, col, solid)

static func _belts(z: Depot6Zone, b: Dictionary) -> void:
	var out := float(b["out"])
	for r in Depot6Facade.records:
		if r["id"] != "biuro" or float(r["h"]) < 9.0:
			continue
		var wrap := out if r["side"] in ["S", "N"] else 0.0  # the long sides close the corners
		for y in b["y"]:
			if float(r["base"]) > 0.0 and float(y[0]) < float(r["base"]) + 1.0:
				continue  # behind the annex
			_b(z, r["side"], float(r["c"]), float(r["a0"]) - wrap, float(r["a1"]) + wrap, float(y[0]), float(y[1]), 0.0, out, String(b["colour"]))

static func _roof(z: Depot6Zone, p: Dictionary, v: Dictionary) -> void:
	var q: Array = p["rect"]
	var t := float(p["t"])
	var y0 := float(p["y"])
	var y1 := y0 + float(p["h"])
	var o := float(p["over"])
	var yc := y1 + float(p["coping"])
	z.box(q[0], q[1], y0, y1, q[2], q[2] + t, "silicate", false)
	z.box(q[0], q[1], y0, y1, q[3] - t, q[3], "silicate", false)
	z.box(q[0], q[0] + t, y0, y1, q[2] + t, q[3] - t, "silicate", false)
	z.box(q[1] - t, q[1], y0, y1, q[2] + t, q[3] - t, "silicate", false)
	z.box(q[0] - o, q[1] + o, y1, yc, q[2] - o, q[2] + t + o, "concrete", false)
	z.box(q[0] - o, q[1] + o, y1, yc, q[3] - t - o, q[3] + o, "concrete", false)
	z.box(q[0] - o, q[0] + t + o, y1, yc, q[2] + t + o, q[3] - t - o, "concrete", false)
	z.box(q[1] - t - o, q[1] + o, y1, yc, q[2] + t + o, q[3] - t - o, "concrete", false)
	var vo := float(v["over"])
	for r in v["rects"]:
		var top := y0 + float(v["h"])
		z.box(r[0], r[1], y0, top, r[2], r[3], "silicate", false)
		z.box(r[0] - vo, r[1] + vo, top, top + float(v["cap"]), r[2] - vo, r[3] + vo, "concrete", false)

static func _entrance(z: Depot6Zone, en: Dictionary, k: Dictionary, lf: Dictionary) -> void:
	var a0 := float(en["a"][0])
	var a1 := float(en["a"][1])
	var s := float(k["side"])
	var side := String(en["side"])
	var c := float(en["c"])
	_b(z, side, c, a0 - s, a1 + s, float(k["y"][0]), float(k["y"][1]), 0.0, float(en["depth"]), "concrete")
	_b(z, side, c, a0 - s * 0.5, a1 + s * 0.5, 0.0, float(k["stepH"]), -0.4, float(en["depth"]) * 0.8, "concrete")
	var h := float(en["leaf"])
	var t := float(lf["t"]) * (1.0 if h > a0 else -1.0)  # opened inwards, just past the jamb
	_b(z, side, c, minf(h, h + t), maxf(h, h + t), 0.1, float(lf["top"]), -0.4, -0.4 - (a1 - a0), String(lf["colour"]), true)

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
	_b(z, side, c, a0 - 0.04, a1 + 0.04, y0 - 0.04, y1 + 0.04, 0.0, 0.04, "steel")
	_b(z, side, c, a0, a1, y0, y1, 0.0, 0.06, "signPlate")
	var labels := Depot6WallDetails.labels
	if not labels.has(z.zone_name):
		labels[z.zone_name] = []
	labels[z.zone_name].append({"pos": Vector3(c + 0.065, (y0 + y1) * 0.5, (a0 + a1) * 0.5), "yaw": PI * 0.5, "text": String(s["text"]), "size": s["size"], "pixel": s["pixel"]})
