# Recipes of the PS1 pack, Soviet-era tunnel materials (#472, docs/PS1_TEXTURES.md): only the mood of a grimy station and
# tunnel, nothing taken from any game. Damage (missing tiles, soot, rust, rot, holes) is a threshold on its own noise via
# Ps1Metal.hit() / soft(), so `wear` scales only that.
class_name Ps1Metro
extends RefCounted

const WEAR_KINDS := ["tunnel_tiles", "tubing_castiron", "patch_tin_boards"]

static func make(kind: String, n: int, seed: int, wear: float) -> PackedFloat32Array:
	match kind:
		"tunnel_tiles": return tunnel_tiles(n, seed, wear)
		"tubing_castiron": return tubing_castiron(n, seed, wear)
		"patch_tin_boards": return patch_tin_boards(n, seed, wear)
	push_error("Ps1Metro: unknown kind %s" % kind)
	return Ps1Draw.field(n)

# Palette: 0 SOOT, 1 ETERNIT_DARK, 2 CONCRETE_DARK (bare wall, grout), 3 WHITEWASH_DARK, 4 PLASTER, 5 WHITEWASH_LIGHT.
# 2 m tall wall anchored to the ceiling (seamlessY false): 16 px tiles (25 cm), every tile one flat tone with a light top edge.
# Soot is a step gradient of 4 tones from the top plus a few long runs (no dither, so it stays calm from far away). Missing
# tiles come in clusters: a blob noise sampled per tile, plus rare single ones.
static func tunnel_tiles(n: int, seed: int, wear := 1.0) -> PackedFloat32Array:
	var tw := 16
	var blob := Ps1Draw.noise(n, seed + 2, 34.0, 2)
	var f := Ps1Draw.field(n)
	for y in n:
		for x in n:
			var xx := (x + 1) % n # grout lines straddle the tile edge, so left and right edges match
			var yy := (y + 1) % n
			var tx := xx / tw
			var ty := yy / tw
			var u := xx % tw
			var v := yy % tw
			var h := Ps1Draw.hash01(tx, ty, seed)
			# Soot level of the tile: 0 clean .. 3 black. Top rows are sootier; a column's run reaches further down.
			var run := Ps1Draw.hash01(tx, 0, seed + 4) < 0.45 * wear
			var reach := 3.0 + (3.0 if run else 0.0) + maxf(wear - 1.0, 0.0) * 0.8 + (Ps1Draw.hash01(tx, 1, seed + 5) - 0.5) * 1.5
			var lvl := clampi(int(floorf(reach - ty * 1.0)), 0, 3)
			var cx := tx * tw + tw / 2 - 1
			var cy := ty * tw + tw / 2 - 1
			var gone := Ps1Metal.hit(blob[Ps1Draw.at(n, cx, cy)], 0.7, wear) or Ps1Draw.hash01(tx, ty, seed + 3) < 0.025 * wear
			var s := 0.0
			if gone:
				s = 2.0 - (1.0 if lvl >= 2 else 0.0)
				if u < 3 or v < 3:
					s = 1.0 if lvl < 3 else 0.0  # shadow in the hole's top-left corner
			elif u < 2 or v < 2:
				s = 2.0 if lvl < 2 else 1.0  # grout
			else:
				s = float(clampi(4 - lvl + (1 if (h > 0.8 and lvl == 0) else 0), 1, 5))
				if (u == 2 or v == 2) and lvl < 3:
					s = minf(s + 1.0, 5.0)
			f[y * n + x] = s
	return f

# Palette: 0 COAL, 1 STEEL_DARK, 2 SOOT, 3 FELT_GREY, 4 RUST, 5 OXIDE_RED, 6 RUST_BRIGHT.
# Cast-iron tunnel lining (tubingi) 1.5 m a tile: 64 px segments, raised flanges of 8 px with a bolt every 16 px, a recessed
# face; dark grime, rust blooms and rust runs.
static func tubing_castiron(n: int, seed: int, wear := 1.0) -> PackedFloat32Array:
	var grime := Ps1Draw.noise(n, seed + 1, 18.0, 3)
	var rustn := Ps1Draw.noise(n, seed + 2, 14.0, 3)
	var fine := Ps1Draw.noise(n, seed + 3, 2.5, 1)
	var drip := Ps1Draw.field(n)
	var rng := Ps1Draw.rng_for(seed + 4)
	for k in int(round(9.0 * wear)):
		Ps1Draw.vstreak(drip, n, rng.randi_range(0, n - 1), rng.randi_range(0, n - 1), rng.randi_range(14, 40), 2, 1.0, rng)
	var f := Ps1Draw.field(n)
	for y in n:
		for x in n:
			var i := y * n + x
			var ux := (x + 28) % 64 # flanges away from the tile edge
			var uy := (y + 28) % 64
			var fl := ux < 8 or uy < 8
			var v := 1.6 + (fine[i] - 0.5) * 0.7 + (grime[i] - 0.5) * 0.8
			if fl:
				v = 3.0 + (fine[i] - 0.5) * 0.7 + (grime[i] - 0.5) * 0.6
				if ux == 0 or uy == 0:
					v = 1.0
				elif ux == 1 or uy == 1:
					v += 0.5
				var bx := ux % 16
				var by := uy % 16
				if (ux < 8 and uy % 16 >= 6 and uy % 16 < 10 and ux >= 2 and ux < 6) or (uy < 8 and ux % 16 >= 6 and ux % 16 < 10 and uy >= 2 and uy < 6):
					v = 4.3 if (bx + by) % 2 == 0 else 2.0
					v = 3.6 if (ux % 16 == 6 or uy % 16 == 6) else 2.2
			elif ux == 8 or uy == 8:
				v = 0.4
			var r := Ps1Metal.soft(rustn[i] + drip[i] * 0.2, 0.66, 0.88, wear)
			if r > 0.0:
				v = lerpf(v, 4.0 + rustn[i] * 2.0, minf(1.0, r * 1.4)) if r > 0.25 else v
			elif Ps1Metal.hit(grime[i], 0.7, wear):
				v = minf(v, 0.8)
			f[i] = v
	return f

# Palette: 0 COAL, 1 PANEL_DARK, 2 WOOD_DARK, 3 WOOD, 4 RUST, 5 OXIDE_RED, 6 RUST_BRIGHT, 7 FENCE_GREY (nail heads), 8 STEEL_DARK.
# A makeshift patch, 1.2 m a tile: four 32 px bands, each either tin sheets (rusty, staggered, nailed every 16 px) or horizontal
# boards (8 px, grain, nails at the ends). Rust blooms, rot and holes are the damage.
static func patch_tin_boards(n: int, seed: int, wear := 1.0) -> PackedFloat32Array:
	var rustn := Ps1Draw.noise(n, seed + 1, 12.0, 3)
	var rot := Ps1Draw.noise(n, seed + 2, 10.0, 2)
	var fine := Ps1Draw.noise(n, seed + 3, 2.5, 1)
	var holes := Ps1Draw.noise(n, seed + 4, 5.0, 2)
	var f := Ps1Draw.field(n)
	for y in n:
		var yy := (y + 16) % n
		var band := yy / 32
		var by := yy % 32
		var tin := Ps1Draw.hash01(band, 0, seed) < 0.5
		if band % 2 == 0:
			tin = true
		for x in n:
			var i := y * n + x
			var v := 0.0
			if tin:
				var off := int(Ps1Draw.hash01(band, 1, seed) * 60.0)
				var sw := 64
				var sx := (x + off) % sw
				var sid := (x + off) / sw
				var t := Ps1Draw.hash01(sid, band, seed + 2)
				var grey := Ps1Draw.hash01(sid, band, seed + 7) < 0.4 # some sheets are galvanised grey, not rusty
				v = (7.0 + t * 0.9) if grey else (4.0 + t * 1.2 + (fine[i] - 0.5) * 0.8)
				if by == 0 or sx == 0:
					v = 0.0
				elif by == 1 or sx == 1:
					v = 6.0
				elif (sx == 4 or sx == sw - 5) and by % 16 == 6 or (by == 5 or by == 26) and sx % 16 == 8:
					v = 6.0 if grey else 7.0
				if Ps1Metal.hit(rustn[i], 0.7, wear):
					v = 4.0 + (rustn[i] - 0.5) * 2.0
			else:
				var pb := by / 8
				var pu := by % 8
				var joint := int(Ps1Draw.hash01(band, pb, seed + 5) * n)
				var px := (x + joint) % n
				var sid := (x + joint) / (n / 2)
				var t := Ps1Draw.hash01(sid, band * 4 + pb, seed + 6)
				v = 2.4 + t * 1.2 + (fine[i] - 0.5) * 0.6
				if (px + 17) % (n / 2) < 2 or pu == 0:
					v = 1.0 if pu == 0 else 0.0
				elif pu == 1:
					v += 0.4
				elif pu == 4 and (fine[i] > 0.62 or (x + by) % 23 == 0):
					v = 2.0
				if (px % 64 == 6 or px % 64 == 58) and pu == 4:
					v = 7.0
				if Ps1Metal.hit(rot[i], 0.72, wear):
					v = minf(v, 1.8)
			if Ps1Metal.hit(holes[i], 0.84, wear):
				v = 0.0
			f[i] = v
	return f
