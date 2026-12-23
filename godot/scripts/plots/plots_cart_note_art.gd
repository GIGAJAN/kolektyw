# The price on a stake by the wrecked cart (#852, looks #1050): three old planks with the price in whitewash, in the same wide brush as
# the board of the shed you can put up (tools/plots_build_shapes.py). The words are data/cart.json WRECK "note" "lines", one to a plank.
# Baked by tools/bake_plots_note.gd to materials/plots/; test/station_looks_test.gd compares.
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const Bench := preload("res://scripts/bench_art.gd")
const Strip := preload("res://scripts/strip_bench_art.gd")
const Worn := preload("res://scripts/worn_mesh.gd")

const DIR := "res://materials/plots/"
const NAMES := ["cart_note"]
const PX := 256
const BOARD := Vector2(1.0, 0.66)           # metres
const FACE := Rect2i(0, 0, 256, 169)
const WOOD := Rect2i(0, 171, 256, 85)       # the stake, the brace, the backs
const INKS := [Palette.NEAR_BLACK, Palette.SOOT, Palette.MUD, Palette.WOOD_DARK, Palette.FLOORBOARDS, Palette.WOOD, Palette.DIRT, Palette.CINDER, Palette.RUST, Palette.STEEL_DARK,
	Palette.CONCRETE_DARK, Palette.CONCRETE, Palette.WHITEWASH_DARK, Palette.WHITEWASH_LIGHT]

static func paint(_n: String) -> Image:
	var out := Image.create(PX, PX, false, Image.FORMAT_RGBA8)
	out.fill(Palette.SOOT)
	var wood := _planks(WOOD, 1, 7)
	out.blit_rect(wood.image(), Rect2i(Vector2i.ZERO, WOOD.size), WOOD.position)
	var s := _planks(FACE, 3, 1)
	var lines: Array = GameData.load_data("cart")["WRECK"]["note"]["lines"]
	for i in lines.size():
		var text := String(lines[i]).to_upper()
		var cw := minf(0.078, 0.88 / (text.length() * 1.36))
		var x := 0.055 + 0.014 * (i % 2)
		var y := 0.045 + i * 0.218
		Bench._word(s, text, x, y, cw, 0.135, Palette.WHITEWASH_LIGHT if i else Palette.WHITEWASH_DARK, 0.0105, 0.95)
	# the brush was dry in places and the rain has had it since
	Strip._soil(s, Palette.WOOD_DARK, 0.85, 0.035, 9, 0.36, func(_u: float, v: float) -> float: return 0.42 + 0.1 * v, Vector2(3.0, 1.0))
	for i in 3:
		for u: float in [0.44, 0.56]:
			s.bolt(u, 0.03 + i * 0.22, 0.007, 0.07 + 0.03 * i)
	Strip._soil(s, Palette.MUD, 0.8, 0.06, 8, 0.26, func(_u: float, v: float) -> float: return pow(v, 5.0))
	s.grain(0.05)
	out.blit_rect(s.image(), Rect2i(Vector2i.ZERO, FACE.size), FACE.position)
	return Bench.few_colours(out, INKS)

static func _planks(r: Rect2i, count: int, own: int) -> Bench.Sheet:
	var s := Bench._s(r, 256.0, 10850 + own)
	Strip._wood(s, [Palette.SOOT, Palette.WOOD_DARK, Palette.MUD, Palette.FLOORBOARDS, Palette.WOOD_DARK, Palette.DIRT], own)
	var high := Bench._h(s) / count
	for i in range(1, count):  # the gaps between the planks
		s.line(Vector2(0, i * high), Vector2(1.0, i * high + 0.004 * (i * 2 - 3)), 0.005, Palette.NEAR_BLACK, 1.0, 0.001, 0.1)
		s.line(Vector2(0, i * high + 0.008), Vector2(1.0, i * high + 0.008), 0.0, Palette.WOOD, 0.6, 0.001, 0.1, 0.3)
	s.crack(0.0, high * 0.35, 0.3, 0.05, Palette.NEAR_BLACK)
	return s

# 0, 0 = the foot of the stake, the board looks to +z, a little up and not quite straight.
static func build() -> MeshInstance3D:
	var w := Worn.new(PX, 852)
	w.wob = 0.006
	w.box(Vector3(0.065, 1.16, 0.05), Vector3(0.0, 0.54, -0.045), WOOD, Vector3(0.0, 0.05, 0.02), 256.0)
	w.box(Vector3(0.05, 0.95, 0.035), Vector3(0.13, 0.40, -0.22), WOOD, Vector3(0.42, 0.0, -0.16), 256.0)
	w.at = Transform3D(Basis.from_euler(Vector3(-0.10, 0.0, -0.025)), Vector3(0.0, 0.86, 0.0))
	w.wob = 0.004
	for i in 3:  # three planks, none as long as the next
		var x0: float = [-0.500, -0.485, -0.500][i]
		var x1: float = [0.485, 0.500, 0.470][i]
		var piece := Rect2(FACE.position.x + (x0 + 0.5) * 256.0, FACE.size.y * i / 3.0, (x1 - x0) * 256.0, FACE.size.y / 3.0)
		w.box(Vector3(x1 - x0, BOARD.y / 3.0 - 0.006, 0.024), Vector3((x0 + x1) * 0.5, BOARD.y * (0.5 - (i + 0.5) / 3.0), 0.004 * (i % 2)), {"front": piece, "all": WOOD}, Vector3(0, 0, 0.006 * (i - 1)), 256.0)
	var mi := MeshInstance3D.new()
	mi.mesh = w.mesh(Worn.skin(DIR + "cart_note.png"))
	return mi
