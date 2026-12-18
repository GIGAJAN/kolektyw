# PS1 foliage atlas (#558, docs/PS1_TEXTURES.md "Foliage cards"): five 64x64 tiles side by side (3 bush tiles, then green and dry weed tiles), hard alpha, every opaque
# pixel exactly one Palette colour (Bayer dither). Numbers in data/foliage_cards.json. Baked by tools/bake_foliage.gd, same seed = same pixels.
class_name FoliageAtlas
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const PNG_PATH := "res://materials/foliage/bush_atlas.png"

static func config() -> Dictionary:
	return GameData.load_data("foliage_cards")

static func paint(cfg: Dictionary) -> Image:
	var n := int(cfg["tile"])
	var vs: Array = cfg["variants"]
	var img := Image.create(n * vs.size(), n, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var consts := (Palette as GDScript).get_script_constant_map()
	for i in vs.size():
		var fn := "_weed" if String(vs[i].get("kind", "")) == "weed" else "_tile"
		Callable(FoliageAtlas, fn).call(img, i * n, n, vs[i], int(cfg["seed"]) + i * 101, (consts[String(cfg["twig"])] as Color))
	return img

static func _tile(img: Image, ox: int, n: int, v: Dictionary, seed: int, twig: Color) -> void:
	var r := Ps1Draw.rng_for(seed)
	var consts := (Palette as GDScript).get_script_constant_map()
	var pal: Array[Color] = []
	for nm in v["palette"]:
		pal.append(consts[String(nm)] as Color)
	var lum := PackedFloat32Array()  # 0..3 palette position of each covered pixel, -1 = empty
	lum.resize(n * n)
	lum.fill(-1.0)
	var dome: Array = v["dome"]
	# the dome outline: ragged height per column (two sines + noise), the foot is flat on the bottom edge
	var top := PackedFloat32Array()
	var ph := r.randf() * TAU
	for x in n:
		var k := float(x) / (n - 1)
		var edge := sin(k * PI)  # low at the sides, high in the middle
		var h := lerpf(float(dome[0]), float(dome[1]), edge) + sin(k * 17.0 + ph) * 0.05 + (r.randf() - 0.5) * 0.06
		top.append(clampf(h, 0.2, 0.97) * n)
	var rr: Array = v["blobR"]
	for b in int(v["blobs"]):
		var cx := r.randf() * n
		var rad := lerpf(float(rr[0]), float(rr[1]), r.randf())
		var maxy: float = top[clampi(int(cx), 0, n - 1)]
		var cy := n - pow(r.randf(), 0.8) * maxy  # y grows downwards in the image
		var warm := r.randf() < float(v["warm"])
		var hole := r.randf() < float(v["holes"]) and cy < n * 0.8
		for y in range(maxi(0, int(cy - rad - 1)), mini(n, int(cy + rad + 2))):
			for x in range(maxi(0, int(cx - rad - 1)), mini(n, int(cx + rad + 2))):
				var d := Vector2(x + 0.5 - cx, (y + 0.5 - cy) * 1.25).length()  # a bit wider than tall: leaf-like
				if d > rad:
					continue
				var i := y * n + x
				if hole:
					lum[i] = -1.0
					continue
				if n - y > top[x]:
					continue  # never above the outline
				var height := float(n - y) / n
				var f := 0.4 + height * 1.8 + (1.0 - d / rad) * 0.5 + (r.randf() - 0.5) * 0.5  # lighter on top, dark in the middle of a clump
				if warm:
					f += 1.4
				lum[i] = clampf(f, 0.0, 2.99)
	# twigs: thin dark stems from the foot, sometimes forking, only near the bottom
	var tw := int(v["twigs"])
	for t in tw:
		var x := float(int(((t + 0.5) / tw + (r.randf() - 0.5) * 0.08) * n))
		var lean := (r.randf() - 0.5) * 0.5
		for y in range(n - 1, int(n * (0.55 + r.randf() * 0.2)), -1):
			x += lean + (r.randf() - 0.5) * 0.3
			if x < 0.0 or x >= n:
				break
			lum[y * n + int(x)] = -2.0  # twig marker
	for y in n:
		for x in n:
			var f := lum[y * n + x]
			if f == -1.0:
				continue
			if f == -2.0:
				img.set_pixel(ox + x, y, twig)
				continue
			var thr := float(Ps1Tiles.BAYER[(y % 4) * 4 + (x % 4)]) / 16.0
			img.set_pixel(ox + x, y, pal[clampi(int(floorf(f + thr - 0.5)), 0, pal.size() - 1)])

# A weed tile: tall thin curved stalks from the bottom edge with side blades, seed heads at some tips and a few broad dock-like leaves
# at the foot. Mostly empty (see-through). Colour = palette position by height + Bayer dither, like the bushes.
static func _weed(img: Image, ox: int, n: int, v: Dictionary, seed: int, _twig: Color) -> void:
	var r := Ps1Draw.rng_for(seed)
	var consts := (Palette as GDScript).get_script_constant_map()
	var pal: Array[Color] = []
	for nm in v["palette"]:
		pal.append(consts[String(nm)] as Color)
	var lum := PackedFloat32Array()
	lum.resize(n * n)
	lum.fill(-1.0)
	var hr: Array = v["height"]
	var lr: Array = v["leafLen"]
	var hs: Array = v["headSize"]
	for b in int(v["broad"]):
		# a broad leaf: a lance-shaped blade rising from the foot, leaning out to one side
		var bx := n * (0.2 + 0.6 * (float(b) + r.randf() * 0.5) / maxf(1.0, float(v["broad"])))
		var side := -1.0 if bx < n * 0.5 else 1.0
		var blen := n * (0.3 + r.randf() * 0.2)
		for t in int(blen * 2):
			var k := float(t) / (blen * 2.0)
			var px := bx + side * k * blen * 0.45
			var py := n - 1.0 - k * blen
			var wd := sin(k * PI) * (4.0 + r.randf() * 0.5) * (1.0 - k * 0.3)
			for dx in range(int(-wd), int(wd) + 1):
				_put(lum, n, int(px) + dx, int(py), 0.5 + k * 1.2 + (r.randf() - 0.5) * 0.4)
	var cnt := int(v["stalks"])
	for i in cnt:
		var x := (float(i) + 0.3 + r.randf() * 0.4) / cnt * n
		var top := lerpf(float(hr[0]), float(hr[1]), r.randf()) * n
		var lean := (r.randf() - 0.5) * 0.7
		var y := n - 1.0
		var thick := 1 + (1 if r.randf() < 0.4 else 0)
		var tipx := x
		_put(lum, n, int(x), n - 1, 0.2)  # the foot sits on the bottom row
		while n - y < top:
			x += lean + (r.randf() - 0.5) * 0.25
			y -= 1.0
			var f := 0.1 + (n - y) / n * 3.1
			for dx in thick:
				_put(lum, n, int(x) + dx, int(y), f)
			tipx = x
			# a side blade every few rows: a thin tapering line going up and out
			if int(y) % 7 == 0 and n - y > n * 0.12 and n - y < top * 0.8:
				for l in int(v["leaves"]):
					var dir := -1.0 if r.randf() < 0.5 else 1.0
					var len := lerpf(float(lr[0]), float(lr[1]), r.randf())
					var slope := 0.35 + r.randf() * 0.5
					for t in int(len):
						_put(lum, n, int(x + dir * t * slope * 1.6), int(y - t * (1.0 - slope * 0.5)), 0.8 + t / len * 2.4)
		if r.randf() < float(v["heads"]):
			# seed head: a small clump of dots around the tip, lightest in the middle
			var hw := lerpf(float(hs[0]), float(hs[1]), r.randf())
			var hh := hw * (1.2 + r.randf() * 0.8)
			for yy in range(int(-hh), 1):
				for xx in range(int(-hw * 0.5), int(hw * 0.5) + 1):
					var e := Vector2(xx / (hw * 0.5), (yy + hh * 0.5) / (hh * 0.5)).length()
					if e <= 1.0 and r.randf() < 0.85:
						_put(lum, n, int(tipx) + xx, int(n - top) + yy, 1.8 + (1.0 - e) * 1.2 + (r.randf() - 0.5) * 0.5)
	for y in n:
		for x in n:
			var f := lum[y * n + x]
			if f < 0.0:
				continue
			var thr := float(Ps1Tiles.BAYER[(y % 4) * 4 + (x % 4)]) / 16.0
			img.set_pixel(ox + x, y, pal[clampi(int(floorf(clampf(f, 0.0, 2.99) + thr - 0.5)), 0, pal.size() - 1)])

static func _put(lum: PackedFloat32Array, n: int, x: int, y: int, f: float) -> void:
	if x >= 0 and x < n and y >= 0 and y < n:
		lum[y * n + x] = f
