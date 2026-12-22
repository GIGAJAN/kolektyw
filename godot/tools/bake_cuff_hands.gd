# Bakes the pictures of the handcuff games (#955). Re-runnable, deterministic.
#   godot --headless --path godot -s res://tools/bake_cuff_hands.gd
# Writes materials/cuffs/*.png; afterwards run `godot --headless --path godot --import`, then test/cuff_hands_test.gd.
extends SceneTree

const Art := preload("res://scripts/cuff_hands_art.gd")

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(Art.DIR))
	for n: String in Art.NAMES:
		var img := Art.paint(n)
		img.save_png(ProjectSettings.globalize_path(Art.DIR + n + ".png"))
		var seen := {}
		for y in img.get_height():
			for x in img.get_width():
				seen[img.get_pixel(x, y).to_rgba32()] = true
		print("BAKED %s: %d colours" % [n, seen.size()])
	quit()
