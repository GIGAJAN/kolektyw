# Writes the depot 6 PLASTER and CONCRETE wall materials (#552, #616): materials/js/js_plaster_wall|js_concrete_wall|js_concrete_dark_wall.tres.
# No texture: shaders/wall_wear.gdshader (kind 1 plaster with flaked plates over the brick bond, kind 2 concrete formwork) draws
# everything by world position and the box of the whole wall. Numbers: "wallProc" of data/wear_layers.json (scripts/wall_proc.gd).
#   godot --headless --path godot -s res://tools/bake_js_walls.gd      then --import
extends SceneTree

const DIR := "res://materials/js/"

func _initialize() -> void:
	for name in WallProc.names_of_kind([1, 2]):
		var f := FileAccess.open(DIR + "%s.tres" % name, FileAccess.WRITE)
		f.store_string(WallProc.material_text(name))
		f.close()
		print("wrote ", name)
	print("BAKE_JS_WALLS OK")
	quit()
