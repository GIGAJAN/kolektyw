# Writes materials/js/js_sleeper.tres (#616): railway sleepers as one creosoted timber each (surface_wear fam 3 with one cell per
# sleeper), numbers in data/wear_layers.json "surfaceProc" kinds "js_sleeper". No texture.
#   godot --headless --path godot -s res://tools/bake_js_sleeper.gd
extends SceneTree

const SurfaceWear := preload("res://tools/surface_wear_tres.gd")

func _initialize() -> void:
	SurfaceWear.write("res://materials/js/js_sleeper.tres", "js_sleeper", "", 0.0, "", "Railway sleeper: one creosoted timber.")
	print("BAKE_JS_SLEEPER OK")
	quit()
