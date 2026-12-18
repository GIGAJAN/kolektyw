# Bakes the depot-6 Soviet concrete fence panel texture (js_fence.png) and js_fence.tres.
# One tile = 6.4 m (256 px, 40 px/m). Plain weathered concrete only: the frame and pyramids are geometry (depot6_ground.gd).
# #588: the tile is CALM now: fine grain, pores and pits, nothing that can be told apart from tile to tile. Panel-scale blotches,
# hairline cracks, rain streaks, rust stains from rebar ends, the damp band and moss at the foot are laid out BY WORLD POSITION
# in shaders/surface_wear.gdshader (numbers: data/wear_layers.json "surface" / "js_fence"), so the 6.4 m repeat is gone.
# The panel band (y 0.1-2.1 m) no longer matters for the texture: damp and moss rise from world y = 0 (the fence foot).
#   godot --headless --path godot -s res://tools/bake_js_fence.gd      then --import
extends SceneTree

const SurfaceWear := preload("res://tools/surface_wear_tres.gd")
const DIR := "res://materials/js/"
const N := 256
const TILE := 6.4
var _s := 5150
var _img: Image

func _rnd() -> float:
	_s = (_s ^ (_s << 13)) & 0xFFFFFFFF
	_s = _s ^ (_s >> 17)
	_s = (_s ^ (_s << 5)) & 0xFFFFFFFF
	return float(_s) / 4294967296.0

func _noise_img(freq: float, seed_: int) -> Image:
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = freq
	n.seed = seed_
	return n.get_seamless_image(N, N)

func _initialize() -> void:
	var pal := (Palette.new().get_script() as GDScript).get_script_constant_map()
	var base := Color.html("#7e7c73")
	_img = Image.create(N, N, false, Image.FORMAT_RGBA8)
	var pore := _noise_img(0.35, 37)   # pits and grit
	for y in N:
		for x in N:
			var pv := pore.get_pixel(x, y).r
			var c := base * (0.93 + 0.14 * pv + (_rnd() - 0.5) * 0.06)
			c.a = 1.0
			if pv < 0.14:
				c = c * 0.7  # pores
			_img.set_pixel(x, y, c)
	var f := (pal["FENCE_GREY"] as Color).get_luminance() * 1.05 / maxf(_avg().get_luminance(), 0.001)
	for y in N:
		for x in N:
			var c := _img.get_pixel(x, y)
			_img.set_pixel(x, y, Color(minf(c.r * f, 1.0), minf(c.g * f, 1.0), minf(c.b * f, 1.0)))
	_img.save_png(ProjectSettings.globalize_path(DIR + "tex/js_fence.png"))
	SurfaceWear.write(DIR + "js_fence.tres", "js_fence", DIR + "tex/js_fence.png", TILE, "", "Calm fence concrete, one tile = 6.4 m.")
	print("BAKE_JS_FENCE OK avg ", _avg().to_html(false))
	quit()

func _avg() -> Color:
	var t := Color(0, 0, 0)
	for y in N:
		for x in N:
			t += _img.get_pixel(x, y)
	return t / float(N * N)
