# Depot 6 stage 6c part B1 (#507): the pieces inside the garages (old small car, works van, engine block, tyre stack,
# canister, workbench), drawn from boxes in a prop's own frame like depot6_office_parts.gd: c = {z, o, uv, vv, fy, cols, axis}
# (u along the width, v from the back wall to the front, y up). Big things get ONE box collider, small ones are visual only.
class_name Depot6GarageParts
extends RefCounted

const OP := preload("res://scripts/depot6/depot6_office_parts.gd")
const SIDES := 8

# The same frame moved by (u, v), so a piece can be built from its own corner.
static func sub(c: Dictionary, u: float, v: float) -> Dictionary:
	var s := c.duplicate()  # "cols" stays the same array
	s["o"] = (c["o"] as Vector2) + (c["uv"] as Vector2) * u + (c["vv"] as Vector2) * v
	return s

static func with_axis(c: Dictionary) -> Dictionary:
	c["axis"] = "x" if absf((c["uv"] as Vector2).x) > 0.5 else "z"  # a wheel axle runs along the width
	return c

# A wheel (8-sided cylinder) with its axle across the car at u0..u1, centre at v, height r above the floor. Visual only.
static func _wheel(c: Dictionary, u0: float, u1: float, v: float, r: float, col: String) -> void:
	var p0: Vector2 = (c["o"] as Vector2) + (c["uv"] as Vector2) * u0 + (c["vv"] as Vector2) * v
	var p1: Vector2 = (c["o"] as Vector2) + (c["uv"] as Vector2) * u1 + (c["vv"] as Vector2) * v
	var along_x: bool = c["axis"] == "x"
	var cy := float(c["fy"]) + r
	var prof := PackedVector2Array()
	for i in SIDES:
		var a := TAU * (float(i) + 0.5) / SIDES
		var across: float = p0.y if along_x else p0.x  # the coordinate that is not the axle
		prof.append(Vector2(across + cos(a) * r, cy + sin(a) * r))
	var a0: float = minf(p0.x, p1.x) if along_x else minf(p0.y, p1.y)
	var a1: float = maxf(p0.x, p1.x) if along_x else maxf(p0.y, p1.y)
	(c["z"] as Depot6Zone).merge.extrude(prof, "x" if along_x else "z", a0, a1, (c["z"] as Depot6Zone).palette_name(col))

# Old small car: body, cabin with a dark glass band, four wheels (one may be missing, the corner on a brick).
static func car(c: Dictionary, w: float, l: float, paint: String, missing: int) -> void:
	OP._b(c, 0.0, w, 0.0, l, 0.25, 0.85, paint)
	OP._b(c, 0.12, w - 0.12, l * 0.28, l * 0.72, 0.85, 1.4, paint)
	OP._b(c, 0.1, w - 0.1, l * 0.3, l * 0.7, 0.95, 1.3, "glass")
	OP._b(c, 0.15, w - 0.15, l * 0.28 - 0.01, l * 0.72 + 0.01, 1.28, 1.4, paint)  # roof over the glass band
	OP._b(c, 0.05, w - 0.05, l, l + 0.04, 0.3, 0.5, "steel")  # bumper
	var i := 0
	for v in [0.6, l - 0.6]:
		for side in [0, 1]:
			var u0: float = 0.0 if side == 0 else w - 0.2
			if i == missing:
				OP._b(c, u0 + 0.02, u0 + 0.18, v - 0.12, v + 0.12, 0.0, 0.25, "brick")
			else:
				_wheel(c, u0, u0 + 0.2, v, 0.3, "coal")
			i += 1
	OP._col(c, 0.0, w, 0.0, l, 1.4)

# Old works van: box body behind a lower cab.
static func van(c: Dictionary, w: float, l: float, paint: String) -> void:
	OP._b(c, 0.0, w, 0.0, l * 0.68, 0.45, 2.1, paint)
	OP._b(c, 0.05, w - 0.05, l * 0.68, l, 0.45, 1.6, paint)
	OP._b(c, 0.1, w - 0.1, l * 0.74, l * 0.97, 1.2, 1.5, "glass")
	OP._b(c, 0.0, w, l, l + 0.05, 0.4, 0.6, "steel")  # bumper
	OP._b(c, 0.0, w, 0.0, 0.03, 0.55, 0.95, "woodDark")  # tail door panel
	for v in [0.9, l - 0.8]:
		_wheel(c, 0.0, 0.25, v, 0.38, "coal")
		_wheel(c, w - 0.25, w, v, 0.38, "coal")
	OP._col(c, 0.0, w, 0.0, l, 2.1)

static func engine(c: Dictionary, w: float, d: float) -> void:
	OP._b(c, 0.0, w, 0.0, d, 0.0, 0.15, "woodDark")  # pallet
	OP._b(c, 0.08, w - 0.08, 0.08, d - 0.08, 0.15, 0.62, "steel")
	OP._b(c, 0.12, w - 0.12, 0.12, d - 0.12, 0.62, 0.78, "rustBright")  # cylinder head
	OP._b(c, w * 0.5 - 0.05, w * 0.5 + 0.05, d - 0.08, d + 0.1, 0.3, 0.38, "copper")  # pipe stub
	OP._col(c, 0.0, w, 0.0, d, 0.78)

# A stack of n tyres (upright 8-sided prisms), one collider.
static func tyres(c: Dictionary, w: float, d: float, n: int) -> void:
	var cen: Vector2 = (c["o"] as Vector2) + (c["uv"] as Vector2) * w * 0.5 + (c["vv"] as Vector2) * d * 0.5
	var r := minf(w, d) * 0.5
	for k in n:
		var pts := PackedVector2Array()
		for i in SIDES:
			var a := TAU * (float(i) + 0.5) / SIDES
			pts.append(cen + Vector2(cos(a), sin(a)) * (r - 0.02 * (k % 2)))
		var y0 := float(c["fy"]) + 0.2 * k
		(c["z"] as Depot6Zone).merge.prism(pts, y0, y0 + 0.2, (c["z"] as Depot6Zone).palette_name("coal"))
	OP._col(c, 0.0, w, 0.0, d, 0.2 * n)

# Fuel canister (kanister): visual only.
static func canister(c: Dictionary, w: float, d: float, paint: String) -> void:
	OP._b(c, 0.0, w, 0.0, d, 0.0, 0.42, paint)
	OP._b(c, w * 0.6, w * 0.9, d * 0.3, d * 0.7, 0.42, 0.47, "steel")  # cap
	OP._b(c, 0.04, w - 0.04, d, d + 0.01, 0.25, 0.3, "steel")  # handle strip

# Workbench: plank top on steel legs with a vice, one collider.
static func bench(c: Dictionary, w: float, d: float) -> void:
	for lu in [0.02, w - 0.08]:
		for lv in [0.02, d - 0.08]:
			OP._b(c, lu, lu + 0.06, lv, lv + 0.06, 0.0, 0.86, "steel")
	OP._b(c, -0.02, w + 0.02, -0.02, d + 0.02, 0.86, 0.92, "wood")
	OP._b(c, 0.1, 0.3, 0.05, 0.25, 0.92, 1.05, "steel")  # vice
	OP._b(c, w - 0.5, w - 0.2, 0.15, 0.4, 0.92, 0.96, "paper")  # drawing
	OP._col(c, 0.0, w, 0.0, d, 0.92)
