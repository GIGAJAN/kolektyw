# The committed depot 6 index must match the data (#613).
#   godot --headless --path godot -s res://test/depot6_index_test.gd
# Prints "DEPOT6INDEX OK" (exit 0) or the regenerate hint (exit 1).
extends SceneTree

const Gen := preload("res://scripts/depot6/depot6_index_gen.gd")

func _initialize() -> void:
	var f := FileAccess.open("res://data/depot6/INDEX.md", FileAccess.READ)
	var have := f.get_as_text() if f != null else ""
	if have != Gen.generate():
		print("INDEX.md is stale: run godot --headless --path godot -s res://tools/depot6_index.gd")
		print("DEPOT6INDEX FAIL")
		quit(1)
		return
	print("DEPOT6INDEX OK")
	quit(0)
