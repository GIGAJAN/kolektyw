# Builds the look of the watchman's hut on the allotments (#833) from what tools/bake_plots_guardhouse.py wrote.
#   godot --headless --path godot -s res://tools/build_plots_guardhouse.gd
# Output: res://places/plots/guardhouse_look.scn, in the hut's own frame; scripts/plots/plots_guardhouse.gd puts it on the site.
# One picture, one mesh per kind (plain or cut out), plus the glass of the bulb.
extends "res://tools/build_plots_shelter.gd"

const HUT := "res://places/plots/guardhouse_look.scn"

func _initialize() -> void:
	_cfg = _json("site")
	_root = Node3D.new()
	_root.name = "Look"
	var title := "site_guardhouse"
	for key: String in _load_set(title):
		if key.get_slice("/", 0) == "glow":
			_glass(title, _sets[title][key])
		else:
			_add(title, key, Transform3D.IDENTITY, 1.0, false)
	for key: String in _parts:
		_mesh(key)
	var scene := PackedScene.new()
	var good := scene.pack(_root) == OK and ResourceSaver.save(scene, HUT, ResourceSaver.FLAG_COMPRESS) == OK
	print("PLOTS GUARDHOUSE BUILD %s: %d meshes, %d triangles" % ["OK" if good else "FAIL", _root.get_child_count(), _tris])
	_root.free()
	quit(0 if good else 1)
