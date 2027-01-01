# Bakes the two layers of the kloszard's coat, and the two of everything else on him (#1237). Re-runnable, deterministic.
#   godot --headless --path godot -s res://tools/bake_bum_coat.gd
# Writes materials/bum/bum_coat.png, bum_coat_dirt.png, bum_kit.png, bum_kit_dirt.png; afterwards run `godot --headless --path godot --import`, then
# test/bum_coat_test.gd and test/bum_kit_test.gd.
extends SceneTree

const Coat := preload("res://scripts/npc/bum_coat.gd")
const Art := preload("res://scripts/npc/bum_coat_art.gd")
const Kit := preload("res://scripts/npc/bum_kit.gd")
const KitArt := preload("res://scripts/npc/bum_kit_art.gd")

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(Coat.CLOTH.get_base_dir()))
	var t0 := Time.get_ticks_msec()
	var to := [Coat.CLOTH, Coat.DIRT, Kit.CLOTH, Kit.DIRT]
	var layers := Art.paint() + KitArt.paint()
	for i in to.size():
		(layers[i] as Image).save_png(ProjectSettings.globalize_path(to[i]))
	print("BAKE_BUM_COAT OK %d ms" % (Time.get_ticks_msec() - t0))
	quit()
