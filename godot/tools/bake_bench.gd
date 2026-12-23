# Bakes the pictures of the electronics bench (#1050). Re-runnable, deterministic.
#   godot --headless --path godot -s res://tools/bake_bench.gd [-- name ...]
# Writes materials/bench/*.png; afterwards run `godot --headless --path godot --import`, then test/station_looks_test.gd.
extends SceneTree

const Art := preload("res://scripts/bench_art.gd")

func _initialize() -> void:
	var only := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(Art.DIR))
	for n: String in Art.NAMES:
		if only.is_empty() or only.has(n):
			Art.paint(n).save_png(ProjectSettings.globalize_path(Art.DIR + n + ".png"))
	print("BAKE_BENCH OK")
	quit()
