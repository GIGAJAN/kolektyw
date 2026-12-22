# The game's own font (#670, #655): a worn office typewriter in fat pixels, the same on every computer. Two sizes, both
# monospaced on whole pixels: body() (capital 9 px, 9 px a letter) and heading() (18 px, 18 px a letter).
# They look right only at whole multiples: font size = size_of(font, k), k = 1, 2, 3; anything else snaps to one of those.
# Letters: pixel_font_glyphs.gd (drawn by hand), inked by pixel_font_art.gd, baked by tools/bake_pixel_font.gd.
extends RefCounted

const DIR := "res://materials/ui/"
# The order of the letters on the sheet; the first one is the space.
const ORDER := " ABCDEFGHIJKLMNOPQRSTUVWXYZŁĄĆĘŃÓŚŹŻabcdefghijklmnopqrstuvwxyząćęłńóśźż0123456789" \
	+ "АБВГДЕЁЖЗИЙКЛМНОПРСТУФХЦЧШЩЪЫЬЭЮЯабвгдеёжзийклмнопрстуфхцчшщъыьэюя" \
	+ ".,:;!?-–—()[]{}/\\|%+=\"'`„”“«»·•°<>*#&@^$_~×№…→←↑↓✓²−≈💰🔥🔦🚐🚗🚲"
const COLUMNS := 16
# In body pixels; the heading is exactly twice that. CELL = one letter on the sheet with a rim of 1 for its outline.
const CELL := Vector2i(10, 19)
const ADVANCE := 9
const ASCENT := 13
const DESCENT := 4

static var _fonts := {}

static func body() -> FontFile:
	return _font("body", 1)

static func heading() -> FontFile:
	return _font("heading", 2)

# The font size that draws every pixel of the letters as k x k pixels.
static func size_of(font: FontFile, k: int) -> int:
	return font.fixed_size * maxi(1, k)

static func _font(sheet: String, s: int) -> FontFile:
	if not _fonts.has(sheet):
		_fonts[sheet] = build((load(DIR + "typewriter_%s.png" % sheet) as Texture2D).get_image(), s)
	return _fonts[sheet]

# The sheet holds the letters on top and their outlines (one block lower), in the same order.
static func build(sheet: Image, s: int) -> FontFile:
	sheet.clear_mipmaps()
	sheet.convert(Image.FORMAT_LA8)
	var f := FontFile.new()
	f.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	f.allow_system_fallback = false
	f.fixed_size = (ASCENT + DESCENT) * s
	f.fixed_size_scale_mode = TextServer.FIXED_SIZE_SCALE_INTEGER_ONLY
	f.set_cache_ascent(0, f.fixed_size, ASCENT * s)
	f.set_cache_descent(0, f.fixed_size, DESCENT * s)
	var block := Vector2i(0, rows() * CELL.y * s)
	for outline in 2:
		var key := Vector2i(f.fixed_size, outline)
		f.set_texture_image(0, key, 0, sheet)
		for i in ORDER.length():
			var code := ORDER.unicode_at(i)
			var at := Vector2i(i % COLUMNS, i / COLUMNS) * CELL * s + block * outline
			f.set_glyph_advance(0, f.fixed_size, code, Vector2(ADVANCE * s, 0))
			f.set_glyph_offset(0, key, code, Vector2(-s, -(ASCENT + 1) * s))
			f.set_glyph_size(0, key, code, Vector2(CELL * s))
			f.set_glyph_uv_rect(0, key, code, Rect2(at, CELL * s))
			f.set_glyph_texture_idx(0, key, code, 0)
	return f

static func rows() -> int:
	return ceili(float(ORDER.length()) / COLUMNS)
