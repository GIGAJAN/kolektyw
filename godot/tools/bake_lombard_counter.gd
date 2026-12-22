# Bakes the pictures of the pawnshop counter (#686). Re-runnable, deterministic.
#   godot --headless --path godot -s res://tools/bake_lombard_counter.gd [-- name ...]
# Writes materials/lombard/*.png; afterwards run `godot --headless --path godot --import`, then test/lombard_test.gd.
extends SceneTree

const Art := preload("res://scripts/lombard_counter_art.gd")

func _initialize() -> void:
	var only := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(Art.DIR))
	var t0 := Time.get_ticks_msec()
	for n: String in Art.NAMES:
		if only.is_empty() or only.has(n):
			Art.paint(n).save_png(ProjectSettings.globalize_path(Art.DIR + n + ".png"))
	print("BAKE_LOMBARD_COUNTER OK %d ms" % (Time.get_ticks_msec() - t0))
	quit()
