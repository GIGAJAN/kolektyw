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

# The recipe's field (palette indexes, fractions allowed) before the dither; `wear` 1.0 = plain, 0 = calm. Add new recipes here.
static func field(kind: String, n: int, seed: int, wear := 1.0) -> PackedFloat32Array:
	match kind:
		"sheet_galvanized": return Ps1Metal.sheet_galvanized(n, seed, wear)
		"grating_deck": return Ps1Metal.grating_deck(n, seed, wear)
	push_error("Ps1Tiles: unknown texture kind %s" % kind)
	return Ps1Draw.field(n)

# Everything the pack bakes, as {name, entry, wear, base}: each texture (wear 1.0) and its variants
# `<name>_light` and `<name>_heavy`. Wear levels: data/ps1_pack.json "wearLevels", per texture overridable by "wear": {"light": .., "heavy": ..}.
static func entries(cfg: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var levels := cfg.get("wearLevels", {}) as Dictionary
	var texs := cfg["textures"] as Dictionary
	for name in texs:
		var e := texs[name] as Dictionary
		out.append({"name": String(name), "entry": e, "wear": 1.0, "base": String(name)})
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
	var f := field(kind, n, seed, wear)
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
