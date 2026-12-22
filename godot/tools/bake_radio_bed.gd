# Bakes the pictures of the cellar radio and of the bed with its alarm clock (#681). Re-runnable, deterministic.
#   godot --headless --path godot -s res://tools/bake_radio_bed.gd [-- name ...]
# Writes materials/radio/*.png and materials/bed/*.png; afterwards run `godot --headless --path godot --import`,
# then test/radio_bed_test.gd.
extends SceneTree

const SETS := [preload("res://scripts/radio_set_art.gd"), preload("res://scripts/bed_clock_art.gd")]

func _initialize() -> void:
	var only := OS.get_cmdline_user_args()
	var t0 := Time.get_ticks_msec()
	for art: GDScript in SETS:
		var dir: String = art.DIR
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
		for n: String in art.NAMES:
			if only.is_empty() or only.has(n):
				(art.paint(n) as Image).save_png(ProjectSettings.globalize_path(dir + n + ".png"))
	print("BAKE_RADIO_BED OK %d ms" % (Time.get_ticks_msec() - t0))
	quit()
