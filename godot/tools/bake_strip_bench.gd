# Bakes the cable-stripping bench (#684). Re-runnable, deterministic.
#   godot --headless --path godot -s res://tools/bake_strip_bench.gd [-- name ...]
# Writes materials/strip/*.png; afterwards run `godot --headless --path godot --import`, then test/strip_test.gd.
extends SceneTree

const Art := preload("res://scripts/strip_bench_art.gd")

func _initialize() -> void:
	var only := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(Art.DIR))
	for n: String in Art.names():
		if only.is_empty() or only.has(n):
			Art.paint(n).save_png(ProjectSettings.globalize_path(Art.DIR + n + ".png"))
	print("BAKE_STRIP_BENCH OK")
	quit()
