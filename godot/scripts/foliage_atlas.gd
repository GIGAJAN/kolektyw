# PS1 foliage atlas (#558, docs/PS1_TEXTURES.md "Foliage cards"): three 64x64 bush tiles side by side, hard alpha, every opaque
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
		_tile(img, i * n, n, vs[i], int(cfg["seed"]) + i * 101, (consts[String(cfg["twig"])] as Color))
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
