# Uniform lines of the procedural wall base (#616) for the wall_wear materials: written by tools/bake_js_bricks.gd and
# tools/bake_js_walls.gd from data/wear_layers.json "wallProc". Colours are Palette names; lift/satur keep the old tile average.
class_name WallProc
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")

static func _col(pal: Dictionary, name: String) -> String:
	var c: Color = pal[name]
	return "Color(%f, %f, %f, 1)" % [c.r, c.g, c.b]

# `brick` = key in wallProc.brick whose colours draw the bricks (also under plaster flakes); `plain` = key in wallProc.plain or "".
static func lines(brick: String, plain: String) -> String:
	var wp: Dictionary = GameData.load_data("wear_layers")["wallProc"]
	if not bool(wp.get("enabled", 0)):
		return ""
	var pal := (Palette.new().get_script() as GDScript).get_script_constant_map()
	var b: Dictionary = wp["brick"][brick]
	var t := "shader_parameter/proc = 1.0\n"
	var cs: Array = b["colors"]
	for i in 4:
		t += "shader_parameter/pb_c%d = %s\n" % [i, _col(pal, cs[i])]
	t += "shader_parameter/pb_mortar = %s\n" % _col(pal, b["mortar"])
	t += "shader_parameter/pb_lift = %s\nshader_parameter/pb_satur = %s\n" % [str(float(b["lift"])), str(float(b["satur"]))]
	t += "shader_parameter/pb_spread = %s\n" % str(float(b.get("spread", 1.0)))
	t += "shader_parameter/pb_header_every = %s\nshader_parameter/pb_chip = %s\n" % [str(float(b["headerEvery"])), str(float(b["chip"]))]
	if plain != "":
		var p: Dictionary = wp["plain"][plain]
		var c: Color = pal[p["color"]]
		var k := float(p["lift"])
		t += "shader_parameter/pb_plain = Color(%f, %f, %f, 1)\n" % [c.r * k, c.g * k, c.b * k]
		t += "shader_parameter/pb_plain_amount = %s\nshader_parameter/pb_plain_scale = %s\n" % [str(float(p["amount"])), str(float(p["scale"]))]
	return t
