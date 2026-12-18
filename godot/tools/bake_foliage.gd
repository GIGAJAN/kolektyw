# Bakes the PS1 foliage atlas (#558): godot --headless --path godot -s res://tools/bake_foliage.gd, then --import.
# Writes materials/foliage/bush_atlas.png from data/foliage_cards.json (deterministic).
extends SceneTree

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://materials/foliage"))
	var img := FoliageAtlas.paint(FoliageAtlas.config())
	img.save_png(ProjectSettings.globalize_path(FoliageAtlas.PNG_PATH))
	print("BAKE_FOLIAGE OK %dx%d" % [img.get_width(), img.get_height()])
	quit()
