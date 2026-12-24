# Depot 6 foundry (odlewnia) and compressor house (sprez) interiors (#506): the extra prop kinds that depot6_hall_parts.gd
# hands over to (cupola furnace, ladles, moulding boxes and sand, castings, grinders, air compressors, receiver, pipes).
# Same rules as the halls: boxes and 8..12-sided prisms, palette names only, only the BIG things get a box collider;
# castings, beds, pipes, gauges, soot are visual. The ember at the tap hole is an unshaded dim colour ("FIRE@glow"), never a light.
class_name Depot6FoundryParts
extends RefCounted

const STEEL := "STEEL_DARK"
const VISUAL := ["sandbed", "castings", "railcart", "ladlehang", "soot", "pipe", "gauge"]

static func ab(zone: Depot6Zone, p: Dictionary, a0: float, a1: float, c0: float, c1: float, y0: float, y1: float, pal: String) -> void:
	Depot6HallParts.ab(zone, p, a0, a1, c0, c1, y0, y1, pal)

static func make(zone: Depot6Zone, p: Dictionary, defs: Dictionary, fl: float) -> void:
	var q := Depot6HallParts.dims(p, defs)
	var x := float(p["x"])
	var z := float(p["z"])
	var hl := float(q.get("l", 1.0)) / 2.0
	var hd := float(q.get("d", 1.0)) / 2.0
	var h := float(q.get("h", 1.0))
	match String(p["k"]):
		"cupola":  # cupola furnace (zeliwiak): legs, hearth, banded steel shell; charging door faces the +z platform, tap hole -z
			var r := float(q["r"])
			for sx in [-1.0, 1.0]:
				for sz in [-1.0, 1.0]:
					zone.merge.box(x + sx * (r - 0.35) - 0.12, x + sx * (r - 0.35) + 0.12, fl, fl + 0.9, z + sz * (r - 0.35) - 0.12, z + sz * (r - 0.35) + 0.12, STEEL)
			Depot6HallParts.cyl(zone, x, z, fl + 0.9, fl + 1.1, r - 0.1, "RUST", 12)
			Depot6HallParts.cyl(zone, x, z, fl + 1.1, fl + 3.2, r - 0.2, STEEL, 12)  # well
			Depot6HallParts.cyl(zone, x, z, fl + 3.2, fl + h, r, STEEL, 12)  # shaft
			for by in [3.17, 5.6, 7.6]:  # rusty bands and soot streaks; the lowest hangs under the shaft: level with its end they flicker
				Depot6HallParts.cyl(zone, x, z, fl + by, fl + by + 0.14, r + 0.04, "RUST", 12)
			Depot6HallParts.cyl(zone, x, z, fl + 4.2, fl + 5.2, r + 0.02, "SOOT", 12)
			ab(zone, p, -0.7, 0.7, r - 0.1, r + 0.12, 6.1, 7.6, "RUST")  # charging door frame, dark opening, chute towards the platform
			ab(zone, p, -0.5, 0.5, r - 0.1, r + 0.14, 6.3, 7.4, "COAL")
			ab(zone, p, -0.5, 0.5, r + 0.1, r + 0.55, 6.0, 6.1, STEEL)
			ab(zone, p, -0.35, 0.35, -r - 0.05, -r + 0.25, fl + 1.2, fl + 1.7, "RUST")  # tap hole: frame, ember, spout
			ab(zone, p, -0.2, 0.2, -r - 0.07, -r + 0.2, fl + 1.3, fl + 1.58, "FIRE@glow")
			ab(zone, p, -0.12, 0.12, -r - 0.55, -r, fl + 1.2, fl + 1.3, "RUST")
			ab(zone, p, -0.2, 0.2, r - 0.1, r + 0.1, fl + 1.5, fl + 1.9, "RUST")  # slag hole on the back
			Depot6HallParts.solid(zone, p, -r, r, -r, r, fl, fl + h)
		"flaskstack":  # stack of wooden moulding boxes (skrzynki formierskie) with sand showing between and steel clamps
			var n := maxi(2, int(h / 0.4))
			for i in n:
				var y0 := fl + 0.4 * float(i)
				var sh := 0.05 if i % 2 == 0 else -0.04
				ab(zone, p, -hl + sh, hl + sh, -hd, hd, y0, y0 + 0.36, "WOOD_DARK")
				ab(zone, p, -hl + 0.06 + sh, hl - 0.06 + sh, -hd + 0.06, hd - 0.06, y0 + 0.36, y0 + 0.4, "MUD")
			for s in [-0.6, 0.6]:
				ab(zone, p, s * hl - 0.03, s * hl + 0.03, -hd - 0.02, hd + 0.02, fl, fl + 0.4 * float(n) + 0.02, "RUST")  # over the sand, not level with it
			Depot6HallParts.solid(zone, p, -hl, hl, -hd, hd, fl, fl + 0.4 * float(n))
		"mound":  # heap of moulding sand (MUD) or coke (COAL): three tapering tiers
			var r := float(q["r"])
			var col := String(p.get("col", "MUD"))
			var hh := float(q.get("h", 1.2))
			Depot6HallParts.cyl(zone, x, z, fl, fl + hh * 0.45, r, col, 8)
			Depot6HallParts.cyl(zone, x, z, fl + hh * 0.45, fl + hh * 0.8, r * 0.68, col, 8)
			Depot6HallParts.cyl(zone, x, z, fl + hh * 0.8, fl + hh, r * 0.34, col, 6)
			zone.collider(x - r * 0.85, x + r * 0.85, fl, fl + hh * 0.8, z - r * 0.85, z + r * 0.85)
		"ladle":  # ladle (kadz) standing on the floor: tapered steel pot, rusty rim, bail, a crust of slag inside
			var r := float(q["r"])
			Depot6HallParts.cyl(zone, x, z, fl, fl + h * 0.5, r * 0.8, STEEL, 8)
			Depot6HallParts.cyl(zone, x, z, fl + h * 0.5, fl + h, r, STEEL, 8)
			Depot6HallParts.cyl(zone, x, z, fl + h - 0.05, fl + h + 0.02, r + 0.04, "RUST", 8)
			Depot6HallParts.cyl(zone, x, z, fl + h + 0.02, fl + h + 0.04, r * 0.85, "COAL", 8)
			zone.merge.box(x - r - 0.05, x + r + 0.05, fl + h * 0.6, fl + h * 0.6 + 0.07, z - 0.04, z + 0.04, "RUST")  # trunnion bar
			zone.collider(x - r, x + r, fl, fl + h, z - r, z + r)
		"ladlehang":  # ladle on the crane hook: bail from the hook block (y = hook, `top` = rim), no collider
			var top := float(p.get("top", 3.0))
			var r := float(p.get("r", 0.55))
			Depot6HallParts.cyl(zone, x, z, top - 0.45, top, r, STEEL, 8)
			Depot6HallParts.cyl(zone, x, z, top - 0.9, top - 0.45, r * 0.75, STEEL, 8)
			Depot6HallParts.cyl(zone, x, z, top - 0.04, top + 0.03, r + 0.04, "RUST", 8)
			Depot6HallParts.cyl(zone, x, z, top + 0.03, top + 0.05, r * 0.85, "COAL", 8)
			var hy := float(p.get("hook", 3.7))
			for s in [-1.0, 1.0]:
				zone.merge.box(x + s * r - 0.02, x + s * r + 0.02, top - 0.3, hy, z - 0.02, z + 0.02, "RUST")
			zone.merge.box(x - r, x + r, hy - 0.04, hy + 0.04, z - 0.03, z + 0.03, "RUST")
		"sandbed":  # a moulding bed: sand patch on the floor with a few moulds (boxes with a pouring cup)
			var n := int(p.get("n", 3))
			var l := float(p.get("l", 3.0))
			var d := float(p.get("d", 1.4))
			ab(zone, p, -l / 2.0, l / 2.0, -d / 2.0, d / 2.0, fl, fl + 0.05, "MUD")
			for i in n:
				var a := -l / 2.0 + l * (float(i) + 0.5) / float(n)
				ab(zone, p, a - 0.35, a + 0.35, -0.3, 0.3, fl + 0.05, fl + 0.3, "WOOD_DARK")
				ab(zone, p, a - 0.3, a + 0.3, -0.25, 0.25, fl + 0.3, fl + 0.33, "MUD")
				var c := Depot6HallParts.at(p, a, 0.0)
				Depot6HallParts.cyl(zone, c.x, c.y, fl + 0.33, fl + 0.4, 0.07, "COAL", 6)
		"castings":  # a scatter of cast iron: stacked wheel centres and brake blocks, deterministic by position
			var rng := RandomNumberGenerator.new()
			rng.seed = int(x * 100.0) * 17 + int(z * 100.0)
			var r := float(p.get("r", 0.6))
			for i in int(p.get("n", 5)):
				var cx := x + rng.randf_range(-r, r)
				var cz := z + rng.randf_range(-r, r)
				if i % 2 == 0:
					var layers := rng.randi_range(1, 3)
					Depot6HallParts.cyl(zone, cx, cz, fl, fl + 0.1 * float(layers) + 0.006 * float(i), 0.3, "BALLAST" if i % 4 == 0 else STEEL, 8)
					Depot6HallParts.cyl(zone, cx, cz, fl, fl + 0.1 * float(layers) + 0.006 * float(i) + 0.01, 0.07, "COAL", 6)
				else:
					zone.merge.box(cx - 0.17, cx + 0.17, fl, fl + 0.12, cz - 0.07, cz + 0.07, "RUST")
		"railcart":  # a few metres of narrow rails with a low cart loaded with castings (visual: rails are 6 cm)
			var l := float(p.get("l", 6.0))
			for s in [-0.3, 0.3]:
				ab(zone, p, -l / 2.0, l / 2.0, s - 0.025, s + 0.025, fl + 0.03, fl + 0.07, STEEL)
			var n := int(l / 0.8)
			for i in n:
				var a := -l / 2.0 + 0.4 + 0.8 * float(i)
				ab(zone, p, a - 0.05, a + 0.05, -0.45, 0.45, fl, fl + 0.03, "WOOD_DARK")
			var ca := float(p.get("cart", 0.0))
			ab(zone, p, ca - 0.7, ca + 0.7, -0.4, 0.4, fl + 0.14, fl + 0.5, "RUST")
			for s in [-0.45, 0.45]:
				ab(zone, p, ca - 0.45, ca - 0.2, s - 0.02, s + 0.02, fl + 0.07, fl + 0.21, STEEL)
				ab(zone, p, ca + 0.2, ca + 0.45, s - 0.02, s + 0.02, fl + 0.07, fl + 0.21, STEEL)
			for i in 3:
				var c := Depot6HallParts.at(p, ca - 0.35 + 0.35 * float(i), 0.0)
				Depot6HallParts.cyl(zone, c.x, c.y, fl + 0.5, fl + 0.6, 0.25, STEEL, 8)
		"grinder":  # grinding bench (szlifierka) of the cleaning shop: heavy bench, a grinding wheel on a pedestal, a vice
			ab(zone, p, -hl, hl, -hd, hd, fl + h - 0.1, fl + h, STEEL)
			for s in [-1.0, 1.0]:
				ab(zone, p, s * (hl - 0.1) - 0.05, s * (hl - 0.1) + 0.05, -hd + 0.05, hd - 0.05, fl, fl + h - 0.1, "RUST")
			ab(zone, p, -hl + 0.3, -hl + 0.5, -0.12, 0.12, fl + h, fl + h + 0.3, STEEL)
			var wc := Depot6HallParts.at(p, -hl + 0.4, 0.0)
			Depot6HallParts.disc(zone, wc.x, fl + h + 0.3, wc.y, "z" if p.get("ax", "x") == "x" else "x", 0.2, 0.08, "BALLAST")
			ab(zone, p, 0.2, 0.4, -0.1, 0.1, fl + h, fl + h + 0.15, "RUST")
			ab(zone, p, -hl + 0.15, hl - 0.15, -hd + 0.08, hd - 0.08, fl + 0.25, fl + 0.3, "WOOD_DARK")  # low shelf with castings
			Depot6HallParts.solid(zone, p, -hl, hl, -hd, hd, fl, fl + h)
		"castpile":  # a pile of finished castings waiting for the grinder: a low plinth and a heap of wheel centres and blocks
			ab(zone, p, -hl, hl, -hd, hd, fl, fl + 0.12, "WOOD_DARK")
			var rng := RandomNumberGenerator.new()
			rng.seed = int(x * 100.0) * 13 + int(z * 100.0)
			for i in 9:
				var c := Depot6HallParts.at(p, rng.randf_range(-hl + 0.3, hl - 0.3), rng.randf_range(-hd + 0.3, hd - 0.3))
				var lay := 1 + floori(float(i) / 3.0)
				Depot6HallParts.cyl(zone, c.x, c.y, fl + 0.12 + 0.12 * float(lay - 1), fl + 0.12 + 0.12 * float(lay) + 0.08 + 0.006 * float(i % 3), 0.3, "BALLAST" if i % 3 == 0 else STEEL, 8)
			ab(zone, p, -0.3, 0.3, -0.2, 0.2, fl + 0.12, fl + h - 0.1, "RUST")
			Depot6HallParts.solid(zone, p, -hl, hl, -hd, hd, fl, fl + h)
		"aircomp":  # old piston air compressor: plinth, two side plates with a big spoked flywheel between them, cylinder block
			var norm := "z" if p.get("ax", "x") == "x" else "x"
			ab(zone, p, -hl, hl, -hd, hd, fl, fl + 0.25, "CONCRETE_DARK")
			for s in [-1.0, 1.0]:
				ab(zone, p, -0.95, 0.5, s * 0.35 - 0.06, s * 0.35 + 0.06, fl + 0.25, fl + 1.0, "RUST")
			var fc := Depot6HallParts.at(p, -0.25, 0.0)
			Depot6HallParts.disc(zone, fc.x, fl + 0.95, fc.y, norm, 0.7, 0.14, "RUST")
			Depot6HallParts.disc(zone, fc.x, fl + 0.95, fc.y, norm, 0.58, 0.2, STEEL)
			Depot6HallParts.disc(zone, fc.x, fl + 0.95, fc.y, norm, 0.16, 0.5, "BALLAST")
			ab(zone, p, 0.45, 1.05, -0.28, 0.28, fl + 0.45, fl + 0.95, STEEL)  # cylinder block, head and the pipe above it
			ab(zone, p, 0.95, 1.1, -0.22, 0.22, fl + 0.5, fl + 0.9, "RUST")
			ab(zone, p, 0.65, 0.8, -0.06, 0.06, fl + 0.95, fl + 1.45, STEEL)
			ab(zone, p, -0.1, 0.0, -0.2, 0.2, fl + 0.25, fl + 0.45, "OXIDE_RED")
			Depot6HallParts.solid(zone, p, -hl, hl, -hd, hd, fl, fl + h)
		"receiver":  # upright air receiver: steel tank on feet, dished top, bands, manhole, pipe stub, a gauge
			var r := float(q["r"])
			for sx in [-1.0, 1.0]:
				for sz in [-1.0, 1.0]:
					zone.merge.box(x + sx * (r - 0.12) - 0.07, x + sx * (r - 0.12) + 0.07, fl, fl + 0.3, z + sz * (r - 0.12) - 0.07, z + sz * (r - 0.12) + 0.07, "RUST")
			Depot6HallParts.cyl(zone, x, z, fl + 0.3, fl + h - 0.15, r, STEEL, 10)
			Depot6HallParts.cyl(zone, x, z, fl + h - 0.15, fl + h, r * 0.65, STEEL, 10)
			for by in [0.9, 1.7]:
				Depot6HallParts.cyl(zone, x, z, fl + by, fl + by + 0.1, r + 0.03, "RUST", 10)
			zone.merge.box(x - 0.15, x + 0.15, fl + 0.5, fl + 0.8, z - r - 0.06, z - r + 0.02, "RUST")
			zone.merge.box(x - 0.05, x + 0.05, fl + h, fl + h + 0.2, z - 0.05, z + 0.05, STEEL)
			Depot6HallParts.disc(zone, x + r + 0.01, fl + 1.6, z, "x", 0.12, 0.04, "BRASS_DARK")
			Depot6HallParts.disc(zone, x + r + 0.03, fl + 1.6, z, "x", 0.09, 0.04, "WHITEWASH_DARK")
			zone.collider(x - r, x + r, fl, fl + h, z - r, z + r)
		"pipe":  # a pipe run: x, z = centre, l along ax, d square section, y0..y1 (absolute); visual
			ab(zone, p, -hl, hl, -hd, hd, float(p["y0"]), float(p["y1"]), String(p.get("col", STEEL)))
			if p.has("flange"):
				for a in [-hl + 0.3, hl - 0.3]:
					ab(zone, p, a - 0.03, a + 0.03, -hd - 0.03, hd + 0.03, float(p["y0"]) - 0.03, float(p["y1"]) + 0.03, "RUST")
		"gauge":  # pressure gauge: a brass ring with a pale face on a wall; norm = the way the wall faces ("x" or "z"), out = +1/-1
			var o := float(p.get("out", 1.0))
			var r := float(p.get("r", 0.12))
			var y := float(p["y"])
			var nm := String(p.get("norm", "x"))
			Depot6HallParts.disc(zone, x, y, z, nm, r, 0.05, "BRASS_DARK")
			Depot6HallParts.disc(zone, x + (o * 0.02 if nm == "x" else 0.0), y, z + (o * 0.02 if nm == "z" else 0.0), nm, r * 0.75, 0.05, "WHITEWASH_DARK")
		"soot":  # dark band or floor stain: x, z centre, l along ax, d across, y0..y1 (absolute); visual
			ab(zone, p, -hl, hl, -hd, hd, float(p["y0"]), float(p["y1"]), String(p.get("col", "SOOT")))
