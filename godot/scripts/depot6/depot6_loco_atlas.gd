# The little that a locomotive of depot 6 needs besides the photo paint: dirty glass (with the arc a wiper left, or cracked), dead lamp
# lenses, bare copper and glazed insulators. One small picture painted in code from palette colours, one material, so all of it is ONE
# extra surface of the locomotive's mesh. Draw into a second Depot6WagonPen, then stamp() what was drawn onto a cell.
class_name Depot6LocoAtlas
extends RefCounted

const Pen := preload("res://scripts/depot6/depot6_wagon_pen.gd")
const W := 256
const H := 128
# name -> pixels of its cell
const CELLS := {"glass": Rect2i(0, 0, 64, 64), "wiped": Rect2i(64, 0, 64, 64), "cracked": Rect2i(128, 0, 64, 64), "lens": Rect2i(192, 0, 32, 32),
	"lens_red": Rect2i(224, 0, 32, 32), "coil": Rect2i(0, 64, 64, 64), "bar": Rect2i(64, 64, 64, 64), "glaze": Rect2i(128, 64, 64, 64)}

static var _mat: StandardMaterial3D

static func material() -> StandardMaterial3D:
	if _mat != null:
		return _mat
	var img := Image.create(W, H, false, Image.FORMAT_RGB8)
	img.fill(Palette.COAL)
	var noise := FastNoiseLite.new()
	noise.seed = 1482
	noise.frequency = 0.09
	for id: String in CELLS:
		var r: Rect2i = CELLS[id]
		for y in r.size.y:
			for x in r.size.x:
				var n := noise.get_noise_2d(r.position.x + x, r.position.y + y) + 0.35 * noise.get_noise_2d(x * 4.1 + r.position.x, y * 4.1)
				img.set_pixel(r.position.x + x, r.position.y + y, _colour(id, x, y, r.size, n))
	img.generate_mipmaps()
	_mat = StandardMaterial3D.new()
	_mat.albedo_texture = ImageTexture.create_from_image(img)
	_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	_mat.roughness = 0.85
	return _mat

static func _colour(id: String, x: int, y: int, size: Vector2i, n: float) -> Color:
	var u := (x + 0.5) / size.x
	var v := (y + 0.5) / size.y   # 0 = the top
	match id:
		"glass", "wiped", "cracked":
			var edge := minf(minf(u, 1.0 - u), minf(v * 1.4, (1.0 - v) * 0.7))   # muck keeps to the rim, most of it at the foot
			var muck := 0.62 - edge * 3.4 + n * 0.9
			if id == "wiped":
				var d := Vector2(u - 0.5, (1.04 - v) * 0.86).length()
				if d > 0.22 and d < 0.80 and absf(u - 0.5) < 0.40 + 0.06 * v:
					muck -= 0.35
				elif d >= 0.80 and d < 0.84:
					muck += 0.25
			if id == "cracked":
				for k in 7:
					var way := Vector2.from_angle(0.5 + k * 0.93)
					var at := Vector2(u - 0.36, v - 0.42)
					if at.dot(way) > 0.0 and absf(at.cross(way) + sin(at.length() * 17.0 + k) * 0.02) < 0.009:
						return Palette.WHITEWASH_DARK if k % 2 == 0 else Palette.GLASS_BLOCK
			if muck > 0.72:
				return Palette.SOOT if n > 0.1 else Palette.DITCH_WATER
			if muck > 0.40:
				return Palette.GLASS_DIRTY
			return Palette.CAB_GLASS if u + v * 0.6 < 0.62 or u + v * 0.6 > 0.80 or n < -0.12 else Palette.GLASS_DIRTY   # one pale slant of a reflection
		"lens", "lens_red":
			var d := Vector2(u - 0.5, v - 0.5).length() * 2.0
			var a := Vector2(u - 0.5, v - 0.5).angle()
			if d > 0.86:
				return Palette.COAL
			if n > 0.26:
				return Palette.SOOT
			if id == "lens_red":
				return Palette.SAUSAGE.lerp(Palette.COAL, 0.6) if sin(a * 8.0) > 0.0 else Palette.SAUSAGE.lerp(Palette.COAL, 0.75)
			if d < 0.20:
				return Palette.CAB_GLASS
			return Palette.ETERNIT_DARK if d > 0.62 or sin(a * 3.0 + 0.6) > 0.55 else Palette.GLASS_DIRTY
		"coil":
			if n > 0.24:
				return Palette.SOOT
			return Palette.COPPER_DARK.lerp(Palette.SOOT, [0.30, 0.50, 0.78][y % 3])
		"bar":
			return Palette.SOOT if n > 0.30 else (Palette.COPPER_DARK.lerp(Palette.RUST, 0.45) if n < -0.08 else Palette.RUST)
	# glaze: once white porcelain, sooty on top and under the sheds
	if n > 0.20:
		return Palette.SOOT
	return Palette.PLASTER if n < -0.16 else (Palette.WHITEWASH_DARK if n < 0.08 else Palette.SILICATE_DARK)

# Lays everything drawn into `p` since point `from` onto a cell: `across` and `up` are the picture's directions.
static func stamp(p: Pen, from: int, cell: String, across: Vector3, up: Vector3) -> void:
	var lo := Vector2(1e9, 1e9)
	var hi := -lo
	for i in range(from, p.v.size()):
		var q := Vector2(p.v[i].dot(across), p.v[i].dot(up))
		lo = lo.min(q)
		hi = hi.max(q)
	var r: Rect2i = CELLS[cell]
	for i in range(from, p.v.size()):
		var q := Vector2(p.v[i].dot(across), p.v[i].dot(up))
		var t := (q - lo) / (hi - lo).max(Vector2(0.001, 0.001))
		p.uv[i] = (Vector2(r.position) + Vector2(0.75, 0.75) + Vector2(t.x, 1.0 - t.y) * (Vector2(r.size) - Vector2(1.5, 1.5))) / Vector2(W, H)
