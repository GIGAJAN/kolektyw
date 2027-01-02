# Depot 6 stage 6d (#508): the prop kinds the warehouse, the weigher's hut and the loco-shed workshop need on top of the
# hall kinds (depot6_hall_parts.gd): rack, crate, sack, pallettruck, lathe, desk, chair, stove. Same prop format and the same
# helpers (ab = box in the prop's frame, solid = collider); colours are palette names, so the PS1 remap of interiors.json
# still textures them. Any other kind is drawn by Depot6HallParts. Big things get a box collider (cover to hide behind).
class_name Depot6YardParts
extends RefCounted

const STEEL := "STEEL_DARK"

static func make(zone: Depot6Zone, p: Dictionary, defs: Dictionary, fl: float) -> void:
	var q := Depot6HallParts.dims(p, defs)
	var hl := float(q.get("l", 1.0)) / 2.0
	var hd := float(q.get("d", 1.0)) / 2.0
	var h := float(q.get("h", 1.0))
	match String(p["k"]):
		"rack": _rack(zone, p, hl, hd, h, fl)
		"crate": _crate(zone, p, hl, hd, h, fl)
		"sack": _sack(zone, p, hl, hd, fl)
		"pallettruck": _pallettruck(zone, p, hl, hd, fl)
		"lathe": _lathe(zone, p, hl, hd, fl)
		"desk": _desk(zone, p, hl, hd, fl)
		"chair": _chair(zone, p, hl, hd, fl)
		"stove": _stove(zone, p, hl, hd, fl)
		_: Depot6HallParts.make(zone, p, defs, fl)

static func _b(zone: Depot6Zone, p: Dictionary, a0: float, a1: float, c0: float, c1: float, y0: float, y1: float, pal: String) -> void:
	Depot6HallParts.ab(zone, p, a0, a1, c0, c1, y0, y1, pal)

# Steel pallet rack: four posts, plank decks on red beams, a few loads (crates, sacks) picked by position.
static func _rack(zone: Depot6Zone, p: Dictionary, hl: float, hd: float, h: float, fl: float) -> void:
	for sa in [-1.0, 1.0]:
		for sc in [-1.0, 1.0]:
			_b(zone, p, sa * (hl - 0.05) - 0.05, sa * (hl - 0.05) + 0.05, sc * (hd - 0.05) - 0.05, sc * (hd - 0.05) + 0.05, fl, fl + h, STEEL)
	var pk := Depot6HallParts.pick(p, 7)
	for i in 4:
		var y := fl + 0.3 + (h - 0.7) * float(i) / 3.0
		_b(zone, p, -hl, hl, -hd, hd, y, y + 0.05, "WOOD")
		for sc in [-1.0, 1.0]:
			_b(zone, p, -hl, hl, sc * (hd - 0.04) - 0.04, sc * (hd - 0.04) + 0.04, y - 0.1, y, "OXIDE_RED")
		for j in 3:
			var a0 := -hl + 0.12 + 0.86 * float(j)
			match (pk + i * 3 + j * 5) % 4:
				0: _b(zone, p, a0, a0 + 0.74, -hd + 0.1, hd - 0.1, y + 0.05, y + 0.55, "WOOD_DARK")  # a crate
				1: _b(zone, p, a0, a0 + 0.74, -hd + 0.12, hd - 0.12, y + 0.05, y + 0.38, "STRAW")  # sacks
				2: _b(zone, p, a0, a0 + 0.5, -hd + 0.15, hd - 0.15, y + 0.05, y + 0.3, "RUST")  # a parts box
				_: pass  # empty bay
	Depot6HallParts.solid(zone, p, -hl, hl, -hd, hd, fl, fl + h)

# Wooden crate(s) stacked to h: a body per 0.7 m layer, darker slats at the layer lines and corners.
static func _crate(zone: Depot6Zone, p: Dictionary, hl: float, hd: float, h: float, fl: float) -> void:
	var n := maxi(1, roundi(h / 0.7))
	var lh := h / float(n)
	for i in n:
		var y0 := fl + lh * float(i)
		_b(zone, p, -hl, hl, -hd, hd, y0, y0 + lh - 0.02, "WOOD")
		_b(zone, p, -hl - 0.01, hl + 0.01, -hd - 0.01, hd + 0.01, y0 + lh * 0.45, y0 + lh * 0.55, "WOOD_DARK")
	for sa in [-1.0, 1.0]:
		for sc in [-1.0, 1.0]:
			_b(zone, p, sa * hl - 0.04, sa * hl + 0.04, sc * hd - 0.04, sc * hd + 0.04, fl, fl + h, "WOOD_DARK")
	Depot6HallParts.solid(zone, p, -hl, hl, -hd, hd, fl, fl + h)

# A stack of sacks: three layers, each a little smaller, two rows across.
static func _sack(zone: Depot6Zone, p: Dictionary, hl: float, hd: float, fl: float) -> void:
	for i in 3:
		var ins := 0.07 * float(i)
		var y := fl + 0.22 * float(i)
		_b(zone, p, -hl + ins, -0.02, -hd + ins, hd - ins, y, y + 0.22, "STRAW")
		_b(zone, p, 0.02, hl - ins, -hd + ins, hd - ins, y, y + 0.22, "STRAW")
		_b(zone, p, -hl + ins, hl - ins, -0.01, 0.01, y + 0.02, y + 0.2, "WOOD")  # the seam between the rows
	Depot6HallParts.solid(zone, p, -hl, hl, -hd, hd, fl, fl + 0.66)

# Hand pallet truck: two forks, a head, a handle standing up. Only the forks collide.
static func _pallettruck(zone: Depot6Zone, p: Dictionary, hl: float, hd: float, fl: float) -> void:
	for sc in [-1.0, 1.0]:
		_b(zone, p, -hl, hl - 0.25, sc * (hd - 0.1) - 0.08, sc * (hd - 0.1) + 0.08, fl + 0.04, fl + 0.14, STEEL)
	_b(zone, p, hl - 0.3, hl, -hd + 0.05, hd - 0.05, fl + 0.04, fl + 0.28, "OXIDE_RED")
	_b(zone, p, hl - 0.24, hl - 0.18, -0.04, 0.04, fl + 0.28, fl + 1.0, STEEL)
	_b(zone, p, hl - 0.34, hl - 0.12, -0.12, 0.12, fl + 0.98, fl + 1.04, "OXIDE_RED")
	Depot6HallParts.solid(zone, p, -hl, hl, -hd, hd, fl, fl + 0.25)

# Lathe: two green cabinets under a steel bed, a headstock with a chuck, a tailstock.
static func _lathe(zone: Depot6Zone, p: Dictionary, hl: float, hd: float, fl: float) -> void:
	_b(zone, p, -hl, -hl + 0.55, -hd + 0.05, hd - 0.05, fl, fl + 0.75, "LOCO_GREEN")
	_b(zone, p, hl - 0.55, hl, -hd + 0.05, hd - 0.05, fl, fl + 0.75, "LOCO_GREEN")
	_b(zone, p, -hl, hl, -hd + 0.1, hd - 0.1, fl + 0.75, fl + 0.9, STEEL)
	_b(zone, p, -hl, -hl + 0.6, -hd + 0.05, hd - 0.05, fl + 0.9, fl + 1.2, "LOCO_GREEN")
	_b(zone, p, -hl + 0.6, -hl + 0.75, -0.13, 0.13, fl + 0.95, fl + 1.15, STEEL)
	_b(zone, p, hl - 0.5, hl - 0.15, -0.1, 0.1, fl + 0.9, fl + 1.1, "LOCO_GREEN")
	_b(zone, p, -hl + 0.75, hl - 0.5, -0.03, 0.03, fl + 1.0, fl + 1.06, STEEL)
	Depot6HallParts.solid(zone, p, -hl, hl, -hd, hd, fl, fl + 1.2)

# The weigher's desk: a plank top on legs, a drawer block, the scale indicator (dial box facing +c) and the logbook.
static func _desk(zone: Depot6Zone, p: Dictionary, hl: float, hd: float, fl: float) -> void:
	_b(zone, p, -hl, hl, -hd, hd, fl + 0.72, fl + 0.78, "WOOD")
	for sa in [-1.0, 1.0]:
		for sc in [-1.0, 1.0]:
			_b(zone, p, sa * (hl - 0.06) - 0.03, sa * (hl - 0.06) + 0.03, sc * (hd - 0.06) - 0.03, sc * (hd - 0.06) + 0.03, fl, fl + 0.72, "WOOD_DARK")
	_b(zone, p, -hl + 0.1, -hl + 0.6, -hd + 0.06, hd - 0.06, fl + 0.2, fl + 0.72, "WOOD_DARK")
	_b(zone, p, 0.15, 0.55, -0.2, 0.2, fl + 0.78, fl + 1.0, STEEL)  # the indicator box
	_b(zone, p, 0.22, 0.48, 0.2, 0.215, fl + 0.84, fl + 0.96, "ALUMINIUM_LIGHT")  # its dial
	_b(zone, p, -0.5, -0.1, -0.2, 0.2, fl + 0.78, fl + 0.82, "WOOD_DARK")  # the logbook: cover
	_b(zone, p, -0.47, -0.13, -0.17, 0.17, fl + 0.82, fl + 0.835, "PAPER")  # and its pages
	Depot6HallParts.solid(zone, p, -hl, hl, -hd, hd, fl, fl + 0.78)

static func _chair(zone: Depot6Zone, p: Dictionary, hl: float, hd: float, fl: float) -> void:
	_b(zone, p, -hl, hl, -hd, hd, fl + 0.42, fl + 0.47, "WOOD")
	for sa in [-1.0, 1.0]:
		for sc in [-1.0, 1.0]:
			_b(zone, p, sa * (hl - 0.03) - 0.02, sa * (hl - 0.03) + 0.02, sc * (hd - 0.03) - 0.02, sc * (hd - 0.03) + 0.02, fl, fl + 0.42, "WOOD_DARK")
	_b(zone, p, -hl, -hl + 0.04, -hd, hd, fl + 0.47, fl + 0.9, "WOOD_DARK")
	Depot6HallParts.solid(zone, p, -hl, hl, -hd, hd, fl, fl + 0.5)

# A small iron stove with its pipe going up into the ceiling (3.2 m, the hut's wall height).
static func _stove(zone: Depot6Zone, p: Dictionary, hl: float, hd: float, fl: float) -> void:
	_b(zone, p, -hl, hl, -hd, hd, fl, fl + 0.8, STEEL)
	_b(zone, p, -hl - 0.02, hl + 0.02, -hd - 0.02, hd + 0.02, fl + 0.8, fl + 0.84, "RUST")
	_b(zone, p, hl - 0.02, hl + 0.01, -0.12, 0.12, fl + 0.25, fl + 0.55, "RUST")  # the fire door
	Depot6HallParts.cyl(zone, float(p["x"]), float(p["z"]), fl + 0.84, fl + float(p.get("pipe", 3.2)), 0.06, "RUST", 6)
	Depot6HallParts.solid(zone, p, -hl, hl, -hd, hd, fl, fl + 0.84)
