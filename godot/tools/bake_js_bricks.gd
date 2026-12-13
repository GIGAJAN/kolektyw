# Bakes the JS-depot style brick textures (#483): bricks painted in code like src/raid/depotTextures.js
# (brickFill, soot, streaks), 40 px per metre, hard pixels, tileable both ways (soot and streaks wrap).
#   godot --headless --path godot -s res://tools/bake_js_bricks.gd
# Writes materials/js/tex/<name>.png and materials/js/<name>.tres (world triplanar, nearest filter). Then run --import.
extends SceneTree

const DIR := "res://materials/js/"
const PX_PER_M := 40.0  # bricks twice the real size (0.54 x 0.17 m), like the earlier depot 6 brick; the player asked for bigger bricks (#483)
const BH := 6       # brick row height in px incl. bed joint
const BW := 22      # brick width in px incl. head joint
const JT := 2       # joint thickness in px (the outer pixel of it is darker = recessed)
const ROWS := 44    # even, so the stagger repeats vertically
const COLS := 12
const N := BW * COLS  # 264 px = 3.3 m
# Colours of the baked pixels (bake-time only; the game never uses them directly).
const MORTAR := "#6f6356"
const SOOT := "#0c0b09"
const STREAK := "#14120e"
const KINDS := {
	"js_brick_red": {"shades": ["#9a5a40", "#8d4f38", "#a4624a", "#864632", "#94543c"], "mortar": "#6f6356", "lift": 1.5, "satur": 0.78},
	"js_brick_dark": {"shades": ["#7e4430", "#743c2b", "#86513c", "#6c3626", "#7a4230"], "mortar": "#5e5348", "lift": 1.42, "satur": 0.85},
	"js_silicate": {"shades": ["#85837b", "#7a786f", "#8b8981", "#807e76", "#8e8c84"], "mortar": "#6b6a63", "lift": 1.38, "satur": 0.85},
}
# grime: soot blobs, streaks, their alpha scale. Dark brick is sooty already.
const GRIME := {
	"_light": {"soot": 2, "streaks": 10, "a": 0.7, "seed": 11},
	"": {"soot": 5, "streaks": 18, "a": 1.0, "seed": 23},
	"_heavy": {"soot": 9, "streaks": 30, "a": 1.4, "seed": 37},
}

var _r_state := 1

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR + "tex"))
	for kind in KINDS:
		for suffix in GRIME:
			if kind == "js_brick_dark" and suffix == "_light":
				continue
			var name: String = kind + suffix
			var img := bake(KINDS[kind], GRIME[suffix], kind == "js_brick_dark")
			img.save_png(ProjectSettings.globalize_path(DIR + "tex/%s.png" % name))
			_write_material(name)
			print("%-18s avg %s" % [name, average(img).to_html(false)])
	print("BAKE_JS_BRICKS OK")
	quit()

# Port of the JS xorshift rng (depotTextures.js l.11).
func _seed(s: int) -> void:
	_r_state = (s & 0xFFFFFFFF) if s != 0 else 1

func _rnd() -> float:
	var s := _r_state
	s = (s ^ (s << 13)) & 0xFFFFFFFF
	s = s ^ (s >> 17)
	s = (s ^ (s << 5)) & 0xFFFFFFFF
	_r_state = s
	return float(s) / 4294967296.0

func bake(kind: Dictionary, grime: Dictionary, dark: bool) -> Image:
	var img := Image.create(N, N, false, Image.FORMAT_RGBA8)
	_seed(int(grime["seed"]) + (100 if dark else 0) + kind["shades"].size())
	_brick_fill(img, kind)
	var a: float = grime["a"] * (1.4 if dark else 1.0)
	for i in int(grime["soot"]):
		_soot(img, int(_rnd() * N), int(_rnd() * N), 28 + _rnd() * 44, 36 + _rnd() * 52, 0.4 * a)
	for i in int(grime["streaks"]):
		_streak(img, int(_rnd() * N), int(_rnd() * N), 28 + _rnd() * 100, 2 + int(_rnd() * 5), (0.1 + _rnd() * 0.25) * a)
	return img

# Stretcher bond like JS brickFill (random shade per brick out of 5), plus the detail of the old layer brick
# (scripts/layer_bases.gd brick()): recessed darker joints, chipped corners and edge runs (dark break + 1 px lighter
# fresh-brick rim), a little grain, a few chipped edge pixels.
func _brick_fill(img: Image, kind: Dictionary) -> void:
	var mortar := Color.html(kind["mortar"])
	var break_c := mortar.darkened(0.45)
	var shades: Array = kind["shades"]
	var sat: float = kind["satur"]
	var lift: float = kind["lift"]
	for row in ROWS:
		var off := 0 if row % 2 == 0 else -BW / 2
		for col in COLS + 1:
			var c := Color.html(shades[int(_rnd() * shades.size())])
			var gl := c.get_luminance()
			c = Color(gl, gl, gl).lerp(c, sat) * lift
			var chip_corner := _rnd() < 0.5
			var corner_right := _rnd() < 0.5
			var run_on := _rnd() < 0.3
			var run_len := 3 + int(_rnd() * 4)
			var run_at := 3 + int(_rnd() * (BW - JT - run_len - 6))
			var run_bottom := _rnd() < 0.5
			for ry in BH:
				for rx in BW:
					var px := posmod(col * BW + off + rx, N)
					var py := row * BH + ry
					var o: Color
					var jx := rx < JT
					var jy := ry >= BH - JT
					if jx or jy:
						o = mortar * (0.9 + (_rnd() - 0.5) * 0.12)
						if rx == 0 or ry == BH - 1:
							o = o.darkened(0.2)  # recessed joint
					else:
						var fx := rx - JT  # face x 0..BW-JT-1, face y ry 0..BH-JT-1
						var fw := BW - JT
						var fh := BH - JT
						o = c * (1.0 + (_rnd() - 0.5) * 0.08)  # grain
						if ry == 0:
							o = o.lightened(0.05)
						elif ry == fh - 1:
							o = o.darkened(0.06)
						var dx := (fw - 1 - fx) if corner_right else fx
						if chip_corner and dx + ry < 2:
							o = break_c
						elif chip_corner and dx + ry == 2:
							o = c.lightened(0.14)
						if run_on and fx >= run_at and fx < run_at + run_len:
							var depth := (fh - 1 - ry) if run_bottom else ry
							if depth < 1:
								o = break_c
							elif depth == 1:
								o = c.lightened(0.14)
						if (fx == 0 or fx == fw - 1 or ry == 0 or ry == fh - 1) and _rnd() < 0.12:
							o = o.lerp(mortar * 0.85, 0.65)
					img.set_pixel(px, py, o)

func _blend(img: Image, x: int, y: int, c: Color, a: float) -> void:
	if a <= 0.0:
		return
	x = posmod(x, N)
	y = posmod(y, N)
	img.set_pixel(x, y, img.get_pixel(x, y).lerp(c, minf(a, 1.0)))

# Soft soot cloud (JS soot(), radial fade 1 -> .45 -> 0), per pixel, wrapping at the tile edges.
func _soot(img: Image, cx: int, cy: int, w: float, h: float, alpha: float) -> void:
	var c := Color.html(SOOT)
	var rad := maxf(w, h)
	var oy := cy - h * 0.2
	for y in range(int(oy - rad), int(oy + rad) + 1):
		for x in range(int(cx - rad), int(cx + rad) + 1):
			var d := Vector2((x - cx) / (w / rad), (y - oy) / (h / rad)).length() / rad
			if d >= 1.0:
				continue
			var f := lerpf(1.0, 0.45, d / 0.5) if d < 0.5 else lerpf(0.45, 0.0, (d - 0.5) / 0.5)
			_blend(img, x, y, c, alpha * f)

# Rain streak running down from y, fading out (JS streaks()).
func _streak(img: Image, x: int, y: int, length: float, width: int, alpha: float) -> void:
	var c := Color.html(STREAK)
	for dy in int(length):
		for dx in width:
			_blend(img, x + dx, y + dy, c, alpha * (1.0 - dy / length))

static func average(img: Image) -> Color:
	var r := 0.0
	var g := 0.0
	var b := 0.0
	for y in img.get_height():
		for x in img.get_width():
			var p := img.get_pixel(x, y)
			r += p.r
			g += p.g
			b += p.b
	var n := float(img.get_width() * img.get_height())
	return Color(r / n, g / n, b / n)

func _write_material(name: String) -> void:
	var k := 1.0 / (N / PX_PER_M)
	var t := "[gd_resource type=\"StandardMaterial3D\" format=3]\n\n"
	t += "[ext_resource type=\"Texture2D\" path=\"%stex/%s.png\" id=\"1_tex\"]\n\n" % [DIR, name]
	t += "; JS-depot style brick (#483), painted in code. One tile = %.1f m, world triplanar. Baked by tools/bake_js_bricks.gd.\n" % (N / PX_PER_M)
	t += "[resource]\nalbedo_color = Color(1, 1, 1, 1)\nalbedo_texture = ExtResource(\"1_tex\")\n"
	t += "roughness = 0.9\nmetallic_specular = 0.2\n"
	t += "uv1_scale = Vector3(%.6f, %.6f, %.6f)\nuv1_triplanar = true\nuv1_triplanar_sharpness = 4.0\nuv1_world_triplanar = true\n" % [k, k, k]
	t += "texture_filter = 2\n"
	var f := FileAccess.open(DIR + "%s.tres" % name, FileAccess.WRITE)
	f.store_string(t)
	f.close()
