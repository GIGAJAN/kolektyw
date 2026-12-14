# The painters behind ObjSheets (#499): one function per "draw" key of data/obj_sheets.json.
# cols[0] is the main colour, the others are accents (see the json). Wear sits where wear happens: bottoms, edges,
# where hands and feet touch (docs/PROP_STYLE_LESSONS.md "The tricks"). Colours come from palette.gd only.
class_name ObjSheetsDraw
extends RefCounted

static func _rng(seed: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = seed
	return r

static func draw(kind: String, img: Image, c: Array[Color], seed: int, e: Dictionary) -> void:
	var cb := Callable(load("res://scripts/obj_sheets_draw.gd"), "_" + kind)
	if not cb.is_valid():
		push_error("ObjSheetsDraw: no painter %s" % kind)
		return
	cb.call(img, c, seed, e)

# ---- small helpers ----

static func box(img: Image, x: int, y: int, w: int, h: int, col: Color, a := 1.0) -> void:
	for j in range(y, y + h):
		for i in range(x, x + w):
			WearKit._paint(img, i, j, col, a)

static func disc(img: Image, cx: float, cy: float, r: float, col: Color, a := 1.0) -> void:
	for j in range(int(cy - r) - 1, int(cy + r) + 2):
		for i in range(int(cx - r) - 1, int(cx + r) + 2):
			if Vector2(i + 0.5, j + 0.5).distance_to(Vector2(cx, cy)) <= r:
				WearKit._paint(img, i, j, col, a)

static func ring(img: Image, cx: float, cy: float, r: float, t: float, col: Color, a := 1.0) -> void:
	for j in range(int(cy - r) - 1, int(cy + r) + 2):
		for i in range(int(cx - r) - 1, int(cx + r) + 2):
			var d := Vector2(i + 0.5, j + 0.5).distance_to(Vector2(cx, cy))
			if d <= r and d > r - t:
				WearKit._paint(img, i, j, col, a)

# Rust creeping up from the bottom: a ragged band, uneven height, a few long runs and gaps, a frayed top edge.
static func rust_up(img: Image, col: Color, seed: int, frac: float, a := 0.8) -> void:
	var rng := _rng(seed)
	var w := img.get_width()
	var h := img.get_height()
	var amp := h * frac
	var p := WearKit.profile(w, rng, amp * 0.7, 0.05, 0.9)
	var x := 0
	while x < w:  # long runs and gaps, a few columns to a third of the width
		var run := rng.randi_range(3, maxi(4, w / 4))
		var kind := rng.randf()
		for k in range(x, mini(w, x + run)):
			if kind < 0.18:
				p[k] = minf(amp, p[k] + amp * rng.randf_range(0.35, 0.7))  # a long run creeping higher
			elif kind < 0.4:
				p[k] *= rng.randf_range(0.0, 0.35)  # a gap, paint still holds
		x += run
	for cx in w:
		var top := int(h - p[cx])
		for y in range(top, h):
			var depth := float(y - top) / maxf(1.0, p[cx])
			if depth < 0.3 and rng.randf() > depth / 0.3 + 0.25:
				continue  # frayed edge: flecks, not a solid line
			WearKit._paint(img, cx, y, col, a * clampf(depth * 1.6, 0.25, 1.0))

static func speckle(img: Image, seed: int, n: int, col: Color, a: float, rmax := 1.5) -> void:
	var rng := _rng(seed)
	for i in n:
		disc(img, rng.randf() * img.get_width(), rng.randf() * img.get_height(), rng.randf_range(0.6, rmax), col, a * rng.randf_range(0.5, 1.0))

# Short horizontal streaks (grain, brushing, rolling marks).
static func streaks(img: Image, seed: int, n: int, col: Color, a: float, len_max := 24) -> void:
	var rng := _rng(seed)
	for i in n:
		var x := rng.randi_range(0, img.get_width() - 1)
		var y := rng.randi_range(0, img.get_height() - 1)
		for k in rng.randi_range(4, len_max):
			WearKit._paint(img, x + k, y, col, a)

# Everything gets: a calm base, grime low, a few chips at the edges.
static func _base(img: Image, base: Color, seed: int, amt := 0.12) -> void:
	WearKit.blotches(img, base, seed, amt)

static func _finish(img: Image, c: Array[Color], seed: int, grime_frac := 0.22, chips := 0.0) -> void:
	WearKit.grime(img, seed + 1, grime_frac)
	if chips > 0.0:
		WearKit.edge_chips(img, c[1], seed + 2, 3.0, chips)

# Wooden planks lying along u (rows) or across (columns), dark gaps between.
static func _planks(img: Image, gap: Color, seed: int, n: int, horizontal: bool) -> void:
	var rng := _rng(seed)
	var span := img.get_height() if horizontal else img.get_width()
	for i in n:
		var p := int(span * float(i) / n)
		var other := img.get_width() if horizontal else img.get_height()
		for k in other:
			if rng.randf() < 0.9:
				var x := k if horizontal else p
				var y := p if horizontal else k
				WearKit._paint(img, x, y, gap, 0.85)
		# each plank a touch lighter or darker
		var sh := rng.randf_range(0.88, 1.1)
		for yy in range(p + 1, int(span * float(i + 1) / n)):
			for k in other:
				var x2 := k if horizontal else yy
				var y2 := yy if horizontal else k
				if x2 < img.get_width() and y2 < img.get_height():
					img.set_pixel(x2, y2, WearKit.shade(img.get_pixel(x2, y2), sh))

# ---- drums ----

static func _drum_side(img: Image, c: Array[Color], seed: int, e: Dictionary) -> void:
	var w := img.get_width()
	var h := img.get_height()
	_base(img, c[0], seed, 0.1)
	streaks(img, seed + 3, 40, WearKit.shade(c[0], 0.8), 0.5, 18)  # brushed paint
	# Rolling hoops at 30% and 70% of the height from the floor (matches the mesh), ridge lit on top.
	for fy in [0.7, 0.3]:
		var y := int(h * fy)
		box(img, 0, y - 3, w, 6, WearKit.shade(c[0], 0.62), 0.9)
		box(img, 0, y - 3, w, 1, WearKit.shade(c[0], 1.3), 0.7)
		box(img, 0, y + 2, w, 1, c[1], 0.8)
	# Faded stencil, between the hoops, off-centre like a bad stencil job.
	var txt := String(e.get("text", "OLEJ"))
	var px := 13.0 if txt.length() < 7 else 10.0
	WearKit.stencil_text(img, txt, Vector2(14 + (seed % 20), h * 0.4), px, seed + 5, WearKit.shade(Palette.TEXT_PAPER, 0.72))
	# A dent: darker upper half-moon, lit lower lip.
	var rng := _rng(seed + 9)
	var dx := rng.randf_range(w * 0.55, w * 0.85)
	var dy := h * 0.52
	disc(img, dx, dy, 9, WearKit.shade(c[0], 0.7), 0.5)
	disc(img, dx + 1.5, dy + 2.5, 8, WearKit.shade(c[0], 1.0), 0.6)
	ring(img, dx, dy + 3, 9, 1.5, WearKit.shade(c[0], 1.35), 0.5)
	# Weld seam at the wrap edge (u=0), also hides the unmatched noise seam.
	box(img, 0, 0, 2, h, c[1], 0.7)
	# Drips from the lid rim, rust rising from the bottom, lid rim worn bright.
	var from: Array[Vector2] = []
	for i in 7:
		from.append(Vector2(rng.randf_range(4, w - 4), 4))
	WearKit.rust_streaks(img, from, seed + 11, c[2])
	box(img, 0, 0, w, 3, WearKit.shade(c[0], 1.3), 0.7)
	rust_up(img, c[2], seed + 13, 0.34)
	speckle(img, seed + 15, 30, c[2], 0.7)
	_finish(img, c, seed, 0.18)

static func _drum_lid(img: Image, c: Array[Color], seed: int, _e: Dictionary) -> void:
	var w := img.get_width()
	_base(img, c[0], seed, 0.1)
	var m := w / 2.0
	disc(img, m, m, m - 1, WearKit.shade(c[0], 1.1))
	ring(img, m, m, m - 1, 4, WearKit.shade(c[0], 0.65))  # rolled rim
	ring(img, m, m, m - 4, 1.5, WearKit.shade(c[0], 1.4), 0.6)
	ring(img, m, m, 14, 2.5, c[2], 0.6)  # clamp ring
	for p in [Vector2(m - 10, m + 4), Vector2(m + 12, m - 8)]:  # bung holes
		disc(img, p.x, p.y, 5, c[2], 0.95)
		disc(img, p.x, p.y, 3, WearKit.shade(c[0], 0.5))
		ring(img, p.x, p.y, 5, 1.2, WearKit.shade(c[0], 1.4), 0.6)
	speckle(img, seed + 4, 25, c[1], 0.6, 2.0)
	WearKit.scratches(img, Rect2i(8, 8, w - 16, w - 16), seed + 6, 5)

# ---- plain fallbacks ----

static func _steel_plain(img: Image, c: Array[Color], seed: int, _e: Dictionary) -> void:
	_base(img, c[0], seed, 0.14)
	rust_up(img, c[1], seed + 2, 0.2, 0.5)
	WearKit.scratches(img, Rect2i(0, 0, img.get_width(), img.get_height()), seed + 4, 4)
	_finish(img, c, seed, 0.2)

static func _wood_plain(img: Image, c: Array[Color], seed: int, _e: Dictionary) -> void:
	_base(img, c[0], seed, 0.12)
	streaks(img, seed + 2, 50, c[1], 0.45, 30)
	_planks(img, c[1], seed + 3, 3, true)
	_finish(img, c, seed, 0.2)

static func _steel_grime(img: Image, c: Array[Color], seed: int, _e: Dictionary) -> void:
	_base(img, c[0], seed, 0.18)
	speckle(img, seed + 2, 70, c[1], 0.7, 2.0)  # soot flecks
	speckle(img, seed + 3, 20, c[2], 0.5, 1.5)
	streaks(img, seed + 4, 20, WearKit.shade(c[0], 1.25), 0.35, 14)
	_finish(img, c, seed, 0.3)

# ---- shelf ----

static func _shelf_upright(img: Image, c: Array[Color], seed: int, _e: Dictionary) -> void:
	var w := img.get_width()
	var h := img.get_height()
	_base(img, c[0], seed, 0.1)  # old pale grey-green paint on the angle steel
	box(img, w / 2 - 1, 0, 2, h, WearKit.shade(c[0], 0.7), 0.8)  # the angle's fold
	for x in [7, w - 8]:  # perforation holes, two columns
		var y := 6
		while y < h - 8:
			box(img, x - 2, y, 4, 5, c[1], 1.0)
			box(img, x - 2, y + 4, 4, 1, WearKit.shade(c[0], 1.4), 0.5)
			y += 12
	WearKit.edge_chips(img, c[0], seed + 2, 3.0, 0.9)  # chipped to bare steel along the edges
	rust_up(img, c[2], seed + 4, 0.22)
	_finish(img, c, seed, 0.15)

static func _shelf_board(img: Image, c: Array[Color], seed: int, e: Dictionary) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var rng := _rng(seed + 1)
	_base(img, c[0], seed, 0.12)
	if bool(e.get("sheet", true)):
		streaks(img, seed + 2, 30, WearKit.shade(c[0], 1.3), 0.35, 20)
		for x in [w / 3, 2 * w / 3]:
			box(img, x, 0, 1, h, WearKit.shade(c[0], 0.6), 0.6)  # sheet seam
	else:
		_planks(img, c[1], seed + 2, 2, true)
		streaks(img, seed + 3, 40, c[1], 0.4, 26)
	for i in 3:  # oil rings left by cans and bottles
		var p := Vector2(rng.randf_range(10, w - 10), rng.randf_range(6, h - 8))
		ring(img, p.x, p.y, rng.randf_range(5, 8), 1.4, c[1], 0.75)
	# Front edge (bottom of the region): worn bright where hands slide things.
	box(img, 0, h - 3, w, 2, WearKit.shade(c[0], 1.55), 0.6)
	box(img, 0, h - 1, w, 1, c[1], 0.8)
	speckle(img, seed + 6, 12, c[2], 0.6)
	WearKit.grime(img, seed + 7, 0.3)

# ---- bench ----

static func _bench_top(img: Image, c: Array[Color], seed: int, _e: Dictionary) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var rng := _rng(seed + 1)
	_base(img, c[0], seed, 0.12)
	streaks(img, seed + 2, 60, c[1], 0.4, 40)  # grain
	_planks(img, c[1], seed + 3, 4, true)
	# Worn pale patch where the worker leans (front = bottom).
	disc(img, w * 0.45, h * 0.8, 18, WearKit.shade(c[0], 1.25), 0.4)
	# Vice marks: two bolt dents and a rectangular footprint, right end.
	box(img, w - 34, 12, 22, 14, c[2], 0.35)
	disc(img, w - 30, 18, 2, c[2], 0.9)
	disc(img, w - 16, 18, 2, c[2], 0.9)
	# Oil patches and one scorch.
	for i in 2:
		disc(img, rng.randf_range(10, w * 0.7), rng.randf_range(8, h - 8), rng.randf_range(5, 9), c[2], 0.3)
	var sx := rng.randf_range(w * 0.2, w * 0.5)
	disc(img, sx, h * 0.3, 7, c[2], 0.7)
	disc(img, sx + 1, h * 0.3, 4, WearKit.shade(Palette.COAL, 0.8), 0.8)
	WearKit.scratches(img, Rect2i(0, 0, w, h), seed + 5, 10)
	box(img, 0, h - 2, w, 2, WearKit.shade(c[0], 1.3), 0.5)  # worn front edge
	WearKit.grime(img, seed + 8, 0.2)

static func _painted_steel(img: Image, c: Array[Color], seed: int, _e: Dictionary) -> void:
	_base(img, c[0], seed, 0.1)
	WearKit.edge_chips(img, c[1], seed + 2, 4.0, 1.0)
	speckle(img, seed + 3, 20, c[1], 0.8, 1.2)
	box(img, img.get_width() / 2 - 1, 0, 2, img.get_height(), WearKit.shade(c[0], 0.6), 0.5)
	rust_up(img, c[2], seed + 4, 0.3)
	_finish(img, c, seed, 0.2)

# ---- wheels, bogie ----

static func _wheel_face(img: Image, c: Array[Color], seed: int, _e: Dictionary) -> void:
	var w := img.get_width()
	var m := w / 2.0
	_base(img, c[1], seed, 0.1)
	disc(img, m, m, m - 2, c[0])
	WearKit.blotches(img, c[0], seed + 1, 0.18)  # cast steel, mottled
	# keep the corners outside the disc dark
	for y in w:
		for x in w:
			if Vector2(x + 0.5, y + 0.5).distance_to(Vector2(m, m)) > m - 2:
				img.set_pixel(x, y, c[1])
	ring(img, m, m, m - 2, 6, WearKit.shade(c[0], 1.3))  # rim, worn bright by the rail
	ring(img, m, m, m - 8, 2, WearKit.shade(c[0], 1.5), 0.5)
	ring(img, m, m, 40, 2, c[1], 0.7)  # web groove
	disc(img, m, m, 18, WearKit.shade(c[0], 1.15))  # hub
	disc(img, m, m, 8, c[1])
	ring(img, m, m, 18, 2, WearKit.shade(c[0], 1.5), 0.6)
	for i in 6:  # bolt heads / lightening holes
		var p := Vector2(m, m) + Vector2.from_angle(TAU * i / 6.0) * 30.0
		disc(img, p.x, p.y, 4, c[1])
		ring(img, p.x, p.y, 4, 1, WearKit.shade(c[0], 1.5), 0.6)
	speckle(img, seed + 4, 60, c[2], 0.55, 2.0)
	WearKit.grime(img, seed + 5, 0.3)

static func _wheel_tread(img: Image, c: Array[Color], seed: int, _e: Dictionary) -> void:
	var h := img.get_height()
	_base(img, c[0], seed, 0.1)
	# Worn bright band down the middle from the rail, darker flange edges.
	for y in h:
		var k := 1.0 - absf(y - h * 0.5) / (h * 0.5)
		box(img, 0, y, img.get_width(), 1, WearKit.shade(c[1], 0.45), k * k * 0.75)
	streaks(img, seed + 2, 50, WearKit.shade(c[1], 0.9), 0.5, 30)
	speckle(img, seed + 3, 14, c[2], 0.6)
	box(img, 0, 0, img.get_width(), 3, c[0], 0.8)
	box(img, 0, h - 3, img.get_width(), 3, c[0], 0.8)

static func _bogie_side(img: Image, c: Array[Color], seed: int, _e: Dictionary) -> void:
	var w := img.get_width()
	var h := img.get_height()
	_base(img, c[0], seed, 0.16)
	box(img, 0, 6, w, 2, WearKit.shade(c[0], 1.4), 0.5)  # frame top edge
	for x in [int(w * 0.18), int(w * 0.68)]:  # axle boxes with grease
		box(img, x, int(h * 0.45), 26, int(h * 0.5), WearKit.shade(c[0], 0.75))
		box(img, x + 3, int(h * 0.5), 20, int(h * 0.3), c[1], 0.9)  # old grease
		box(img, x, int(h * 0.45), 26, 2, WearKit.shade(c[0], 1.5), 0.6)
		for k in [3, 21]:
			disc(img, x + k, int(h * 0.88), 1.8, WearKit.shade(c[0], 1.5), 0.7)  # bolts
		for k in 4:  # grease run-out below the box
			box(img, x + 4 + k * 5, int(h * 0.9), 2, 8, c[1], 0.7)
	speckle(img, seed + 3, 40, c[2], 0.6, 2.0)
	WearKit.edge_chips(img, c[2], seed + 4, 3.0, 0.6)
	WearKit.grime(img, seed + 5, 0.3)

# ---- trestle, cart, trolley, sandbox, jack, compressor ----

static func _trestle(img: Image, c: Array[Color], seed: int, _e: Dictionary) -> void:
	var w := img.get_width()
	var h := img.get_height()
	_base(img, c[0], seed, 0.12)
	WearKit.edge_chips(img, c[2], seed + 2, 3.0, 0.8)
	box(img, w / 2 - 1, 12, 2, h - 12, WearKit.shade(c[0], 0.6), 0.5)
	rust_up(img, c[2], seed + 4, 0.25)
	var top := Image.create(w, 12, false, Image.FORMAT_RGBA8)  # worn wood beam on top
	WearKit.blotches(top, c[1], seed + 6, 0.12)
	streaks(top, seed + 7, 12, WearKit.shade(c[1], 0.6), 0.5, 20)
	img.blit_rect(top, Rect2i(0, 0, w, 12), Vector2i.ZERO)
	box(img, 0, 11, w, 1, Palette.COAL, 0.7)
	WearKit.grime(img, seed + 8, 0.25)

static func _cart_side(img: Image, c: Array[Color], seed: int, e: Dictionary) -> void:
	var w := img.get_width()
	var h := img.get_height()
	_base(img, c[0], seed, 0.12)
	box(img, 0, int(h * 0.55), w, 3, WearKit.shade(c[0], 0.6), 0.8)  # platform edge
	# Faded green gas-bottle band at the top of the back frame.
	box(img, 0, 0, w, int(h * 0.12), c[1], 0.8)
	WearKit.stencil_text(img, String(e.get("text", "SPAWANIE")), Vector2(10, h * 0.2), 12.0, seed + 3, WearKit.shade(Palette.TEXT_PAPER, 0.7))
	WearKit.edge_chips(img, c[2], seed + 2, 3.0, 0.8)
	for x in [8, w - 8]:
		disc(img, x, h * 0.62, 2, WearKit.shade(c[0], 1.5), 0.7)
	rust_up(img, c[2], seed + 4, 0.3)
	_finish(img, c, seed, 0.25)

static func _trolley_side(img: Image, c: Array[Color], seed: int, _e: Dictionary) -> void:
	var w := img.get_width()
	var h := img.get_height()
	_base(img, c[0], seed, 0.1)
	for i in 3:  # drawer lines with handles, hands wear the paint off around them
		var y := int(h * (0.18 + 0.22 * i))
		box(img, 4, y, w - 8, 2, c[1], 0.9)
		box(img, w / 2 - 12, y + 7, 24, 3, WearKit.shade(Palette.ALUMINIUM, 0.55))
		disc(img, w / 2, y + 12, 9, WearKit.shade(c[0], 1.35), 0.3)
	box(img, 0, 0, w, 6, WearKit.shade(Palette.STEEL_DARK, 1.2))  # top tray rim
	WearKit.edge_chips(img, Palette.STEEL_DARK, seed + 2, 3.0, 1.0)
	rust_up(img, c[2], seed + 4, 0.2)
	box(img, 0, int(h * 0.9), w, h, c[1], 0.9)  # plinth
	_finish(img, c, seed, 0.2)

static func _sandbox_side(img: Image, c: Array[Color], seed: int, e: Dictionary) -> void:
	var w := img.get_width()
	var h := img.get_height()
	_base(img, c[0], seed, 0.1)
	box(img, 0, 0, w, 3, WearKit.shade(c[0], 0.6), 0.8)  # lid seam
	WearKit.stencil_text(img, String(e.get("text", "PIASEK")), Vector2(14, h * 0.3), 14.0, seed + 3, WearKit.shade(Palette.TEXT_PAPER, 0.75))
	box(img, w / 2 - 14, int(h * 0.6), 28, 4, WearKit.shade(Palette.ALUMINIUM, 0.5))  # hasp
	disc(img, w / 2, int(h * 0.63) + 6, 3, c[1])
	for p in [Vector2(6, 10), Vector2(w - 6, 10), Vector2(6, h - 14), Vector2(w - 6, h - 14)]:
		disc(img, p.x, p.y, 2, WearKit.shade(c[0], 1.5), 0.7)  # rivets
	WearKit.edge_chips(img, c[1], seed + 2, 4.0, 1.0)
	speckle(img, seed + 6, 30, Palette.WOOL, 0.35, 1.2)  # sand dust
	rust_up(img, c[2], seed + 4, 0.32)
	_finish(img, c, seed, 0.22)

static func _sandbox_top(img: Image, c: Array[Color], seed: int, _e: Dictionary) -> void:
	var w := img.get_width()
	_base(img, c[0], seed, 0.14)
	box(img, 0, 0, w, 3, c[1], 0.8)
	box(img, 0, w - 3, w, 3, c[1], 0.8)
	box(img, 0, 0, 3, w, c[1], 0.8)
	box(img, w - 3, 0, 3, w, c[1], 0.8)
	box(img, 18, 26, 28, 5, WearKit.shade(Palette.ALUMINIUM, 0.5))  # handle
	box(img, 18, 26, 28, 1, WearKit.shade(Palette.ALUMINIUM, 0.8), 0.7)
	speckle(img, seed + 3, 40, Palette.WOOL, 0.35, 1.5)
	speckle(img, seed + 4, 30, c[2], 0.6, 2.0)
	WearKit.scratches(img, Rect2i(4, 4, w - 8, w - 8), seed + 5, 6)

static func _jack_body(img: Image, c: Array[Color], seed: int, e: Dictionary) -> void:
	var w := img.get_width()
	var h := img.get_height()
	_base(img, c[0], seed, 0.1)
	box(img, 0, h / 2, w, 3, WearKit.shade(c[0], 0.6), 0.7)  # ram joint
	box(img, 10, 0, 3, h, WearKit.shade(c[0], 1.35), 0.4)  # lit column ridge
	WearKit.stencil_text(img, String(e.get("text", "5T")), Vector2(w * 0.35, h * 0.15), 12.0, seed + 3, WearKit.shade(Palette.TEXT_PAPER, 0.7))
	streaks(img, seed + 4, 14, c[1], 0.7, 8)  # grease smears
	WearKit.edge_chips(img, c[1], seed + 2, 3.0, 0.8)
	rust_up(img, c[2], seed + 5, 0.3)
	_finish(img, c, seed, 0.2)

static func _compressor_side(img: Image, c: Array[Color], seed: int, e: Dictionary) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var split := int(w * 0.72)
	_base(img, c[0], seed, 0.1)  # the tank
	var mot := Image.create(w - split, h, false, Image.FORMAT_RGBA8)  # the motor box, bare steel
	WearKit.blotches(mot, c[1], seed + 1, 0.14)
	for y in range(8, h - 8, 7):
		box(mot, 4, y, mot.get_width() - 8, 2, WearKit.shade(c[1], 0.55), 0.8)  # cooling fins
		box(mot, 4, y + 2, mot.get_width() - 8, 1, WearKit.shade(c[1], 1.5), 0.4)
	img.blit_rect(mot, Rect2i(0, 0, mot.get_width(), h), Vector2i(split, 0))
	box(img, split - 2, 0, 3, h, WearKit.shade(c[0], 0.5))  # tank end cap seam
	for x in [20, split - 24]:
		box(img, x, 0, 3, h, WearKit.shade(c[0], 0.65), 0.7)  # weld rings
	# Rating plate with stencil text, a bit crooked paint over it.
	box(img, 40, 22, 56, 34, WearKit.shade(Palette.ALUMINIUM, 0.5))
	box(img, 40, 22, 56, 1, WearKit.shade(Palette.ALUMINIUM, 0.9), 0.7)
	for p in [Vector2(43, 25), Vector2(93, 25), Vector2(43, 53), Vector2(93, 53)]:
		disc(img, p.x, p.y, 1.2, c[1])
	WearKit.stencil_text(img, String(e.get("text", "6 BAR")), Vector2(46, 32), 14.0, seed + 3, Palette.COAL)
	WearKit.edge_chips(img, c[1], seed + 2, 3.0, 0.8)
	rust_up(img, c[2], seed + 4, 0.28)
	speckle(img, seed + 5, 30, Palette.COAL, 0.6, 2.0)
	_finish(img, c, seed, 0.25)

# ---- stepladder, pallet ----

static func _stepladder(img: Image, c: Array[Color], seed: int, _e: Dictionary) -> void:
	var w := img.get_width()
	var h := img.get_height()
	_base(img, c[0], seed, 0.12)
	streaks(img, seed + 2, 30, c[1], 0.5, 8)
	for i in 5:  # rungs at the heights the mesh uses (floor at the bottom)
		var y := int(h * (1.0 - (0.3 + 0.3 * i) / 1.8))
		box(img, 0, y, w, 4, c[1], 0.85)
		box(img, 0, y, w, 1, WearKit.shade(c[0], 1.4), 0.5)
		box(img, 0, y + 4, w, 1, Palette.COAL, 0.4)
	speckle(img, seed + 3, 40, c[2], 0.85, 1.6)  # old whitewash splatter
	box(img, 0, 0, 3, h, c[1], 0.6)
	box(img, w - 3, 0, 3, h, c[1], 0.6)
	_finish(img, c, seed, 0.15)

static func _pallet_top(img: Image, c: Array[Color], seed: int, _e: Dictionary) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var rng := _rng(seed + 1)
	_base(img, c[0], seed, 0.13)
	streaks(img, seed + 2, 40, c[1], 0.4, 30)
	_planks(img, c[2], seed + 3, 5, true)  # dark gaps between boards
	for r in range(3):  # nail heads on each board over the stringers
		for x in [10, w / 2, w - 10]:
			disc(img, x + rng.randi_range(-1, 1), int(h * (0.1 + 0.2 * r + 0.05)) , 1.3, WearKit.shade(Palette.ALUMINIUM, 0.55), 0.9)
	speckle(img, seed + 4, 14, c[2], 0.5, 2.0)
	box(img, 0, h - 2, w, 2, WearKit.shade(c[0], 1.35), 0.5)
	WearKit.scratches(img, Rect2i(0, 0, w, h), seed + 5, 6)

static func _pallet_side(img: Image, c: Array[Color], seed: int, _e: Dictionary) -> void:
	var w := img.get_width()
	var h := img.get_height()
	_base(img, c[0], seed, 0.13)
	streaks(img, seed + 2, 40, c[1], 0.4, 30)
	box(img, 0, int(h * 0.3) - 1, w, 2, c[2], 0.85)  # gap under the deck boards
	for i in 3:  # blocks between deck and bottom boards, dark gaps between them
		var x := int(w * (0.08 + 0.34 * i))
		box(img, x + 22 + int(w * 0.18), int(h * 0.3), int(w * 0.16) , int(h * 0.45), c[2], 0.9)  # shadowed gap
	box(img, 0, int(h * 0.75), w, 2, c[2], 0.9)
	for x in [10, w - 10, w / 2]:
		disc(img, x, int(h * 0.15), 1.3, WearKit.shade(Palette.ALUMINIUM, 0.55), 0.9)
		disc(img, x, int(h * 0.88), 1.3, WearKit.shade(Palette.ALUMINIUM, 0.55), 0.9)
	box(img, 0, h - 2, w, 2, WearKit.shade(c[0], 0.5), 0.8)  # bottom board scuffed
	WearKit.grime(img, seed + 4, 0.3)
