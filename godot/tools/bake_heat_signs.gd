# Bakes the pictures of the neighbours' signs and of the search protocol (#683). Re-runnable, deterministic.
#   godot --headless --path godot -s res://tools/bake_heat_signs.gd [-- name ...]
# Writes materials/heat/*.png; afterwards run `godot --headless --path godot --import`, then test/heat_signs_test.gd.
extends SceneTree

const Signs := preload("res://scripts/heat_signs_art.gd")
const Form := preload("res://scripts/raid_protocol_art.gd")

func _initialize() -> void:
	var only := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(Signs.DIR))
	var t0 := Time.get_ticks_msec()
	for art: GDScript in [Signs, Form]:
		for n: String in art.NAMES:
			if only.is_empty() or only.has(n):
				art.paint(n).save_png(ProjectSettings.globalize_path(Signs.DIR + n + ".png"))
	print("BAKE_HEAT_SIGNS OK %d ms" % (Time.get_ticks_msec() - t0))
	quit()
