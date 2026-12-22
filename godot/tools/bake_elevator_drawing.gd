# Bakes the pictures of the elevator's build board (#688). Re-runnable, deterministic.
#   godot --headless --path godot -s res://tools/bake_elevator_drawing.gd [-- name ...]
# Writes materials/elevator/*.png; afterwards run `godot --headless --path godot --import`, then test/elevator_test.gd.
extends SceneTree

const Art := preload("res://scripts/elevator_drawing_art.gd")

func _initialize() -> void:
	var only := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(Art.DIR))
	var t0 := Time.get_ticks_msec()
	for n: String in Art.NAMES:
		if only.is_empty() or only.has(n):
			Art.paint(n).save_png(ProjectSettings.globalize_path(Art.DIR + n + ".png"))
	print("BAKE_ELEVATOR_DRAWING OK %d ms" % (Time.get_ticks_msec() - t0))
	quit()
