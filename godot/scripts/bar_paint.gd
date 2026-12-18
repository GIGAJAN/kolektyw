# The worn look shared by the two stealth bars (noise_bar.gd, visibility_bar.gd): a dark panel, a plank edge with chips, a concrete
# fill with a ragged end, scratches, a number on the bar and a tiny label. Colours only from palette.gd. Static helpers, no node.
extends RefCounted

const PaletteScript := preload("res://scripts/palette.gd")

# A small deterministic wobble (0..1) so the edges look chipped, but never flicker.
static func wob(i: int) -> float:
	return float((i * 7919 + 104729) % 13) / 12.0

## The panel, chipped plank edge, fill (frac 0..1) and scratches. Returns the inner rect (where the ticks are measured).
static func panel_fill(c: Control, origin: Vector2, size: Vector2, frac: float, red: bool) -> Rect2:
	c.draw_rect(Rect2(origin, size), PaletteScript.STEEL_DARK)
	var seg := 8
	var w := size.x / float(seg)
	for i in seg:
		var chip := 1.0 + floorf(wob(i) * 2.0)
		c.draw_rect(Rect2(origin.x + w * i, origin.y - 1.0, w, chip), PaletteScript.WOOD)
		c.draw_rect(Rect2(origin.x + w * i, origin.y + size.y - chip + 1.0, w, chip), PaletteScript.WOOD)
	c.draw_rect(Rect2(origin.x - 1.0, origin.y, 2.0, size.y), PaletteScript.WOOD)
	c.draw_rect(Rect2(origin.x + size.x - 1.0, origin.y + 1.0, 2.0, size.y - 2.0), PaletteScript.WOOD)
	var inner := Rect2(origin + Vector2(2.0, 2.0), size - Vector2(4.0, 4.0))
	var fill_w := inner.size.x * clampf(frac, 0.0, 1.0)
	var col := PaletteScript.WARNING_RED if red else PaletteScript.CONCRETE
	c.draw_rect(Rect2(inner.position, Vector2(fill_w, inner.size.y)), col)
	for j in int(inner.size.y / 2.0):
		var jag := (wob(j) - 0.5) * 3.0
		c.draw_rect(Rect2(inner.position.x + fill_w - 1.0 + jag, inner.position.y + j * 2.0, 2.0, 2.0), col if jag < 0.0 else PaletteScript.STEEL_DARK)
	for k in 3:
		var sx := inner.position.x + inner.size.x * (0.2 + 0.3 * k)
		c.draw_line(Vector2(sx, inner.position.y), Vector2(sx + 3.0, inner.position.y + inner.size.y), Color(PaletteScript.STEEL_DARK, 0.35), 1.0)
	return inner

## A pale full-height tick at `value` (1..100) on the bar: the guard's threshold.
static func guard_tick(c: Control, inner: Rect2, origin: Vector2, size: Vector2, value: float, width: float) -> void:
	var gx := inner.position.x + inner.size.x * clampf(value / 100.0, 0.0, 1.0)
	c.draw_rect(Rect2(gx - 1.0, origin.y - 3.0, width, size.y + 6.0), PaletteScript.TEXT_PAPER)

## The number on the left of the bar and the small label on its right, paper on a dark outline.
static func texts(c: Control, font: Font, origin: Vector2, size: Vector2, number: int, label: String, font_size: int) -> void:
	var tp := Vector2(origin.x + 6.0, origin.y + size.y - 3.0)
	c.draw_string_outline(font, tp, str(number), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 4, PaletteScript.PANEL_DARK)
	c.draw_string(font, tp, str(number), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, PaletteScript.TEXT_PAPER)
	var lp := Vector2(origin.x + size.x - 6.0 - font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size - 3).x, tp.y)
	c.draw_string_outline(font, lp, label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size - 3, 4, PaletteScript.PANEL_DARK)
	c.draw_string(font, lp, label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size - 3, Color(PaletteScript.TEXT_PAPER, 0.8))

## The monospace font the bars use.
static func make_font() -> Font:
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Consolas", "Courier New", "monospace"])
	return f
