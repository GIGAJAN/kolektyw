# Writes materials/js/js_corrugated.tres (#616): the old warehouse's corrugated rusty sheet as a surface_wear material (fam 4 plates
# with sf_corr bands), numbers in data/wear_layers.json "surfaceProc" kinds "js_corrugated". No texture.
#   godot --headless --path godot -s res://tools/bake_js_corrugated.gd
extends SceneTree

const SurfaceWear := preload("res://tools/surface_wear_tres.gd")

func _initialize() -> void:
	SurfaceWear.write("res://materials/js/js_corrugated.tres", "js_corrugated", "", 0.0, "", "Corrugated rusty sheet of the old warehouse.")
	print("BAKE_JS_CORRUGATED OK")
	quit()
