# Writes the depot 6 BRICK wall materials (#483, #501, #616): materials/js/js_brick_red|js_brick_dark|js_silicate.tres.
# There is no texture any more: shaders/wall_wear.gdshader draws the bricks by world position and the box of the whole wall; all numbers
# are the "wallProc" block of data/wear_layers.json (text built by scripts/wall_proc.gd).
#   godot --headless --path godot -s res://tools/bake_js_bricks.gd      then --import
extends SceneTree

const DIR := "res://materials/js/"

func _initialize() -> void:
	for name in WallProc.names_of_kind([0]):
		var f := FileAccess.open(DIR + "%s.tres" % name, FileAccess.WRITE)
		f.store_string(WallProc.material_text(name))
		f.close()
		print("wrote ", name)
	print("BAKE_JS_BRICKS OK")
	quit()
