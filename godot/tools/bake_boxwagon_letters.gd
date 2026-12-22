# Bakes the box wagon LETTERING decals (#616): the old JS export painted a whole picture of each wagon side (planks, a barn door with an
# X brace, round rust rings, lettering). That picture is the old texture pack and is not used any more. This tool keeps ONLY what a
# painter would put on a real wagon side, the high-contrast marks: graffiti (white, cream, yellow, blue, purple, pink, black outlines and
# tags) and the small stencilled numbers. Everything in the reddish-brown body range (boards, door, X brace, rust rings, drips) becomes
# transparent; the photo paint and the wear come from shaders/rolling_wear.gdshader (#699), the sliding door is geometry (#705).
# Old, washed-out spray: a bit darker than the picture, in palette colours only.
#   godot --headless --path godot -s res://tools/bake_boxwagon_letters.gd            (writes textures/photo/wagon_marks_*.png)
#   godot --headless --path godot -s res://tools/bake_boxwagon_letters.gd -- check   (fresh bake == files on disk: BOXWAGON LETTERS OK)
# Alpha is hard 0 / 1 (PS1 look, no soft edges); single stray pixels are dropped.
extends SceneTree

const SRC := "res://places/depot6_old/boxWagon%d_%d.png"
const DST := "res://textures/photo/wagon_marks_%d_%d.png"
const DIM := 0.92
const COLOURS := ["WARNING_BLACK", "SOOT", "WHITEWASH_DARK", "SILICATE", "SILICATE_DARK", "GUARD_OLD_CAP_TOP", "BUM_PATCH_B", "SAFETY_YELLOW_FADED", "STRAW",
	"DOG_MUZZLE", "GUARD_FUR", "GUARD_SKIN_DRIED_SHADE", "BUM_SCARF"]

func _init() -> void:
	var check := Array(OS.get_cmdline_user_args()).has("check")
	var bad := 0
	for i in [1, 2, 3]:
		for j in [0, 1]:
			var src := Image.load_from_file(ProjectSettings.globalize_path(SRC % [i, j]))
			var out := letters(src)
			var path := DST % [i, j]
			if check:
				var disk := Image.load_from_file(ProjectSettings.globalize_path(path))
				if disk == null or disk.get_data() != _rgba(out).get_data():
					print("BOXWAGON LETTERS FAIL: %s differs from a fresh bake (run the tool)" % path)
					bad += 1
			else:
				out.save_png(ProjectSettings.globalize_path(path))
				print("wrote ", path)
	if check and bad == 0:
		print("BOXWAGON LETTERS OK")
	quit(1 if bad > 0 else 0)

static func _rgba(im: Image) -> Image:
	var c := im.duplicate() as Image
	c.convert(Image.FORMAT_RGBA8)
	return c

# Is this pixel a painted mark (not the wagon body)? Thresholds in 0..255, read off the six pictures: the body is a saturated
# red-brown (g < 0.7 r, b < g); marks are light and neutral, bluish / purplish / pink (b >= g), or near-black and neutral.
static func is_mark(c: Color) -> bool:
	var r := c.r * 255.0
	var g := c.g * 255.0
	var b := c.b * 255.0
	var lum := 0.3 * r + 0.59 * g + 0.11 * b
	var dark := maxf(r, maxf(g, b)) <= 52.0 and r - b <= 20.0 and r - g <= 14.0
	var light := lum >= 78.0 and g >= 0.70 * r
	var cool := b >= g - 2.0 and b >= 64.0
	var grey := g >= r - 4.0 and lum >= 60.0
	return dark or light or cool or grey

static func letters(src: Image) -> Image:
	var im := _rgba(src)
	var w := im.get_width()
	var h := im.get_height()
	var keep := PackedByteArray()
	keep.resize(w * h)
	for y in h:
		for x in w:
			keep[y * w + x] = 1 if is_mark(im.get_pixel(x, y)) else 0
	var out := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			if keep[y * w + x] == 0:
				continue
			var n := 0
			for dy in [-1, 0, 1]:
				for dx in [-1, 0, 1]:
					if (dx != 0 or dy != 0) and x + dx >= 0 and x + dx < w and y + dy >= 0 and y + dy < h:
						n += keep[(y + dy) * w + x + dx]
			if n >= 1:  # a lone pixel is noise, not a letter
				var c := im.get_pixel(x, y)
				out.set_pixel(x, y, _nearest(Color(c.r * DIM, c.g * DIM, c.b * DIM)))
	return out

static var _pal: Array = []  # [colour, its oklab]
static var _seen := {}

# The nearest of COLOURS, hue counting more than light (as in tools/bake_photo_station.py cut()).
static func _nearest(c: Color) -> Color:
	if _pal.is_empty():
		var all := (Palette.new().get_script() as GDScript).get_script_constant_map()
		for n: String in COLOURS:
			_pal.append([all[n], _oklab(all[n])])
	var key := c.to_rgba32()
	if not _seen.has(key):
		var q := _oklab(c)
		var best := 1e9
		for p: Array in _pal:
			var d: Vector3 = p[1] - q
			var e := d.x * d.x + 4.0 * (d.y * d.y + d.z * d.z)
			if e < best:
				best = e
				_seen[key] = Color((p[0] as Color), 1.0)
	return _seen[key]

static func _oklab(c: Color) -> Vector3:
	var l := c.srgb_to_linear()
	var a := pow(0.4122214708 * l.r + 0.5363325363 * l.g + 0.0514459929 * l.b, 1.0 / 3.0)
	var b := pow(0.2119034982 * l.r + 0.6806995451 * l.g + 0.1073969566 * l.b, 1.0 / 3.0)
	var d := pow(0.0883024619 * l.r + 0.2817188376 * l.g + 0.6299787005 * l.b, 1.0 / 3.0)
	return Vector3(0.2104542553 * a + 0.7936177850 * b - 0.0040720468 * d, 1.9779984951 * a - 2.4285922050 * b + 0.4505937099 * d, 0.0259040371 * a + 0.7827717662 * b - 0.8086757660 * d)
