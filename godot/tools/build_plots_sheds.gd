# Builds the look of the two working sheds on the allotments (#832) from what tools/bake_plots_sheds.py wrote.
#   godot --headless --path godot -s res://tools/build_plots_sheds.gd
# Output: res://places/plots/shed_stove_look.scn and shed_bench_look.scn, each in the shed's own frame; scripts/plots/plots_sheds.gd
# puts them on the site. One picture per shed, one mesh per kind (plain or cut out), plus the glass of the lamp.
extends "res://tools/build_plots_shelter.gd"

func _initialize() -> void:
	_cfg = _json("site")
	var ok := true
	for shed: String in ["stove", "bench"]:
		_root = Node3D.new()
		_root.name = "Look"
		_parts = {}
		_tris = 0
		var title := "site_shed_" + shed
		for key: String in _load_set(title):
			if key.get_slice("/", 0) == "glow":
				_glass(title, _sets[title][key])
			else:
				_add(title, key, Transform3D.IDENTITY, 1.0, false)
		for key: String in _parts:
			_mesh(key)
		var scene := PackedScene.new()
		var good := scene.pack(_root) == OK and ResourceSaver.save(scene, "res://places/plots/shed_%s_look.scn" % shed, ResourceSaver.FLAG_COMPRESS) == OK
		ok = ok and good
		print("PLOTS SHEDS BUILD %s: %s, %d meshes, %d triangles" % ["OK" if good else "FAIL", shed, _root.get_child_count(), _tris])
		_root.free()
	quit(0 if ok else 1)
