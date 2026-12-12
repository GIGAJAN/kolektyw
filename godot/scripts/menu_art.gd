# Hand-made look of the menu, drawn in code (no image files, no fonts shipped): torn paper, cardboard,
# rusty plates, masking tape, a stencilled title, tape-measure slider, scratched-in tick boxes.
# Everything is made of Palette colours, low-res (one texture pixel = PX screen pixels) and dirty on purpose.
# Used by menu.gd, menu_scrap.gd, menu_sheet.gd. Textures are cached by their parameters.
extends RefCounted

const PX := 2  # one texture pixel = 2 screen pixels: chunky and a bit rough

# How ragged each kind of scrap is (in texture pixels): amp = deepest bite, jump = chance of a tear, smooth = wobble.
const KINDS := {
	"paper": {"amp": 3.5, "jump": 0.07, "smooth": 0.55},
	"card": {"amp": 3.0, "jump": 0.05, "smooth": 0.5},
	"plate": {"amp": 1.4, "jump": 0.02, "smooth": 0.25},
	"tape": {"amp": 0.9, "jump": 0.0, "smooth": 0.25},
}

static var _cache := {}

static func base_color(kind: String) -> Color:
	match kind:
		"paper":
			return Palette.PAPER.lerp(Palette.TEXT_PAPER, 0.12)
		"card":
			return Palette.STRAW.lerp(Palette.PAPER, 0.4)
		"plate":
			return Palette.RUST
		_:
			return Palette.PAPER.lerp(Palette.TEXT_PAPER, 0.4)

static func _shade(c: Color, k: float) -> Color:
	return Color(clampf(c.r * k, 0.0, 1.0), clampf(c.g * k, 0.0, 1.0), clampf(c.b * k, 0.0, 1.0), c.a)

# How far each row/column is bitten in from its edge: a wobbling walk with now and then a torn-off bite.
static func _profile(n: int, rng: RandomNumberGenerator, amp: float, jump: float, smooth: float) -> PackedFloat32Array:
	var p := PackedFloat32Array()
	p.resize(n)
	var v := rng.randf() * amp * 0.5
	for i in n:
		v += rng.randf_range(-smooth, smooth)
		if rng.randf() < jump:
			v += rng.randf_range(-amp, amp) * 0.8
		v = clampf(v, 0.0, amp)
		p[i] = v
	return p

# Upscale with nearest so pixels stay chunky, then wrap as a texture.
static func _tex(img: Image, scale := PX) -> ImageTexture:
	if scale > 1:
		img.resize(img.get_width() * scale, img.get_height() * scale, Image.INTERPOLATE_NEAREST)
	return ImageTexture.create_from_image(img)

static func _stamp(img: Image, p: Vector2, r: float, col: Color) -> void:
	for y in range(int(p.y - r - 1.0), int(p.y + r + 2.0)):
		for x in range(int(p.x - r - 1.0), int(p.x + r + 2.0)):
			if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
				if Vector2(x + 0.5, y + 0.5).distance_to(p) <= r:
					img.set_pixel(x, y, col)

# A hand-drawn line: a row of slightly shaky dabs.
static func _line(img: Image, a: Vector2, b: Vector2, col: Color, thick: float, rng: RandomNumberGenerator) -> void:
	var n := int(a.distance_to(b) * 2.0) + 1
	for i in n + 1:
		var q := a.lerp(b, float(i) / n) + Vector2(rng.randf_range(-0.3, 0.3), rng.randf_range(-0.3, 0.3))
		_stamp(img, q, thick * 0.5, col)

# ---- scraps ----

# Returns [base image, wear image]: the wear image holds specks and scratches copied from the base,
# drawn over the text so the ink looks worn off.
static func _scrap_images(kind: String, w: int, h: int, seed: int) -> Array:
	var iw := maxi(8, w / PX)
	var ih := maxi(6, h / PX)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var k: Dictionary = KINDS[kind]
	var amp: float = k["amp"]
	var jump: float = k["jump"]
	var smooth: float = k["smooth"]
	var left := _profile(ih, rng, amp, jump, smooth)
	var right := _profile(ih, rng, amp, jump, smooth)
	var top := _profile(iw, rng, amp, jump, smooth)
	var bot := _profile(iw, rng, amp, jump, smooth)
	if kind == "tape":  # ends cut with scissors: a zigzag
		var o1 := rng.randf() * 6.0
		var o2 := rng.randf() * 6.0
		for i in ih:
			left[i] = absf(fposmod(i + o1, 6.0) - 3.0) * 0.9
			right[i] = absf(fposmod(i + o2, 6.0) - 3.0) * 0.9
	var corners := [Vector2(0, 0), Vector2(iw - 1, 0), Vector2(0, ih - 1), Vector2(iw - 1, ih - 1)]
	var cuts: Array = []  # chipped corners: [corner, size]
	if kind != "tape":
		for i in rng.randi_range(1, 2):
			cuts.append([corners[rng.randi_range(0, 3)], rng.randi_range(3, 7)])
	var noise := FastNoiseLite.new()
	noise.seed = seed
	noise.frequency = 0.09
	var stain := FastNoiseLite.new()
	stain.seed = seed + 7
	stain.frequency = 0.025
	var streak := FastNoiseLite.new()
	streak.seed = seed + 11
	streak.frequency = 0.12
	var base := base_color(kind)
	if kind == "tape":
		base.a = 0.94
	var crease := -10
	var crease_vertical := rng.randf() < 0.6
	if kind == "paper" and rng.randf() < 0.75:
		crease = rng.randi_range((iw if crease_vertical else ih) / 5, (iw if crease_vertical else ih) * 4 / 5)
	var img := Image.create(iw, ih, false, Image.FORMAT_RGBA8)
	for y in ih:
		for x in iw:
			if x < left[y] or x >= iw - right[y] or y < top[x] or y >= ih - bot[x]:
				continue
			var chipped := false
			for c in cuts:
				var cp: Vector2 = c[0]
				if absf(x - cp.x) + absf(y - cp.y) < float(c[1]):
					chipped = true
			if chipped:
				continue
			var d := minf(minf(x - left[y], iw - 1.0 - right[y] - x), minf(y - top[x], ih - 1.0 - bot[x] - y))
			var col := _shade(base, 1.0 + noise.get_noise_2d(x, y) * 0.16)
			var s := stain.get_noise_2d(x, y)
			if s > 0.2:
				col = col.lerp(Palette.FOG_CELLAR if kind == "plate" else Palette.WOOD_DARK, minf(0.7, (s - 0.2) * 1.1))
			if kind == "plate":  # rust runs down in streaks
				var st := streak.get_noise_2d(x * 0.3, y * 1.8)
				if st > 0.25:
					col = col.lerp(Palette.COPPER.darkened(0.55), minf(0.8, (st - 0.25) * 1.6))
			if rng.randf() < 0.012:
				col = col.darkened(0.4)  # a speck of dirt
			if d < 1.2:
				col = col.lerp(Palette.TEXT_PAPER, 0.45) if kind != "plate" else col.darkened(0.4)  # torn fibres / bent metal edge
			elif kind == "card" and d < 2.6 and (x + y) % 2 == 0:
				col = col.lerp(Palette.PAPER, 0.3)  # corrugated layer showing at the tear
			var cx := x if crease_vertical else y
			if cx == crease + ((y >> 3) & 1 if crease_vertical else (x >> 3) & 1):
				col = _shade(col, 0.72)  # a fold line, not quite straight
			elif cx == crease + 1:
				col = _shade(col, 1.1)
			img.set_pixel(x, y, col)
	if kind == "plate" and iw >= 20 and ih >= 12:  # four bolts
		for bp in [Vector2i(4, 4), Vector2i(iw - 5, 4), Vector2i(4, ih - 5), Vector2i(iw - 5, ih - 5)]:
			if img.get_pixel(bp.x, bp.y).a > 0.0:
				_stamp(img, Vector2(bp) + Vector2(0.5, 0.5), 1.7, Palette.ALUMINIUM.darkened(0.5))
				img.set_pixel(bp.x, bp.y, Palette.ALUMINIUM.darkened(0.15))
	var wear := Image.create(iw, ih, false, Image.FORMAT_RGBA8)
	var wn := FastNoiseLite.new()
	wn.seed = seed + 3
	wn.frequency = 0.35
	for y in ih:
		for x in iw:
			var p := img.get_pixel(x, y)
			if p.a > 0.0 and (wn.get_noise_2d(x, y) > 0.45 or rng.randf() < 0.008):
				wear.set_pixel(x, y, p)
	for i in rng.randi_range(2, 3):  # scratches
		var a := Vector2(rng.randf() * iw, rng.randf() * ih)
		var b := a + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(6.0, 18.0)
		var n := int(a.distance_to(b))
		for j in n:
			var q := a.lerp(b, float(j) / maxi(1, n))
			var qi := Vector2i(int(q.x), int(q.y))
			if qi.x >= 0 and qi.y >= 0 and qi.x < iw and qi.y < ih and img.get_pixel(qi.x, qi.y).a > 0.0:
				wear.set_pixel(qi.x, qi.y, _shade(img.get_pixel(qi.x, qi.y), 1.18))
	return [img, wear]

# {"tex": scrap, "wear": overlay to draw above the text}
static func scrap(kind: String, w: int, h: int, seed: int) -> Dictionary:
	var key := "%s_%d_%d_%d" % [kind, w, h, seed]
	if _cache.has(key):
		return _cache[key]
	var im := _scrap_images(kind, w, h, seed)
	var out := {"tex": _tex(im[0] as Image), "wear": _tex(im[1] as Image)}
	_cache[key] = out
	return out

# ---- the stencilled title ----

static func _rect(x0: float, y0: float, x1: float, y1: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(x0, y0), Vector2(x1, y0), Vector2(x1, y1), Vector2(x0, y1)])

static func _poly(pts: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in pts:
		out.append(Vector2(p[0], p[1]))
	return out

# Stencil letters on a grid 8 units high: [width, parts]. Gaps between parts are the stencil bridges.
static func _glyph(ch: String) -> Array:
	match ch:
		"Z":
			return [5.0, [_rect(0, 0, 5, 1.4), _poly([[3.5, 1.7], [5, 1.7], [1.5, 6.3], [0, 6.3]]), _rect(0, 6.6, 5, 8)]]
		"Ł":
			return [5.0, [_rect(0, 0, 1.6, 6.3), _rect(0, 6.6, 5, 8), _poly([[-0.5, 4.4], [2.3, 2.8], [2.5, 3.6], [-0.3, 5.2]])]]
		"O":
			return [5.0, [_rect(0.5, 0, 4.5, 1.4), _rect(0.5, 6.6, 4.5, 8), _rect(0, 1.7, 1.5, 6.3), _rect(3.5, 1.7, 5, 6.3)]]
		"M":
			return [6.6, [_rect(0, 0, 1.5, 8), _rect(5.1, 0, 6.6, 8), _poly([[1.8, 0], [3.0, 0], [4.0, 5.4], [2.7, 5.4]]), _poly([[4.8, 0], [3.6, 0], [2.6, 5.4], [3.9, 5.4]])]]
		"I":
			return [1.6, [_rect(0, 0, 1.6, 8)]]
		"A":
			return [5.6, [_poly([[0, 8], [1.5, 8], [2.7, 0], [2.0, 0]]), _poly([[2.9, 0], [3.6, 0], [5.6, 8], [4.1, 8]]), _rect(1.6, 5.0, 4.0, 6.2)]]
		"R":
			return [5.2, [_rect(0, 0, 1.5, 8), _rect(1.8, 0, 4.2, 1.3), _rect(1.8, 3.4, 4.2, 4.7), _rect(3.7, 1.6, 5.2, 3.1), _poly([[2.4, 5.0], [3.8, 5.0], [5.2, 8], [3.7, 8]])]]
	return [3.0, []]

# A rusty plate with the word stencilled and sprayed on it: crooked letters, ink bleed, worn paint, drips.
static func title_plate(text: String, seed: int) -> ImageTexture:
	var key := "title_%s_%d" % [text, seed]
	if _cache.has(key):
		return _cache[key]
	var u := 5.0  # texture pixels per grid unit
	var gap := 1.5
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var total := 0.0
	for ch in text:
		total += float(_glyph(ch)[0]) + gap
	var pad := 15
	var iw := int((total - gap) * u) + pad * 2
	var ih := int(8.0 * u) + pad * 2 + 6
	var im := _scrap_images("plate", iw * PX, ih * PX, seed)
	var img: Image = im[0]
	var wear: Image = im[1]
	var mask := PackedByteArray()
	mask.resize(iw * ih)
	var cx := float(pad)
	for ch in text:
		var g := _glyph(ch)
		var gw: float = g[0]
		var rot := rng.randf_range(-0.07, 0.07)  # each letter a little crooked
		var sc := rng.randf_range(0.95, 1.05)
		var dy := rng.randf_range(-0.35, 0.35) * u
		var origin := Vector2(cx, pad + 3.0 + dy)
		var centre := Vector2(gw * 0.5, 4.0)
		for part in (g[1] as Array):
			var pts := PackedVector2Array()
			for p in (part as PackedVector2Array):
				pts.append((((p - centre).rotated(rot)) * sc + centre) * u + origin)
			var lo := Vector2(1e9, 1e9)
			var hi := Vector2(-1e9, -1e9)
			for p in pts:
				lo = lo.min(p)
				hi = hi.max(p)
			for y in range(maxi(0, int(lo.y)), mini(ih, int(hi.y) + 1)):
				for x in range(maxi(0, int(lo.x)), mini(iw, int(hi.x) + 1)):
					if Geometry2D.is_point_in_polygon(Vector2(x + 0.5, y + 0.5), pts):
						mask[y * iw + x] = 1
		cx += (gw + gap) * u
	var wn := FastNoiseLite.new()
	wn.seed = seed + 5
	wn.frequency = 0.3
	for y in ih:  # worn paint: the metal shows through in patches
		for x in iw:
			if mask[y * iw + x] == 1 and (wn.get_noise_2d(x, y) > 0.4 or rng.randf() < 0.02):
				mask[y * iw + x] = 0
	var paint := Palette.PAPER.lerp(Palette.TEXT_PAPER, 0.55)
	var drips: Array = []
	for y in ih:
		for x in iw:
			var here := mask[y * iw + x] == 1
			if here:
				img.set_pixel(x, y, _shade(paint, rng.randf_range(0.88, 1.04)))
				if y + 1 < ih and mask[(y + 1) * iw + x] == 0 and rng.randf() < 0.05:
					drips.append(Vector2i(x, y))
			elif img.get_pixel(x, y).a > 0.0:
				var near := (x > 0 and mask[y * iw + x - 1] == 1) or (x + 1 < iw and mask[y * iw + x + 1] == 1) \
					or (y > 0 and mask[(y - 1) * iw + x] == 1) or (y + 1 < ih and mask[(y + 1) * iw + x] == 1)
				if near and rng.randf() < 0.55:
					img.set_pixel(x, y, img.get_pixel(x, y).lerp(paint, 0.4))  # ink bleeds into the rust
	for dp in drips:  # spray runs
		var dl := rng.randi_range(3, 9)
		for j in dl:
			var yy: int = dp.y + 1 + j
			if yy < ih and img.get_pixel(dp.x, yy).a > 0.0:
				img.set_pixel(dp.x, yy, img.get_pixel(dp.x, yy).lerp(paint, 0.7 - float(j) / dl * 0.6))
	for y in ih:  # a little of the old plate over the paint again
		for x in iw:
			if wear.get_pixel(x, y).a > 0.0 and mask[y * iw + x] == 1:
				img.set_pixel(x, y, wear.get_pixel(x, y))
	var out := _tex(img)
	_cache[key] = out
	return out

# ---- settings widgets ----

# Slider track: a yellowed tape measure with notches.
static func tape_measure(w: int, h: int, seed: int) -> ImageTexture:
	var key := "measure_%d_%d_%d" % [w, h, seed]
	if _cache.has(key):
		return _cache[key]
	var iw := w / PX
	var ih := h / PX
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var noise := FastNoiseLite.new()
	noise.seed = seed
	noise.frequency = 0.12
	var base := Palette.BRASS.lerp(Palette.STRAW, 0.5)
	var img := Image.create(iw, ih, false, Image.FORMAT_RGBA8)
	var l := rng.randi_range(0, 2)
	var r := rng.randi_range(0, 2)
	for y in ih:
		for x in iw:
			if x < l + (1 if y % 3 == 0 else 0) or x >= iw - r:
				continue
			var c := _shade(base, 1.0 + noise.get_noise_2d(x, y) * 0.18)
			if rng.randf() < 0.02:
				c = c.darkened(0.35)
			if y == 0 or y == ih - 1:
				c = c.darkened(0.3)
			img.set_pixel(x, y, c)
	var ink := Palette.FOG_CELLAR
	for x in range(3, iw - 2, 4):
		var tall := ((x - 3) / 4) % 5 == 0
		var th := 8 if tall else 4
		for y in range(ih - 1 - th, ih - 1):
			img.set_pixel(x, y, ink)
	var out := _tex(img)
	_cache[key] = out
	return out

# The slider handle: a thick red marker stroke with a blob on top.
static func slider_mark(h: int, seed: int) -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var ih := h / PX
	var img := Image.create(8, ih, false, Image.FORMAT_RGBA8)
	var x0 := 3.0
	for y in range(2, ih):
		x0 += rng.randf_range(-0.35, 0.35)
		_stamp(img, Vector2(x0 + 1.0, y + 0.5), 2.2, Palette.FOG_CELLAR)
	x0 = 3.0
	for y in range(2, ih):
		x0 += rng.randf_range(-0.35, 0.35)
		_stamp(img, Vector2(x0 + 1.0, y + 0.5), 1.2, Palette.WARNING_RED)
	_stamp(img, Vector2(4.0, 3.0), 3.0, Palette.FOG_CELLAR)
	_stamp(img, Vector2(4.0, 3.0), 2.0, Palette.WARNING_RED)
	return _tex(img)

# Tick box drawn in pencil; "checked" has an X scratched through it.
static func box_icon(checked: bool, seed: int) -> ImageTexture:
	var key := "box_%s_%d" % [checked, seed]
	if _cache.has(key):
		return _cache[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	var pencil := Palette.PANEL_DARK
	var c := [Vector2(2, 2), Vector2(12.5, 2.5), Vector2(12, 12.5), Vector2(2.5, 12)]
	for i in 4:  # four separate strokes that don't quite meet
		var a: Vector2 = c[i] + Vector2(rng.randf_range(-0.8, 0.8), rng.randf_range(-0.8, 0.8))
		var b: Vector2 = c[(i + 1) % 4] + Vector2(rng.randf_range(-1.4, 1.4), rng.randf_range(-1.4, 1.4))
		_line(img, a, b, pencil, 1.5, rng)
	if checked:
		_line(img, Vector2(0.5, 1.0), Vector2(13.5, 14.0), Palette.WARNING_RED, 2.0, rng)
		_line(img, Vector2(14.0, 0.5), Vector2(2.0, 14.5), Palette.WARNING_RED, 2.0, rng)
	var out := _tex(img)
	_cache[key] = out
	return out

# A loose red marker loop, 9-patch: shows which setting has the keyboard focus.
static func scribble_ring(seed: int) -> ImageTexture:
	var key := "ring_%d" % seed
	if _cache.has(key):
		return _cache[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var img := Image.create(72, 40, false, Image.FORMAT_RGBA8)
	var prev := Vector2.ZERO
	var steps := 110
	var ph1 := rng.randf() * TAU
	var ph2 := rng.randf() * TAU
	for i in steps + 1:
		var f := float(i) / steps
		var t := f * TAU * 1.18 + 0.5
		var wob := 1.0 + 0.09 * sin(t * 2.0 + ph1) + 0.05 * sin(t * 3.0 + ph2) + rng.randf_range(-0.015, 0.015)
		var drift := f * f * 5.0  # the loop doesn't close: the end overshoots inwards
		var p := Vector2(34, 20) + Vector2(cos(t) * (32.0 - drift) * wob, sin(t) * (15.0 - drift * 0.5) * wob)
		if i > 0:
			_line(img, prev, p, Palette.WARNING_RED, 2.0, rng)
		prev = p
	var out := _tex(img, 1)
	_cache[key] = out
	return out

# Pencil line points (for draw_polyline): a wobbly scribble back and forth between two x values.
static func scribble(x0: float, x1: float, y: float, passes: int, seed: int, wob := 1.6) -> PackedVector2Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var pts := PackedVector2Array()
	var dir := 1
	var yy := y
	for pass_i in passes:
		var a := x0 if dir == 1 else x1
		var b := x1 if dir == 1 else x0
		for i in 6:
			pts.append(Vector2(lerpf(a, b, float(i) / 5.0) + rng.randf_range(-1.0, 1.0), yy + rng.randf_range(-wob, wob)))
		yy += rng.randf_range(1.5, 3.0)
		dir = -dir
	return pts
