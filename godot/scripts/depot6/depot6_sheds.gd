# Depot 6 sheet-metal garages and concrete fences (#555): their own procedural wear shader (shaders/shed_wear.gdshader), no tile texture.
# Only the garage walls and the fence code ask for these keys; the generic "rust" / "fence" / "concrete" colours (gutters, barrels,
# wagons...) keep their old materials. Numbers: data/depot6/sheds.json. Wood sheds do not exist in depot 6 (junk-pile crates are props).
class_name Depot6Sheds
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const KINDS := {"sheet": "RUST", "fence": "FENCE_GREY", "post": "CONCRETE"}  # key -> base palette colour

const OP_COLORS := {"op_soot_col": "SOOT", "op_damp_col": "MOSS", "op_rust_col": "RUST", "op_cement_col": "CONCRETE_LIGHT", "op_paint_col": "PAINT_GREEN_FADED", "op_dust_col": "FENCE_GREY", "op_oil_col": "SOOT"}

static var _mats := {}  # kind -> shared ShaderMaterial

static func key(kind: String) -> String:
	return "shed:" + kind

# Tell the merge which object the next shapes belong to: its footprint, its top height and (garages) the door side.
static func aim(zone: Depot6Zone, x0: float, z0: float, x1: float, z1: float, top: float, door_side := 0.0) -> void:
	zone.merge.roof_rect = Vector4(minf(x0, x1), minf(z0, z1), maxf(x0, x1), maxf(z0, z1))
	zone.merge.roof_y = Vector2(top, door_side)
	zone.merge.aim_object(Vector3(minf(x0, x1), 0.0, minf(z0, z1)), Vector3(maxf(x0, x1), top, maxf(z0, z1)))  # whole-shed frame (#616)

# +1 when the garage door gap is in the north wall, -1 south, 0 none (shells.json garageDoor.side by id prefix).
static func door_side(id: String, cfg: Dictionary) -> float:
	var best := ""
	for k in cfg["garageDoor"]["side"]:
		if id.begins_with(k) and k.length() > best.length():
			best = k
	if best == "":
		return 0.0
	return 1.0 if cfg["garageDoor"]["side"][best] == "N" else -1.0

static func material(kind: String) -> ShaderMaterial:
	if not _mats.has(kind):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/shed_wear.gdshader") as Shader
		var pal: Dictionary = (Palette.new().get_script() as GDScript).get_script_constant_map()
		m.set_shader_parameter("kind", 0.0 if kind == "sheet" else 1.0)
		m.set_shader_parameter("c_base", pal[KINDS[kind]])
		m.set_shader_parameter("c_steel", pal["STEEL_DARK"])
		m.set_shader_parameter("c_paint", pal["PAINT_GREEN_FADED"])
		m.set_shader_parameter("c_rust", pal["RUST"])
		m.set_shader_parameter("c_rust_bright", pal["RUST_BRIGHT"])
		m.set_shader_parameter("c_moss", pal["MOSS"])
		m.set_shader_parameter("c_dirt", pal["DIRT"])
		m.set_shader_parameter("c_oxide", pal["OXIDE_RED"])
		for oc in OP_COLORS:  # the shared obj_proc layer colours (palette names)
			m.set_shader_parameter(oc, pal[OP_COLORS[oc]])
		var d: Dictionary = GameData.load_data("depot6/sheds")
		for k in d["shader"]:
			if not String(k).begins_with("_"):
				var v: Variant = d["shader"][k]
				m.set_shader_parameter(k, int(v) if k == "op_patch_n" else v)
		if kind != "sheet": # concrete has no bricks: its stains must not step along courses (#616)
			for k in d["fence"]:
				if not String(k).begins_with("_"):
					m.set_shader_parameter(k, d["fence"][k])
		_mats[kind] = m
	return _mats[kind]
