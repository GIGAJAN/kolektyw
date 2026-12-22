# Bakes the pictures of the travel map on the cellar wall (#680). Re-runnable, deterministic.
#   godot --headless --path godot -s res://tools/bake_wall_map.gd [-- name ...]
# Writes materials/wall_map/*.png; afterwards run `godot --headless --path godot --import`, then test/map_test.gd.
extends SceneTree

const Art := preload("res://scripts/wall_map_art.gd")

func _initialize() -> void:
	var only := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(Art.DIR))
	var t0 := Time.get_ticks_msec()
	for n: String in Art.NAMES:
		if only.is_empty() or only.has(n):
			Art.paint(n).save_png(ProjectSettings.globalize_path(Art.DIR + n + ".png"))
	print("BAKE_WALL_MAP OK %d ms" % (Time.get_ticks_msec() - t0))
	quit()
