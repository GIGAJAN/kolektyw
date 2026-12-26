# Bakes the pictures of the manhole (#1128). Re-runnable, deterministic.
#   godot --headless --path godot -s res://tools/bake_manhole.gd [-- name ...]
# Writes materials/manhole/*.png; afterwards run `godot --headless --path godot --import`, then test/manhole_art_test.gd.
extends SceneTree

const Art := preload("res://scripts/manhole_paint.gd")

func _initialize() -> void:
	var only := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(Art.DIR))
	for n: String in Art.NAMES:
		if only.is_empty() or only.has(n):
			Art.paint(n).save_png(ProjectSettings.globalize_path(Art.DIR + n + ".png"))
	print("BAKE_MANHOLE OK")
	quit()
