# Bakes the picture of the folding bicycle (#1160). Re-runnable, deterministic.
#   godot --headless --path godot -s res://tools/bake_folding_bike.gd
# Writes materials/bike/folding_bike.png; afterwards run `godot --headless --path godot --import`, then test/folding_bike_test.gd.
extends SceneTree

const Bike := preload("res://scripts/folding_bike.gd")
const Art := preload("res://scripts/folding_bike_art.gd")

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(Bike.PICTURE.get_base_dir()))
	var t0 := Time.get_ticks_msec()
	Art.paint().save_png(ProjectSettings.globalize_path(Bike.PICTURE))
	print("BAKE_FOLDING_BIKE OK %d ms" % (Time.get_ticks_msec() - t0))
	quit()
