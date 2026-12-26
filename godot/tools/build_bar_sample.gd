# Builds the looks of the seedy station bar samples (#1123), room and outside, from what tools/bake_bar_sample.py wrote.
#   godot --headless --path godot -s res://tools/build_bar_sample.gd [-- outside | -- room]     (nothing = both)
# Input : res://data/bar/<set>.json + .bin (meshes; layout: see tools/bake_cellar_props.py), res://materials/bar/*.tres
# Output: res://places/bar/sample_look.scn, outside_look.scn (what you see; the bulb, colliders and spawn come from data/bar/sample.json when the scene starts)
extends SceneTree

const SETS := ["north", "east", "south", "west", "floor", "ceiling", "top", "counter", "bottles", "glass", "things", "phone", "papers",
	"panel_north", "panel_east", "panel_south", "panel_west", "window", "panes", "night", "curtain", "radiator", "neon", "door", "tables", "chairs", "litter", "hall"]
const NO_SHADOW := ["north", "east", "south", "west", "floor", "ceiling", "lamp", "papers", "glass",
	"panel_north", "panel_east", "panel_south", "panel_west", "window", "panes", "night", "curtain", "neon", "neon_tired", "door", "mat", "shade"]  # the room closes the light in; the lamp would shade itself; clear glass lets light through
const OUTSIDE := ["out_front", "out_back", "out_east", "out_west", "out_trim", "out_roof", "out_canopy", "out_bench", "out_door", "out_yard", "out_ground", "out_edge"]
const OUTSIDE_NO_SHADOW := ["out_ground", "out_edge", "shade", "out_canopy", "out_board", "out_trim", "out_litter"]
const FAR := ["out_ground", "out_edge"]  # baked round the middle of the ground
const OUTSIDE_LAYER := 2  # the room's lamps have no shadows, so they must not see what stands outside (bar_outside_sample.gd)
const OUT := "res://places/bar/%s_look.scn"

func _initialize() -> void:
	var only := OS.get_cmdline_user_args()
	var ok := true
	if not only.has("outside"):
		ok = _build("sample", SETS)
	if not only.has("room"):
		ok = _build("outside", OUTSIDE) and ok
	quit(0 if ok else 1)

func _build(title: String, sets: Array) -> bool:
	var look := Node3D.new()
	look.name = "Look"
	var tris := 0
	for s: String in sets:
		var n := _add_set(look, s)
		if n < 0:
			return false
		tris += n
	var scene := PackedScene.new()
	var err := scene.pack(look)
	if err == OK:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path((OUT % title).get_base_dir()))
		err = ResourceSaver.save(scene, OUT % title, ResourceSaver.FLAG_COMPRESS)
	print("BAR BUILD %s: %s, %d meshes, %d triangles" % ["OK" if err == OK else "FAIL", title, look.get_child_count(), tris])
	look.free()
	return err == OK

func _add_set(look: Node3D, set_name: String) -> int:
	var base := "res://data/bar/%s" % set_name
	var bin := FileAccess.get_file_as_bytes(base + ".bin")
	var info: Variant = JSON.parse_string(FileAccess.get_file_as_string(base + ".json"))
	if bin.is_empty() or not info is Dictionary:
		push_error("cannot read %s.json / .bin: run tools/bake_bar_sample.py" % base)
		return -1
	var tris := 0
	for m: Dictionary in info["meshes"]:
		var at := int(m["at"])
		var count := int(m["vertices"])
		var pos := PackedVector3Array()
		var nrm := PackedVector3Array()
		var uv := PackedVector2Array()
		for i in count:
			var o := at + i * 14
			pos.append(Vector3(bin.decode_s16(o), bin.decode_s16(o + 2), bin.decode_s16(o + 4)) * 0.0005)
			nrm.append(Vector3(bin.decode_s8(o + 6), bin.decode_s8(o + 7), bin.decode_s8(o + 8)).normalized())
			uv.append(Vector2(bin.decode_u16(o + 10), bin.decode_u16(o + 12)) / 65535.0)
		var from := at + count * 14
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = pos
		arrays[Mesh.ARRAY_NORMAL] = nrm
		arrays[Mesh.ARRAY_TEX_UV] = uv
		arrays[Mesh.ARRAY_INDEX] = bin.slice(from, from + int(m["corners"]) * 4).to_int32_array()
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		tris += int(m["corners"]) / 3
		var piece := String(m["piece"])
		var layer := "" if String(m["layer"]) == "solid" else "_" + String(m["layer"])  # _cut: holes, _lit: glows by itself, _dead: glass lit from behind
		var mi := MeshInstance3D.new()
		mi.name = (piece + layer).capitalize().replace(" ", "")
		mi.mesh = mesh
		mi.material_override = load("res://materials/bar/%s.tres" % (set_name + layer)) as Material
		if set_name in OUTSIDE:
			mi.layers = OUTSIDE_LAYER | 1 if set_name == "out_door" else OUTSIDE_LAYER  # the door is seen from both sides
		if set_name in FAR:
			var g: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string("res://data/bar/outside.json")) as Dictionary)["ground"]
			mi.position = Vector3((float(g["x"][0]) + float(g["x"][1])) * 0.5, 0.0, (float(g["z"][0]) + float(g["z"][1])) * 0.5)
		if piece in (OUTSIDE_NO_SHADOW if set_name in OUTSIDE else NO_SHADOW):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		look.add_child(mi)
		mi.owner = look
	return tris
