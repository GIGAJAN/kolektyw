# Depot 6 hall interiors (#466): cold mercury-vapour lamps, replacing the small cage lamps. High-bay pendants hang from the
# roof ties over the walkways, bulkhead lamps sit on the long walls. Fake glow only, no Light nodes (DEPOT6_BUILD.md 3.7).
# All numbers: interiors.json "mercury". Returns one record per lamp so the test can check clearances.
class_name Depot6HallLamps
extends RefCounted

const STEEL := "STEEL_DARK"
const GLOW := "MERCURY_LAMP@glow"

# Stable 0..1 from a position, so dead lamps never change between builds.
static func hash01(x: float, z: float) -> float:
	var h := ((int(x * 10.0) * 73856093) ^ (int(z * 10.0) * 19349663)) * 1274126177 >> 7
	return float(absi(h) % 1000) / 1000.0

static func _ring(cx: float, cz: float, r: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 8:
		var a := TAU * (float(i) + 0.5) / 8.0
		pts.append(Vector2(cx + cos(a) * r, cz + sin(a) * r))
	return pts

# All lamps of one hall: pendants (xs x zs grid minus skip), wall bulkheads. Returns records [{kind, x, z, bottom, top, half, dead, flicker}].
static func build(zone: Depot6Zone, hall: Dictionary, m: Dictionary, fl: float) -> Array:
	var recs: Array = []
	var hm: Dictionary = hall["mercury"]
	var dead_share := float(m["dead"])
	var flick: Array = hm.get("flicker", [])
	var on: bool = m.get("on", true)  # false: the whole hall lighting is switched off (#478)
	if not on:
		dead_share = 2.0
		flick = []
	var skip: Array = hm.get("skip", [])
	for z in hm["zs"]:
		for x in hm["xs"]:
			if _listed(skip, float(x), float(z)):
				continue
			var fk := _listed(flick, float(x), float(z))
			var dead := not fk and hash01(float(x), float(z)) < dead_share
			recs.append(pendant(zone, float(x), float(z), float(hm["bottom"]), float(hm["hangTo"]), m["pendant"], dead, fk, m, fl))
	for w in hm.get("wall", []):
		var dead := hash01(float(w["x"]) + 0.3, float(w["z"])) < dead_share
		recs.append(bulkhead(zone, w, m["bulkhead"], dead))
	return recs

static func _listed(list: Array, x: float, z: float) -> bool:
	for p in list:
		if absf(float(p[0]) - x) < 0.01 and absf(float(p[1]) - z) < 0.01:
			return true
	return false

# One high-bay pendant: rod from the tie, gear box, a stepped bell shade (green outside, pale rim), bulb under it.
# yb = the shade's rim; hang_to = underside of the roof tie the rod is fixed to.
static func pendant(zone: Depot6Zone, x: float, z: float, yb: float, hang_to: float, s: Dictionary, dead: bool, flicker: bool, m: Dictionary, fl: float) -> Dictionary:
	var h := float(s["h"])
	var r := float(s["r"])
	var gb := float(s["gear"])
	var mg := zone.merge
	var top := yb + h + gb
	mg.box(x - 0.015, x + 0.015, top, hang_to, z - 0.015, z + 0.015, STEEL)
	mg.box(x - 0.1, x + 0.1, yb + h, top, z - 0.1, z + 0.1, STEEL)
	var ps1 = mg.remap
	if not str(mg.remap.get("LOCO_GREEN", "")).begins_with("prop:"):
		mg.remap = {}  # flat colour on the shade: too small for the PS1 texture
	var tiers := 3
	for i in tiers:
		var rr := r * (1.0 - 0.5 * float(i) / float(tiers))
		mg.prism(_ring(x, z, rr), yb + h * float(i) / float(tiers), yb + h * float(i + 1) / float(tiers), "LOCO_GREEN")
	mg.remap = ps1
	mg.prism(_ring(x, z, r * 0.9), yb - 0.015, yb, "PLASTER")  # the pale inside, seen from below
	var bulb_lo := yb - float(s["bulb"])
	if dead:
		mg.box(x - 0.04, x + 0.04, yb - 0.05, yb, z - 0.04, z + 0.04, STEEL)  # empty socket
		bulb_lo = yb - 0.05
	elif flicker:  # own mesh and material, toggled by Depot6LampFlicker
		zone.lamp_nodes.append({"pos": Vector3(x, yb - float(s["bulb"]) * 0.4, z), "size": Vector3(0.18, float(s["bulb"]), 0.18), "flicker": m["flicker"], "seed": hash01(x, z)})
	else:
		mg.box(x - 0.09, x + 0.09, bulb_lo, yb + 0.03, z - 0.09, z + 0.09, GLOW)
	if not dead:  # light pool on the floor: two soft steps, paler than the floor
		var pl: Dictionary = m["pool"]
		mg.prism(_ring(x, z, float(pl["r"])), fl, fl + 0.008, String(pl["col"]))
		mg.prism(_ring(x, z, float(pl["r"]) * 0.55), fl + 0.008, fl + 0.016, String(pl["col2"]))
	return {"kind": "pendant", "x": x, "z": z, "bottom": bulb_lo, "top": hang_to, "half": r, "dead": dead, "flicker": flicker}

# A small cast box on a wall with a grid in front of a dim glass. w = {x, z (the wall plane), face "s"|"n"|"w"|"e" (the way it
# looks), y (centre)}.
static func bulkhead(zone: Depot6Zone, w: Dictionary, s: Dictionary, dead: bool) -> Dictionary:
	var x := float(w["x"])
	var z := float(w["z"])
	var y := float(w["y"])
	var face := String(w["face"])
	var dx := 0.0
	var dz := 0.0
	match face:
		"s": dz = 1.0
		"n": dz = -1.0
		"w": dx = 1.0
		_: dx = -1.0
	var hw := float(s["w"]) / 2.0
	var hh := float(s["h"]) / 2.0
	var dep := float(s["d"])
	# local frame: a = along the wall, o = out from the wall
	var box := func(a0: float, a1: float, o0: float, o1: float, y0: float, y1: float, col: String) -> void:
		var p0 := Vector2(x, z) + Vector2(dx, dz) * o0 + Vector2(dz, dx) * a0
		var p1 := Vector2(x, z) + Vector2(dx, dz) * o1 + Vector2(dz, dx) * a1
		zone.merge.box(minf(p0.x, p1.x), maxf(p0.x, p1.x), y0, y1, minf(p0.y, p1.y), maxf(p0.y, p1.y), col)
	box.call(-hw, hw, 0.0, dep, y - hh, y + hh, STEEL)
	if not dead:
		box.call(-hw + 0.04, hw - 0.04, dep, dep + 0.012, y - hh + 0.04, y + hh - 0.04, GLOW)
	for i in 3:  # grid bars over the glass
		var yy := y - hh + 0.05 + (2.0 * hh - 0.1) * float(i) / 2.0
		box.call(-hw, hw, dep, dep + 0.03, yy - 0.01, yy + 0.01, STEEL)
	for a in [-hw, hw - 0.02]:
		box.call(a, a + 0.02, dep, dep + 0.03, y - hh, y + hh, STEEL)
	return {"kind": "bulkhead", "x": x, "z": z, "bottom": y - hh, "top": y + hh, "half": hw, "dead": dead, "flicker": false}
