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
		"brick_red_clean": return Ps1Walls.brick_red_sooty(n, seed, 0.0)  # depot 6: soot comes from wall strips, not the tile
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
		"concrete_floor_dirty": return Ps1Floors.concrete_floor_dirty(n, seed)
		"terrazzo": return Ps1Floors.terrazzo(n, seed)
		"linoleum_worn": return Ps1Floors.linoleum_worn(n, seed)
		"parquet_herringbone": return Ps1Floors.parquet_herringbone(n, seed)
		"boards_painted": return Ps1Floors.boards_painted(n, seed)
		"terracotta": return Ps1Floors.terracotta(n, seed)
		"asphalt_cracked": return Ps1Ground.asphalt_cracked(n, seed)
		"road_slab": return Ps1Ground.road_slab(n, seed)
		"depot_slab_road": return Ps1Ground.depot_slab_road(n, seed)
		"road_slab_openwork": return Ps1Ground.road_slab_openwork(n, seed)
		"cobbles": return Ps1Ground.cobbles(n, seed)
		"ballast": return Ps1Ground.ballast(n, seed)
		"mud": return Ps1Ground.mud(n, seed)
		"grass_dead": return Ps1Ground.grass_dead(n, seed)
		"depot_yard_plaza": return Ps1Places.depot_yard_plaza(n, seed)
		"earth_trodden": return Ps1Places.earth_trodden(n, seed)
		"grass_autumn_dark": return Ps1Places.grass_autumn_dark(n, seed)
		"gravel_track": return Ps1Places.gravel_track(n, seed)
		"ditch_water": return Ps1Places.ditch_water(n, seed)
		"wagon_boards_rust": return Ps1Places.wagon_boards_rust(n, seed)
		"planks_door": return Ps1Places.planks_door(n, seed)
		"asphalt_worn_grey": return Ps1Places.asphalt_worn_grey(n, seed)
		"platform_slab": return Ps1Places.platform_slab(n, seed)
		"tiles_greygreen": return Ps1Places.tiles_greygreen(n, seed)
		"cellar_painted_wall": return Ps1Places.cellar_painted_wall(n, seed)
		"ceiling_slab": return Ps1Places.ceiling_slab(n, seed)
		"tunnel_tiles": return Ps1Metro.tunnel_tiles(n, seed)
		"tubing_castiron": return Ps1Metro.tubing_castiron(n, seed)
		"patch_tin_boards": return Ps1Metro.patch_tin_boards(n, seed)
		"sleeper_creosote": return Ps1Industry.sleeper_creosote(n, seed)
		"sleeper_concrete": return Ps1Industry.sleeper_concrete(n, seed)
		"ballast_oily": return Ps1Industry.ballast_oily(n, seed)
		"rail_side": return Ps1Industry.rail_side(n, seed)
		"wagon_wall_brown": return Ps1Industry.wagon_wall_brown(n, seed)
		"wagon_deck_boards": return Ps1Industry.wagon_deck_boards(n, seed)
		"loco_skin": return Ps1Industry.loco_skin(n, seed)
		"grating_deck": return Ps1Industry.grating_deck(n, seed)
		"platform_edge": return Ps1Industry.platform_edge(n, seed)
		"pipe_steel_rust": return Ps1Industry.pipe_steel_rust(n, seed)
		"pipe_cladding_sheet": return Ps1Industry.pipe_cladding_sheet(n, seed)
		"pipe_wrap_felt": return Ps1Industry.pipe_wrap_felt(n, seed)
		"pipe_cast_tar": return Ps1Industry.pipe_cast_tar(n, seed)
		"pipe_painted_bands": return Ps1Industry.pipe_painted_bands(n, seed)
		"chimney_brick_sooty": return Ps1Smoke.chimney_brick_sooty(n, seed)
		"plaster_soot_streaks": return Ps1Smoke.plaster_soot_streaks(n, seed)
		"ceiling_soot": return Ps1Smoke.ceiling_soot(n, seed)
		"chimney_steel": return Ps1Smoke.chimney_steel(n, seed)
		"slag_ash": return Ps1Smoke.slag_ash(n, seed)
	push_error("Ps1Tiles: unknown texture kind %s" % kind)
	return Ps1Draw.field(n)

# The same, drawn more or less worn (`wear` 1.0 = the base texture; see Ps1Walls). Kinds that have wear variants: has_wear().
static func field_wear(kind: String, n: int, seed: int, wear: float) -> PackedFloat32Array:
	if kind in Ps1Walls.WEAR_KINDS:
		return Ps1Walls.make(kind, n, seed, wear)
	if kind in Ps1Metal.WEAR_KINDS:
		return Ps1Metal.make(kind, n, seed, wear)
	if kind in Ps1Floors.WEAR_KINDS:
		return Ps1Floors.make(kind, n, seed, wear)
	if kind in Ps1Ground.WEAR_KINDS:
		return Ps1Ground.make(kind, n, seed, wear)
	if kind in Ps1Places.WEAR_KINDS:
		return Ps1Places.make(kind, n, seed, wear)
	if kind in Ps1Metro.WEAR_KINDS:
		return Ps1Metro.make(kind, n, seed, wear)
	if kind in Ps1Industry.WEAR_KINDS:
		return Ps1Industry.make(kind, n, seed, wear)
	if kind in Ps1Smoke.WEAR_KINDS:
		return Ps1Smoke.make(kind, n, seed, wear)
	push_error("Ps1Tiles: %s has no wear variants" % kind)
	return Ps1Draw.field(n)

static func has_wear(kind: String) -> bool:
	return kind in Ps1Walls.WEAR_KINDS or kind in Ps1Metal.WEAR_KINDS or kind in Ps1Floors.WEAR_KINDS or kind in Ps1Ground.WEAR_KINDS or kind in Ps1Metro.WEAR_KINDS or kind in Ps1Places.WEAR_KINDS or kind in Ps1Industry.WEAR_KINDS or kind in Ps1Smoke.WEAR_KINDS

# Everything the pack bakes, as {name, entry, wear, base}: each texture (wear 1.0), and for kinds with wear variants also
# `<name>_light` and `<name>_heavy`. Wear levels: data/ps1_pack.json "wearLevels", per texture overridable by "wear": {"light": .., "heavy": ..}.
static func entries(cfg: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var levels := cfg.get("wearLevels", {}) as Dictionary
	var texs := cfg["textures"] as Dictionary
	for name in texs:
		var e := texs[name] as Dictionary
		out.append({"name": String(name), "entry": e, "wear": 1.0, "base": String(name)})
		if has_wear(String(name)):
			var own := e.get("wear", {}) as Dictionary
			for level in ["light", "heavy"]:
				out.append({"name": "%s_%s" % [name, level], "entry": e, "wear": float(own.get(level, levels.get(level, 1.0))), "base": String(name)})
	return out

# Palette index of one pixel: a whole number stays as it is, a fraction mixes the two neighbours by the Bayer pattern
# (`dither` 0 = hard steps, 1 = full mix).
static func index_at(v: float, x: int, y: int, dither: float, count: int) -> int:
	var b: float = (float(BAYER[(y & 3) * 4 + (x & 3)]) + 0.5) / 16.0
	var t: float = 0.5 + (b - 0.5) * dither
	return clampi(int(floorf(v + t)), 0, count - 1)

# Bakes one entry of data/ps1_pack.json to an RGB8 image (`kind` = the base texture's name). `seed_override` >= 0 replaces the entry's seed (for the test).
static func bake(kind: String, entry: Dictionary, dither: float, seed_override := -1, wear := 1.0) -> Image:
	var n := int(entry["size"])
	var seed := int(entry["seed"]) if seed_override < 0 else seed_override
	var cols := palette_colours(entry["palette"] as Array)
	if bool(entry.get("shaderWear", false)):  # #588: drawn calm, the damage is laid out by world position in surface_wear.gdshader
		wear = 0.0
	var f := field(kind, n, seed) if wear == 1.0 else field_wear(kind, n, seed, wear)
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
