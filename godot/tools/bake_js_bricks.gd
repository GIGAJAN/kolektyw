# Bakes the JS-depot style brick textures (#483): bricks painted in code like src/raid/depotTextures.js (brickFill),
# 40 px per metre, hard pixels, tileable both ways. The tile is CALM: no soot, no streaks (#501). All dirt comes from
# shaders/wall_wear.gdshader by world position on the whole building; its numbers are the "wall" block of data/wear_layers.json.
#   godot --headless --path godot -s res://tools/bake_js_bricks.gd
# Writes materials/js/tex/<name>.png and materials/js/<name>.tres (ShaderMaterial, world space). Then run --import.
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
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
const KINDS := {
	"js_brick_red": {"shades": ["#9a5a40", "#8d4f38", "#a4624a", "#864632", "#94543c"], "mortar": "#6f6356", "lift": 1.25, "satur": 0.78},
	"js_brick_dark": {"shades": ["#7e4430", "#743c2b", "#86513c", "#6c3626", "#7a4230"], "mortar": "#5e5348", "lift": 1.18, "satur": 0.85},
	"js_silicate": {"shades": ["#85837b", "#7a786f", "#8b8981", "#807e76", "#8e8c84"], "mortar": "#6b6a63", "lift": 1.15, "satur": 0.85},
}
const SEED := 23  # same bricks as the earlier plain tile, only the painted dirt is gone

var _r_state := 1

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR + "tex"))
	for kind in KINDS:
		var img := bake(KINDS[kind], kind == "js_brick_dark")
		img.save_png(ProjectSettings.globalize_path(DIR + "tex/%s.png" % kind))
		_write_material(kind)
		print("%-18s avg %s" % [kind, average(img).to_html(false)])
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

func bake(kind: Dictionary, dark: bool) -> Image:
	var img := Image.create(N, N, false, Image.FORMAT_RGBA8)
	_seed(SEED + (100 if dark else 0) + kind["shades"].size())
	_brick_fill(img, kind)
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
	var w: Dictionary = GameData.load_data("wear_layers")["wall"]
	var pal := (Palette.new().get_script() as GDScript).get_script_constant_map()
	var t := "[gd_resource type=\"ShaderMaterial\" format=3]\n\n"
	t += "[ext_resource type=\"Shader\" path=\"res://shaders/wall_wear.gdshader\" id=\"1_sh\"]\n"
	t += "[ext_resource type=\"Texture2D\" path=\"%stex/%s.png\" id=\"2_tex\"]\n" % [DIR, name]
	t += "[ext_resource type=\"Texture2D\" path=\"res://materials/layers/tex/layer_noise.png\" id=\"3_noise\"]\n\n"
	t += "; Depot 6 brick wall (#501): calm brick tile + dirt by world position on the whole building. Baked by tools/bake_js_bricks.gd.\n"
	t += "[resource]\nshader = ExtResource(\"1_sh\")\nshader_parameter/base_tex = ExtResource(\"2_tex\")\nshader_parameter/noise_tex = ExtResource(\"3_noise\")\n"
	t += "shader_parameter/wear = %s\n" % str(float(w["wearByKind"][name]))
	t += "shader_parameter/tile_m = %s\nshader_parameter/texels_per_m = %s\n" % [str(N / PX_PER_M), str(float(w["texelsPerM"]))]
	for key in w:
		if key in ["_comment", "tileM", "texelsPerM", "wearByKind"]:
			continue
		var v: Variant = w[key]
		var u := (key as String).to_snake_case()
		if v is String:
			var c: Color = pal[v]
			t += "shader_parameter/%s = Color(%f, %f, %f, 1)\n" % [u, c.r, c.g, c.b]
		else:
			t += "shader_parameter/%s = %s\n" % [u, str(float(v))]
	t += WallProc.lines(name, "")  # #616: bricks drawn in the shader, the tile above is only the fallback
	var f := FileAccess.open(DIR + "%s.tres" % name, FileAccess.WRITE)
	f.store_string(t)
	f.close()
