# Drawing helpers for the raggedy scrapyard / elevator sheets: a price corrected by pen and a dashed marker warning box.
# Kept apart from the shared ragged_ui.gd. Look rules: docs/MOODBOARD.md "Menus".
class_name RaggedLedger
extends RefCounted

const MenuArt := preload("res://scripts/menu_art.gd")

# "old" struck through with a pen scribble, the new price written next to it.
static func corrected_price(old_text: String, new_text: String, font: Font, size: int, ink: Color, seed := 1) -> Control:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	box.alignment = BoxContainer.ALIGNMENT_END
	var old := Label.new()
	old.text = old_text
	old.add_theme_font_override("font", font)
	old.add_theme_font_size_override("font_size", size - 3)
	old.add_theme_color_override("font_color", ink.lerp(Palette.PAPER, 0.35))
	var w := font.get_string_size(old_text, HORIZONTAL_ALIGNMENT_LEFT, -1, size - 3).x
	old.add_child(_scribble(0.0, w, float(size) * 0.62, seed, Palette.WARNING_RED))
	box.add_child(old)
	var fresh := Label.new()
	fresh.text = new_text
	fresh.add_theme_font_override("font", font)
	fresh.add_theme_font_size_override("font_size", size)
	fresh.add_theme_color_override("font_color", ink)
	fresh.rotation = 0.012
	box.add_child(fresh)
	return box

static func _scribble(x0: float, x1: float, y: float, seed: int, col: Color) -> Line2D:
	var ln := Line2D.new()
	ln.points = MenuArt.scribble(x0 - 2.0, x1 + 2.0, y, 2, seed)
	ln.width = 2.0
	ln.default_color = col
	return ln

# A crooked dashed marker frame around a warning text (the child is the label; margins leave room for the dashes).
static func dashed_box(content: Control, seed := 1) -> Control:
	var m := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 10)
	m.add_child(content)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	m.draw.connect(func() -> void:
		var s := m.size
		var j := func() -> float: return rng.randf_range(-2.0, 2.0)
		var corners := [Vector2(2, 2 + j.call()), Vector2(s.x - 2, 4 + j.call()), Vector2(s.x - 4, s.y - 2), Vector2(3, s.y - 4 + j.call())]
		for i in 4:
			var a: Vector2 = corners[i]
			var b: Vector2 = corners[(i + 1) % 4]
			var n := int(a.distance_to(b) / 14.0)
			for k in n:
				m.draw_line(a.lerp(b, float(k) / n), a.lerp(b, (float(k) + 0.6) / n), Palette.WARNING_RED, 2.0))
	return m
