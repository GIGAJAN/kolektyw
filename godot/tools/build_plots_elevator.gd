# Builds the look of the space elevator on the allotments (#831) from what tools/bake_plots_elevator.py wrote.
#   godot --headless --path godot -s res://tools/build_plots_elevator.gd
# Output: res://places/plots/elevator_look.scn, in the elevator's own frame; scripts/plots/plots_elevator.gd puts it on the site.
# One node per piece, named as scripts/elevator_site.gd wants it (Marking, Junk, StageN_*); pieces ending in "Lit" shine.
extends "res://tools/build_plots_site.gd"

const ELEVATOR := "res://places/plots/elevator_look.scn"
const Pal := preload("res://scripts/palette.gd")
const GLOWS := {"LanternLit": "lantern", "Stage3_LampLit": "work", "Stage5_WindowLit": "window", "Stage6_LampLit": "warning"}  # -> elevator.json "lights"

func _initialize() -> void:
	_cfg = _json("elevator")
	_root = Node3D.new()
	_root.name = "ElevatorLook"
	var grow := Transform3D(Basis.from_scale(Vector3.ONE / float(_cfg["shrink"])), Vector3.ZERO)
	var meshes := {}  # piece -> its mesh: one surface plain, one cut out
	for part: String in ["ground", "mast", "top"]:
		var title := "site_elev_" + part
		for key: String in _load_set(title):
			var piece := key.get_slice("/", 0)
			var src: Array = _sets[title][key]
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = grow * (src[0] as PackedVector3Array)
			arrays[Mesh.ARRAY_NORMAL] = src[1]
			arrays[Mesh.ARRAY_TEX_UV] = src[2]
			arrays[Mesh.ARRAY_INDEX] = src[3]
			if not meshes.has(piece):
				meshes[piece] = ArrayMesh.new()
			var mesh: ArrayMesh = meshes[piece]
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			var mat := _material(title + ("_cut" if key.get_slice("/", 1) == "cut" else ""))
			mesh.surface_set_material(mesh.get_surface_count() - 1, _shining(mat, _cfg["lights"][GLOWS[piece]]) if GLOWS.has(piece) else mat)
			_tris += (src[3] as PackedInt32Array).size() / 3
	for piece: String in meshes:
		var mi := MeshInstance3D.new()
		mi.name = piece
		mi.mesh = meshes[piece]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if GLOWS.has(piece) else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		_root.add_child(mi)
		mi.owner = _root
	var scene := PackedScene.new()
	var err := scene.pack(_root)
	if err == OK:
		err = ResourceSaver.save(scene, ELEVATOR, ResourceSaver.FLAG_COMPRESS)
	print("PLOTS ELEVATOR BUILD %s: %d meshes, %d triangles" % ["OK" if err == OK else "FAIL", _root.get_child_count(), _tris])
	_root.free()
	quit(0 if err == OK else 1)

func _shining(from: Material, light: Dictionary) -> StandardMaterial3D:
	var mat := from.duplicate() as StandardMaterial3D
	mat.vertex_color_use_as_albedo = false
	mat.emission_enabled = true
	mat.emission = (Pal as GDScript).get_script_constant_map()[light["color"]]
	mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	mat.emission_texture = mat.albedo_texture
	mat.emission_energy_multiplier = float(light.get("glow", 1.0))
	return mat
