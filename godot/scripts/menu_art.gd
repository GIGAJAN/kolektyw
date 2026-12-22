# The torn scraps the few old-style pieces still use (#690), drawn in code: torn paper, cardboard, masking tape,
# a tape-measure bar and marker scribbles.
# Everything is made of Palette colours, low-res (one texture pixel = PX screen pixels) and dirty on purpose.
# Used by menu_scrap.gd, menu_sheet.gd, ragged_ui.gd, hud_tape.gd, net_raid.gd. Textures are cached by their parameters.
extends RefCounted

const PX := 2  # one texture pixel = 2 screen pixels: chunky and a bit rough

# How ragged each kind of scrap is (in texture pixels): amp = deepest bite, jump = chance of a tear, smooth = wobble.
const KINDS := {
	"paper": {"amp": 3.5, "jump": 0.07, "smooth": 0.55},
	"card": {"amp": 3.0, "jump": 0.05, "smooth": 0.5},
	"tape": {"amp": 0.9, "jump": 0.0, "smooth": 0.25},
}

static var _cache := {}

static func base_color(kind: String) -> Color:
	match kind:
		"paper":
			return Palette.PAPER.lerp(Palette.TEXT_PAPER, 0.12)
		"card":
			return Palette.STRAW.lerp(Palette.PAPER, 0.4)
		_:
			return Palette.PAPER.lerp(Palette.TEXT_PAPER, 0.4)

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
	var left := WearKit.profile(ih, rng, amp, jump, smooth)
	var right := WearKit.profile(ih, rng, amp, jump, smooth)
	var top := WearKit.profile(iw, rng, amp, jump, smooth)
	var bot := WearKit.profile(iw, rng, amp, jump, smooth)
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
			var col := WearKit.shade(base, 1.0 + noise.get_noise_2d(x, y) * 0.16)
			var s := stain.get_noise_2d(x, y)
			if s > 0.2:
				col = col.lerp(Palette.WOOD_DARK, minf(0.7, (s - 0.2) * 1.1))
			if rng.randf() < 0.012:
				col = col.darkened(0.4)  # a speck of dirt
			if d < 1.2:
				col = col.lerp(Palette.TEXT_PAPER, 0.45)  # torn fibres
			elif kind == "card" and d < 2.6 and (x + y) % 2 == 0:
				col = col.lerp(Palette.PAPER, 0.3)  # corrugated layer showing at the tear
			var cx := x if crease_vertical else y
			if cx == crease + ((y >> 3) & 1 if crease_vertical else (x >> 3) & 1):
				col = WearKit.shade(col, 0.72)  # a fold line, not quite straight
			elif cx == crease + 1:
				col = WearKit.shade(col, 1.1)
			img.set_pixel(x, y, col)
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
				wear.set_pixel(qi.x, qi.y, WearKit.shade(img.get_pixel(qi.x, qi.y), 1.18))
	return [img, wear]

# {"tex": scrap, "wear": overlay to draw above the text}
static func scrap(kind: String, w: int, h: int, seed: int) -> Dictionary:
	var key := "%s_%d_%d_%d" % [kind, w, h, seed]
	if _cache.has(key):
		return _cache[key]
	var im := _scrap_images(kind, w, h, seed)
	var out := {"tex": WearKit.to_texture(im[0] as Image, PX), "wear": WearKit.to_texture(im[1] as Image, PX)}
	_cache[key] = out
	return out

# ---- bar and pencil lines ----

# Bar track: a yellowed tape measure with notches.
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
			var c := WearKit.shade(base, 1.0 + noise.get_noise_2d(x, y) * 0.18)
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
	var out := WearKit.to_texture(img, PX)
	_cache[key] = out
	return out

# The marker on the bar: a thick red marker stroke with a blob on top.
static func slider_mark(h: int, seed: int) -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var ih := h / PX
	var img := Image.create(8, ih, false, Image.FORMAT_RGBA8)
	var x0 := 3.0
	for y in range(2, ih):
		x0 += rng.randf_range(-0.35, 0.35)
		WearKit.stamp(img, Vector2(x0 + 1.0, y + 0.5), 2.2, Palette.FOG_CELLAR)
	x0 = 3.0
	for y in range(2, ih):
		x0 += rng.randf_range(-0.35, 0.35)
		WearKit.stamp(img, Vector2(x0 + 1.0, y + 0.5), 1.2, Palette.WARNING_RED)
	WearKit.stamp(img, Vector2(4.0, 3.0), 3.0, Palette.FOG_CELLAR)
	WearKit.stamp(img, Vector2(4.0, 3.0), 2.0, Palette.WARNING_RED)
	return WearKit.to_texture(img, PX)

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
