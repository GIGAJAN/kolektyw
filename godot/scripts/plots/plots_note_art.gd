# The board's note on the gate of the allotments (#1010): its picture and its sheet. The back of an old wall form, damp, one
# corner rolled up, tied to the mesh with two twists of wire, block capitals in copying pencil that ran where the rain got at it.
# paint() is baked by tools/bake_plots_note.gd (materials/plots/gate_note.png); mesh() is built when the place opens.
# Numbers: data/plots/gate_note.json. Same brush as the title stairwell, colours only from the palette.
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const Pal := preload("res://scripts/palette.gd")
const Title := preload("res://scripts/title_stairwell_art.gd")
const Pen := preload("res://scripts/scrapyard_scale_art.gd")
const FILE := "res://materials/plots/gate_note.png"
const FILE_AFTER := "res://materials/plots/gate_note_after.png"  # #868
const SIDE := 256          # the picture: the sheet on top, the strip below it is the wire
const WIRE_ROWS := 28

static func config() -> Dictionary:
	return GameData.load_data("plots/gate_note")

# ---- the picture ----

# The sheet after the launch: the first one's numbers with those of "after" over them.
static func config_after() -> Dictionary:
	var c := config().duplicate()
	c.merge(c["after"], true)
	return c

static func paint(c := config()) -> Image:
	var w := float(c["size"][0])
	var h := float(c["size"][1])
	var s := Title.Sheet.new(w, h, float(c["px"]), int(c["seed"]))
	var clean := Pal.WALLPAPER_LIGHT.lerp(Pal.PAPER, 0.25)  # not lighter: the torch from a metre burns a pale sheet out to a white label
	s.base([Pal.WALLPAPER_LIGHT.lerp(Pal.WALLPAPER, 0.4), clean, Pal.WALLPAPER_LIGHT, clean], 0.13)
	_form_behind(s, w, h)
	_damp(s)
	_folds(s, w, h)
	_words(s, c)
	_stamp(s, c["stamp"])
	_rain(s, w, h)
	for p: Array in c["wires"]:
		_wire_hole(s, float(p[0]), float(p[1]))
	s.dirt(Pal.DIRT, 0.55, 0.03, 61, 0.62, func(x: float, y: float) -> float: return 0.25 + 0.7 * maxf(absf(x - 0.5), absf(y - 0.5)) * 1.5)
	s.edge_wear(Pal.WALLPAPER_DARK, 0.75, 0.011, 62)
	s.edge_wear(Pal.DIRT, 0.7, 0.005, 63)
	s.grain(0.06)
	_under_curl(s, c)
	_tear(s)
	var img := Image.create(SIDE, SIDE, false, Image.FORMAT_RGBA8)
	img.fill(Color(Pal.WALLPAPER_DARK, 0.0))
	img.blit_rect(s.image(), Rect2i(0, 0, s.w, s.h), Vector2i.ZERO)
	for y in range(SIDE - WIRE_ROWS, SIDE):  # old binding wire: dark, with rust on it
		for x in SIDE:
			var v := s.rng.randf()
			img.set_pixel(x, y, Pal.STEEL_DARK if v < 0.5 else Pal.RUST if v < 0.85 else Pal.RUST_BRIGHT)
	return img

# The printed side shows through, turned round: a frame, a heading and ruled columns, a little out of true.
static func _form_behind(s: Title.Sheet, w: float, h: float) -> void:
	var ink := Pal.WALLPAPER_DARK
	for i in 10:
		var y := 0.085 + i * 0.036
		s.line(Vector2(0.024, y), Vector2(w - 0.03, y + 0.006), 0.0, ink, 0.42, 0.0008, 0.0, 0.12)
	for x: float in [0.024, 0.118, 0.31, 0.386, 0.468]:
		s.line(Vector2(x, 0.085), Vector2(x - 0.005, h - 0.02), 0.0, ink, 0.42, 0.0008, 0.0, 0.12)
	for q: Array in [[0.19, 0.022, 0.2, 0.011], [0.25, 0.042, 0.1, 0.007], [0.04, 0.07, 0.06, 0.005], [0.14, 0.071, 0.13, 0.005], [0.33, 0.071, 0.04, 0.005]]:
		for x in range(int(q[0] * s.ppm), int((q[0] + q[2]) * s.ppm)):
			if x % 9 < 7:
				for y in range(int(q[1] * s.ppm), int((q[1] + q[3]) * s.ppm)):
					if s.rng.randf() < 0.75:
						s.mix(x, y, ink, 0.34)

# Water that climbed from the lower edge and came in at one side: darker paper inside, a brown rim where it stopped, twice.
static func _damp(s: Title.Sheet) -> void:
	var n := s.noise(0.16, 21)
	var fine := s.noise(0.025, 22)
	for y in s.h:
		for x in s.w:
			var u := float(x) / s.w
			var v := float(y) / s.h
			var i := y * s.w + x
			var wet := maxf(v * 1.15 - 0.62 + absf(u - 0.45) * 0.45, 0.42 - Vector2(u * 1.5, v - 0.22).length()) + (n[i] - 0.5) * 0.75 + (fine[i] - 0.5) * 0.1
			for edge: float in [0.1, 0.34]:
				if wet > edge:
					s.mix(x, y, Pal.WALLPAPER_DARK, 0.36)
				if absf(wet - edge - 0.012) < 0.016:
					s.mix(x, y, Pal.WOOD, 0.7)

# Folded in four in somebody's pocket: a dark crease with a light lip, worn through where the folds cross.
static func _folds(s: Title.Sheet, w: float, h: float) -> void:
	for f: Array in [[Vector2(0.258, 0.0), Vector2(0.249, h)], [Vector2(0.0, 0.206), Vector2(w, 0.2)]]:
		s.line(f[0], f[1], 0.0, Pal.DIRT, 0.7, 0.0015, 0.0, 0.1)
		s.line(f[0] + Vector2(0.002, 0.002), f[1] + Vector2(0.002, 0.002), 0.0, Pal.TEXT_PAPER, 0.55, 0.0015, 0.0, 0.3)
	s.disc(0.254, 0.203, 0.0075, Pal.DIRT, 0.7, 0.6)
	for i in 5:  # small creases from a hand that crushed it
		var o := Vector2(s.rng.randf_range(0.05, w - 0.05), s.rng.randf_range(0.05, h - 0.05))
		var to := o + Vector2.from_angle(s.rng.randf_range(0.0, TAU)) * s.rng.randf_range(0.04, 0.1)
		s.line(o, to, 0.0, Pal.DIRT, 0.4, 0.003)
		s.line(o + Vector2(0.002, 0.002), to + Vector2(0.002, 0.002), 0.0, Pal.TEXT_PAPER, 0.4, 0.003)

static func _words(s: Title.Sheet, c: Dictionary) -> void:
	var lead := Pal.GUARD_ARMBAND.lerp(Pal.NEAR_BLACK, 0.72)
	for l: Array in c["lines"]:
		var text: String = l[0]
		var tall := float(l[3])
		var step := tall * float(c["pitch"])
		var slope := s.rng.randf_range(-0.03, 0.022)
		var x := float(l[1])
		for ch in text:
			var size := tall * s.rng.randf_range(0.88, 1.08)
			var y := float(l[2]) + (x - float(l[1])) * slope + s.rng.randf_range(-0.0025, 0.0025)
			if ch != " ":
				var press := s.rng.randf_range(0.86, 1.0)
				var lean := s.rng.randf_range(-0.03, 0.13) * size
				for g: Array in Pen.glyph(ch):
					for k in range(0, g.size() - 2, 2):
						var a := Vector2(x + g[k] / 4.0 * size * 0.56 + (3.0 - g[k + 1]) / 6.0 * lean, y + g[k + 1] / 6.0 * size)
						var b := Vector2(x + g[k + 2] / 4.0 * size * 0.56 + (3.0 - g[k + 3]) / 6.0 * lean, y + g[k + 3] / 6.0 * size)
						s.line(a, b, float(c["stroke"]) * s.rng.randf_range(0.88, 1.12), lead, press, 0.0009, 0.25, 0.04)
				if s.rng.randf() < 0.3:  # the pencil turns to ink where a drop ran over it
					s.run(x + size * s.rng.randf_range(0.05, 0.5), y + size, s.rng.randf_range(0.015, 0.05), 0.004, Pal.GUARD_ARMBAND, 0.4)
			x += step * s.rng.randf_range(0.97, 1.03)

# The board's stamp: a crooked frame pressed half dry, washed-out red.
static func _stamp(s: Title.Sheet, c: Dictionary) -> void:
	var red := Pal.GUARD_RIBBON
	var at := Vector2(c["at"][0], c["at"][1])
	var half := Vector2(c["size"][0], c["size"][1]) * 0.5
	var turn := deg_to_rad(float(c["turn"]))
	var put := func(p: Vector2) -> Vector2: return at + p.rotated(turn)
	for inset: float in [0.0, 0.006]:
		var q := half - Vector2.ONE * inset
		var ring := [Vector2(-q.x, -q.y), Vector2(q.x, -q.y), q, Vector2(-q.x, q.y), Vector2(-q.x, -q.y)]
		for i in 4:
			s.line(put.call(ring[i]), put.call(ring[i + 1]), 0.0014 if inset == 0.0 else 0.0, red, 0.7, 0.0006, 0.4, 0.22)
	var lines: Array = c["text"]
	var room := (half.y * 2.0 - 0.022) / lines.size()
	for i in lines.size():
		var text: String = lines[i]
		var step := minf((half.x * 2.0 - 0.024) / text.length(), room * 0.85)
		for k in text.length():
			var o := Vector2(-text.length() * step * 0.5 + k * step + step * 0.12, -half.y + 0.0125 + i * room)
			for g: Array in Pen.glyph(text[k]):
				for j in range(0, g.size() - 2, 2):
					s.line(put.call(o + Vector2(g[j] / 4.0 * step * 0.7, g[j + 1] / 6.0 * room * 0.74)), put.call(o + Vector2(g[j + 2] / 4.0 * step * 0.7, g[j + 3] / 6.0 * room * 0.74)), 0.0011, red, 0.75, 0.0, 0.3, 0.2)

# Rain down the whole sheet: pale washed ways with a dirty rim, starting at the top edge.
static func _rain(s: Title.Sheet, w: float, h: float) -> void:
	for i in 9:
		var x := (i + s.rng.randf_range(0.15, 0.85)) / 9.0 * w
		var far := s.rng.randf_range(0.25, 0.95) * h
		s.run(x, 0.0, far, 0.007, Pal.WALLPAPER_DARK, 0.34)
		s.run(x + 0.004, 0.0, far * 0.8, 0.003, Pal.TEXT_PAPER, 0.3)

static func _wire_hole(s: Title.Sheet, x: float, y: float) -> void:
	s.run(x, y, 0.12, 0.012, Pal.RUST, 0.55)
	s.run(x + 0.006, y, 0.07, 0.006, Pal.RUST_BRIGHT, 0.55)
	s.disc(x, y, 0.012, Pal.RUST, 0.6, 0.6)
	s.disc(x, y, 0.004, Pal.NEAR_BLACK, 0.95)

# The rolled corner keeps the light off the paper behind it, and its own underside is the printed, darker one.
static func _under_curl(s: Title.Sheet, c: Dictionary) -> void:
	var roll := float(c["curl"]["roll"])
	for y in s.h:
		for x in s.w:
			var past := _past(c, Vector2(s.w, s.h) / s.ppm, Vector2(x + 0.5, y + 0.5) / s.ppm)
			if past > roll * 0.9:
				s.mix(x, y, Pal.DIRT, 0.8 if (x - y + 512) % 11 < 8 else 0.45)
			elif past > -0.014 and (x + y) % 2 == 0 or past > -0.004:
				s.mix(x, y, Pal.MUD, 0.7)

# How far (metres) a point of the flat sheet lies beyond the line where the corner starts to roll.
static func _past(c: Dictionary, size: Vector2, q: Vector2) -> float:
	return float(c["curl"]["long"]) - ((size.x - q.x) + (size.y - q.y)) * sqrt(0.5)

# Torn off a pad along the left, frayed everywhere, a bite out of the upper right corner and a rip up from below.
static func _tear(s: Title.Sheet) -> void:
	var n := s.noise(0.045, 51)
	for y in s.h:
		for x in s.w:
			var k := n[y * s.w + x]
			var edge := minf(minf(x * 0.75, s.w - 1 - x), minf(y, s.h - 1 - y))
			var corner := float(s.w - x) + y * 1.35
			var rip := absf(x - 82.0 - (s.h - y) * 0.22 - (k - 0.5) * 9.0) - (1.0 - (s.h - y) / 30.0) * 3.2
			if edge < (k - 0.32) * 13.0 or corner < 34.0 + k * 30.0 or (s.h - y < 30 and rip < 0.0):
				s.p[y * s.w + x].a = 0.0
	# rotted through where the wet sat longest, the mesh shows behind; the rim is brown
	for q: Array in [[0.452, 0.148, 0.017], [0.468, 0.178, 0.009], [0.254, 0.203, 0.006], [0.012, 0.3, 0.012]]:
		for y in s.h:
			for x in s.w:
				var i := y * s.w + x
				var d := Vector2(x / s.ppm - q[0], (y / s.ppm - q[1]) * 0.8).length() / float(q[2]) + (n[i] - 0.5) * 1.6
				if d < 1.0:
					s.p[i].a = 0.0
				elif d < 1.45:
					s.mix(x, y, Pal.WOOD, 0.65)

# ---- the sheet ----

# x to the right, y up, z towards who reads it; the origin is the middle of the sheet.
static func mesh() -> ArrayMesh:
	var c := config()
	var size := Vector2(c["size"][0], c["size"][1])
	var n := Vector2i(int(c["cells"][0]), int(c["cells"][1]))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in n.y:
		for i in n.x:
			for k: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var q := Vector2(i + k.x, j + k.y) / Vector2(n) * size
				st.set_uv(q * float(c["px"]) / SIDE)
				st.add_vertex(_bent(c, size, q))
	for w: Array in c["wires"]:
		_twist(st, _bent(c, size, Vector2(w[0], w[1])), 1.0 if float(w[0]) < size.x * 0.5 else -1.0)
	st.index()
	st.generate_normals()
	return st.commit()

# Where a point of the flat sheet (metres from its upper left corner) really is.
static func _bent(c: Dictionary, size: Vector2, q: Vector2) -> Vector3:
	var a := float(c["wires"][0][0])
	var b := float(c["wires"][1][0])
	var across := (q.x - a) / (b - a)  # 0 and 1 at the wires: between them it hangs, outside them the ears droop forward
	var drop := float(c["sag"]) * (4.0 * across * (1.0 - across)) * (1.0 - q.y / size.y)
	var down := q.y / size.y
	var z := float(c["belly"]) * (sin(down * PI) * (0.6 + 0.4 * sin(across * 5.0)) + 0.35 * sin(across * 8.0 + 1.0) * down + (0.9 if across < 0.0 or across > 1.0 else 0.0) * absf(across - clampf(across, 0.0, 1.0)) * 4.0)
	var out := Vector3(q.x - size.x * 0.5, size.y * 0.5 - q.y - drop, z)
	var past := _past(c, size, q)
	if past > 0.0:  # the corner rolls up towards you round a roll of this radius
		var r := float(c["curl"]["roll"])
		var away := Vector3(1, -1, 0).normalized()
		out += away * (r * sin(past / r) - past) + Vector3(0, 0, r * (1.0 - cos(past / r)))
	return out

# A piece of wire through the hole, over the top edge into the mesh, its two ends twisted and left sticking out.
static func _twist(st: SurfaceTool, hole: Vector3, way: float) -> void:
	var p := hole + Vector3(0, 0, 0.004)
	_wire(st, p, p + Vector3(way * 0.006, 0.05, -0.002))
	_wire(st, p + Vector3(way * 0.006, 0.05, -0.002), p + Vector3(way * -0.012, 0.058, -0.03))
	_wire(st, p + Vector3(way * -0.006, 0.014, 0.002), p + Vector3(way * 0.006, -0.02, 0.012))
	_wire(st, p + Vector3(way * 0.006, 0.014, 0.004), p + Vector3(way * -0.004, -0.02, 0.014))
	_wire(st, p + Vector3(way * 0.006, -0.02, 0.012), p + Vector3(way * -0.012, -0.05, 0.022))
	_wire(st, p + Vector3(way * -0.004, -0.02, 0.014), p + Vector3(way * 0.018, -0.04, 0.026))

static func _wire(st: SurfaceTool, a: Vector3, b: Vector3) -> void:
	var along := (b - a).normalized()
	var side := along.cross(Vector3.BACK if absf(along.z) < 0.9 else Vector3.UP).normalized()
	var up := side.cross(along)
	var top := (SIDE - WIRE_ROWS + 4.0) / SIDE
	for i in 3:
		var r0 := (side * cos(i * TAU / 3.0) + up * sin(i * TAU / 3.0)) * 0.0042
		var r1 := (side * cos((i + 1) * TAU / 3.0) + up * sin((i + 1) * TAU / 3.0)) * 0.0042
		var ring := [a + r0, b + r0, b + r1, a + r1]
		var uv := [Vector2(0.1, top), Vector2(0.1 + a.distance_to(b), top), Vector2(0.1 + a.distance_to(b), top + 0.03), Vector2(0.1, top + 0.03)]
		for k: int in [0, 2, 1, 0, 3, 2]:
			st.set_uv(uv[k])
			st.add_vertex(ring[k])
