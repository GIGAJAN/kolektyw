# Paints the sheet of the rag on the hurt hand (#773): the whole rag in one picture, laid out by where each spot sits on the hand
# (so one dark patch runs across several turns), never a repeating tile.
#   godot --headless --path godot -s res://tools/bake_rag.gd ; then --import
# (test/rag_test.gd paints it again and compares).
# Hard pixels, only palette colours, nothing mixed, no red (dirt and grease, not blood). Seeded: the same picture every time.
extends SceneTree

const Rag := preload("res://scripts/fp_rag.gd")
const FpArms := preload("res://scripts/fp_arms.gd")
# Dark to light.
const TONES: Array[Color] = [Palette.SOOT, Palette.PLASTER_GROOVE, Palette.WOOD_DARK, Palette.DIRT, Palette.SILICATE_DARK, Palette.SILICATE, Palette.SILICATE_LIGHT]
const STAIN: Array[Color] = [Palette.NEAR_BLACK, Palette.MUD, Palette.SOOT, Palette.PLASTER_GROOVE]

static var _n := FastNoiseLite.new()

func _initialize() -> void:
	_run()

func _run() -> void:
	var arms: Node3D = FpArms.new()
	root.add_child(arms)
	for i in 4:
		await process_frame
	var img := paint(arms.call("rag_strips"))
	img.save_png(ProjectSettings.globalize_path(Rag.SHEET))
	var seen := {}
	for y in img.get_height():
		for x in img.get_width():
			seen[img.get_pixel(x, y).to_html(false)] = true
	print("BAKE_RAG OK: %d colours" % seen.size())
	quit()

static func _noise(p: Vector3, mm: float, off: float) -> float:
	return clampf(0.5 + 0.7 * _n.get_noise_3dv(p * 1000.0 / mm + Vector3.ONE * off), 0.0, 1.0)

static func paint(all: Array) -> Image:
	_n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_n.seed = 773
	_n.frequency = 1.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 773
	var img := Image.create_empty(Rag.SHEET_PX, Rag.SHEET_PX, false, Image.FORMAT_RGBA8)
	img.fill(Color(Palette.DIRT, 0.0))
	var main: Array = all[0]
	# The two dried patches: a big one on the crossing you see, a small one by the knuckles.
	var patches := [[main[int(5.62 * Rag.STEPS)]["p"][0], 0.017], [main[int(3.6 * Rag.STEPS)]["p"][1], 0.010]]
	for piece: Array in Rag.pieces(all):
		var a := Rag.sheet_at(piece[0], 0.0, piece[2])
		var b := Rag.sheet_at(piece[1], 0.0, piece[2])
		for x in range(floori(a.x), mini(ceili(b.x), Rag.SHEET_PX)):
			var t := clampf((x + 0.5 - a.x) / maxf(b.x - a.x, 0.01), 0.0, 1.0)
			var col := Rag.between(piece[0], piece[1], t)
			var s := float(col["px"])
			for y in Rag.STRIP_PX:
				var v := (y + 0.5) / Rag.STRIP_PX
				var p: Vector3 = (col["p"][0] as Vector3).lerp(col["p"][1], v * 2.0) if v < 0.5 else (col["p"][1] as Vector3).lerp(col["p"][2], v * 2.0 - 1.0)
				img.set_pixel(x, int(a.y) + y, _pixel(p, s, v, x, y, patches, _under(main, p, s), col.has("row"), rng))
	return img

# Is the edge of a later turn lying right beside this spot? It throws a thin shadow.
static func _under(main: Array, p: Vector3, s: float) -> bool:
	for i in main.size() - 1:
		if float(main[i]["px"]) < s + 120.0:
			continue
		for k: int in [0, 2]:
			if Geometry3D.get_closest_point_to_segment(p, main[i]["p"][k], main[i + 1]["p"][k]).distance_squared_to(p) < 0.0035 * 0.0035:
				return true
	return false

static func _pixel(p: Vector3, s: float, v: float, x: int, y: int, patches: Array, under: bool, tail: bool, rng: RandomNumberGenerator) -> Color:
	var from_edge := minf(v, 1.0 - v) * Rag.STRIP_PX
	var torn := _noise(Vector3(s, signf(v - 0.5) * 40.0, 0.0) * 0.001, 5.0, 3.0) * 4.0 - 0.9
	if from_edge < torn and rng.randf() > 0.12:   # the odd thread stays
		return Color(Palette.DIRT, 0.0)
	var q := 4.1 + (_noise(p, 24.0, 0.0) - 0.5) * 3.4 + (_noise(p, 5.0, 9.0) - 0.5) * 1.6
	# folds along the strip, wandering across it: a dark line with a light ridge beside it
	for f in 3:
		var at := 0.2 + 0.3 * f + (_noise(Vector3(s, f * 50.0, 0.0) * 0.001, 38.0, 20.0) - 0.5) * 0.5
		var d := (v - at) * Rag.STRIP_PX
		if _noise(Vector3(s, f * 70.0, 0.0) * 0.001, 26.0, 40.0) > 0.42:
			if absf(d) < 0.8:
				q -= 2.0
			elif d > 0.0 and d < 2.4:
				q += 0.9
	q += 0.35 if (x + y) % 2 == 0 else -0.35    # the coarse weave
	if from_edge < torn + 1.6:
		q -= 0.9
	if under:
		q -= 2.2
	if tail:
		q -= 0.4
	for patch: Array in patches:
		var r := p.distance_to(patch[0]) / float(patch[1]) + (_noise(p, 9.0, 60.0) - 0.5) * 0.7
		if r < 1.0:   # dried in: a crusted rim, a little paler inside
			var k := (0.4 if r > 0.8 else 1.5) + (_noise(p, 4.0, 80.0) - 0.5) * 2.6
			return STAIN[clampi(roundi(k), 0, 2 if r > 0.8 else 3)]
		elif r < 1.25:
			q -= 1.3
	return TONES[clampi(roundi(q + rng.randf_range(-0.35, 0.35)), 0, TONES.size() - 1)]
