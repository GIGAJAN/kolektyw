# Bakes the picture of the bike's home-made hitch (#1184). Re-runnable, deterministic.
#   godot --headless --path godot -s res://tools/bake_bike_hitch.gd
# Writes materials/bike/bike_hitch.png; afterwards run `godot --headless --path godot --import`, then test/bike_hitch_test.gd.
extends SceneTree

const Art := preload("res://scripts/bike_hitch_art.gd")

func _initialize() -> void:
	var t0 := Time.get_ticks_msec()
	Art.paint().save_png(ProjectSettings.globalize_path(Art.PICTURE))
	print("BAKE_BIKE_HITCH OK %d ms, triangles %s" % [Time.get_ticks_msec() - t0, Art.triangles()])
	quit()
