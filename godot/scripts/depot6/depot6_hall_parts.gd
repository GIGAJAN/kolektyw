# Depot 6 hall interiors (#466): the floor props of the repair halls, built from boxes and 8-sided prisms into the hall's
# cell zone. Colours are palette.gd constant names (merged per zone and colour). Only the BIG props get a box collider
# (cover to hide behind); bottles, cans, scrap heaps, hoses and decals are visual only.
# A prop is a Dictionary {k, x, z, ax ("x"|"z" = its long side), l, d, h, r, col, ...}; numbers not given come from interiors.json "defs".
class_name Depot6HallParts
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const VISUAL := ["bottle", "heap", "cans", "hose", "pool"]
const STEEL := "STEEL_DARK"

# Footprint and top height: [Rect2 (x, z, w, d), top y] or [Rect2(), 0] for visual-only kinds.
static func footprint(p: Dictionary, defs: Dictionary, fl: float) -> Array:
	var k := String(p["k"])
	if VISUAL.has(k) or Depot6FoundryParts.VISUAL.has(k):
		return [Rect2(), 0.0]
	var q := dims(p, defs)
	var w: float = q["d"] if p.get("ax", "x") == "z" else q["l"]
	var dd: float = q["l"] if p.get("ax", "x") == "z" else q["d"]
	return [Rect2(float(p["x"]) - w / 2.0, float(p["z"]) - dd / 2.0, w, dd), fl + float(q["h"])]

static func dims(p: Dictionary, defs: Dictionary) -> Dictionary:
	var q: Dictionary = (defs.get(String(p["k"]), {}) as Dictionary).duplicate()
	for key in ["l", "d", "h", "r"]:
		if p.has(key):
			q[key] = p[key]
	if q.has("r"):  # round things: footprint = diameter
		q["l"] = float(q["r"]) * 2.0
		q["d"] = float(q["r"]) * 2.0
	return q

# (a along the long side, c across) -> world x, z
static func at(p: Dictionary, a: float, c: float) -> Vector2:
	var x := float(p["x"])
	var z := float(p["z"])
	return Vector2(x + c, z + a) if p.get("ax", "x") == "z" else Vector2(x + a, z + c)

# A box in the prop's own frame.
static func ab(zone: Depot6Zone, p: Dictionary, a0: float, a1: float, c0: float, c1: float, y0: float, y1: float, pal: String) -> void:
	var u := at(p, a0, c0)
	var v := at(p, a1, c1)
	zone.merge.box(minf(u.x, v.x), maxf(u.x, v.x), y0, y1, minf(u.y, v.y), maxf(u.y, v.y), pal)

static func solid(zone: Depot6Zone, p: Dictionary, a0: float, a1: float, c0: float, c1: float, y0: float, y1: float) -> void:
	var u := at(p, a0, c0)
	var v := at(p, a1, c1)
	zone.collider(minf(u.x, v.x), maxf(u.x, v.x), y0, y1, minf(u.y, v.y), maxf(u.y, v.y))

# Photo look of the props (#499, #648): parts, paints and numbers live in data/obj_sheets.json, see depot6_prop_photo.gd.
static func part(kind: String, key: String) -> int:
	return Depot6PropPhoto.part(String(Depot6PropPhoto.cfg()["kinds"][kind][key]))

# Stable pick 0..n-1 from a prop's position (the same prop always looks the same).
static func pick(p: Dictionary, n: int) -> int:
	var a := roundi(float(p["x"]) * 10.0)
	var c := roundi(float(p["z"]) * 10.0)
	return absi(((a * 73856093) ^ (c * 19349663)) * 1274126177 >> 7) % n

# Textured box in the prop's own frame: long faces, end faces, top (part numbers).
static func abt(zone: Depot6Zone, p: Dictionary, a0: float, a1: float, c0: float, c1: float, y0: float, y1: float, long_r: int, end_r: int, top_r: int) -> void:
	var pts := PackedVector2Array([at(p, a0, c0), at(p, a1, c0), at(p, a1, c1), at(p, a0, c1)])
	var sides: Array = [long_r, end_r, long_r, end_r]  # edges 0 and 2 run along the prop's long axis
	zone.merge.prism_uv(pts, y0, y1, sides, top_r, Vector2(1, 0) if p.get("ax", "x") == "x" else Vector2(0, 1))

# Textured standing prism (drum): the face runs once round, lid on top.
static func cylt(zone: Depot6Zone, cx: float, cz: float, y0: float, y1: float, r: float, side_r: int, top_r: int, sides := 8) -> void:
	var pts := PackedVector2Array()
	for i in sides:
		var a := TAU * i / sides
		pts.append(Vector2(cx + cos(a) * r, cz + sin(a) * r))
	zone.merge.prism_uv(pts, y0, y1, [side_r], top_r, Vector2(1, 0), true)

# Textured wheel disc (see disc()).
static func disct(zone: Depot6Zone, cx: float, cy: float, cz: float, norm: String, r: float, t: float, tread_r: int, cap_r: int) -> void:
	var prof := PackedVector2Array()
	for i in 8:
		var a := TAU * i / 8.0
		prof.append(Vector2((cz if norm == "x" else cx) + cos(a) * r, cy + sin(a) * r))
	zone.merge.extrude_uv(prof, norm, (cx if norm == "x" else cz) - t / 2.0, (cx if norm == "x" else cz) + t / 2.0, tread_r, cap_r)

# Standing prism (drum, bottle, can).
static func cyl(zone: Depot6Zone, cx: float, cz: float, y0: float, y1: float, r: float, pal: String, sides := 8) -> void:
	var pts := PackedVector2Array()
	for i in sides:
		var a := TAU * i / sides
		pts.append(Vector2(cx + cos(a) * r, cz + sin(a) * r))
	zone.merge.prism(pts, y0, y1, pal)

# A wheel disc whose axle runs along `norm` ("x"|"z").
static func disc(zone: Depot6Zone, cx: float, cy: float, cz: float, norm: String, r: float, t: float, pal: String) -> void:
	var prof := PackedVector2Array()
	for i in 8:
		var a := TAU * i / 8.0
		prof.append(Vector2((cz if norm == "x" else cx) + cos(a) * r, cy + sin(a) * r))
	zone.merge.extrude(prof, norm, (cx if norm == "x" else cz) - t / 2.0, (cx if norm == "x" else cz) + t / 2.0, pal)

# Two wheels on an axle lying on the floor; axle along `norm`.
static func wheelset(zone: Depot6Zone, cx: float, cz: float, norm: String, half: float, r: float, fl: float) -> void:
	var u := Vector2(1, 0) if norm == "x" else Vector2(0, 1)
	var yc := fl + r
	for s in [-1.0, 1.0]:
		var c: Vector2 = Vector2(cx, cz) + u * (half - 0.12) * s
		disct(zone, c.x, yc, c.y, norm, r, 0.12, part("wheelset", "tread"), part("wheelset", "face"))
		disct(zone, c.x, yc, c.y, norm, r * 0.45, 0.2, part("wheelset", "hub"), part("wheelset", "hub"))
	var a := Vector2(cx, cz) - u * half
	var b := Vector2(cx, cz) + u * half
	var x0 := minf(a.x, b.x) - (0.0 if norm == "x" else 0.07)
	var x1 := maxf(a.x, b.x) + (0.0 if norm == "x" else 0.07)
	var z0 := minf(a.y, b.y) - (0.0 if norm == "z" else 0.07)
	var z1 := maxf(a.y, b.y) + (0.0 if norm == "z" else 0.07)
	var ar := part("wheelset", "axle")
	zone.merge.prism_uv(PackedVector2Array([Vector2(x0, z0), Vector2(x1, z0), Vector2(x1, z1), Vector2(x0, z1)]), yc - 0.07, yc + 0.07, [ar], ar, u)

static func make(zone: Depot6Zone, p: Dictionary, defs: Dictionary, fl: float) -> void:
	var k := String(p["k"])
	var q := dims(p, defs)
	var x := float(p["x"])
	var z := float(p["z"])
	var l := float(q.get("l", 1.0))
	var d := float(q.get("d", 1.0))
	var h := float(q.get("h", 1.0))
	var col := String(p.get("col", "STEEL_DARK"))
	var hl := l / 2.0
	var hd := d / 2.0
	var mg := zone.merge
	mg.prop_seed = float(pick(p, 997)) / 997.0
	mg.prop_floor = fl
	mg.prop_family = Depot6PropPhoto.paint_of(k, String(p.get("col", "")), mg.prop_seed)
	match k:
		"bench":
			var fr := part("bench", "frame")  # legs, a low shelf, the top, a vice and a crate
			for s in [-1.0, 1.0]:
				abt(zone, p, s * (hl - 0.08) - 0.04, s * (hl - 0.08) + 0.04, -hd + 0.05, hd - 0.05, fl, fl + h - 0.08, fr, fr, part("bench", "frameTop"))
			abt(zone, p, -hl, hl, -hd, hd, fl + h - 0.08, fl + h, part("bench", "worktopSide"), part("bench", "worktopSide"), part("bench", "top"))
			abt(zone, p, -hl + 0.1, hl - 0.1, -hd + 0.08, hd - 0.08, fl + 0.25, fl + 0.3, part("bench", "lowShelf"), part("bench", "lowShelf"), part("bench", "lowShelf"))
			abt(zone, p, hl - 0.4, hl - 0.2, -0.1, 0.1, fl + h, fl + h + 0.16, part("bench", "vice"), part("bench", "vice"), part("bench", "vice"))
			abt(zone, p, -0.4, 0.1, -hd + 0.1, hd - 0.1, fl + h, fl + h + 0.22, part("bench", "crate"), part("bench", "crate"), part("bench", "crate"))
			solid(zone, p, -hl, hl, -hd, hd, fl, fl + h)
		"shelf":  # steel frame, steel-sheet levels (#477: boards read as brick); "cans" = a list of palette colours for rows of paint cans
			var lv := int(q.get("levels", 3))
			var up := part("shelf", "upright")
			var board := part("shelf", "board")
			for sa in [-1.0, 1.0]:
				for sc in [-1.0, 1.0]:
					abt(zone, p, sa * (hl - 0.03) - 0.03, sa * (hl - 0.03) + 0.03, sc * (hd - 0.03) - 0.03, sc * (hd - 0.03) + 0.03, fl, fl + h, up, up, part("shelf", "uprightTop"))
			for i in lv:
				var y := fl + 0.2 + (h - 0.3) * float(i) / float(maxi(lv - 1, 1))
				abt(zone, p, -hl, hl, -hd, hd, y, y + 0.05, part("shelf", "boardSide"), part("shelf", "boardSide"), board)
				if p.has("cans"):
					cans_row(zone, p, -hl + 0.2, hl - 0.2, 0.0, y + 0.05, p["cans"], 0.24)
				elif i % 2 == 0:
					var wr := part("shelf", "crate")
					abt(zone, p, -hl + 0.2, -hl + 0.7 + 0.2 * float(i), -hd + 0.07, hd - 0.07, y + 0.05, y + 0.35, wr, wr, wr)
			solid(zone, p, -hl, hl, -hd, hd, fl, fl + h)
		"drum":
			var r := float(q.get("r", 0.3))
			cylt(zone, x, z, fl, fl + h, r, part("drum", "side"), part("drum", "lid"))
			var hoop := part("drum", "hoop")
			cylt(zone, x, z, fl + h * 0.3, fl + h * 0.3 + 0.05, r + 0.015, hoop, hoop)
			cylt(zone, x, z, fl + h * 0.7, fl + h * 0.7 + 0.05, r + 0.015, hoop, hoop)
			zone.collider(x - r, x + r, fl, fl + h, z - r, z + r)
		"hall_lathe", "press", "press_big", "sheetstack", "drill_bench", "wheel_lathe", "wheel_press", "hall_wheelset":  # baked real shapes (#609, tools/depot_machines_shapes.py; plain "lathe" is the small one of the yard shed); "piece" = which variant
			# The operator stands on the +z side, or +x with ax "z"; "flip" is a half turn: -z, or -x.
			var turned: bool = p.get("ax", "x") == "z"
			var s := -1.0 if p.get("flip", false) else 1.0
			Depot6Shapes.place(zone, "machines", String(p.get("piece", k.trim_prefix("hall_"))), {"o": at(p, (hl if turned else -hl) * s, -hd * s), "vv": (Vector2(1, 0) if turned else Vector2(0, 1)) * s, "fy": fl})
			var low := float(q.get("top", h))  # a bench: its box ends at the top, the machine standing on it has a box of its own
			solid(zone, p, -hl, hl, -hd, hd, fl, fl + low)
			if q.has("on"):  # x, z = its middle from the back left corner, as the operator sees it
				var on: Dictionary = q["on"]
				var a := (float(on["x"]) - hl) * s * (-1.0 if turned else 1.0)
				var c := (float(on["z"]) - hd) * s
				solid(zone, p, a - float(on["l"]) / 2.0, a + float(on["l"]) / 2.0, c - float(on["d"]) / 2.0, c + float(on["d"]) / 2.0, fl + low, fl + h)
		"bottle":  # n gas bottles in a row, visual only
			for i in int(p.get("n", 1)):
				var c := at(p, float(i) * 0.26, 0.0)
				mg.prop_seed = fposmod(mg.prop_seed + 0.381, 1.0)
				cylt(zone, c.x, c.y, fl, fl + 1.25, 0.1, part("bottle", "body"), part("bottle", "body"))
				cylt(zone, c.x, c.y, fl + 1.25, fl + 1.4, 0.05, part("bottle", "neck"), part("bottle", "neck"))
		"cart":  # welding cart: platform, two bottles, a back frame, two wheels
			var cp := part("cart", "plain")
			var cw := part("cart", "wheel")
			abt(zone, p, -hl, hl, -hd, hd, fl + 0.22, fl + 0.3, cp, cp, cp)
			abt(zone, p, -hl, -hl + 0.05, -hd, hd, fl + 0.3, fl + 1.3, cp, part("cart", "frame"), cp)  # the wide faces are its "ends"
			for s in [-0.2, 0.2]:
				var c := at(p, s, 0.0)
				mg.prop_family = "rolling_green" if s < 0.0 else "gallery_cabinet"  # oxygen and acetylene are never the same colour
				cylt(zone, c.x, c.y, fl + 0.3, fl + 1.45, 0.1, part("cart", "bottle"), part("cart", "bottle"))
			abt(zone, p, -0.15, 0.15, hd, hd + 0.04, fl + 0.05, fl + 0.4, cw, cw, cw)
			abt(zone, p, -0.15, 0.15, -hd - 0.04, -hd, fl + 0.05, fl + 0.4, cw, cw, cw)
			solid(zone, p, -hl, hl, -hd, hd, fl, fl + 1.0)
		"wheelset":  # a removed wheelset lying on the floor; its axle runs along ax
			wheelset(zone, x, z, String(p.get("ax", "x")), hl, h / 2.0, fl)
			solid(zone, p, -hl, hl, -hd, hd, fl, fl + h)
		"bogie":  # a removed bogie: two side frames and two wheelsets across them
			var norm := "z" if p.get("ax", "x") == "x" else "x"
			for s in [-1.0, 1.0]:
				var bg := part("bogie", "grime")
				abt(zone, p, -hl, hl, s * (hd - 0.12) - 0.09, s * (hd - 0.12) + 0.09, fl + h * 0.45, fl + h * 0.8, part("bogie", "side"), bg, bg)
				var c := at(p, s * (hl - 0.5), 0.0)
				wheelset(zone, c.x, c.y, norm, hd - 0.05, 0.38, fl)
			var bb := part("bogie", "grime")
			abt(zone, p, -0.15, 0.15, -hd + 0.1, hd - 0.1, fl + h * 0.5, fl + h * 0.7, bb, bb, bb)
			solid(zone, p, -hl, hl, -hd, hd, fl, fl + h * 0.85)
		"jack":  # lifting jack: base plate, tall column, head and a lever
			var jb := part("jack", "base")
			var jc := part("jack", "column")
			var jh := part("jack", "head")
			abt(zone, p, -hl, hl, -hd, hd, fl, fl + 0.12, jb, jb, jb)
			abt(zone, p, -0.17, 0.17, -0.17, 0.17, fl + 0.12, fl + h, jc, jc, jh)
			abt(zone, p, -0.24, 0.24, -0.24, 0.24, fl + h, fl + h + 0.12, jh, jh, jh)
			abt(zone, p, 0.17, 0.75, -0.04, 0.04, fl + 0.6, fl + 0.68, jh, jh, jh)
			solid(zone, p, -hl, hl, -hd, hd, fl, fl + 0.12)
			solid(zone, p, -0.2, 0.2, -0.2, 0.2, fl, fl + h)
		"trestle":
			for s in [-1.0, 1.0]:
				var tp := part("trestle", "plain")  # the legs' wide faces are across the prop, so they are the "ends"
				abt(zone, p, s * (hl - 0.1) - 0.05, s * (hl - 0.1) + 0.05, -hd, hd, fl, fl + h - 0.12, tp, part("trestle", "leg"), tp)
			var tw := part("trestle", "beam")
			abt(zone, p, -hl, hl, -hd + 0.03, hd - 0.03, fl + h - 0.12, fl + h, tw, tw, tw)
			solid(zone, p, -hl, hl, -hd, hd, fl, fl + h)
		"sandbox":  # sand box for the loco: boxy chest with a lid and a handle
			var sc := part("sandbox", "chest")
			var sr := part("sandbox", "rim")
			abt(zone, p, -hl, hl, -hd, hd, fl, fl + h, sc, sc, part("sandbox", "top"))
			abt(zone, p, -hl - 0.03, hl + 0.03, -hd - 0.03, hd + 0.03, fl + h, fl + h + 0.06, sr, sr, sr)
			abt(zone, p, -0.2, 0.2, hd, hd + 0.04, fl + h * 0.4 - 0.02, fl + h * 0.4 + 0.03, sr, sr, sr)  # where the picture paints its hasp
			solid(zone, p, -hl, hl, -hd, hd, fl, fl + h)
		"trolley":  # tool trolley: cabinet with drawer lines and a top tray
			var tc := part("trolley", "cabinet")
			var tt := part("trolley", "top")
			var tg := part("trolley", "grime")
			abt(zone, p, -hl, hl, -hd, hd, fl + 0.12, fl + h, tc, tc, tt)
			abt(zone, p, -hl, hl, -hd + 0.03, hd - 0.03, fl + h, fl + h + 0.05, tt, tt, tt)
			for i in 3:
				var y := fl + 0.3 + 0.18 * float(i)
				abt(zone, p, -hl + 0.04, hl - 0.04, hd, hd + 0.015, y, y + 0.03, tg, tg, tg)
			abt(zone, p, -hl + 0.05, hl - 0.05, -hd + 0.05, hd - 0.05, fl, fl + 0.12, tg, tg, tg)
			solid(zone, p, -hl, hl, -hd, hd, fl, fl + h)
		"compressor":  # air tank lying on legs plus a motor box
			var cr := part("compressor", "tank")
			var cm := part("compressor", "motor")
			var cpl := part("compressor", "plain")
			var cg := part("compressor", "grime")
			abt(zone, p, -hl, hl - 0.3, -hd + 0.1, hd - 0.1, fl + 0.3, fl + 0.3 + d - 0.2, cr, cpl, cpl)
			abt(zone, p, hl - 0.3, hl, -hd + 0.05, hd - 0.05, fl + 0.1, fl + 0.7, cm, cm, cg)
			for s in [-0.7, 0.2]:
				abt(zone, p, s * hl - 0.04, s * hl + 0.04, -hd + 0.05, hd - 0.05, fl, fl + 0.3, cpl, cpl, cpl)
			solid(zone, p, -hl, hl, -hd, hd, fl, fl + h)
		"stepladder":  # painter's A-frame ladder, drawn as two frames with steps
			for sc in [-1.0, 1.0]:
				var sw := part("stepladder", "wood")
				abt(zone, p, -hl, hl, sc * hd - 0.025, sc * hd + 0.025, fl, fl + h, part("stepladder", "frame"), sw, sw)
			var rw := part("stepladder", "wood")
			for i in 5:
				var y := fl + 0.3 + 0.3 * float(i)
				abt(zone, p, -hl + 0.03, hl - 0.03, -hd, hd, y, y + 0.04, rw, rw, rw)
			solid(zone, p, -hl, hl, -hd, hd, fl, fl + h)
		"pallet":  # wooden pallet with a stack of paint cans or a crate
			var ps := part("pallet", "side")
			var pt := part("pallet", "top")
			abt(zone, p, -hl, hl, -hd, hd, fl, fl + 0.14, ps, ps, pt)
			if p.has("cans"):
				for j in int(p.get("rows", 3)):
					cans_row(zone, p, -hl + 0.15, hl - 0.15, -hd + 0.15 + (d - 0.3) * float(j) / 2.0, fl + 0.14, p["cans"], 0.3)
			else:
				var pw := part("pallet", "wood")
				abt(zone, p, -hl + 0.05, hl - 0.05, -hd + 0.05, hd - 0.05, fl + 0.14, fl + h, pw, pw, pt)
			solid(zone, p, -hl, hl, -hd, hd, fl, fl + h)
		"heap":  # scrap heap: a few tumbled boxes, deterministic by position
			var rng := RandomNumberGenerator.new()
			rng.seed = int(x * 100.0) * 31 + int(z * 100.0)
			var r := float(p.get("r", 0.6))
			for i in int(p.get("n", 6)):
				var cx := x + rng.randf_range(-r, r)
				var cz := z + rng.randf_range(-r, r)
				var s := rng.randf_range(0.15, 0.4)
				var y0 := fl + (0.0 if i < 3 else 0.2)
				var rng_h := rng.randf_range(0.15, 0.45)
				var jk := part("heap", "piece")
				mg.prop_seed = fposmod(mg.prop_seed + 0.381, 1.0)
				mg.prism_uv(PackedVector2Array([Vector2(cx - s, cz - s * 0.7), Vector2(cx + s, cz - s * 0.7), Vector2(cx + s, cz + s * 0.7), Vector2(cx - s, cz + s * 0.7)]), y0, y0 + rng_h, [jk], jk, Vector2(1, 0))
		"cans":  # one free row of paint cans on the floor / a surface at y
			cans_row(zone, p, 0.0, float(p.get("len", 1.0)), 0.0, float(p.get("y", fl)), p["cols"], 0.26)
		"hose":  # flat dark strip along points [[x, z], ...]
			var pts: Array = p["pts"]
			for i in pts.size() - 1:
				var poly := strip_poly(pts[i], pts[i + 1], 0.06)
				mg.prism_uv(poly, fl, fl + 0.05, [part("hose", "piece")], part("hose", "piece"), poly[1] - poly[0])
		"pool":  # darker stain on the floor under a lamp
			var hs := float(p.get("r", 1.2))
			mg.prism_uv(PackedVector2Array([Vector2(x - hs, z - hs), Vector2(x + hs, z - hs), Vector2(x + hs, z + hs), Vector2(x - hs, z + hs)]), fl, fl + 0.012, [part("pool", "piece")], part("pool", "piece"), Vector2(1, 0))
		_:  # foundry and compressor house kinds (#506)
			Depot6FoundryParts.make(zone, p, defs, fl)
	mg.prop_seed = -1.0
	mg.prop_floor = INF
	mg.prop_family = ""

static func strip_poly(a: Array, b: Array, w: float) -> PackedVector2Array:
	var pa := Vector2(float(a[0]), float(a[1]))
	var pb := Vector2(float(b[0]), float(b[1]))
	var s := (pb - pa).orthogonal().normalized() * (w / 2.0)
	return PackedVector2Array([pa + s, pb + s, pb - s, pa - s])

# A row of small cans from a to b along the prop's axis, at across-offset c, standing on y.
static func cans_row(zone: Depot6Zone, p: Dictionary, a0: float, a1: float, c: float, y: float, cols: Array, step: float) -> void:
	var n := maxi(1, int((a1 - a0) / step))
	for i in n:
		var w := at(p, a0 + step * (float(i) + 0.5), c)
		zone.merge.prop_seed = -1.0  # every can is its own
		zone.merge.prop_family = Depot6PropPhoto.paint_of("cans", String(cols[i % cols.size()]), 0.0)
		cylt(zone, w.x, w.y, y, y + 0.2, 0.08, part("cans", "can"), part("cans", "can"), 6)
