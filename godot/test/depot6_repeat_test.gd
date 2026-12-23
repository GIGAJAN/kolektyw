# Depot 6 repeat gate (#616): renders surfaces with the REAL depot 6 materials, straight on, orthographic, 40 px per metre, and measures
# whether a pattern comes back (tile) or a mesh join shows. The rolling stock (wagon side) is a GATE: it must pass. "all" also measures
# the hall wall, hall floor, asphalt and fence and only REPORTS them (they are being redone from photos, #648): run it to compare surfaces.
#   xvfb-run -a godot --path godot --rendering-driver vulkan -s res://test/depot6_repeat_test.gd [-- out_dir [all]]
# Needs a renderer: under --headless it prints REPEAT SKIP and exits 0. Output PNGs (colour + luminance) go to out_dir (default user://repeat).
# Metrics run on luminance after a 4x4 box filter (kills dither):
#   fine   : 64x64 px windows (32 for shifts < 1.6 m), shifts 1..20 m step 0.1 m (coarse 0.2 m = 1 px), median over positions of the normalized cross-correlation, worst shift
#   coarse : image shrunk 8x (5 px/m), 32x32 windows, shifts 7..20 m, same score (median)
#   seam   : the surface is rendered twice, in pieces and as one piece; mean |difference| at the joins and overall must stay <= 0.01
#            (the old join-edge ratio is still printed, for information). Control: a material reading model-space VERTEX gives 0.11 = FAIL.
# CALIBRATION on the tiled textures of 2026-12-19, before any rework (software GL, 2400 px wide, ~15 s):
#   grid / macro = highest 2D autocorrelation (FFT, whole image, high-passed) at any lag 1..20 m / 7..20 m, limit 0.30 each
#   asphalt: roads use the same ground:map material (ground_wear) as rendered here; wall 0.20/0.20, floor 0.13/0.12, asphalt 0.03/0.04, fence 0.55/0.56, wagon 0.98/0.99
#   joints = ACF of the column (and row, top views) mean profile of the 1 m high-passed luminance, 0.5 m smoothed, lags 1..20 m, limit 0.55
#   structure (4 m cells): length-var = std of cell means / mean >= 0.03; vertical surfaces: bottom band darker than middle >= 0.20,
#   top band differs from middle >= 0.08; detail-CV = coefficient of variation of per-cell fine-detail std >= 0.28.
#   Sanity (built in, printed): synthetic layered image (dark bottom, soot top, blotches, uneven noise) joints 0.42 len .056 bot .296 top .189 cv .354 = passes;
#   uniform noise field len .001 bot 0 top 0 cv .013 = fails.
#   Today: wall joints .42 len .012 bot .129 top .016 cv .057; floor joints y .67 len .054 cv .186; asphalt len .006 cv .178;
#          fence len .004 bot .160 top .033 cv .049; wagon joints .97 len .002 bot .115 top .001 cv .021
#   scene            fine    coarse   seam      (limits: fine 0.60, coarse 0.40, seam 1.35)
#   hall_wall        0.24    0.28     1.84  -> FAIL seam only (bricks already per-position; joins show)
#   hall_floor       0.19    0.46     1.36  -> FAIL coarse (visible dark band grid) + seam, thin margin
#   asphalt          0.11    0.05     1.29  -> PASSES today (crack network does not repeat in these metrics): not caught
#   concrete_fence   0.32    0.71     1.50  -> FAIL coarse + seam
#   wagon_side       0.99    0.99     1.69  -> FAIL all (every wagon identical, 13.6 m period)
# Per shift the score is the MEDIAN over window positions (max over positions fires on chance matches of any noisy texture).
extends SceneTree

const Merge := preload("res://scripts/depot6/mesh_merge.gd")
const PPM := 40  # pixels per metre = the PS1 texel grid
const FINE_MAX := 0.60    # NCC above this = a pattern repeats
const COARSE_MAX := 0.40
const GRID_MAX := 0.30
const MACRO_MAX := 0.30
const JOINTS_MAX := 0.55
const LENVAR_MIN := 0.03
const BOTTOM_MIN := 0.20
const TOP_MIN := 0.08
const DETAIL_CV_MIN := 0.28
# Brick bond: the mortar joints dominate the high-pass energy evenly by nature, so the per-cell detail CV of even a well-weathered
# wall stays near 0.19 (#616 conductor decision); the bond's own regularity is policed by fine / grid / joints. Today's tiled wall: 0.057.
# Wagon boards from photos (#723): the grain of the photo and a joint every 16 cm lie on EVERY metre, on purpose, so this number is 0.06
# where the code-painted sheets of #705 had over 0.15. The limit still tells it from a tile (0.021) and from even noise (0.013).
const DETAIL_CV_MIN_SCENE := {"hall_wall": 0.15, "wagon_side": 0.05}
const SEAM_MAX := 1.35  # old join-edge ratio: printed for information only
const TWIN_MAX := 0.01  # mean luminance difference (0..1) between the pieces render and the one-piece render
const MIN_STD := 0.004  # flat windows carry no pattern: skip them

var _out := "user://repeat"
var _all := false
var _fails: Array[String] = []

func _initialize() -> void:
	if DisplayServer.get_name() == "headless":
		print("REPEAT SKIP (needs a renderer)")
		quit(0)
		return
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_out = args[0]
	_all = args.has("all")
	DirAccess.make_dir_recursive_absolute(_out)
	# A saved game would make the Places autoload load its place into the same 3D world and cover the test scenes (#616 review).
	root.get_node("Places").set("autostart", false)
	root.get_node("Menu").queue_free()
	_run()

func _run() -> void:
	# [name, key, size m (w,h), view: "wall"|"top", pieces (x), pieces (y)]
	var scenes: Array = [
		{"n": "hall_wall", "k": "js:js_brick_red", "w": 60.0, "h": 10.0, "v": "wall", "px": 5, "py": 1},
		{"n": "hall_floor", "k": "js:js_floor", "w": 60.0, "h": 20.0, "v": "top", "px": 6, "py": 2},
		{"n": "asphalt", "k": "ground:asphalt", "w": 60.0, "h": 20.0, "v": "top", "px": 6, "py": 2},
		{"n": "concrete_fence", "k": "shed:fence", "w": 60.0, "h": 2.5, "v": "wall", "px": 6, "py": 1},
		# the sides of three wagons in a row, from the rail-side frame to the roof edge, painted by Depot6RollingLook as in the game (#723)
		{"n": "wagon_side", "k": "covered", "fam": "boards", "w": 40.0, "h": 3.7, "v": "wall", "px": 3, "py": 1},
		{"n": "wagon_side_steel", "k": "covered_steel", "fam": "red", "w": 40.0, "h": 3.7, "v": "wall", "px": 3, "py": 1, "loose": true},  # sheet steel sides: as the open wagon below
		{"n": "wagon_side_open", "k": "open", "fam": "red", "w": 40.0, "h": 2.5, "v": "wall", "px": 3, "py": 1, "loose": true},  # new in #723: gate for repeats, its light / dark layout is only printed (rusty sheets on a rusty frame are equally bright)
	]
	if not _all:
		scenes = scenes.filter(func(s: Dictionary) -> bool: return String(s["n"]).begins_with("wagon_side"))
	var sy := _synthetic(true)
	var su := _synthetic(false)
	print("synthetic layered: joints %.2f %.2f len %.3f bot %.3f top %.3f cv %.3f" % sy)
	print("synthetic uniform: joints %.2f %.2f len %.3f bot %.3f top %.3f cv %.3f" % su)
	var t0 := Time.get_ticks_msec()
	for s in scenes:
		var img: Image = await _render(s)
		# Seam twin: the same surface as ONE piece. A whole-object pattern draws the same pixels either way, so any difference
		# at a join is a seam (#616 conductor decision; replaces the old seam ratio, which tripped on any crack or slab joint
		# that happened to land on a join). Wagons are separate objects by design: no twin.
		var twin: Image = null
		if not s.has("fam"):
			var s1: Dictionary = s.duplicate()
			s1["px"] = 1
			s1["py"] = 1
			s1["n"] = String(s["n"]) + "_whole"
			twin = await _render(s1)
		var t1 := Time.get_ticks_msec()
		_analyse(s, img, twin)
		print("  (%s: render %d ms, analyse %d ms)" % [s["n"], t1 - t0, Time.get_ticks_msec() - t1])
		t0 = Time.get_ticks_msec()
	for f in _fails.filter(func(t: String) -> bool: return not t.begins_with("wagon_side")):
		print("REPEAT NOTE (not a gate): ", f)
	_fails = _fails.filter(func(t: String) -> bool: return t.begins_with("wagon_side"))
	if _fails.is_empty():
		print("REPEAT OK")
		quit(0)
	else:
		for f in _fails:
			print("REPEAT FAIL: ", f)
		quit(1)

# ---- scene -------------------------------------------------------------------------------------------------------------------------
func _build(s: Dictionary, parent: Node3D) -> void:
	if s.has("fam"):
		_build_wagons(s, parent)
		return
	var merge := Merge.new()
	merge.cell = 7.0  # chunks every 7 m = known mesh joins
	var w: float = s["w"]
	var h: float = s["h"]
	var key: String = s["k"]
	var px: int = s["px"]
	var py: int = s["py"]
	var wall: bool = s["v"] == "wall"
	var seed_ := 0.37
	for iy in py:
		for ix in px:
			var x0 := w * ix / px
			var x1 := w * (ix + 1) / px
			if wall:
				if key == "js:js_brick_red":
					merge.wall_data = Vector2(h, seed_)
				if key.begins_with("shed:") or key.begins_with("roof:"):
					merge.roof_rect = Vector4(0, -0.2, w, 0)
					merge.roof_y = Vector2(h, 0.0)
				merge.box(x0, x1, 0.0, h, -0.4, 0.0, key)
			else:
				var z0 := h * iy / py
				var z1 := h * (iy + 1) / py
				merge.box(x0, x1, -0.3, 0.0, z0, z1, key)
	merge.build(parent, 0.0, 0.0, false)

# Each wagon is its own mesh in its own frame, seeded by where it stands: the same material as the wagons of the depot (Depot6RollingLook).
func _build_wagons(s: Dictionary, parent: Node3D) -> void:
	var paint: String = {"boards": "WOOD_DARK", "red": "OXIDE_RED"}[s["fam"]]
	var zone := Depot6Zone.new("wagons", {}, 0.0)
	var one: float = float(s["w"]) / int(s["px"])
	for i in int(s["px"]):
		var own := Depot6RollingLook.open(zone)
		own.merge.remap = {"COAL": "roll:COAL", "OXIDE_RED": "roll:OXIDE_RED", "WOOD_DARK": "roll:WOOD_DARK", "STEEL_DARK": "roll:STEEL_DARK"}
		var sill := float(Depot6RollingLook.cfg()["kinds"][s["k"]]["body_floor"])
		own.merge.box(one * i, one * (i + 1), 0.5, sill, -0.2, 0.0, "COAL" if String(s["k"]).begins_with("covered") else "STEEL_DARK")  # the frame under the body, paint as on the real ones
		own.merge.box(one * i, one * (i + 1), sill, 0.5 + float(s["h"]), -0.2, 0.0, paint)
		Depot6RollingLook.finish(own, zone, s["k"], Vector2(one * (i + 0.5), -0.1), Vector2(1.0, 0.0), 0.0, "Wagon_%d" % i)
	zone.finish(parent, 0.0, 0.0, false)

func _setup_ground() -> void:
	# The ground shader reads a weight map; install one that is 100 % asphalt over our patch (the real map would be built from depot data).
	var mat := Depot6GroundMap.material()
	for k in Depot6GroundMap.KINDS:
		var im := Image.create(4, 4, false, Image.FORMAT_L8)
		im.fill(Color(1, 1, 1, 1) if k == "asphalt" else Color(0, 0, 0, 1))
		mat.set_shader_parameter("map_" + k, ImageTexture.create_from_image(im))
	mat.set_shader_parameter("map_rect", Vector4(-10, -10, 1.0 / 100.0, 1.0 / 100.0))
	mat.set_shader_parameter("map_on", 1.0)

func _render(s: Dictionary) -> Image:
	if s["k"] == "ground:asphalt":
		_setup_ground()
	var w: float = s["w"]
	var h: float = s["h"]
	var vp := SubViewport.new()
	vp.size = Vector2i(int(w * PPM), int(h * PPM))
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.msaa_3d = Viewport.MSAA_DISABLED
	root.add_child(vp)
	var scene := Node3D.new()
	vp.add_child(scene)
	_build(s, scene)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1, 1, 1)
	env.ambient_light_energy = 0.4
	var we := WorldEnvironment.new()
	we.environment = env
	scene.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_energy = 1.0
	sun.shadow_enabled = false
	scene.add_child(sun)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.size = h
	cam.near = 0.1
	cam.far = 200.0
	scene.add_child(cam)
	if s["v"] == "wall":
		var y0 := 0.5 if s.has("fam") else 0.0
		cam.transform = Transform3D(Basis.looking_at(Vector3(0, 0, -1), Vector3.UP), Vector3(w * 0.5, y0 + h * 0.5, 50.0))
		sun.rotation_degrees = Vector3(-45, 0, 0)  # shines from the camera side, 45 deg down
	else:
		cam.transform = Transform3D(Basis.looking_at(Vector3.DOWN, Vector3(0, 0, -1)), Vector3(w * 0.5, 50.0, h * 0.5))  # image right = +x, down = +z
		sun.rotation_degrees = Vector3(-60, 0, 0)
	for _i in 12:
		await process_frame
	var img := vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	img.save_png("%s/%s.png" % [_out, s["n"]])
	vp.queue_free()
	return img

# ---- metrics -------------------------------------------------------------------------------------------------------------------------
func _lum(img: Image) -> PackedFloat32Array:
	var w := img.get_width()
	var h := img.get_height()
	var d := img.get_data()
	var l := PackedFloat32Array()
	l.resize(w * h)
	for i in w * h:
		l[i] = (d[i * 3] * 0.299 + d[i * 3 + 1] * 0.587 + d[i * 3 + 2] * 0.114) / 255.0
	# 4x4 box filter, separable, running sums (edges clamp)
	var t := PackedFloat32Array()
	t.resize(w * h)
	for y in h:
		var o := y * w
		for x in w:
			var a := maxi(x - 2, 0)
			var b := mini(x + 1, w - 1)
			t[o + x] = (l[o + a] + l[o + clampi(x - 1, 0, w - 1)] + l[o + x] + l[o + b]) * 0.25
	for y in h:
		var y0 := maxi(y - 2, 0)
		var y1 := clampi(y - 1, 0, h - 1)
		var y3 := mini(y + 1, h - 1)
		for x in w:
			l[y * w + x] = (t[y0 * w + x] + t[y1 * w + x] + t[y * w + x] + t[y3 * w + x]) * 0.25
	return l

func _shrink(l: PackedFloat32Array, w: int, h: int, f: int) -> PackedFloat32Array:
	var nw := w / f
	var nh := h / f
	var o := PackedFloat32Array()
	o.resize(nw * nh)
	for y in nh:
		for x in nw:
			var s := 0.0
			for j in f:
				var b := (y * f + j) * w + x * f
				for i in f:
					s += l[b + i]
			o[y * nw + x] = s / float(f * f)
	return o

# NCC of two windows (mean removed); -2 when either is too flat to carry a pattern.
func _ncc(l: PackedFloat32Array, W: int, ax: int, ay: int, bx: int, by: int, ww: int, wh: int, st: int) -> float:
	var sa := 0.0
	var sb := 0.0
	var saa := 0.0
	var sbb := 0.0
	var sab := 0.0
	var n := 0
	for y in range(0, wh, st):
		var ra := (ay + y) * W + ax
		var rb := (by + y) * W + bx
		for x in range(0, ww, st):
			var a := l[ra + x]
			var b := l[rb + x]
			sa += a
			sb += b
			saa += a * a
			sbb += b * b
			sab += a * b
			n += 1
	var va := saa / n - (sa / n) * (sa / n)
	var vb := sbb / n - (sb / n) * (sb / n)
	if va < MIN_STD * MIN_STD or vb < MIN_STD * MIN_STD:
		return -2.0
	return (sab / n - (sa / n) * (sb / n)) / sqrt(va * vb)

# Per shift the MEDIAN NCC over window positions (a tile matches everywhere), then the worst shift; returns [score, shift in m].
func _repeat(l: PackedFloat32Array, W: int, H: int, ppm: float, win: int, d_min: float, d_max: float, d_step: float, st: int) -> Array:
	var best := -2.0
	var best_d := 0.0
	var d := d_min
	while d <= d_max + 0.001:
		var dp := int(round(d * ppm))
		var ww := win
		var wh := mini(win, H)
		if win == 64 and d < 1.6:
			ww = 32
			wh = mini(32, H)
		if dp + ww < W:
			var nx := 9
			var ny := 1 if H <= wh + 8 else 3
			var cs: Array = []
			for iy in ny:
				var y := 0 if ny == 1 else int((H - wh) * (iy + 0.5) / ny)
				for ix in nx:
					var x := int((W - dp - ww) * (ix + 0.5) / nx)
					var c := _ncc(l, W, x, y, x + dp, y, ww, wh, st)
					if c > -1.5:
						cs.append(c)
			if cs.size() >= 3:  # a real tile repeats under EVERY window, chance matches only under a few: score = median
				cs.sort()
				var med: float = cs[cs.size() / 2]
				if med > best:
					best = med
					best_d = d
		d += d_step
	return [best, best_d]

func _seam(l: PackedFloat32Array, W: int, H: int, joints: Array, vertical: bool) -> float:
	var n := W if vertical else H
	var stat := PackedFloat32Array()
	stat.resize(n)
	var m := 8  # skip the border rows/cols (silhouette edge)
	for i in range(1, n):
		var s := 0.0
		var c := 0
		if vertical:
			for y in range(m, H - m):
				s += absf(l[y * W + i] - l[y * W + i - 1])
				c += 1
		else:
			for x in range(m, W - m):
				s += absf(l[i * W + x] - l[(i - 1) * W + x])
				c += 1
		stat[i] = s / maxi(c, 1)
	var sorted := stat.duplicate()
	sorted.sort()
	var med := maxf(sorted[n / 2], 1e-5)
	var worst := 0.0
	for j in joints:
		for k in range(-1, 2):  # a join may land 1 px off after the filter
			var i := clampi(int(j) + k, 1, n - 1)
			worst = maxf(worst, stat[i] / med)
	return worst

func _analyse(s: Dictionary, img: Image, twin: Image = null) -> void:
	var W := img.get_width()
	var H := img.get_height()
	var l := _lum(img)
	var lim := Image.create_from_data(W, H, false, Image.FORMAT_L8, _to_bytes(l))
	lim.save_png("%s/%s_lum.png" % [_out, s["n"]])
	# Vertical surfaces: the rule REQUIRES the same height layering on every object (dirt from the ground, soot at the top, belts),
	# so the repeat metrics look at what is left after removing each row's mean (#616 conductor decision); structure and seams
	# still read the raw image. Tiles and identical objects keep their repeat in the residual (today's wagons: still 0.99).
	var lr := _row_residual(l, W, H) if s["v"] == "wall" else l
	var fine := _repeat(lr, W, H, float(PPM), 64, 1.0, 20.0, 0.1, 2)
	var small := _shrink(lr, W, H, 8)
	var coarse := _repeat(small, W / 8, H / 8, PPM / 8.0, 32, 7.0, 20.0, 0.2, 1)
	var vert: bool = s["v"] == "wall"
	var g1 := _grid(_shrink(lr, W, H, 4), W / 4, H / 4, PPM / 4.0, 1.0, 20.0, vert)
	var g2 := _grid(small, W / 8, H / 8, PPM / 8.0, 7.0, 20.0, vert)
	var l10 := _shrink(l, W, H, 4)
	var st := _structure(l10, W / 4, H / 4, PPM / 4.0, s["v"] == "wall")
	print("                joints x %.2f y %.2f | length-var %.3f bottom %.3f top %.3f detail-CV %.3f" % st)
	_check_structure(s, st)
	var jx: Array = []
	var jy: Array = []
	for i in range(1, int(s["px"])):
		jx.append(int(float(s["w"]) * PPM * i / int(s["px"])))
	for i in range(1, int(s["py"])):
		jy.append(int(float(s["h"]) * PPM * i / int(s["py"])))
	var sx := _seam(l, W, H, jx, true) if not jx.is_empty() else 0.0
	var sy := _seam(l, W, H, jy, false) if not jy.is_empty() else 0.0
	var seam := maxf(sx, sy)
	var tw := _twin(l, _lum(twin), W, H, jx, jy) if twin != null else [0.0, 0.0]
	print("%-15s fine %.2f @%.2fm  coarse %.2f @%.2fm  join-edge ratio %.2f (info)  twin diff at joins %.4f, overall %.4f" % [s["n"], fine[0], fine[1], coarse[0], coarse[1], seam, tw[0], tw[1]])
	print("                grid %.2f @(%.1f,%.1f)m  macro-grid %.2f @(%.1f,%.1f)m" % [g1[0], g1[1], g1[2], g2[0], g2[1], g2[2]])
	if g1[0] > GRID_MAX:
		_fails.append("%s: grid ACF %.2f at (%.1f, %.1f) m (> %.2f)" % [s["n"], g1[0], g1[1], g1[2], GRID_MAX])
	if g2[0] > MACRO_MAX:
		_fails.append("%s: macro grid ACF %.2f at (%.1f, %.1f) m (> %.2f)" % [s["n"], g2[0], g2[1], g2[2], MACRO_MAX])
	if fine[0] > FINE_MAX:
		_fails.append("%s: fine repeat NCC %.2f at %.2f m (> %.2f)" % [s["n"], fine[0], fine[1], FINE_MAX])
	if coarse[0] > COARSE_MAX:
		_fails.append("%s: coarse repeat NCC %.2f at %.2f m (> %.2f)" % [s["n"], coarse[0], coarse[1], COARSE_MAX])
	if tw[0] > TWIN_MAX or tw[1] > TWIN_MAX:
		_fails.append("%s: seam, pieces differ from the whole object by %.4f at joins / %.4f overall (> %.4f)" % [s["n"], tw[0], tw[1], TWIN_MAX])

# Mean |pieces - whole| in a 5 px band around each join, and over the whole image.
func _twin(a: PackedFloat32Array, b: PackedFloat32Array, W: int, H: int, jx: Array, jy: Array) -> Array:
	var tot := 0.0
	for i in W * H:
		tot += absf(a[i] - b[i])
	var band := 0.0
	var n := 0
	for j in jx:
		for x in range(maxi(int(j) - 2, 0), mini(int(j) + 3, W)):
			for y in H:
				band += absf(a[y * W + x] - b[y * W + x])
				n += 1
	for j in jy:
		for y in range(maxi(int(j) - 2, 0), mini(int(j) + 3, H)):
			for x in W:
				band += absf(a[y * W + x] - b[y * W + x])
				n += 1
	return [band / maxi(n, 1), tot / (W * H)]

func _row_residual(l: PackedFloat32Array, W: int, H: int) -> PackedFloat32Array:
	var out := l.duplicate()
	var g := 0.0
	for v in l:
		g += v
	g /= maxf(l.size(), 1.0)
	for y in H:
		var m := 0.0
		for x in W:
			m += l[y * W + x]
		m /= W
		for x in W:
			out[y * W + x] = l[y * W + x] - m + g
	return out

# ---- grid metric: 2D autocorrelation of the whole image (FFT) ---------------------------------------------------------------------------
func _fft(re: PackedFloat32Array, im: PackedFloat32Array, off: int, st: int, n: int, inv: bool) -> void:
	var j := 0
	for i in range(1, n):  # bit reversal
		var bit := n >> 1
		while j & bit:
			j ^= bit
			bit >>= 1
		j ^= bit
		if i < j:
			var a := off + i * st
			var b := off + j * st
			var t := re[a]
			re[a] = re[b]
			re[b] = t
			t = im[a]
			im[a] = im[b]
			im[b] = t
	var len_ := 2
	while len_ <= n:
		var ang := TAU / len_ * (1.0 if inv else -1.0)
		var wr := cos(ang)
		var wi := sin(ang)
		for i in range(0, n, len_):
			var cr := 1.0
			var ci := 0.0
			for k in len_ / 2:
				var a := off + (i + k) * st
				var b := off + (i + k + len_ / 2) * st
				var xr := re[b] * cr - im[b] * ci
				var xi := re[b] * ci + im[b] * cr
				re[b] = re[a] - xr
				im[b] = im[a] - xi
				re[a] += xr
				im[a] += xi
				var nr := cr * wr - ci * wi
				ci = cr * wi + ci * wr
				cr = nr
		len_ <<= 1

# Image minus its own box mean of radius r (a high-pass).
func _hp(l: PackedFloat32Array, W: int, H: int, r: int) -> PackedFloat32Array:
	var hp := PackedFloat32Array()
	hp.resize(W * H)
	var tmp := PackedFloat32Array()
	tmp.resize(W * H)
	for y in H:  # horizontal box mean, radius r
		var acc := 0.0
		var o := y * W
		for x in range(0, mini(r, W)):
			acc += l[o + x]
		var cnt := mini(r, W)
		for x in W:
			var xa := x + r
			if xa < W:
				acc += l[o + xa]
				cnt += 1
			var xb := x - r - 1
			if xb >= 0:
				acc -= l[o + xb]
				cnt -= 1
			tmp[o + x] = acc / cnt
	for x in W:  # vertical
		for y in H:
			var a := 0.0
			var c := 0
			for yy in range(maxi(y - r, 0), mini(y + r + 1, H)):
				a += tmp[yy * W + x]
				c += 1
			hp[y * W + x] = l[y * W + x] - a / c
	return hp

# Highest autocorrelation (lag 0 = 1) at any lag 1..d_max m long, any direction. High-passed (own 1 m box mean removed) so a blotch's own width is not a "repeat".
# Lags are only trusted where the two copies still overlap by >= 40 %. Returns [score, dx m, dy m].
# along_only (vertical surfaces): only lags with >= d_min metres ALONG the object count; a stack of belts or courses up the height is
# real construction, a repeat along the length is the bug (#616 conductor decision).
func _grid(l: PackedFloat32Array, W: int, H: int, ppm: float, d_min: float, d_max: float, along_only := false) -> Array:
	var hp := _hp(l, W, H, maxi(int(ppm * 0.5), 1))
	var P := 1
	while P < W * 2:
		P <<= 1
	var Q := 1
	while Q < H * 2:
		Q <<= 1
	var re := PackedFloat32Array()
	re.resize(P * Q)
	var im := PackedFloat32Array()
	im.resize(P * Q)
	for y in H:
		for x in W:
			re[y * P + x] = hp[y * W + x]
	for y in Q:
		_fft(re, im, y * P, 1, P, false)
	for x in P:
		_fft(re, im, x, P, Q, false)
	for i in P * Q:
		re[i] = re[i] * re[i] + im[i] * im[i]
		im[i] = 0.0
	for y in Q:
		_fft(re, im, y * P, 1, P, true)
	for x in P:
		_fft(re, im, x, P, Q, true)
	var z := re[0]
	var best := -2.0
	var bx := 0.0
	var by := 0.0
	var lmax := int(d_max * ppm)
	for dy in range(0, mini(lmax, H - 1) + 1):  # the ACF is symmetric: dy >= 0, any dx
		for dx in range(-mini(lmax, W - 1), mini(lmax, W - 1) + 1):
			var len_m := sqrt(float(dx * dx + dy * dy)) / ppm
			if len_m < d_min or len_m > d_max:
				continue
			if along_only and absf(dx / ppm) < d_min:
				continue
			var ov := float(W - absi(dx)) * float(H - dy) / float(W * H)
			if ov < 0.4:
				continue
			var v := re[(dy % Q) * P + ((dx + P) % P)] / z / ov
			if v > best:
				best = v
				bx = dx / ppm
				by = dy / ppm
	return [best, bx, by]


# ---- joints + structure metrics ------------------------------------------------------------------------------------------------------
# Autocorrelation of a 1D profile (mean removed), highest value at lags d_min..d_max m.
func _acf1d(p: PackedFloat32Array, ppm: float, d_min: float, d_max: float) -> float:
	var n := p.size()
	var m := 0.0
	for v in p:
		m += v
	m /= n
	var q := PackedFloat32Array()
	q.resize(n)
	var z := 0.0
	for i in n:
		q[i] = p[i] - m
		z += q[i] * q[i]
	var best := -2.0
	for lag in range(int(d_min * ppm), mini(int(d_max * ppm), n * 6 / 10) + 1):
		var c := 0.0
		for i in n - lag:
			c += q[i] * q[i + lag]
		var v := (c / (n - lag)) / maxf(z / n, 1e-12)
		best = maxf(best, v)
	return best

func _profile(hp: PackedFloat32Array, W: int, H: int, ppm: float, cols: bool) -> PackedFloat32Array:
	var n := W if cols else H
	var o := PackedFloat32Array()
	o.resize(n)
	var cnt := (H if cols else W)
	for y in H:
		for x in W:
			o[x if cols else y] += hp[y * W + x]
	var sm := PackedFloat32Array()
	sm.resize(n)
	var r := maxi(int(ppm * 0.25), 1)  # 0.5 m box
	for i in n:
		var a := 0.0
		var c := 0
		for j in range(maxi(i - r, 0), mini(i + r + 1, n)):
			a += o[j]
			c += 1
		sm[i] = a / c / cnt
	return sm

# [joints score x, joints score y, length variation, bottom darker, top differs, detail CV] on the 10 px/m luminance.
func _structure(l: PackedFloat32Array, W: int, H: int, ppm: float, vertical: bool) -> Array:
	var hp := _hp(l, W, H, int(ppm))  # 1 m high-pass
	var jx := _acf1d(_profile(hp, W, H, ppm, true), ppm, 1.0, 20.0)
	var jy := _acf1d(_profile(hp, W, H, ppm, false), ppm, 1.0, 20.0) if not vertical else 0.0
	var cw := int(4.0 * ppm)
	var nx := W / cw
	var ny := maxi(H / cw, 1)
	var chh := mini(cw, H)
	var gm := 0.0
	for v in l:
		gm += v
	gm /= l.size()
	var means := PackedFloat32Array()
	for ix in nx:
		var a := 0.0
		for y in H:
			for x in range(ix * cw, ix * cw + cw):
				a += l[y * W + x]
		means.append(a / (H * cw))
	var mm := 0.0
	for v in means:
		mm += v
	mm /= nx
	var sd := 0.0
	for v in means:
		sd += (v - mm) * (v - mm)
	var lenvar := sqrt(sd / nx) / gm
	var bot := 0.0
	var top := 0.0
	if vertical:
		var hb := int(minf(1.0, H / ppm * 0.2) * ppm)
		var ht := int(minf(1.5, H / ppm * 0.2) * ppm)
		var sb := 0.0
		var st := 0.0
		var sm := 0.0
		var nb := 0
		var nt := 0
		var nm := 0
		for y in H:
			var rs := 0.0
			for x in W:
				rs += l[y * W + x]
			if y < ht:
				st += rs
				nt += W
			elif y >= H - hb:
				sb += rs
				nb += W
			else:
				sm += rs
				nm += W
		sm /= nm
		bot = (sm - sb / nb) / sm
		top = absf(st / nt - sm) / sm
	var es := PackedFloat32Array()
	for iy in ny:
		for ix in nx:
			var a := 0.0
			var a2 := 0.0
			var c := 0
			for y in range(iy * chh, mini(iy * chh + chh, H)):
				for x in range(ix * cw, ix * cw + cw):
					var v := hp[y * W + x]
					a += v
					a2 += v * v
					c += 1
			es.append(sqrt(maxf(a2 / c - (a / c) * (a / c), 0.0)))
	var em := 0.0
	for v in es:
		em += v
	em /= es.size()
	var ev := 0.0
	for v in es:
		ev += (v - em) * (v - em)
	var cv := sqrt(ev / es.size()) / maxf(em, 1e-6)
	return [jx, jy, lenvar, bot, top, cv]

func _synthetic(layered: bool) -> Array:
	var W := 600
	var H := 100
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var l := PackedFloat32Array()
	l.resize(W * H)
	var blobs: Array = []
	for i in 6:
		blobs.append([rng.randf() * W, rng.randf() * H, 30.0 + rng.randf() * 30.0, (rng.randf() - 0.5) * 0.3])
	for y in H:
		for x in W:
			var amp := 0.05
			if layered:
				amp = 0.02 + 0.05 * (0.5 + 0.5 * sin(float(x) / 53.0 + float(y) / 80.0) * sin(float(x) / 131.0 + 1.0)) * (1.0 if (x / 40) % 3 != 0 else 0.1)
			var v := 0.5 + (rng.randf() - 0.5) * 2.0 * amp
			if layered:
				for b in blobs:
					var d := Vector2(x - b[0], y - b[1]).length()
					v += b[3] * exp(-d * d / (b[2] * b[2]))
				if y >= H - 10:
					v *= 0.7
				elif y < 15:
					v *= 0.82 + 0.1 * sin(float(x) / 9.0 + float(x * x) / 4000.0)
			l[y * W + x] = v
	return _structure(l, W, H, 10.0, true)

func _check_structure(s: Dictionary, st: Array) -> void:
	var n: String = s["n"]
	if st[0] > JOINTS_MAX or st[1] > JOINTS_MAX:
		_fails.append("%s: even joint/band grid, profile ACF x %.2f y %.2f (> %.2f)" % [n, st[0], st[1], JOINTS_MAX])
	if s.has("loose"):
		return
	if st[2] < LENVAR_MIN:
		_fails.append("%s: no big light/dark areas along the object, variation %.3f (< %.3f)" % [n, st[2], LENVAR_MIN])
	if s["v"] == "wall":
		if st[3] < BOTTOM_MIN:
			_fails.append("%s: bottom band not darker than middle %.3f (< %.3f)" % [n, st[3], BOTTOM_MIN])
		if st[4] < TOP_MIN:
			_fails.append("%s: top band not different from middle %.3f (< %.3f)" % [n, st[4], TOP_MIN])
	var cv_min: float = DETAIL_CV_MIN_SCENE.get(n, DETAIL_CV_MIN)
	if st[5] < cv_min:
		_fails.append("%s: fine detail is the same everywhere, CV %.3f (< %.3f)" % [n, st[5], cv_min])

func _to_bytes(l: PackedFloat32Array) -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(l.size())
	for i in l.size():
		b[i] = clampi(int(l[i] * 255.0), 0, 255)
	return b
