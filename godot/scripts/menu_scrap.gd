# One menu entry made to look like a scrap pinned on a wall: torn paper, cardboard, a rusty plate or a strip of tape
# with the word on it. Tilted a little, different width every time. Hover / keyboard focus: the scrap slides a bit,
# a scribbled underline appears and an arrow is scrawled next to it. Look rules: docs/MOODBOARD.md "Menus".
extends Button

const MenuArt := preload("res://scripts/menu_art.gd")

var label := ""
var kind := "paper"
var font: Font
var fsize := 22
var ink := Color.BLACK
var mark_col := Color.RED     # underline colour (red marker on paper, white chalk on the plate)
var indent := 0.0             # the scrap hangs a bit further right than its neighbours
var nudge := 9.0              # how far it slides when marked
var angle := 0.0
var pad := 20.0
var _tex: ImageTexture
var _wear: ImageTexture
var _text_w := 0.0
var _under := PackedVector2Array()
var _arrow := PackedVector2Array()
var _arrow_head := PackedVector2Array()
var _strike := PackedVector2Array()

func setup(text_label: String, cfg: Dictionary, scrap_kind: String, rnd_seed: int, text_font: Font, text_ink: Color) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = rnd_seed
	label = text_label
	kind = scrap_kind
	font = text_font
	ink = text_ink
	fsize = int(cfg["fontSize"])
	pad = float(cfg["pad"])
	nudge = float(cfg["nudge"])
	var a_max := deg_to_rad(float(cfg["angle"]))
	angle = rng.randf_range(-a_max, a_max)
	var ind: Array = cfg["indent"]
	indent = rng.randf_range(float(ind[0]), float(ind[1]))
	_text_w = font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
	var extra: Array = cfg["extraWidth"]
	var hs: Array = cfg["height"]
	var w := int(_text_w + pad * 2.0 + rng.randf_range(float(extra[0]), float(extra[1])))
	var h := int(rng.randf_range(float(hs[0]), float(hs[1])))
	var art := MenuArt.scrap(kind, maxi(w, int(cfg["minWidth"])), h, rnd_seed)
	_tex = art["tex"]
	_wear = art["wear"]
	var s := _tex.get_size()
	custom_minimum_size = Vector2(indent + s.x + nudge + 6.0, s.y + 6.0)
	for st in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		add_theme_stylebox_override(st, StyleBoxEmpty.new())  # the scrap is the button
	mark_col = Palette.TEXT_PAPER if kind == "plate" else Palette.WARNING_RED
	var lx := -s.x * 0.5 + pad - 4.0
	var uy := s.y * 0.5 + fsize * 0.5 + 2.0
	_under = MenuArt.scribble(lx, lx + _text_w + 10.0, minf(uy, s.y * 0.5 - 4.0), 2, rnd_seed + 1)
	_strike = MenuArt.scribble(lx, lx + _text_w + 10.0, 0.0, 1, rnd_seed + 2, 1.0)
	_arrow = PackedVector2Array([Vector2(-50, 1), Vector2(-40, -1), Vector2(-27, 1), Vector2(-16, 0)])
	_arrow_head = PackedVector2Array([Vector2(-27, -10), Vector2(-15, 1), Vector2(-28, 11)])
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)

func _draw() -> void:
	if _tex == null:
		return
	var marked := not disabled and (has_focus() or is_hovered())
	var s := _tex.get_size()
	var pivot := Vector2(indent + (nudge if marked else 0.0) + s.x * 0.5, size.y * 0.5)
	var tilt := angle - (0.012 if marked else 0.0)
	draw_set_transform(pivot, tilt, Vector2.ONE)
	draw_texture(_tex, -s * 0.5)
	var col := ink if not disabled else Color(ink.r, ink.g, ink.b, 0.5)
	var asc := font.get_ascent(fsize)
	var desc := font.get_descent(fsize)
	var base_y := -(asc + desc) * 0.5 + asc
	draw_string(font, Vector2(-s.x * 0.5 + pad, base_y), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, col)
	draw_texture(_wear, -s * 0.5)
	if disabled:  # crossed out in pencil
		draw_polyline(_strike, ink, 2.0)
	if marked:
		draw_polyline(_under, mark_col, 3.0)
		draw_set_transform(Vector2(indent + nudge, size.y * 0.5), 0.0, Vector2.ONE)
		draw_polyline(_arrow, Palette.TEXT_PAPER, 4.0)  # chalk arrow on the wall beside it
		draw_polyline(_arrow_head, Palette.TEXT_PAPER, 4.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
