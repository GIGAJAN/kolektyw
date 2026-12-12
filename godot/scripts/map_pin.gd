# A pin on the paper map: a push-pin (brick-red head) for places you can go to, a ballpoint circle with a cross
# for the ones "wkrotce". Crooked a little per place. Drawn in code, no StyleBox. Look rules: docs/MOODBOARD.md "Menus".
extends Button

var ported := true
var wobble := 0.0

func setup(is_ported: bool, rnd_seed: int) -> void:
	ported = is_ported
	var rng := RandomNumberGenerator.new()
	rng.seed = rnd_seed
	wobble = rng.randf_range(-0.5, 0.5)
	custom_minimum_size = Vector2(24, 24)
	size = Vector2(24, 24)
	for st in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		add_theme_stylebox_override(st, StyleBoxEmpty.new())

func _draw() -> void:
	var c := size / 2.0
	var hot := is_hovered()
	if ported:
		draw_line(c + Vector2(2, 2), c + Vector2(8, 8), Palette.PANEL_DARK, 2.0)  # needle slanting out
		draw_circle(c, 8.0, Palette.PANEL_DARK)                                    # dark rim
		draw_circle(c + Vector2(-0.5, -0.5), 6.5, Palette.BRASS if hot else Palette.BRICK)
		draw_circle(c + Vector2(-2.5, -2.5), 2.0, Palette.TEXT_PAPER)              # glint
	else:
		var pts := PackedVector2Array()
		for i in 15:  # a loose ballpoint loop that doesn't quite close
			var a := wobble + float(i) / 13.0 * TAU
			pts.append(c + Vector2(cos(a), sin(a)) * (7.0 + 0.9 * sin(i * 2.3 + wobble)))
		draw_polyline(pts, Palette.BRASS if hot else Palette.PANEL_DARK, 2.0)
		draw_line(c + Vector2(-5, -4), c + Vector2(5, 5), Palette.PANEL_DARK, 2.0)
		draw_line(c + Vector2(5, -5), c + Vector2(-4, 5), Palette.PANEL_DARK, 2.0)
