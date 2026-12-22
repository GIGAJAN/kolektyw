# Bakes JS-depot style metal textures (#483 stage 2): rusty corrugated roof sheet, tar paper, oxide-red wagon planks,
# dark steel, rusty green shunter paint, plain rust. Painted in code like src/raid/depotTextures.js (rust blotches,
# streaks, roofTexture, wagonSideTexture, rustyPaintTexture) with PS1-pack detail (chips, grain, seams), 40 px/m,
# hard pixels, tileable both ways. Colours are normalised to the palette colour they stand in for.
# #588: the tile is CALM now (pattern + grain only). Rust, streaks, graffiti, chalky and dusty patches are laid out by world position
# in shaders/surface_wear.gdshader (numbers: data/wear_layers.json "surface"), so no 6.4 m repeat. The _light / _heavy files keep
# their names but share the base tile; they only differ in the shader's `wear` number.
#   godot --headless --path godot -s res://tools/bake_js_metal.gd      then --import
extends SceneTree

const SurfaceWear := preload("res://tools/surface_wear_tres.gd")
const DIR := "res://materials/js/"
const PX_PER_M := 40.0
const N := 256  # 6.4 m; every period below divides 256 so the pattern tiles
# kind -> palette colour it stands in for (the average is scaled to it), base paint, rust amount, pattern
const KINDS := {
	"js_roof_rust": {"pal": "RUST", "base": "#5a3a26", "pattern": "ribs", "rust": 1.0},
	"js_tar": {"pal": "TAR", "base": "#2a2926", "pattern": "tar", "rust": 0.0},
	"js_wagon_red": {"pal": "OXIDE_RED", "base": "#6e3b2c", "pattern": "planks", "rust": 0.9},
	"js_steel_dark": {"pal": "STEEL_DARK", "base": "#34362f", "pattern": "plates", "rust": 0.6},
	"js_loco_green": {"pal": "LOCO_GREEN", "base": "#46604f", "pattern": "plates", "rust": 0.7},
	"js_rust": {"pal": "RUST", "base": "#5a3a26", "pattern": "plain", "rust": 1.2},
}
const GRIME := {"_light": {"k": 0.5, "seed": 3}, "": {"k": 1.0, "seed": 7}, "_heavy": {"k": 1.6, "seed": 13}}
const STEPS := {"js_roof_rust": [""], "js_tar": [""], "js_steel_dark": ["", "_light"]}  # only the wear steps the game uses
const SPRAY := ["#a0646a", "#6a8aa0", "#b39a4a", "#e8dfc8", "#7a9a6a", "#9a7aa0"]  # faded paint of the JS graffiti
var _s := 1

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR + "tex"))
	var pal := (Palette.new().get_script() as GDScript).get_script_constant_map()
	for kind in KINDS:
		var img := bake(KINDS[kind], GRIME[""], int(hash(kind)) & 0xFFFF)
		_normalise(img, (pal[KINDS[kind]["pal"]] as Color).get_luminance() * 1.05)
		img.save_png(ProjectSettings.globalize_path(DIR + "tex/%s.png" % kind))
		for suffix in STEPS.get(kind, ["", "_light", "_heavy"]):
			SurfaceWear.write(DIR + "%s%s.tres" % [kind, suffix], kind, "%stex/%s.png" % [DIR, kind], N / PX_PER_M, suffix, "Calm %s tile, one tile = %.1f m." % [kind, N / PX_PER_M])
		print("%-22s avg %s" % [kind, _avg(img).to_html(false)])
	print("BAKE_JS_METAL OK")
	quit()

func _rnd() -> float:  # JS xorshift (depotTextures.js l.11)
	_s = (_s ^ (_s << 13)) & 0xFFFFFFFF
	_s = _s ^ (_s >> 17)
	_s = (_s ^ (_s << 5)) & 0xFFFFFFFF
	return float(_s) / 4294967296.0

func bake(kind: Dictionary, grime: Dictionary, salt: int) -> Image:
	_s = int(grime["seed"]) * 977 + salt + 1
	var img := Image.create(N, N, false, Image.FORMAT_RGBA8)
	var base := Color.html(kind["base"])
	match kind["pattern"]:
		"ribs": _ribs(img, base)
		"tar": _tar(img, base)
		"planks": _planks(img, base)
		"plates": _plates(img, base)
		_: _plain(img, base)
	# rust, streaks, graffiti, chalky / dusty patches: surface_wear.gdshader by world position (#588)
	return img

# Corrugated sheet: a dark groove and a light crest per 8 px rib, grain, seams every 64 px (JS roofTexture).
func _ribs(img: Image, base: Color) -> void:
	for y in N:
		for x in N:
			var c := base * (1.0 + (_rnd() - 0.5) * 0.1)
			var m := x % 8
			if m == 0 or m == 1:
				c = c.darkened(0.3)
			elif m == 4 or m == 5:
				c = c.lightened(0.14)
			img.set_pixel(x, y, c)
	for i in 4:
		var sy := 64 * i + int(_rnd() * 6)
		for x in N:
			img.set_pixel(x, sy % N, Color.html("#14100c") * 1.0)
			img.set_pixel(x, (sy + 1) % N, base.darkened(0.45))
			if x % 24 < 2:  # rivet heads along the seam
				img.set_pixel(x, (sy + 3) % N, base.lightened(0.22))

# Overlapping tar-paper strips 0.8 m wide (seam #1e1d1b, lighter lip), grain, a few tacked edge pixels.
func _tar(img: Image, base: Color) -> void:
	var seam := Color.html("#1e1d1b")
	for y in N:
		for x in N:
			var c := base * (1.0 + (_rnd() - 0.5) * 0.14)
			var m := y % 32
			if m == 0:
				c = seam.darkened(0.15)
			elif m == 1:
				c = base.lightened(0.14)
			elif m == 2:
				c = c.darkened(0.08)
			if m > 3 and _rnd() < 0.015:
				c = base.lightened(0.2)  # tar grit
			img.set_pixel(x, y, c)

# Planks 8 px (0.2 m) with dark lines and a steel post every 32 px (JS wagonSideTexture).
func _planks(img: Image, base: Color) -> void:
	var post := Color.html("#5c3124")
	for y in N:
		var plank_shade := 1.0 + (float(((y / 8) * 7919) % 13) / 13.0 - 0.5) * 0.12
		for x in N:
			var c := base * plank_shade * (1.0 + (_rnd() - 0.5) * 0.1)
			if y % 8 == 0:
				c = base.darkened(0.45)
			elif y % 8 == 1:
				c = c.lightened(0.06)
			if x % 32 < 4:
				c = post * (1.0 + (_rnd() - 0.5) * 0.1)
				if x % 32 == 0:
					c = c.darkened(0.3)
			img.set_pixel(x, y, c)

# Dark painted steel plates (#599): big sheets with ONE seam per plate, not a 64 x 32 px grid. Rows are 72 / 64 / 64 / 56 px (1.8 / 1.6 /
# 1.6 / 1.4 m) and every row has its own vertical seams (two per 6.4 m), so no seam lines up with the next row and no regular
# panel grid shows on a container, crate or coach side. Seams are low contrast (one dark texel and one light texel), a few rivets
# sit beside the vertical ones. Rust and dirt come from the shader by world position.
const PLATE_ROWS := [0, 72, 136, 200]
const PLATE_SEAMS := [[40, 168], [112, 224], [8, 136], [72, 188]]  # per row: x of the vertical seams
const PLATE_SHIFT := 24  # rows start 24 px below the tile edge, so no seam line sits on the tile join (the join test sees it as a seam)

func _plates(img: Image, base: Color) -> void:
	for y in N:
		var yy := posmod(y - PLATE_SHIFT, N)
		var row := 0
		for r in PLATE_ROWS.size():
			if yy >= PLATE_ROWS[r]:
				row = r
		var ry: int = yy - PLATE_ROWS[row]
		for x in N:
			var c := base * (1.0 + (_rnd() - 0.5) * 0.1)
			var dx := N  # distance to the nearest vertical seam, right side (dr) is where the highlight sits
			var dr := N
			for sx in PLATE_SEAMS[row]:
				dr = mini(dr, posmod(x - int(sx), N))
				dx = mini(dx, mini(posmod(x - int(sx), N), posmod(int(sx) - x, N)))
			if ry == 0 or dr == 0:
				c = c.darkened(0.26)
			elif ry == 1 or dr == 1:
				c = c.lightened(0.06)
			elif dx == 4 and ry % 12 == 6:
				c = c.lightened(0.16)  # rivet
			img.set_pixel(x, y, c)

# Plain painted sheet (js_rust): grain only. #599: it had a dark line every 1.6 / 3.2 m, a grid on every rust box and container.
func _plain(img: Image, base: Color) -> void:
	for y in N:
		for x in N:
			img.set_pixel(x, y, base * (1.0 + (_rnd() - 0.5) * 0.14))

func _blend(img: Image, x: int, y: int, c: Color, a: float) -> void:
	x = posmod(x, N)
	y = posmod(y, N)
	img.set_pixel(x, y, img.get_pixel(x, y).lerp(c, minf(a, 1.0)))

func _rect(img: Image, x: int, y: int, w: int, h: int, c: Color, a: float) -> void:
	for yy in h:
		for xx in w:
			_blend(img, x + xx, y + yy, c, a)

# Rust blotch like JS rust(): orange-brown rim, dark brown core, hard-edged ellipses, wrapping.
func _rust(img: Image, cx: float, cy: float, s: float, pale := false) -> void:
	var rim := Color.html("#8a4a35")
	var core := Color.html("#5a3a26")
	if pale:
		rim = Color.html("#4a4843")
		core = Color.html("#3a3834")
	var ang := _rnd() * 3.0
	var sq := 0.5 + _rnd() * 0.6
	for pass_i in 2:
		var rx := s * (1.0 if pass_i == 0 else 0.6)
		var ry := s * (sq if pass_i == 0 else 0.4)
		var cs := cos(ang)
		var sn := sin(ang)
		var ext := int(maxf(rx, ry)) + 1
		for dy in range(-ext, ext + 1):
			for dx in range(-ext, ext + 1):
				var u := (dx * cs + dy * sn) / rx
				var v := (-dx * sn + dy * cs) / ry
				if u * u + v * v <= 1.0:
					_blend(img, int(cx) + dx, int(cy) + dy, rim if pass_i == 0 else core, 0.4 if pass_i == 0 else 0.6)

func _streak(img: Image, x: int, y: int, length: float, width: int, alpha: float, c: Color) -> void:
	for dy in int(length):
		for dx in width:
			_blend(img, x + dx, y + dy, c, alpha * (1.0 - dy / length))

# Faded graffiti on wagons: abstract tags (no words, no logos), sun-bleached towards the paint, with drips.
func _graffiti(img: Image, base: Color, k: float) -> void:
	for i in int(2 + k):
		var c := Color.html(SPRAY[int(_rnd() * SPRAY.size())]).lerp(base, 0.55)
		var x := _rnd() * N
		var y := 40.0 + _rnd() * 160.0
		var dir := _rnd() * 0.6 - 0.3
		for seg in 8:
			var nx := x + 10 + _rnd() * 8
			var ny := y + (_rnd() - 0.5) * 22 + dir * 6
			for t in 12:
				var f := t / 11.0
				var px := int(lerpf(x, nx, f))
				var py := int(lerpf(y, ny, f))
				_rect(img, px, py, 3, 3, c, 0.7)
			if _rnd() < 0.3:
				_streak(img, int(nx), int(ny), 8 + _rnd() * 20, 1, 0.6, c)
			x = nx
			y = ny
	# a faded stencil block (load mark) in bleached white
	_rect(img, 20 + int(_rnd() * 150), 24 + int(_rnd() * 40), 28, 5, Color.html("#e8dfc8").lerp(base, 0.5), 0.5)

func _normalise(img: Image, want_lum: float) -> void:
	var f := want_lum / maxf(_avg(img).get_luminance(), 0.001)
	for y in N:
		for x in N:
			var c := img.get_pixel(x, y)
			img.set_pixel(x, y, Color(minf(c.r * f, 1.0), minf(c.g * f, 1.0), minf(c.b * f, 1.0)))

func _avg(img: Image) -> Color:
	var t := Color(0, 0, 0)
	for y in N:
		for x in N:
			t += img.get_pixel(x, y)
	return t / float(N * N)
