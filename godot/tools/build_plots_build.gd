# Builds the look of the sheds you can put up on the allotments, and of the ruins they start from (#834), from what
# tools/bake_plots_build.py wrote.
#   godot --headless --path godot -s res://tools/build_plots_build.gd
# Output: res://places/plots/build_<id>_shed_look.scn and build_<id>_ruin_look.scn, each in the shed's own frame.
extends "res://tools/build_plots_shelter.gd"

func _initialize() -> void:
	_cfg = _json("site")
	var ok := true
	for shed: Dictionary in _json("build")["sheds"]:
		for part: String in ["shed", "ruin"]:
			_root = Node3D.new()
			_root.name = "Look"
			_parts = {}
			_tris = 0
			var name_of := "build_%s_%s" % [shed["id"], part]
			var title := "site_" + name_of
			for key: String in _load_set(title):
				if key.get_slice("/", 0) == "glow":
					_glass(title, _sets[title][key])
				else:
					_add(title, key, Transform3D.IDENTITY, 1.0, false)
			for key: String in _parts:
				_mesh(key)
			var scene := PackedScene.new()
			var good := scene.pack(_root) == OK and ResourceSaver.save(scene, "res://places/plots/%s_look.scn" % name_of, ResourceSaver.FLAG_COMPRESS) == OK
			ok = ok and good
			print("PLOTS BUILD BUILD %s: %s, %d meshes, %d triangles" % ["OK" if good else "FAIL", name_of, _root.get_child_count(), _tris])
			_root.free()
	quit(0 if ok else 1)
