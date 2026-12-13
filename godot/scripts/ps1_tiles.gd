# PS1 texture pack (#472, docs/PS1_TEXTURES.md): turns a recipe's palette-index field into a small pixel image whose every
# pixel is exactly one Palette colour. Baked by tools/bake_ps1_pack.gd from data/ps1_pack.json; same seed gives the same pixels.
class_name Ps1Tiles
extends RefCounted

# 4x4 Bayer matrix (0..15): the ordered dither, same idea as shaders/retro.gdshader.
const BAYER := [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]

static func palette_colours(names: Array) -> Array[Color]:
	var consts := (Palette as GDScript).get_script_constant_map()
	var out: Array[Color] = []
	for nm in names:
		if not consts.has(String(nm)):
			push_error("Ps1Tiles: no Palette colour called %s" % nm)
			out.append(Color.MAGENTA)
		else:
			out.append(consts[String(nm)] as Color)
	return out

# The recipe's field (palette indexes, fractions allowed) before the dither. Add new recipes here.
static func field(kind: String, n: int, seed: int) -> PackedFloat32Array:
	match kind:
		"brick_red_sooty": return Ps1Walls.brick_red_sooty(n, seed)
		"brick_silicate": return Ps1Walls.brick_silicate(n, seed)
		"plaster_white_peeling": return Ps1Walls.plaster_white_peeling(n, seed)
		"plaster_grey_cracked": return Ps1Walls.plaster_grey_cracked(n, seed)
		"lamperia": return Ps1Walls.lamperia(n, seed)
		"panel_wall": return Ps1Walls.panel_wall(n, seed)
		"fence_concrete_rhombus": return Ps1Walls.fence_concrete_rhombus(n, seed)
		"tiles_15": return Ps1Walls.tiles_15(n, seed)
		"wallpaper_faded": return Ps1Walls.wallpaper_faded(n, seed)
		"boazeria": return Ps1Walls.boazeria(n, seed)
		"roofing_felt": return Ps1Walls.roofing_felt(n, seed)
		"eternit_corrugated": return Ps1Walls.eternit_corrugated(n, seed)
		"tin_corrugated_rust": return Ps1Walls.tin_corrugated_rust(n, seed)
		"steel_door_green": return Ps1Metal.steel_door_green(n, seed)
		"sheet_rust": return Ps1Metal.sheet_rust(n, seed)
		"sheet_checker": return Ps1Metal.sheet_checker(n, seed)
		"sheet_galvanized": return Ps1Metal.sheet_galvanized(n, seed)
		"window_steel_grid": return Ps1Metal.window_steel_grid(n, seed)
		"glass_block": return Ps1Metal.glass_block(n, seed)
		"concrete_oil": return Ps1Floors.concrete_oil(n, seed)
		"terrazzo": return Ps1Floors.terrazzo(n, seed)
		"linoleum_worn": return Ps1Floors.linoleum_worn(n, seed)
		"parquet_herringbone": return Ps1Floors.parquet_herringbone(n, seed)
		"boards_painted": return Ps1Floors.boards_painted(n, seed)
		"terracotta": return Ps1Floors.terracotta(n, seed)
	push_error("Ps1Tiles: unknown texture kind %s" % kind)
	return Ps1Draw.field(n)

# Palette index of one pixel: a whole number stays as it is, a fraction mixes the two neighbours by the Bayer pattern
# (`dither` 0 = hard steps, 1 = full mix).
static func index_at(v: float, x: int, y: int, dither: float, count: int) -> int:
	var b: float = (float(BAYER[(y & 3) * 4 + (x & 3)]) + 0.5) / 16.0
	var t: float = 0.5 + (b - 0.5) * dither
	return clampi(int(floorf(v + t)), 0, count - 1)

# Bakes one entry of data/ps1_pack.json to an RGB8 image. `seed_override` >= 0 replaces the entry's seed (for the test).
static func bake(kind: String, entry: Dictionary, dither: float, seed_override := -1) -> Image:
	var n := int(entry["size"])
	var seed := int(entry["seed"]) if seed_override < 0 else seed_override
	var cols := palette_colours(entry["palette"] as Array)
	var f := field(kind, n, seed)
	var bytes := PackedByteArray()
	bytes.resize(n * n * 3)
	for y in n:
		for x in n:
			var c := cols[index_at(f[y * n + x], x, y, dither, cols.size())]
			var o := (y * n + x) * 3
			bytes[o] = c.r8
			bytes[o + 1] = c.g8
			bytes[o + 2] = c.b8
	return Image.create_from_data(n, n, false, Image.FORMAT_RGB8, bytes)
