# Depot 6 sheet-metal garages (#555: shaders/shed_wear.gdshader, procedural) and concrete fences (#692: shaders/fence_photo.gdshader, photos).
# Only the garage walls and the fence code ask for these keys; the generic "rust" / "fence" / "concrete" colours (gutters, barrels,
# wagons...) keep their old materials. Numbers: data/depot6/sheds.json. Wood sheds do not exist in depot 6 (junk-pile crates are props).
class_name Depot6Sheds
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")

# The fence and its posts (#692): concrete from our own photos in seven states, the order of the numbers in shaders/fence_photo.gdshader.
const FENCE_TEX := "res://textures/photo/fence_%s.png"
const FENCE_STATES := ["clean", "grime1", "grime2", "damp", "moss", "rust", "bare"]

static var _mats := {}  # kind -> shared ShaderMaterial

static func key(kind: String) -> String:
	return "shed:" + kind

# Tell the merge which object the next shapes belong to: its footprint, its top height and (garages) the door side.
static func aim(zone: Depot6Zone, x0: float, z0: float, x1: float, z1: float, top: float, door_side := 0.0) -> void:
	zone.merge.roof_rect = Vector4(minf(x0, x1), minf(z0, z1), maxf(x0, x1), maxf(z0, z1))
	zone.merge.roof_y = Vector2(top, door_side)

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
	if not _mats.has(kind) and kind != "sheet":
		_mats[kind] = _fence_material(kind)
	if not _mats.has(kind):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/shed_wear.gdshader") as Shader
		var pal: Dictionary = (Palette.new().get_script() as GDScript).get_script_constant_map()
		m.set_shader_parameter("kind", 0.0)
		m.set_shader_parameter("c_base", pal["RUST"])
		m.set_shader_parameter("c_steel", pal["STEEL_DARK"])
		m.set_shader_parameter("c_paint", pal["PAINT_GREEN_FADED"])
		m.set_shader_parameter("c_rust", pal["RUST"])
		m.set_shader_parameter("c_rust_bright", pal["RUST_BRIGHT"])
		var d: Dictionary = GameData.load_data("depot6/sheds")
		for k in d["shader"]:
			if not String(k).begins_with("_"):
				m.set_shader_parameter(k, d["shader"][k])
		_mats[kind] = m
	return _mats[kind]

static func _fence_material(kind: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/fence_photo.gdshader") as Shader
	var pics: Array[Image] = []
	for n in FENCE_STATES:
		pics.append((load(FENCE_TEX % n) as Texture2D).get_image())
	var stack := Texture2DArray.new()
	stack.create_from_images(pics)
	m.set_shader_parameter("pics", stack)
	m.set_shader_parameter("masks", load(Depot6GroundMap.TEX % "masks"))
	m.set_shader_parameter("post", kind == "post")
	var d: Dictionary = GameData.load_data("depot6/sheds")["fencePhoto"]
	for k in d:
		if not String(k).begins_with("_"):
			m.set_shader_parameter(k, float(d[k]))
	return m
