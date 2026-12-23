# Builds the look of the lean-to on the allotments (#830) from what tools/bake_plots_shelter.py wrote.
#   godot --headless --path godot -s res://tools/build_plots_shelter.gd
# Output: res://places/plots/shelter_look.scn, in the shelter's own frame; scripts/plots/plots_shelter.gd puts it on the site.
# One mesh per picture and kind (plain or cut out), plus the lamp's glass, whose shine the script moves.
extends "res://tools/build_plots_site.gd"

const SHELTER := "res://places/plots/shelter_look.scn"

func _initialize() -> void:
	_cfg = _json("site")
	_root = Node3D.new()
	_root.name = "ShelterLook"
	for part: String in ["walls", "roof", "in", "yard"]:
		var title := "site_shelter_" + part
		for key: String in _load_set(title):
			if key.get_slice("/", 0) == "glow":
				_glass(title, _sets[title][key])
			else:
				_add(title, key, Transform3D.IDENTITY, 1.0, false)
	for key: String in _parts:
		_mesh(key)
	var scene := PackedScene.new()
	var err := scene.pack(_root)
	if err == OK:
		err = ResourceSaver.save(scene, SHELTER, ResourceSaver.FLAG_COMPRESS)
	print("PLOTS SHELTER BUILD %s: %d meshes, %d triangles" % ["OK" if err == OK else "FAIL", _root.get_child_count(), _tris])
	_root.free()
	quit(0 if err == OK else 1)

func _glass(title: String, src: Array) -> void:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = src[0]
	arrays[Mesh.ARRAY_NORMAL] = src[1]
	arrays[Mesh.ARRAY_TEX_UV] = src[2]
	arrays[Mesh.ARRAY_INDEX] = src[3]
	var mat := (load(MATS + "shed.tres") as StandardMaterial3D).duplicate() as StandardMaterial3D
	mat.albedo_texture = load(MATS + title + ".png")
	mat.emission_enabled = true
	mat.emission = preload("res://scripts/palette.gd").TORCH_BULB
	mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	mat.emission_texture = mat.albedo_texture
	mat.emission_energy_multiplier = 1.0
	_node("LampGlass", arrays, mat, false)  # no shadow: the light burns inside it
