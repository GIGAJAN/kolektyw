# One-picture mock-up of the new raggedy UI style (docs/STYLE_UNIFICATION_PLAN.md, stage 1). Mock only: no real screen is changed.
# Needs a real window, NOT --headless:  godot --path godot -s res://tools/style_sketch.gd -- docs/img/style-sketch-test.png
extends SceneTree

const MenuArt := preload("res://scripts/menu_art.gd")

class Sketch extends Control:
	var hand: Font
	var typew: Font

	func _init() -> void:
		var h := SystemFont.new()
		h.font_names = PackedStringArray(["Segoe Print", "Ink Free", "Bradley Hand", "Marker Felt", "Comic Sans MS", "sans-serif"])
		h.font_weight = 700
		hand = h
		var t := SystemFont.new()
		t.font_names = PackedStringArray(["Courier New", "Courier", "Consolas", "monospace"])
		t.font_weight = 700
		typew = t

	# Draw a texture centred at c, tilted by deg.
	func _put(tex: Texture2D, c: Vector2, deg: float) -> void:
		draw_set_transform(c, deg_to_rad(deg), Vector2.ONE)
		draw_texture(tex, -tex.get_size() * 0.5)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Text that "bleeds": a faint copy 1-2 px off, then the sharp one.
	func _ink(f: Font, s: String, p: Vector2, size: int, col: Color) -> void:
		draw_string(f, p + Vector2(1.5, 1.0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(col, 0.35))
		draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)

	func _strike(a: Vector2, b: Vector2, col: Color, seed_v: int) -> void:
		draw_polyline(MenuArt.scribble(a.x, b.x, 0.0, 1, seed_v, 1.2).duplicate(), col, 2.0)

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Palette.PANEL_DARK.lerp(Palette.FOG_CELLAR, 0.35))
		# dirty wall: a few big uneven stains, only palette colours
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		for i in 12:
			var c := Vector2(rng.randf_range(0, 1280), rng.randf_range(0, 720))
			draw_rect(Rect2(c, Vector2(rng.randf_range(40, 260), rng.randf_range(10, 90))), Color(Palette.DIRT, rng.randf_range(0.03, 0.06)))

		# ---- 1. Skup zlomu: a board, a torn sheet on it ----
		var board: Dictionary = MenuArt.scrap("card", 600, 600, 11)
		_put(board["tex"], Vector2(350, 372), -1.2)
		_put(board["wear"], Vector2(350, 372), -1.2)
		var sheet: Dictionary = MenuArt.scrap("paper", 500, 520, 23)
		var sc := Vector2(338, 392)
		_put(sheet["tex"], sc, 2.0)
		# everything on the sheet shares its tilt
		draw_set_transform(sc, deg_to_rad(2.0), Vector2.ONE)
		var o := Vector2(-250, -260)  # sheet top-left
		var plate := MenuArt.title_plate("ZŁOM", 5)  # the stencil font has no S,K,U,P yet: "skup" is handwritten
		draw_texture_rect(plate, Rect2(o + Vector2(130, 40), plate.get_size() * 0.36), false)
		_ink(hand, "skup", o + Vector2(46, 78), 34, Palette.PANEL_DARK)
		var rows := [["Stal", "2"], ["Aluminium", "14"], ["Ołów", "8"], ["Mosiądz", "22"], ["Miedź błyszcząca", "42"], ["Sztaby miedzi", "55"]]
		var ink := Palette.PANEL_DARK
		var y := o.y + 168
		_ink(typew, "zł za kg, dziś", Vector2(o.x + 44, y - 12), 17, Palette.WOOD)
		y += 26
		for i in rows.size():
			var yy := y + i * 44 + (i % 3) * 2
			var xo := o.x + 46 + (i % 2) * 5
			_ink(typew, rows[i][0], Vector2(xo, yy), 24, ink)
			var pr := Vector2(o.x + 372, yy)
			_ink(typew, rows[i][1], pr, 24, ink)
			if i == 1:  # crossed out, corrected in pen
				draw_polyline(MenuArt.scribble(pr.x - 4, pr.x + 40, yy - 8, 1, 3, 1.0), Palette.PANEL_DARK, 2.0)
				_ink(hand, "16", pr + Vector2(46, -6), 24, Palette.GUARD_GREEN_DARK.lerp(Palette.PANEL_DARK, 0.4))
			if i == 2:
				draw_polyline(MenuArt.scribble(pr.x - 2, pr.x + 28, yy - 8, 1, 9, 1.0), Palette.PANEL_DARK, 2.0)
				_ink(hand, "9", pr + Vector2(36, -9), 26, Palette.GUARD_GREEN_DARK.lerp(Palette.PANEL_DARK, 0.4))
			if i == 4:
				var ring: Texture2D = MenuArt.scribble_ring(4)
				draw_texture_rect(ring, Rect2(xo - 36, yy - 52, 456, 86), false)
		# "Sprzedaj wszystko": its own torn scrap, laid on the sheet
		var btn_tex: Dictionary = MenuArt.scrap("paper", 290, 70, 41)
		var bp := Vector2(8, 212)
		draw_set_transform(sc + bp, deg_to_rad(-1.8 + 2.0), Vector2.ONE)
		draw_texture(btn_tex["tex"], -btn_tex["tex"].get_size() * 0.5)
		_ink(hand, "Sprzedaj wszystko", Vector2(-124, 10), 26, ink)
		draw_polyline(MenuArt.scribble(-128, 112, 24, 2, 8, 2.0) , Palette.WARNING_RED, 3.0)
		draw_texture(btn_tex["wear"], -btn_tex["wear"].get_size() * 0.5)
		draw_set_transform(sc, deg_to_rad(2.0), Vector2.ONE)
		draw_texture(sheet["wear"], o)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		# two crooked strips of tape holding the sheet to the board
		_put(MenuArt.scrap("tape", 96, 34, 31)["tex"], Vector2(170, 140), -14.0)
		_put(MenuArt.scrap("tape", 80, 30, 32)["tex"], Vector2(520, 134), 9.0)

		# ---- 2. raid HUD: masking tape strips, top right ----
		var t1: Dictionary = MenuArt.scrap("tape", 330, 84, 51)
		_put(t1["tex"], Vector2(1070, 70), -3.0)
		draw_set_transform(Vector2(1070, 70), deg_to_rad(-3.0), Vector2.ONE)
		_ink(hand, "torba 7/12 kg", Vector2(-148, -8), 28, Palette.PANEL_DARK)
		_ink(hand, "04:32", Vector2(78, 26), 24, Palette.PANEL_DARK)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var t2: Dictionary = MenuArt.scrap("tape", 150, 56, 52)
		_put(t2["tex"], Vector2(1168, 146), 2.5)
		draw_set_transform(Vector2(1168, 146), deg_to_rad(2.5), Vector2.ONE)
		_ink(hand, "00:48", Vector2(-48, 11), 28, Palette.WARNING_RED.lerp(Palette.RUST, 0.45))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		# ---- 3. stove work bar: tape measure with a red marker handle, bottom right ----
		var bar := MenuArt.tape_measure(380, 40, 61)
		_put(bar, Vector2(1030, 606), -2.0)
		draw_set_transform(Vector2(1030, 606), deg_to_rad(-2.0), Vector2.ONE)
		_ink(hand, "piec", Vector2(-170, -34), 30, Palette.TEXT_PAPER)
		var hx := -190.0 + 380.0 * 0.6
		draw_rect(Rect2(hx - 3, -30, 7, 58), Palette.WARNING_RED)
		draw_rect(Rect2(hx - 1, -26, 3, 50), Palette.WARNING_RED.lerp(Palette.RUST, 0.4))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _initialize() -> void:
	root.get_node("Menu").queue_free()  # the title menu autoload would draw over the mock-up
	root.size = Vector2i(1280, 720)
	var s := Sketch.new()
	s.size = Vector2(1280, 720)
	root.add_child(s)

var _frames := 0
func _process(_d: float) -> bool:
	_frames += 1
	if _frames == 10:
		var out := OS.get_cmdline_user_args()[0]
		root.get_texture().get_image().save_png(out)
		print("SHOT saved ", out)
		quit(0)
	return false
