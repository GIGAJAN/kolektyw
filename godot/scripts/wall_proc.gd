# Text of the depot 6 wall materials (#616): shaders/wall_wear.gdshader draws brick, plaster and concrete itself from the position in the
# world and the box of the whole wall (shaders/obj_proc.gdshaderinc), so a material has NO texture, only numbers. Written by
# tools/bake_js_bricks.gd (brick) and tools/bake_js_walls.gd (plaster, concrete) from data/wear_layers.json "wallProc":
# "common" numbers + the per-material block under "kinds" (which may override any common key). Colours are Palette names.
class_name WallProc
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const SKIP := ["kind", "wear", "colors", "repl", "mortar", "lift", "satur", "spread", "plain", "amount", "scale", "brick"]  # not plain uniforms

static func _col(pal: Dictionary, name: String, k := 1.0) -> String:
	var c: Color = pal[name]
	return "Color(%f, %f, %f, 1)" % [c.r * k, c.g * k, c.b * k]

# Full .tres text of the wall material `name` (a key of wallProc.kinds).
static func material_text(name: String) -> String:
	var wp: Dictionary = GameData.load_data("wear_layers")["wallProc"]
	var pal := (Palette.new().get_script() as GDScript).get_script_constant_map()
	var k: Dictionary = wp["kinds"][name]
	var t := "[gd_resource type=\"ShaderMaterial\" format=3]\n\n"
	t += "[ext_resource type=\"Shader\" path=\"res://shaders/wall_wear.gdshader\" id=\"1_sh\"]\n\n"
	t += "; Depot 6 wall (#616): drawn in the shader by world position and the box of the whole wall, no texture. Baked by tools/bake_js_bricks.gd / bake_js_walls.gd from data/wear_layers.json wallProc.\n"
	t += "[resource]\nshader = ExtResource(\"1_sh\")\n"
	t += "shader_parameter/kind = %d\nshader_parameter/wear = %s\n" % [int(k["kind"]), str(float(k["wear"]))]
	t += "shader_parameter/texels_per_m = %s\nshader_parameter/roughness = %s\nshader_parameter/specular = %s\n" % [str(float(wp["texelsPerM"])), str(float(wp["roughness"])), str(float(wp["specular"]))]
	t += "shader_parameter/building_tone = %s\nshader_parameter/building_warm = %s\n" % [str(float(wp["buildingTone"])), str(float(wp["buildingWarm"]))]
	var nums: Dictionary = (wp["common"] as Dictionary).duplicate()
	for key in k:
		if not key in SKIP:
			nums[key] = k[key]
	for key in nums:
		var v: Variant = nums[key]
		var u := (key as String).to_snake_case()
		if v is String:
			t += "shader_parameter/%s = %s\n" % [u, _col(pal, v)]
		elif key == "opPatchN":
			t += "shader_parameter/%s = %d\n" % [u, int(v)]
		else:
			t += "shader_parameter/%s = %s\n" % [u, str(float(v))]
	# bricks: the brick material to draw (plaster flakes show the brick of `brick`)
	var b: Dictionary = wp["kinds"][String(k.get("brick", name))]
	if b.has("colors"):
		var cs: Array = b["colors"]
		for i in 4:
			t += "shader_parameter/pb_c%d = %s\n" % [i, _col(pal, cs[i])]
		t += "shader_parameter/pb_repl = %s\nshader_parameter/pb_mortar = %s\n" % [_col(pal, b["repl"]), _col(pal, b["mortar"])]
		t += "shader_parameter/pb_lift = %s\nshader_parameter/pb_satur = %s\nshader_parameter/pb_spread = %s\n" % [str(float(b["lift"])), str(float(b["satur"])), str(float(b.get("spread", 1.0)))]
	if k.has("plain"):
		t += "shader_parameter/pb_plain = %s\n" % _col(pal, k["plain"], float(k["lift"]))
		t += "shader_parameter/pb_plain_amount = %s\nshader_parameter/pb_plain_scale = %s\n" % [str(float(k["amount"])), str(float(k["scale"]))]
	return t

static func names_of_kind(kinds: Array) -> Array:
	var out: Array = []
	var ks: Dictionary = GameData.load_data("wear_layers")["wallProc"]["kinds"]
	for n in ks:
		if int(ks[n]["kind"]) in kinds:
			out.append(n)
	return out
