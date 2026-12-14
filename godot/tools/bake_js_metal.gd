# Bakes JS-depot style metal textures (#483 stage 2): rusty corrugated roof sheet, tar paper, oxide-red wagon planks,
# dark steel, rusty green shunter paint, plain rust. Painted in code like src/raid/depotTextures.js (rust blotches,
# streaks, roofTexture, wagonSideTexture, rustyPaintTexture) with PS1-pack detail (chips, grain, seams), 40 px/m,
# hard pixels, tileable both ways. Colours are normalised to the palette colour they stand in for.
#   godot --headless --path godot -s res://tools/bake_js_metal.gd      then --import
extends SceneTree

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
const SPRAY := ["#a0646a", "#6a8aa0", "#b39a4a", "#e8dfc8", "#7a9a6a", "#9a7aa0"]  # faded paint of the JS graffiti
var _s := 1

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR + "tex"))
	var pal := (Palette.new().get_script() as GDScript).get_script_constant_map()
	for kind in KINDS:
		for suffix in GRIME:
			var name: String = kind + suffix
			var img := bake(KINDS[kind], GRIME[suffix], int(hash(kind)) & 0xFFFF)
			_normalise(img, (pal[KINDS[kind]["pal"]] as Color).get_luminance() * 1.05)
			img.save_png(ProjectSettings.globalize_path(DIR + "tex/%s.png" % name))
			_write_material(name)
			print("%-22s avg %s" % [name, _avg(img).to_html(false)])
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
	var k: float = grime["k"]
	var rk: float = kind["rust"] * k
	match kind["pattern"]:
		"ribs": _ribs(img, base)
		"tar": _tar(img, base)
		"planks": _planks(img, base)
		"plates": _plates(img, base)
		_: _plain(img, base)
	if kind["pattern"] == "planks":
		_graffiti(img, base, k)
	if kind["pattern"] == "plates" and kind["pal"] == "LOCO_GREEN":
		for i in int(30 * k):  # chalky faded paint (rustyPaintTexture)
			_rect(img, int(_rnd() * N), int(_rnd() * N), 6 + int(_rnd() * 20), 3 + int(_rnd() * 10), Color.html("#e8dfc8"), 0.04 + _rnd() * 0.06)
	for i in int(14 * rk):
		_rust(img, _rnd() * N, _rnd() * N, 3 + _rnd() * 11)
	for i in int(12 * k):
		_streak(img, int(_rnd() * N), int(_rnd() * N), 20 + _rnd() * 90, 1 + int(_rnd() * 3), (0.08 + _rnd() * 0.22) * k, Color.html("#14120e" if kind["rust"] < 0.1 else "#3a2616"))
	if kind["pattern"] == "tar":
		for i in int(5 * k):  # lighter dusty / wet patches
			_rust(img, _rnd() * N, _rnd() * N, 6 + _rnd() * 14, true)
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

# Dark painted steel plates 64 x 32 px with recessed joints and rivets, light chips on the paint.
func _plates(img: Image, base: Color) -> void:
	for y in N:
		for x in N:
			var c := base * (1.0 + (_rnd() - 0.5) * 0.1)
			var px := x % 64
			var py := y % 32
			if px == 0 or py == 0:
				c = c.darkened(0.4)
			elif px == 1 or py == 1:
				c = c.lightened(0.1)
			elif (px == 4 or px == 60) and py % 8 == 4:
				c = c.lightened(0.22)  # rivet
			img.set_pixel(x, y, c)

func _plain(img: Image, base: Color) -> void:
	for y in N:
		for x in N:
			var c := base * (1.0 + (_rnd() - 0.5) * 0.14)
			if (y % 64 == 0) or (x % 128 == 0):
				c = c.darkened(0.35)
			img.set_pixel(x, y, c)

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

func _write_material(name: String) -> void:
	var k := 1.0 / (N / PX_PER_M)
	var t := "[gd_resource type=\"StandardMaterial3D\" format=3]\n\n"
	t += "[ext_resource type=\"Texture2D\" path=\"%stex/%s.png\" id=\"1_tex\"]\n\n" % [DIR, name]
	t += "; JS-depot style metal (#483), painted in code. One tile = %.1f m, world triplanar. Baked by tools/bake_js_metal.gd.\n" % (N / PX_PER_M)
	t += "[resource]\nalbedo_color = Color(1, 1, 1, 1)\nalbedo_texture = ExtResource(\"1_tex\")\n"
	t += "roughness = 0.9\nmetallic_specular = 0.2\n"
	t += "uv1_scale = Vector3(%.6f, %.6f, %.6f)\nuv1_triplanar = true\nuv1_triplanar_sharpness = 4.0\nuv1_world_triplanar = true\n" % [k, k, k]
	t += "texture_filter = 2\n"
	var f := FileAccess.open(DIR + "%s.tres" % name, FileAccess.WRITE)
	f.store_string(t)
	f.close()
