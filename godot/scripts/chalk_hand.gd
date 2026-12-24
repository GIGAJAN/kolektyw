# Writes with chalk at play time (#953): letters are cut from the baked sheet materials/chalk/chalk.png (chalk_art.gd), each as wide
# as it was drawn, a little off the line, neighbours never the same drawing. Everything here is a plain copy of pixels, so a whole
# board is written in a few milliseconds. Nothing is random: the same words with the same seed look the same on every computer.
extends RefCounted

const Art := preload("res://scripts/chalk_art.gd")
const GAP := 4.0
const SPACE := 14.0

static var _sheet: Image
static var _ink := {}   # cell -> the part of it that has chalk on it

static func picture(n: String) -> Image:
	var img := (load(Art.DIR + n + ".png") as Texture2D).get_image()
	img.clear_mipmaps()
	img.convert(Image.FORMAT_RGBA8)
	return img

static func _cell(i: int) -> Rect2i:
	if _sheet == null:
		_sheet = picture("chalk")
	if not _ink.has(i):
		var all := Art.cell_rect(i)
		var used := _sheet.get_region(all).get_used_rect()
		_ink[i] = Rect2i(all.position.x + used.position.x, all.position.y, used.size.x, all.size.y)
	return _ink[i]

static func width(text: String, gap := GAP) -> float:
	var w := 0.0
	for ch in text:
		w += SPACE if ch == " " else _cell(Art.cells(ch)[0]).size.x + gap
	return maxf(0.0, w - gap)

# `at` = top left of the capitals, `slope` = pixels down per pixel to the right; longer than `max_w` = the letters crowd together.
# Returns the box the chalk takes.
static func write(img: Image, text: String, at: Vector2, rnd_seed: int, slope := 0.0, max_w := 0.0) -> Rect2:
	var rng := RandomNumberGenerator.new()
	rng.seed = rnd_seed * 131   # not from the words: a clock may change its last digit and the rest must stand still
	var gap := GAP
	if max_w > 0.0 and width(text) > max_w and text.length() > 1:
		gap = maxf(-7.0, GAP - (width(text) - max_w) / (text.length() - 1))
	var x := at.x
	var turn := {}   # letter -> which drawing is next
	for ch in text:
		if ch == " ":
			x += SPACE * rng.randf_range(0.85, 1.2)
			continue
		var cells := Art.cells(ch)
		turn[ch] = int(turn.get(ch, rng.randi() % cells.size())) + 1
		var src := _cell(cells[turn[ch] % cells.size()])
		var y := at.y + (x - at.x) * slope + rng.randf_range(-1.8, 1.8) - Art.FOOT.y
		img.blend_rect(_sheet, src, Vector2i(roundi(x), roundi(y)))
		x += src.size.x + gap + rng.randf_range(-1.0, 1.0)
	return Rect2(at.x, at.y, x - gap - at.x, Art.UNIT * 6.0 + absf(slope) * (x - at.x))
