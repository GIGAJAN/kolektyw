# The look shared by the two stealth bars (noise_bar.gd, visibility_bar.gd): a chunky gauge of small blocks in the fat
# pixels of the picture, painted by the same hand as the eye (stealth_eye_draw.gd): lit from above, grain, 4 x 4 Bayer dither,
# a black edge, a few dead and chipped pixels; no smooth gradient, no plain flat colour. Colours only from palette.gd. Static helpers.
# The three pictures of a bar (dark, lit, lit red) are painted once per size; a frame only shows more or less of the lit one.
extends RefCounted

const PixelFont := preload("res://scripts/pixel_font.gd")
const EyeDraw := preload("res://scripts/stealth_eye_draw.gd")

const BLOCK := 5    # one block of the gauge and the dark gap after it
const EDGE := 1     # black edge around the fill
# The little dog, side view, nose to the right: "#" coat, "d" its shaded legs and belly, "n" nose, "e" eye.
const DOG := [
	"...............##......",
	"...............###.....",
	"#.............######...",
	"##............##e#####.",
	".##..........#######nn.",
	"..################dd...",
	"...##############......",
	"...##############......",
	"...##dddddddd####......",
	"...#d........#d#.......",
	"...#d........#.d.......",
	"...#.d.......#.d.......",
	"...##.d......##.d......"]

static var _pictures := {}
static var _dogs := {}

static func canvas(painter: Callable) -> Control:
	var c := Control.new()
	c.set_anchors_preset(Control.PRESET_TOP_LEFT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST  # hard pixels
	c.draw.connect(painter)
	return c

## How many of `width` pixels are lit at `frac` (0..1).
static func fill_pixels(width: float, frac: float) -> int:
	return roundi(width * clampf(frac, 0.0, 1.0))

## The gauge, filled to `frac` (0..1). Returns the inner rect (where the ticks are measured).
static func gauge(c: Control, origin: Vector2, size: Vector2, frac: float, red: bool) -> Rect2:
	var inner := Rect2(origin + Vector2.ONE * EDGE, size - Vector2.ONE * EDGE * 2.0)
	c.draw_texture(picture(size, "dark"), origin)
	var lit := fill_pixels(inner.size.x, frac)
	if lit > 0:
		var part := Rect2(EDGE, EDGE, lit, inner.size.y)
		c.draw_texture_rect_region(picture(size, "red" if red else "lit"), Rect2(origin + part.position, part.size), part)
	return inner

static func picture(size: Vector2, kind: String) -> ImageTexture:
	var key := "%s %dx%d" % [kind, size.x, size.y]
	if not _pictures.has(key):
		_pictures[key] = ImageTexture.create_from_image(paint(Vector2i(size), kind))
	return _pictures[key]

static func paint(size: Vector2i, kind: String) -> Image:
	var tones: Array[Color] = [Palette.NEAR_BLACK, Palette.STEEL_DARK, Palette.STEEL_DARK]
	if kind == "lit":
		tones = [Palette.CONCRETE_DARK, Palette.CONCRETE, Palette.TEXT_PAPER]
	elif kind == "red":
		tones = [Palette.EYE_VEIN, Palette.WARNING_RED, Palette.WARNING_RED]
	var img := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	img.fill(Palette.NEAR_BLACK)
	for corner in [Vector2i(0, 0), Vector2i(size.x - 1, 0), Vector2i(0, size.y - 1), Vector2i(size.x - 1, size.y - 1)]:
		img.set_pixelv(corner, Color(Palette.NEAR_BLACK, 0.0))   # not a perfect box
	var h := size.y - EDGE * 2
	for y in h:
		for x in size.x - EDGE * 2:
			if x % BLOCK == BLOCK - 1:
				continue   # the gap between two blocks
			var block := x / BLOCK
			var chip := EyeDraw._hash(block * 3 + 1, 7)
			if (chip < 0.3 and y == 0 and x % BLOCK == 0) or (chip > 0.72 and y == h - 1 and x % BLOCK == BLOCK - 2):
				continue   # a corner is knocked off
			# lit from above, rounder at the bottom; every block a little different, grain on top
			var t := 1.75 - 1.7 * float(y) / float(h - 1) + (chip - 0.5) * 0.5 + (EyeDraw._hash(x, y) - 0.5) * 0.5
			var step := clampf(t, 0.0, 1.99)
			var up := fposmod(step, 1.0) > (float(EyeDraw.BAYER[y % 4][x % 4]) + 0.5) / 16.0
			img.set_pixel(x + EDGE, y + EDGE, tones[int(step) + (1 if up else 0)])
	return img

# Where `value` (1..100) falls on the bar.
static func _tick_x(inner: Rect2, value: float) -> float:
	return inner.position.x + fill_pixels(inner.size.x, value / 100.0)

## A pale tick over the whole bar at `value` (1..100): the guard's threshold.
static func guard_tick(c: Control, inner: Rect2, value: float, width: float) -> void:
	var at := Rect2(_tick_x(inner, value) - 1.0, inner.position.y - 3.0, width, inner.size.y + 6.0)
	c.draw_rect(at.grow(1.0), Palette.NEAR_BLACK)
	c.draw_rect(at, Palette.TEXT_PAPER)

## The dog's: brown, with a notch on top.
static func dog_tick(c: Control, inner: Rect2, value: float, width: float) -> void:
	var at := Rect2(_tick_x(inner, value) - 1.0, inner.position.y - 2.0, width, inner.size.y + 4.0)
	var notch := Rect2(at.position + Vector2(-2.0, -2.0), Vector2(width + 4.0, 2.0))
	c.draw_rect(at.grow(1.0), Palette.NEAR_BLACK)
	c.draw_rect(notch.grow(1.0), Palette.NEAR_BLACK)
	c.draw_rect(at, Palette.DOG_MUZZLE)
	c.draw_rect(notch, Palette.DOG_MUZZLE)

## The number and the name to the right of the bar (never on it: they would hide the fill). Returns where they end (x).
static func texts(c: Control, origin: Vector2, size: Vector2, number: int, label: String) -> float:
	var x := origin.x + size.x + 5.0
	var y := origin.y + size.y - 1.0
	_text(c, Vector2(x, y), str(number).lpad(3), Palette.TEXT_PAPER)
	x += 3 * PixelFont.ADVANCE + 6.0
	_text(c, Vector2(x, y), label, Palette.PAPER)
	return x + label.length() * PixelFont.ADVANCE

static func _text(c: Control, at: Vector2, text: String, ink: Color) -> void:
	var font := PixelFont.body()
	var fs := PixelFont.size_of(font, 1)
	c.draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 1, Palette.NEAR_BLACK)  # the font's own edge
	c.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)

## The little dog: half gone when it finds nothing, bright when it does, scent wisps before its nose, sound marks over its ear.
static func dog(c: Control, at: Vector2, lit: bool, smells: bool, hears: bool) -> void:
	c.draw_texture(_dog_picture(lit), at, Color.WHITE if lit else Color(Color.WHITE, 0.6))
	if smells:
		for wisp in [[Vector2(26, 4), Vector2(27, 3), Vector2(28, 3)], [Vector2(26, 7), Vector2(27, 7), Vector2(28, 6)]]:
			_pixels(c, at, wisp)
	if hears:
		_pixels(c, at, [Vector2(12, 0), Vector2(13, -1), Vector2(14, -2), Vector2(15, -2), Vector2(20, -2), Vector2(21, -1), Vector2(22, 0)])

static func _pixels(c: Control, at: Vector2, list: Array) -> void:
	for p: Vector2 in list:
		c.draw_rect(Rect2(at + p, Vector2.ONE).grow(1.0), Palette.NEAR_BLACK)
	for p: Vector2 in list:
		c.draw_rect(Rect2(at + p, Vector2.ONE), Palette.TEXT_PAPER)

static func _dog_picture(lit: bool) -> ImageTexture:
	if not _dogs.has(lit):
		var inks := {"#": Palette.DOG_MUZZLE if lit else Palette.DOG_COAT, "d": Palette.DOG_COAT if lit else Palette.RUST,
			"n": Palette.NEAR_BLACK, "e": Palette.TEXT_PAPER if lit else Palette.NEAR_BLACK}
		var w := String(DOG[0]).length()
		var img := Image.create_empty(w + 2, DOG.size() + 2, false, Image.FORMAT_RGBA8)
		for edge in [true, false]:
			for y in DOG.size():
				for x in w:
					if DOG[y][x] == ".":
						continue
					if edge:
						img.fill_rect(Rect2i(x, y, 3, 3), Palette.NEAR_BLACK)
					else:
						img.set_pixel(x + 1, y + 1, inks[DOG[y][x]])
		_dogs[lit] = ImageTexture.create_from_image(img)
	return _dogs[lit]
