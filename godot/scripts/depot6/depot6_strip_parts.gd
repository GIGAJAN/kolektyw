# Depot 6 stage 6c part B2 (#507): the pieces inside the canteen + baths (stolowka) and the material store (magMat), drawn from
# boxes and 8/10-sided cylinders in a prop's own frame like depot6_office_parts.gd: c = {z, o, uv, vv, fy, cols}
# (u along the width, v from the back to the front, y up). Big things get ONE box collider, small ones are visual only.
# The desk and the steel shelf are the office's (depot6_office_parts.gd). Sizes come from "kinds" in data/depot6/strip.json.
class_name Depot6StripParts
extends RefCounted

const OP := preload("res://scripts/depot6/depot6_office_parts.gd")

static func make(c: Dictionary, kind: String, p: Dictionary, k: Dictionary, rng: RandomNumberGenerator) -> void:
	var w := float(p.get("w", k["w"]))
	var d := float(p.get("d", k["d"]))
	var h := float(p.get("h", k["h"]))
	match kind:
		"ctable": _ctable(c, w, d, h, rng)
		"kettle": _kettle(c, w, d)
		"range": _range(c, w, d, h)
		"sink": _sink(c, w, d, h)
		"potshelf": _potshelf(c, w, d, h)
		"menu": _menu(c, w, rng)
		"locker": _locker(c, w, d, h)
		"lbench": _lbench(c, w, d, h)
		"shower": _shower(c, w)
		"drain": _drain(c, w, d, float(p.get("lift", 0.0)))
		"rack": _rack(c, w, d, h, rng, bool(p.get("photo", false)))
		"crate": _crate(c, w, d, h, bool(p.get("photo", false)))
		"wagonik": _wagonik(c, w, d, bool(p.get("photo", false)))
		"kartoteka": _kartoteka(c, w, d, h)
		_: OP.make(c, kind, p, k, rng)  # desk, shelf

# An upright cylinder (n sides) at (uc, vc) in the prop's frame, y0..y1 above the floor. Visual only.
static func _cyl(c: Dictionary, uc: float, vc: float, r: float, y0: float, y1: float, col: String, n := 8) -> void:
	var cen: Vector2 = (c["o"] as Vector2) + (c["uv"] as Vector2) * uc + (c["vv"] as Vector2) * vc
	var pts := PackedVector2Array()
	for i in n:
		var a := TAU * (float(i) + 0.5) / n
		pts.append(cen + Vector2(cos(a), sin(a)) * r)
	var fy := float(c["fy"])
	(c["z"] as Depot6Zone).merge.prism(pts, fy + y0, fy + y1, (c["z"] as Depot6Zone).palette_name(col))

# --- canteen -------------------------------------------------------------------------------------------------------

# Dining table with a bench along each long side, one collider for the lot.
static func _ctable(c: Dictionary, w: float, d: float, h: float, rng: RandomNumberGenerator) -> void:
	var v0 := d * 0.5 - 0.4
	var v1 := d * 0.5 + 0.4
	OP._b(c, 0.0, w, v0, v1, h - 0.05, h, "varnishLight")
	for lu in [0.08, w - 0.16]:
		OP._b(c, lu, lu + 0.08, v0 + 0.05, v1 - 0.05, 0.0, h - 0.05, "steel")
	for bv in [v0 - 0.4, v1 + 0.1]:
		OP._b(c, 0.05, w - 0.05, bv, bv + 0.3, 0.4, 0.45, "wood")
		for lu in [0.2, w - 0.28]:
			OP._b(c, lu, lu + 0.08, bv + 0.05, bv + 0.25, 0.0, 0.4, "steel")
	for i in 3:  # a few aluminium bowls, one left on the table
		if rng.randf() < 0.75:
			var u := 0.2 + (w - 0.6) * float(i) / 2.0 + rng.randf_range(-0.05, 0.05)
			OP._b(c, u, u + 0.2, d * 0.5 - 0.1, d * 0.5 + 0.1, h, h + 0.05, "alu")
	OP._col(c, 0.0, w, v0 - 0.4, v1 + 0.4, h)

# Big cooking kettle (kocioł): tiled base, aluminium drum, lid with a knob, a tap at the front.
static func _kettle(c: Dictionary, w: float, d: float) -> void:
	OP._b(c, 0.05, w - 0.05, 0.05, d - 0.05, 0.0, 0.3, "tile")
	_cyl(c, w * 0.5, d * 0.5, 0.45, 0.3, 1.2, "alu", 10)
	_cyl(c, w * 0.5, d * 0.5, 0.4, 1.2, 1.26, "steel", 10)
	OP._b(c, w * 0.5 - 0.04, w * 0.5 + 0.04, d * 0.5 - 0.04, d * 0.5 + 0.04, 1.26, 1.34, "sootBlack")
	OP._b(c, w * 0.5 - 0.03, w * 0.5 + 0.03, d - 0.12, d - 0.03, 0.4, 0.5, "copper")  # tap
	OP._col(c, 0.05, w - 0.05, 0.05, d - 0.05, 1.3)

# Long stove range: steel body, four black hot plates, oven doors, a hood high above the plates.
static func _range(c: Dictionary, w: float, d: float, h: float) -> void:
	OP._b(c, 0.0, w, 0.0, d, 0.0, h, "steel")
	for i in 4:
		var u := 0.15 + (w - 0.3) * float(i) / 4.0
		OP._b(c, u, u + (w - 0.3) / 4.0 - 0.1, 0.12, d - 0.12, h, h + 0.03, "sootBlack")
		OP._b(c, u + 0.05, u + (w - 0.3) / 4.0 - 0.15, d, d + 0.015, 0.15, 0.55, "sootBlack")  # oven door
	OP._b(c, 0.0, w, 0.0, 0.05, h + 0.03, 1.95, "steel")  # splashback
	OP._b(c, 0.0, w, 0.0, d * 0.8, 1.95, 2.15, "steel")  # hood
	OP._col(c, 0.0, w, 0.0, d, h)

static func _sink(c: Dictionary, w: float, d: float, h: float) -> void:
	OP._b(c, 0.0, w, 0.0, d, 0.0, h - 0.08, "steel")
	OP._b(c, -0.02, w + 0.02, -0.02, d + 0.02, h - 0.08, h, "alu")
	OP._b(c, 0.1, w - 0.1, 0.08, d - 0.08, h, h + 0.01, "coal")  # the basin, dark
	OP._b(c, w * 0.5 - 0.02, w * 0.5 + 0.02, 0.03, 0.07, h, h + 0.3, "copper")  # tap riser
	OP._b(c, w * 0.5 - 0.02, w * 0.5 + 0.02, 0.03, 0.18, h + 0.28, h + 0.32, "copper")
	OP._col(c, 0.0, w, 0.0, d, h)

# Steel shelf unit with aluminium pots and lids.
static func _potshelf(c: Dictionary, w: float, d: float, h: float) -> void:
	for lu in [0.0, w - 0.04]:
		OP._b(c, lu, lu + 0.04, 0.0, d, 0.0, h, "steel")
	for y in [0.5, 1.05, 1.6]:
		OP._b(c, 0.04, w - 0.04, 0.0, d, y, y + 0.03, "steel")
		for i in 2:
			var u := w * (0.3 + 0.4 * float(i))
			_cyl(c, u, d * 0.5, 0.12, y + 0.03, y + 0.27, "alu")
			_cyl(c, u, d * 0.5, 0.12, y + 0.27, y + 0.3, "steel")
	OP._col(c, 0.0, w, 0.0, d, h)

# Menu board on the wall: dark board in a wooden frame, a few chalk lines, no real text.
static func _menu(c: Dictionary, w: float, rng: RandomNumberGenerator) -> void:
	OP._b(c, 0.0, w, 0.0, 0.03, 1.0, 1.9, "woodDark")
	OP._b(c, 0.04, w - 0.04, 0.03, 0.04, 1.04, 1.86, "guardDark")
	for i in 6:
		var y := 1.75 - 0.12 * float(i)
		OP._b(c, 0.1, 0.1 + rng.randf_range(0.4, w - 0.35), 0.04, 0.045, y, y + 0.02, "paper")

# --- baths ---------------------------------------------------------------------------------------------------------

# Bank of steel lockers (guard-green), a door line and vent slots on every locker.
static func _locker(c: Dictionary, w: float, d: float, h: float) -> void:
	OP._b(c, 0.0, w, 0.0, d, 0.0, h, "guard")
	var n := maxi(1, roundi(w / 0.4))
	for i in n:
		var u0 := w * float(i) / n
		OP._b(c, u0, u0 + 0.015, d, d + 0.012, 0.05, h - 0.05, "guardDark")
		OP._b(c, u0 + 0.06, u0 + w / n - 0.06, d, d + 0.012, h - 0.25, h - 0.2, "sootBlack")  # vent
		OP._b(c, u0 + w / n - 0.1, u0 + w / n - 0.07, d, d + 0.03, 0.9, 1.0, "steel")  # handle
	OP._col(c, 0.0, w, 0.0, d, h)

static func _lbench(c: Dictionary, w: float, d: float, h: float) -> void:
	OP._b(c, 0.0, w, 0.0, d, h - 0.05, h, "wood")
	for lu in [0.1, w - 0.18]:
		OP._b(c, lu, lu + 0.08, 0.05, d - 0.05, 0.0, h - 0.05, "steel")
	OP._col(c, 0.0, w, 0.0, d, h)

# Open shower on the wall: a pipe up the tile, a bent arm and a head, a valve. Visual only.
static func _shower(c: Dictionary, w: float) -> void:
	OP._b(c, w * 0.5 - 0.02, w * 0.5 + 0.02, 0.0, 0.04, 0.0, 2.0, "steel")
	OP._b(c, w * 0.5 - 0.02, w * 0.5 + 0.02, 0.0, 0.22, 1.98, 2.02, "steel")
	OP._b(c, w * 0.5 - 0.08, w * 0.5 + 0.08, 0.14, 0.3, 1.93, 1.98, "alu")  # head
	OP._b(c, w * 0.5 - 0.05, w * 0.5 + 0.05, 0.0, 0.1, 1.2, 1.28, "copper")  # valve

# lift = how far the floor's skin lies above the floor level the drain is counted from.
static func _drain(c: Dictionary, w: float, d: float, lift: float) -> void:
	var y := lift + 0.015
	OP._b(c, 0.0, w, 0.0, d, 0.0, y, "sootBlack")
	for i in 4:
		OP._b(c, 0.06 + i * (w - 0.12) / 4.0, 0.06 + i * (w - 0.12) / 4.0 + 0.05, 0.04, d - 0.04, y, y + 0.005, "steel")

# --- material store ------------------------------------------------------------------------------------------------

# Colours of the store's racks, goods and crates; with "photo": true on a prop in strip.json they are parts of data/obj_sheets.json
# instead (#869). The switch sits on each prop, not in "kinds": the workshop strip borrows those kinds and keeps the plain look.
const RACK_PLAIN := {"post": "steel", "board": "steel", "wood": "wood", "woodDark": "woodDark", "carton": "rust", "ring": "steel", "ringTop": "alu", "coil": "copper"}

static func rack_look(photo: bool) -> Dictionary:
	if not photo:
		return RACK_PLAIN
	var out: Dictionary = (Depot6PropPhoto.cfg()["kinds"]["storeRack"] as Dictionary).duplicate()
	for key: String in out:
		out[key] = "prop:" + String(out[key])
	return out

# Steel rack: four uprights, shelf boards, and on every shelf a few boxes, bearings (rings of steel) and copper coils.
# The goods come from the room's shared rng: one call more or less changes every later rack, so the look must never use it
# (a photo piece takes its wear from its own place, Depot6Merge._piece).
static func _rack(c: Dictionary, w: float, d: float, h: float, rng: RandomNumberGenerator, photo := false) -> void:
	var look := rack_look(photo)
	var merge := (c["z"] as Depot6Zone).merge
	if photo:
		merge.prop_floor = float(c["fy"])  # rust and dirt climb from here
	for lu in [0.0, w - 0.06]:
		for lv in [0.0, d - 0.06]:
			OP._b(c, lu, lu + 0.06, lv, lv + 0.06, 0.0, h, look["post"])
	var n := 3 if h < 2.0 else 4
	var step := (h - 0.2) / float(n)
	for i in n + 1:
		var y := 0.15 + step * float(i)
		OP._b(c, 0.0, w, 0.0, d, y, y + 0.04, look["board"])
		if i == n:
			break
		var u := 0.12
		var room := step - 0.12
		while u < w - 0.3:
			var kind := rng.randi() % 4
			var iw := rng.randf_range(0.2, 0.4)
			var ih := minf(rng.randf_range(0.15, 0.4), room)
			match kind:
				0:
					OP._b(c, u, u + iw, 0.1, d - 0.08, y + 0.04, y + 0.04 + ih, look["wood"] if rng.randf() < 0.6 else look["woodDark"])
				1:
					OP._b(c, u, u + iw, 0.1, d - 0.08, y + 0.04, y + 0.04 + minf(ih, 0.25), look["carton"])
				2:  # bearings: two flat steel rings stacked
					_cyl(c, u + 0.12, d * 0.5, 0.11, y + 0.04, y + 0.1, look["ring"])
					_cyl(c, u + 0.12, d * 0.5, 0.09, y + 0.1, y + 0.16, look["ringTop"])
					iw = 0.26
				_:  # copper wire coil
					_cyl(c, u + 0.15, d * 0.5, 0.15, y + 0.04, y + 0.04 + minf(ih, 0.22), look["coil"])
					iw = 0.32
			u += iw + rng.randf_range(0.05, 0.15)
	merge.prop_floor = INF
	OP._col(c, 0.0, w, 0.0, d, h)

# Wooden crate: plank body, corner posts and a lid cross. One collider.
static func _crate(c: Dictionary, w: float, d: float, h: float, photo := false) -> void:
	var look := rack_look(photo)
	var merge := (c["z"] as Depot6Zone).merge
	if photo:
		merge.prop_floor = float(c["fy"])
	OP._b(c, 0.0, w, 0.0, d, 0.0, h, look["wood"])
	for lu in [0.0, w - 0.06]:
		for lv in [0.0, d - 0.06]:
			OP._b(c, lu - 0.01, lu + 0.07, lv - 0.01, lv + 0.07, 0.0, h, look["woodDark"])
	OP._b(c, 0.0, w, d * 0.5 - 0.04, d * 0.5 + 0.04, h, h + 0.01, look["woodDark"])
	merge.prop_floor = INF
	OP._col(c, 0.0, w, 0.0, d, h)

# Hand trolley (wagonik ręczny): flat bed on four small wheels, a push bar at the back, a load of two boxes (bed and load wear
# the photo look, wheels and bar do not; the bed takes the paler boards, the darker ones came out one even brown). The collider is the bed only, the bar is visual.
static func _wagonik(c: Dictionary, w: float, d: float, photo := false) -> void:
	var look := rack_look(photo)
	var merge := (c["z"] as Depot6Zone).merge
	if photo:
		merge.prop_floor = float(c["fy"])
	OP._b(c, 0.0, w, 0.0, d, 0.14, 0.19, look["wood"] if photo else "woodDark")
	merge.prop_floor = INF
	for u in [0.06, w - 0.14]:
		for v in [0.04, d - 0.12]:
			OP._b(c, u, u + 0.08, v, v + 0.08, 0.0, 0.14, "coal")
	for u in [0.08, w - 0.12]:
		OP._b(c, u, u + 0.04, 0.0, 0.04, 0.19, 0.9, "steel")  # bar uprights
	OP._b(c, 0.08, w - 0.08, 0.0, 0.04, 0.88, 0.92, "steel")  # push bar
	if photo:
		merge.prop_floor = float(c["fy"])
	OP._b(c, 0.3, 0.7, 0.15, 0.4, 0.19, 0.4, look["carton"])
	OP._b(c, 0.5, 0.85, 0.28, 0.5, 0.19, 0.34, look["wood"])
	merge.prop_floor = INF
	OP._col(c, 0.0, w, 0.0, d, 0.5)

# --- issue room ----------------------------------------------------------------------------------------------------

# Card-index cabinet (kartoteka): a grid of small drawers with brass pulls and paper label slots.
static func _kartoteka(c: Dictionary, w: float, d: float, h: float) -> void:
	OP._b(c, 0.0, w, 0.0, d, 0.0, h, "guard")
	for col in 3:
		for row in 5:
			var u0 := 0.04 + (w - 0.08) * float(col) / 3.0
			var y0 := 0.06 + (h - 0.12) * float(row) / 5.0
			OP._b(c, u0 + 0.01, u0 + (w - 0.08) / 3.0 - 0.01, d, d + 0.012, y0 + 0.01, y0 + (h - 0.12) / 5.0 - 0.01, "guardDark")
			OP._b(c, u0 + 0.07, u0 + 0.15, d + 0.012, d + 0.018, y0 + 0.16 * (h - 0.12) / 5.0, y0 + 0.4 * (h - 0.12) / 5.0, "paper")
			OP._b(c, u0 + 0.09, u0 + 0.13, d + 0.012, d + 0.03, y0 + 0.6 * (h - 0.12) / 5.0, y0 + 0.7 * (h - 0.12) / 5.0, "brassDark")
	OP._col(c, 0.0, w, 0.0, d, h)
