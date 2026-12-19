# Writes godot/data/depot6/INDEX.md (#613).
#   godot --headless --path godot -s res://tools/depot6_index.gd
extends SceneTree

const Gen := preload("res://scripts/depot6/depot6_index_gen.gd")

func _initialize() -> void:
	var text: String = Gen.generate()
	var f := FileAccess.open("res://data/depot6/INDEX.md", FileAccess.WRITE)
	if f == null:
		push_error("cannot write INDEX.md")
		quit(1)
		return
	f.store_string(text)
	f.close()
	print("INDEX.md written: %d lines, %d bytes" % [text.count("\n"), text.length()])
	quit(0)
