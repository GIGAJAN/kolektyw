# Depot 6 transfer-table pit (#456): a 1.5 m deep concrete pit in the TABLE rect, a floor, four rails, two ramps out at the
# north end and a static walkable deck at the south dead end (the table does not move yet). The ground has a HOLE over the
# rect (builder `holes`), the pit walls stand INSIDE the rect. All numbers: shells.json "table".
# Walking: the ramps are 30 degrees (the player has no ladders and no step-up); the deck plate top is 0.08 so you roll onto it.
class_name Depot6Table
extends RefCounted

static func hole(item: Dictionary) -> Rect2:
	var r: Dictionary = item["rect"]
	return Rect2(r["x0"], r["z0"], r["x1"] - r["x0"], r["z1"] - r["z0"])

# Slab centre of a ramp whose top surface runs from (z0, y0) up to (z1, y1) (rising towards +z), thickness t.
# Returns [centre Vector3, pitch, length].
static func slab(xc: float, z0: float, y0: float, z1: float, y1: float, t: float) -> Array:
	var h := y1 - y0
	var r := z1 - z0
	var a := atan2(h, r)
	var n := Vector3(0.0, cos(a), -sin(a))  # top normal after tilting by pitch = -a
	var m := Vector3(xc, (y0 + y1) * 0.5, (z0 + z1) * 0.5)
	return [m - n * (t * 0.5), -a, sqrt(h * h + r * r)]

static func build(zone: Depot6Zone, item: Dictionary, stop_z: float, trk_cfg: Dictionary, cfg: Dictionary) -> void:
	var tb: Dictionary = cfg["table"]
	var r: Dictionary = item["rect"]
	var fy := float(tb["floorY"])
	var wt := float(tb["wallT"])
	# floor (solid, 0.5 thick: it is the ground of the pit; poured concrete like the hall floors, #504) and the four walls inside the rect
	zone.box(r["x0"], r["x1"], fy - float(tb["floorT"]), fy, r["z0"], r["z1"], String(tb.get("floorMat", "darkConcrete")))
	zone.box(r["x0"], r["x0"] + wt, fy, 0.0, r["z0"], r["z1"], "js:js_concrete_wall")
	zone.box(r["x1"] - wt, r["x1"], fy, 0.0, r["z0"], r["z1"], "js:js_concrete_wall")
	zone.box(r["x0"] + wt, r["x1"] - wt, fy, 0.0, r["z0"], r["z0"] + wt, "js:js_concrete_wall")
	zone.box(r["x0"] + wt, r["x1"] - wt, fy, 0.0, r["z1"] - wt, r["z1"], "js:js_concrete_wall")
	# a coping band on the ground round the rim, visual only. It hangs over the pit by copingLip: flush with the hole its face lay in the
	# same plane as the cut edges of the ground, and the two flickered through each other along the whole rim
	var cw := float(tb["copingW"])
	var ch := float(tb["copingH"])
	var lip := float(tb["copingLip"])
	zone.box(r["x0"] - cw, r["x1"] + cw, 0.0, ch, r["z0"] - cw, r["z0"] + lip, "concrete", false)
	zone.box(r["x0"] - cw, r["x1"] + cw, 0.0, ch, r["z1"] - lip, r["z1"] + cw, "concrete", false)
	zone.box(r["x0"] - cw, r["x0"] + lip, 0.0, ch, r["z0"] + lip, r["z1"] - lip, "concrete", false)
	zone.box(r["x1"] - lip, r["x1"] + cw, 0.0, ch, r["z0"] + lip, r["z1"] - lip, "concrete", false)
	# the four rails of the table on the pit floor (visual)
	var rw := float(tb["railW"]) / 2.0
	for x in tb["railX"]:
		zone.box(x - rw, x + rw, fy, fy + float(tb["railH"]), r["z0"] + wt, r["z1"] - wt, "steel", false)
	_ramps(zone, r, tb)
	_deck(zone, item, stop_z, trk_cfg, tb)

# Two ramps against the inner north wall: solid slab (tilted collider) + six visual steps.
static func _ramps(zone: Depot6Zone, r: Dictionary, tb: Dictionary) -> void:
	var rp: Dictionary = tb["ramps"]
	var fy := float(tb["floorY"])
	var z1 := float(r["z1"]) - float(tb["wallT"])  # inner face of the north wall
	var z0 := z1 - float(rp["run"])
	var hw := float(rp["w"]) / 2.0
	var steps := int(rp["steps"])
	var tread := float(rp["run"]) / steps
	var rise := -fy / steps
	for xc in rp["xs"]:
		var sl := slab(float(xc), z0, fy, z1, 0.0, float(rp["slabT"]))
		var c: Vector3 = sl[0]
		zone.collider(c.x - hw, c.x + hw, c.y - float(rp["slabT"]) / 2.0, c.y + float(rp["slabT"]) / 2.0, c.z - sl[2] / 2.0, c.z + sl[2] / 2.0, 0.0, sl[1])
		for i in steps:  # tread top at the slope height in the middle of the tread
			zone.box(xc - hw, xc + hw, fy, fy + rise * (i + 0.5), z0 + tread * i, z1, "concrete", false)

# The deck: walk plate, edge girders, four wheel trucks per side and the rails of the siding's first metres.
static func _deck(zone: Depot6Zone, item: Dictionary, stop_z: float, tc: Dictionary, tb: Dictionary) -> void:
	var dk: Dictionary = tb["deck"]
	var r: Dictionary = item["rect"]
	var x0 := float(r["x0"]) + float(dk["inset"])
	var x1 := float(r["x1"]) - float(dk["inset"])
	var z0 := float(item["deck"]["z0"])
	var z1 := float(item["deck"]["z1"])
	var py0 := float(dk["plateY0"])
	var py1 := float(dk["plateY1"])
	zone.box(x0, x1, py0, py1, z0, z1, "steel")
	var gt := float(dk["girderT"])
	var gy0 := float(dk["girderY0"])
	zone.box(x0, x1, gy0, py0, z0, z0 + gt, "steel")
	zone.box(x0, x1, gy0, py0, z1 - gt, z1, "steel")
	var lg := float(dk["leg"])
	for x in tb["railX"]:
		for z in [z0 + lg / 2.0, z1 - lg / 2.0]:
			zone.box(x - lg / 2.0, x + lg / 2.0, float(dk["legY0"]), gy0, z - lg / 2.0, z + lg / 2.0, "steel")
	# deck track along x at stopZ: sole strips under the rails, railTop as everywhere
	var half_g := float(tc["gauge"]) / 2.0
	var sw := float(dk["soleW"]) / 2.0
	var rw := float(tc["railW"]) / 2.0
	for sg in [1.0, -1.0]:
		var zc: float = stop_z + sg * half_g
		zone.box(x0, x1, py1, float(dk["soleY1"]), zc - sw, zc + sw, "steel", false)
		zone.box(x0, x1, float(dk["soleY1"]), float(tc["railTop"]), zc - rw, zc + rw, "rail", false)
