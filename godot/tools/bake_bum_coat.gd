# Bakes the two layers of the kloszard's coat (#1237). Re-runnable, deterministic.
#   godot --headless --path godot -s res://tools/bake_bum_coat.gd
# Writes materials/bum/bum_coat.png and bum_coat_dirt.png; afterwards run `godot --headless --path godot --import`, then
# test/bum_coat_test.gd.
extends SceneTree

const Coat := preload("res://scripts/npc/bum_coat.gd")
const Art := preload("res://scripts/npc/bum_coat_art.gd")

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(Coat.CLOTH.get_base_dir()))
	var t0 := Time.get_ticks_msec()
	var layers := Art.paint()
	(layers[0] as Image).save_png(ProjectSettings.globalize_path(Coat.CLOTH))
	(layers[1] as Image).save_png(ProjectSettings.globalize_path(Coat.DIRT))
	print("BAKE_BUM_COAT OK %d ms" % (Time.get_ticks_msec() - t0))
	quit()
