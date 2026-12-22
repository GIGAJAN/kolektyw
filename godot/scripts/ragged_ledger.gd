# Drawing helper for the raggedy elevator sheet: a dashed marker warning box.
# Kept apart from the shared ragged_ui.gd. Look rules: docs/MOODBOARD.md "Menus".
class_name RaggedLedger
extends RefCounted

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
