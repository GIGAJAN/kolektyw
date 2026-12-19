# Depot 6 workshop service strip (#606): the few pieces of furniture of depot6_workshop_strip.gd that the office and the
# canteen do not have: a WC cubicle, a fume hood, a shelf of reagent bottles, a tool board. Same frame as
# depot6_office_parts.gd: c = {z, o, uv, vv, fy, cols} (u along the width, v from the back wall to the front, y up).
# Colours are the names of shells.json "colors". Anything else is handed on to the canteen / office kinds.
class_name Depot6WStripParts
extends RefCounted

const SP := preload("res://scripts/depot6/depot6_strip_parts.gd")
const OP := preload("res://scripts/depot6/depot6_office_parts.gd")

static func make(c: Dictionary, kind: String, p: Dictionary, k: Dictionary, rng: RandomNumberGenerator) -> void:
	var w := float(p.get("w", k["w"]))
	var d := float(p.get("d", k["d"]))
	var h := float(p.get("h", k["h"]))
	match kind:
		"stall": _stall(c, w, d)
		"hood": _hood(c, w, d, h)
		"bottles": _bottles(c, w, d, h, rng)
		"toolboard": _toolboard(c, w, rng)
		_:
			var k2 := k.duplicate()  # the office kinds read their height from k
			k2["h"] = h
			SP.make(c, kind, p, k2, rng)

# WC cubicle: two side panels, an open front, a bowl with a seat and a cistern high on the wall. One collider per panel and the bowl.
static func _stall(c: Dictionary, w: float, d: float) -> void:
	for lu in [0.0, w - 0.04]:
		OP._b(c, lu, lu + 0.04, 0.0, d, 0.12, 1.95, "paintGreen")
		OP._col(c, lu, lu + 0.04, 0.0, d, 1.95)
	OP._b(c, 0.0, w, 0.0, 0.03, 0.12, 1.95, "paintGreen")  # back panel in front of the wall
	OP._b(c, w * 0.5 - 0.2, w * 0.5 + 0.2, 0.08, 0.7, 0.0, 0.38, "plaster")  # bowl
	OP._b(c, w * 0.5 - 0.19, w * 0.5 + 0.19, 0.12, 0.66, 0.38, 0.42, "woodDark")  # seat
	OP._col(c, w * 0.5 - 0.2, w * 0.5 + 0.2, 0.08, 0.7, 0.42)
	OP._b(c, w * 0.5 - 0.18, w * 0.5 + 0.18, 0.04, 0.2, 1.45, 1.9, "alu")  # cistern
	OP._b(c, w * 0.5 - 0.02, w * 0.5 + 0.02, 0.07, 0.11, 0.42, 1.45, "steel")  # flush pipe

# Fume hood: a cabinet with a tile worktop, a steel frame, a canopy and a duct that goes up to the roof. A few flasks on the top.
static func _hood(c: Dictionary, w: float, d: float, h: float) -> void:
	OP._b(c, 0.0, w, 0.0, d, 0.0, 0.85, "guard")
	OP._b(c, -0.02, w + 0.02, -0.02, d + 0.02, 0.85, 0.9, "tile")
	for lu in [0.0, w - 0.04]:
		OP._b(c, lu, lu + 0.04, 0.0, d, 0.9, 2.05, "steel")
	OP._b(c, 0.04, w - 0.04, 0.0, 0.04, 0.9, 2.05, "steel")
	OP._b(c, 0.0, w, d - 0.05, d, 1.95, 2.05, "steel")  # front bar of the sash
	OP._b(c, 0.0, w, 0.0, d * 0.9, 2.05, h, "steel")  # canopy
	OP._b(c, w * 0.5 - 0.15, w * 0.5 + 0.15, 0.1, 0.4, h, h + 0.9, "sootBlack")  # duct
	OP._col(c, 0.0, w, 0.0, d, 2.0)
	SP._cyl(c, w * 0.3, d * 0.5, 0.07, 0.9, 1.08, "alu", 6)
	SP._cyl(c, w * 0.5, d * 0.4, 0.05, 0.9, 1.15, "paintGreen", 6)
	SP._cyl(c, w * 0.7, d * 0.5, 0.06, 0.9, 1.05, "brassDark", 6)

# Open steel shelf with rows of reagent bottles.
static func _bottles(c: Dictionary, w: float, d: float, h: float, rng: RandomNumberGenerator) -> void:
	for lu in [0.0, w - 0.04]:
		for lv in [0.0, d - 0.04]:
			OP._b(c, lu, lu + 0.04, lv, lv + 0.04, 0.0, h, "steel")
	OP._col(c, 0.0, w, 0.0, d, h)
	var cols := ["paintGreen", "brassDark", "alu", "rust", "paintGreen"]
	for i in 4:
		var y := 0.2 + 0.5 * float(i)
		OP._b(c, 0.0, w, 0.0, d, y, y + 0.03, "steel")
		var u := 0.12
		while u < w - 0.1:
			SP._cyl(c, u, d * 0.5, rng.randf_range(0.04, 0.065), y + 0.03, y + 0.03 + rng.randf_range(0.14, 0.26), String(cols[rng.randi() % cols.size()]), 6)
			u += 0.16

# Tool board on the wall (wydawka): a dark panel with the dull shapes of hung tools. Flat, visual only.
static func _toolboard(c: Dictionary, w: float, rng: RandomNumberGenerator) -> void:
	OP._b(c, 0.0, w, 0.0, 0.04, 1.0, 2.0, "woodDark")
	var u := 0.1
	while u < w - 0.15:
		var tall := rng.randf_range(0.25, 0.6)
		OP._b(c, u, u + 0.04, 0.04, 0.07, 1.9 - tall, 1.9, "steel")
		OP._b(c, u - 0.04, u + 0.08, 0.04, 0.07, 1.9 - tall, 1.9 - tall + 0.08, "rust")
		u += rng.randf_range(0.12, 0.2)
