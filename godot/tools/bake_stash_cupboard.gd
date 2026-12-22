# Bakes the picture of the cellar wardrobe and the stash's own small things (#679). Re-runnable, deterministic.
#   godot --headless --path godot -s res://tools/bake_stash_cupboard.gd
# Writes materials/stash/cupboard.png; afterwards run `godot --headless --path godot --import`, then test/stash_test.gd.
extends SceneTree

const Art := preload("res://scripts/stash_cupboard_art.gd")

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(Art.PATH.get_base_dir()))
	var t0 := Time.get_ticks_msec()
	Art.paint().save_png(ProjectSettings.globalize_path(Art.PATH))
	print("BAKE_STASH_CUPBOARD OK %d ms" % (Time.get_ticks_msec() - t0))
	quit()
