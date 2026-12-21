# Hall props of depot 6 (#499, whole-object since #616): no picture any more. Each PART of a prop (drum side, lid, crate, cabinet...)
# has an index; Depot6Merge writes it per vertex (CUSTOM0) with the face size, and shaders/prop_wear.gdshader draws the part's own
# features and the wear from the shape of the whole prop. This file turns data/obj_sheets.json "parts" into the shader's uniform
# arrays (pattern, material class, palette colours, stencil letter count). Checked by test/obj_sheets_test.gd.
class_name ObjSheets
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const SHADER := "res://shaders/prop_wear.gdshader"
const MAX_PARTS := 32
# "draw" names in the order of the shader's part_kind numbers (see the prop_wear.gdshader header).
const DRAWS := ["steel_plain", "wood_plain", "steel_grime", "drum_side", "drum_lid", "bench_top", "painted_steel", "shelf_upright",
	"shelf_board", "sandbox_top", "jack_body", "pallet_top", "pallet_side", "wheel_face", "wheel_tread", "bogie_side", "trestle",
	"cart_side", "stepladder", "trolley_side", "sandbox_side", "compressor_tank", "compressor_motor", "crate"]
const MATS := ["paint", "steel", "wood"]

static var _mat: ShaderMaterial

static func config() -> Dictionary:
	return GameData.load_data("obj_sheets")

static func part_names(cfg: Dictionary) -> Array:
	return (cfg["parts"] as Dictionary).keys()

# Part index (what the mesh carries) of a part name; -1 if unknown.
static func part_index(cfg: Dictionary, name: String) -> int:
	return part_names(cfg).find(name)

static func _palette() -> Dictionary:
	return (load("res://scripts/palette.gd") as Script).get_script_constant_map()

static func colours_of(e: Dictionary) -> Array[Color]:
	var map := _palette()
	var out: Array[Color] = []
	for n in e["colours"]:
		out.append(map[n])
	return out

# Letters of the stencil field (spaces count: they become gaps).
static func letters(e: Dictionary) -> int:
	return String(e.get("text", "")).length()

# The one shared material of every hall prop bucket (one per zone, so draw calls stay as they were).
static func material() -> ShaderMaterial:
	if _mat != null:
		return _mat
	var cfg := config()
	var m := ShaderMaterial.new()
	m.shader = load(SHADER)
	var kinds := PackedInt32Array()
	var mats := PackedInt32Array()
	var txt := PackedInt32Array()
	var cs: Array[PackedColorArray] = [PackedColorArray(), PackedColorArray(), PackedColorArray()]
	for name in part_names(cfg):
		var e: Dictionary = cfg["parts"][name]
		kinds.append(maxi(DRAWS.find(String(e["draw"])), 0))
		mats.append(maxi(MATS.find(String(e.get("mat", "paint"))), 0))
		txt.append(letters(e))
		var cl := colours_of(e)
		for i in 3:
			cs[i].append(cl[mini(i, cl.size() - 1)])
	while kinds.size() < MAX_PARTS:
		kinds.append(0)
		mats.append(0)
		txt.append(0)
		for i in 3:
			cs[i].append(Color.BLACK)
	m.set_shader_parameter("part_kind", kinds)
	m.set_shader_parameter("part_mat", mats)
	m.set_shader_parameter("part_txt", txt)
	m.set_shader_parameter("part_c0", cs[0])
	m.set_shader_parameter("part_c1", cs[1])
	m.set_shader_parameter("part_c2", cs[2])
	var pal := _palette()
	for key in cfg["wearColours"]:
		m.set_shader_parameter(key, pal[cfg["wearColours"][key]] as Color)
	for key in cfg["wear"]:
		m.set_shader_parameter(key, float(cfg["wear"][key]))
	_mat = m
	return m
