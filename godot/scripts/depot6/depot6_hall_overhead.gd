# Depot 6 hall interiors (#466): everything above head height and the fake lamp glow. Nothing here has a collider.
# Lamps are NOT lights (DEPOT6_BUILD.md 3.7): a small dim unshaded box ("TORCH_BULB@glow", see mesh_merge.gd) in a cage.
class_name Depot6HallOverhead
extends RefCounted

const STEEL := "STEEL_DARK"
const DUCT := "PLASTER@duct"  # ductwork: flat PLASTER unless interiors.json "ps1" maps it

static func b(zone: Depot6Zone, x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, pal: String) -> void:
	zone.merge.box(x0, x1, y0, y1, z0, z1, pal)

# A hanging cage lamp: cord to the roof, cage, dim glow. y = the lamp's centre.
static func lamp(zone: Depot6Zone, x: float, z: float, y: float, roof_y: float) -> void:
	b(zone, x - 0.015, x + 0.015, y + 0.2, roof_y, z - 0.015, z + 0.015, STEEL)
	b(zone, x - 0.14, x + 0.14, y + 0.14, y + 0.2, z - 0.14, z + 0.14, STEEL)
	b(zone, x - 0.14, x + 0.14, y - 0.2, y - 0.14, z - 0.14, z + 0.14, STEEL)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			b(zone, x + sx * 0.13 - 0.012, x + sx * 0.13 + 0.012, y - 0.14, y + 0.14, z + sz * 0.13 - 0.012, z + sz * 0.13 + 0.012, STEEL)
	b(zone, x - 0.07, x + 0.07, y - 0.1, y + 0.1, z - 0.07, z + 0.07, "TORCH_BULB@glow")

# Overhead crane: a bridge girder along z at `x`, rolling on runway beams along x at z_n and z_s (hung from the roof
# every `hang` m), a trolley on the girder and a hook block on two cables.
# c = {x, y (girder bottom), z0, z1 (girder ends), run_x0, run_x1, run_zs [z, ...], trolley_z, hook_y, roof_y, hang}
static func crane(zone: Depot6Zone, c: Dictionary) -> void:
	var x := float(c["x"])
	var y := float(c["y"])
	var z0 := float(c["z0"])
	var z1 := float(c["z1"])
	var roof := float(c["roof_y"])
	var rx0 := float(c["run_x0"])
	var rx1 := float(c["run_x1"])
	for rz in c["run_zs"]:  # runway beams, with hangers up to the roof ties
		var zr := float(rz)
		b(zone, rx0, rx1, y - 0.1, y + 0.3, zr - 0.2, zr + 0.2, STEEL)
		var hx := rx0 + 3.0
		while hx < rx1:
			b(zone, hx - 0.06, hx + 0.06, y + 0.3, roof, zr - 0.06, zr + 0.06, STEEL)
			hx += float(c["hang"])
	b(zone, x - 0.9, x + 0.9, y, y + 0.55, z0 - 0.1, z0 + 0.5, "RUST")  # end carriages
	b(zone, x - 0.9, x + 0.9, y, y + 0.55, z1 - 0.5, z1 + 0.12, "RUST")  # clear of the runway's face and the girder clear of its underside: level they flicker
	b(zone, x - 0.3, x + 0.3, y + 0.5, y + 0.58, z0, z1, STEEL)  # girder: flanges and web
	b(zone, x - 0.3, x + 0.3, y - 0.02, y + 0.08, z0, z1, STEEL)
	b(zone, x - 0.04, x + 0.04, y + 0.08, y + 0.5, z0, z1, "OXIDE_RED")
	var tz := float(c["trolley_z"])
	b(zone, x - 0.45, x + 0.45, y + 0.58, y + 0.95, tz - 0.6, tz + 0.6, "RUST")  # trolley with its drum
	b(zone, x - 0.3, x + 0.3, y + 0.95, y + 1.15, tz - 0.3, tz + 0.3, STEEL)
	var hy := float(c["hook_y"])
	for s in [-0.12, 0.12]:  # two cables down to the hook block
		b(zone, x + s - 0.012, x + s + 0.012, hy + 0.5, y + 0.58, tz - 0.012, tz + 0.012, STEEL)
	b(zone, x - 0.2, x + 0.2, hy, hy + 0.5, tz - 0.12, tz + 0.12, "OXIDE_RED")
	b(zone, x - 0.05, x + 0.05, hy - 0.45, hy, tz - 0.05, tz + 0.05, STEEL)
	b(zone, x - 0.05, x + 0.18, hy - 0.5, hy - 0.42, tz - 0.05, tz + 0.05, STEEL)

# Roof ties: steel cross beams under the saw roof at the given x positions, plus a lengthwise one.
static func ties(zone: Depot6Zone, t: Dictionary) -> void:
	var y := float(t["y"])
	for tx in t["xs"]:
		var x := float(tx)
		b(zone, x - 0.12, x + 0.12, y, y + 0.28, float(t["z0"]), float(t["z1"]), STEEL)
		b(zone, x - 0.05, x + 0.05, y - 0.35, y, float(t["z0"]) + 0.5, float(t["z0"]) + 0.6, STEEL)
	b(zone, float(t["x0"]), float(t["x1"]), y + 0.1, y + 0.3, (float(t["z0"]) + float(t["z1"])) / 2.0 - 0.1, (float(t["z0"]) + float(t["z1"])) / 2.0 + 0.1, STEEL)

# The big rectangular extraction duct along the paint shop under the roof, with flanges, hangers and drops to the booths.
# d = {x0, x1, z (centre), w, y0, y1, roof_y, drops [[x, z, y_bottom, size]]}
static func duct(zone: Depot6Zone, d: Dictionary) -> void:
	var x0 := float(d["x0"])
	var x1 := float(d["x1"])
	var z := float(d["z"])
	var hw := float(d["w"]) / 2.0
	var y0 := float(d["y0"])
	var y1 := float(d["y1"])
	b(zone, x0, x1, y0, y1, z - hw, z + hw, DUCT)
	var x := x0 + 1.5
	while x < x1:
		b(zone, x - 0.05, x + 0.05, y0 - 0.06, y1 + 0.06, z - hw - 0.06, z + hw + 0.06, STEEL)  # flange
		b(zone, x - 0.04, x + 0.04, y1 + 0.06, float(d["roof_y"]), z - hw + 0.1, z - hw + 0.18, STEEL)
		b(zone, x - 0.04, x + 0.04, y1 + 0.06, float(d["roof_y"]), z + hw - 0.18, z + hw - 0.1, STEEL)
		x += 3.0
	for dr in d["drops"]:  # branch: along z at the top, then down
		var dx := float(dr[0])
		var dz := float(dr[1])
		var s := float(dr[3]) / 2.0
		b(zone, dx - s, dx + s, y0, y1, minf(z, dz) - s, maxf(z, dz) + s, DUCT)
		b(zone, dx - s, dx + s, float(dr[2]), y1, dz - s, dz + s, DUCT)
		b(zone, dx - s - 0.05, dx + s + 0.05, float(dr[2]), float(dr[2]) + 0.08, dz - s - 0.05, dz + s + 0.05, STEEL)

# Spray booth: steel posts and rails with dirty foil sheets (thin boxes, some torn away). Walk-through, so no collider.
# s = {x0, x1, z0, z1, h, cols [palette names]}
static func booth(zone: Depot6Zone, s: Dictionary) -> void:
	var x0 := float(s["x0"])
	var x1 := float(s["x1"])
	var z0 := float(s["z0"])
	var z1 := float(s["z1"])
	var h := float(s["h"])
	var cols: Array = s["cols"]
	var step := 2.0
	var n := maxi(1, int((x1 - x0) / step))
	for i in n + 1:
		var px := x0 + (x1 - x0) * float(i) / float(n)
		for pz in [z0, z1]:
			b(zone, px - 0.06, px + 0.06, 0.1, h, float(pz) - 0.06, float(pz) + 0.06, STEEL)
	for pz in [z0, z1]:
		b(zone, x0, x1, h - 0.1, h, float(pz) - 0.04, float(pz) + 0.04, STEEL)
		b(zone, x0, x1, 1.2, 1.26, float(pz) - 0.03, float(pz) + 0.03, STEEL)
	for px in [x0, x1]:
		b(zone, float(px) - 0.04, float(px) + 0.04, h - 0.1, h, z0, z1, STEEL)
	for i in n:  # foil on both long sides; every fourth sheet is missing (torn) so the frame shows
		if i % 4 == 3:
			continue
		var a := x0 + (x1 - x0) * float(i) / float(n) + 0.08
		var e := x0 + (x1 - x0) * float(i + 1) / float(n) - 0.08
		for pz in [z0, z1]:
			b(zone, a, e, 0.5 + 0.15 * float(i % 2), h - 0.15, float(pz) - 0.012, float(pz) + 0.012, String(cols[i % cols.size()]))
	b(zone, x0 + 0.08, x0 + 0.1, 0.5, h - 0.15, z0 + 0.1, z1 - 0.1, String(cols[0]))  # the back sheet

# Masking sheets hung on a coach side: thin pale boxes laid against it at z, from x0 to x1, y0..y1.
static func masking(zone: Depot6Zone, m: Dictionary) -> void:
	var x := float(m["x0"])
	var z := float(m["z"])
	var out := float(m.get("out", 1.0))  # +1 = on the north face (sheet sits at z + 0.02), -1 south
	while x + 2.0 <= float(m["x1"]) + 0.01:
		b(zone, x + 0.05, x + 1.95, float(m["y0"]), float(m["y1"]), z + out * 0.02 - 0.01, z + out * 0.02 + 0.01, "PLASTER")
		b(zone, x + 0.05, x + 1.95, float(m["y0"]) + 1.0, float(m["y0"]) + 1.06, z + out * 0.02 - 0.015, z + out * 0.02 + 0.015, "OXIDE_RED")  # tape
		x += 2.0
