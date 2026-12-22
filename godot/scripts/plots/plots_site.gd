# The allotment garden (#828, stage 2 of the new base #825): the whole site. Mud, plots, paths, fence, gate, sheds, well, the dark wood round it.
# Open it: F9 in the game (data/samples.json), `godot --path godot res://scenes/places/plots.tscn`, or F6 on the scene in the editor.
# No map leads here yet (#829). Numbers: data/plots/site.json. The look is baked (tools/bake_plots_site.py, tools/build_plots_site.gd); this
# script adds what the data places: colliders, the one weak lamp by the gate, the wood, the moon, the spawn, and depot 6's fat pixels.
extends Node3D

const GameData := preload("res://scripts/game_data.gd")
const Pal := preload("res://scripts/palette.gd")
const RetroPass := preload("res://scripts/retro_pass.gd")

var _cfg: Dictionary

func _enter_tree() -> void:
	# Started straight from the editor: stay here instead of jumping to the place in the save.
	if get_tree().current_scene == null or get_tree().current_scene == self:
		get_node("/root/Places").set("autostart", false)

func _ready() -> void:
	_cfg = GameData.load_data("plots/site")
	_body("GroundBody", _box(Vector3(110, 1, 110)), Transform3D(Basis.IDENTITY, Vector3(0, -0.5, 0)))
	_fence()
	_things()
	LampPost.build(self, _cfg["lamp"])
	_night()
	DarkEdge.build(self, _cfg["edge"], ($WorldEnvironment as WorldEnvironment).environment)
	_spawn()
	_moon()
	_glow()
	_retro()
	_skip_title()

# Four walls on the line of the wire, higher than anybody jumps from a barrel or a compost heap; the closed gate is part of the south one.
func _fence() -> void:
	var f: Dictionary = _cfg["fence"]
	var half := Vector2(f["half"][0], f["half"][1])
	var h := float(f["body"])
	for s: float in [-1.0, 1.0]:
		_body("FenceSouth" if s > 0.0 else "FenceNorth", _box(Vector3(half.x * 2.0 + 0.6, h, 0.6)), Transform3D(Basis.IDENTITY, Vector3(0, h * 0.5, s * (half.y + 0.1))))
		_body("FenceEast" if s > 0.0 else "FenceWest", _box(Vector3(0.6, h, half.y * 2.0 + 0.6)), Transform3D(Basis.IDENTITY, Vector3(s * (half.x + 0.1), h * 0.5, 0)))

func _things() -> void:
	var i := 0
	for t: Dictionary in _cfg["things"]:
		if not t.has("body"):
			continue
		var b: Dictionary = t["body"]
		var off: Array = b.get("off", [0.0, 0.0])
		var tilt: Array = b.get("tilt", [0.0, 0.0])
		var at := Transform3D(Basis(Vector3.UP, deg_to_rad(float(t.get("ry", 0.0)))) * Basis(Vector3.RIGHT, deg_to_rad(float(tilt[0]))) * Basis(Vector3.BACK, deg_to_rad(float(tilt[1]))), Vector3(t["at"][0], 0, t["at"][1]))
		at = at * Transform3D(Basis(Vector3.UP, deg_to_rad(float(b.get("ry", 0.0)))), Vector3(off[0], 0, off[1]))
		var shape: Shape3D
		var h: float
		if b.has("box"):
			h = float(b["box"][1])
			shape = _box(Vector3(b["box"][0], h, b["box"][2]))
		else:
			h = float(b["post"][1])
			shape = CylinderShape3D.new()
			(shape as CylinderShape3D).radius = float(b["post"][0])
			(shape as CylinderShape3D).height = h
		_body("Thing%d_%s" % [i, t.get("piece", t["set"])], shape, at * Transform3D(Basis.IDENTITY, Vector3(0, h * 0.5, 0)))
		i += 1

func _box(size: Vector3) -> BoxShape3D:
	var s := BoxShape3D.new()
	s.size = size
	return s

func _body(title: String, shape: Shape3D, at: Transform3D) -> void:
	var c := CollisionShape3D.new()
	c.shape = shape
	var body := StaticBody3D.new()
	body.name = title
	body.transform = at
	body.add_child(c)
	add_child(body)

func _spawn() -> void:
	var s: Dictionary = _cfg["spawn"]
	var t := Transform3D(Basis(Vector3.UP, deg_to_rad(float(s["ry"]))), Vector3(s["at"][0], s["at"][1], s["at"][2]))
	($Spawn as Marker3D).transform = t
	($Player as Node3D).transform = t

func _color(title: String) -> Color:
	return (Pal as GDScript).get_script_constant_map()[title]

# This place only (#949): a little more cold light from the open sky than over depot 6, so that you can find your way without the torch.
func _night() -> void:
	var n: Dictionary = _cfg["night"]
	var env := ($WorldEnvironment as WorldEnvironment).environment
	env.ambient_light_color = _color(n["sky"]["color"])
	env.ambient_light_energy = float(n["sky"]["energy"])
	env.fog_light_color = _color(n["fog"]["color"]) * float(n["fog"]["share"])
	env.fog_depth_begin = float(n["fog"]["begin"])

# A town far away behind the wood and the chimney: a dull stain low in the sky. It is only seen, it lights nothing.
func _glow() -> void:
	var g: Dictionary = _cfg["night"]["glow"]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in 17:
		var a := deg_to_rad(float(g["yaw"]) + (i / 16.0 - 0.5) * float(g["wide"]))
		for top in 2:
			st.set_uv(Vector2(i / 16.0, 1.0 - top))
			st.add_vertex(Vector3(-sin(a) * float(g["away"]), float(g["high"]) * top, -cos(a) * float(g["away"])))
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/plots_glow.gdshader")
	mat.set_shader_parameter("color", _color(g["color"]))
	mat.set_shader_parameter("strength", float(g["strength"]))
	var mi := MeshInstance3D.new()
	mi.name = "FarGlow"
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

# The same moon as over depot 6, standing where it stood in the accepted sample.
func _moon() -> void:
	Depot6Moon.apply(self)
	var m: Dictionary = _cfg["moon"]
	var yaw := deg_to_rad(float(m["yaw"]))
	var up := deg_to_rad(float(m["height"]))
	var to := Vector3(-sin(yaw) * cos(up), sin(up), -cos(yaw) * cos(up))
	($Moon as Node3D).basis = Basis.looking_at(-to)
	($Moon as DirectionalLight3D).light_energy *= float(_cfg["night"]["moon"])
	(($WorldEnvironment as WorldEnvironment).environment.sky.sky_material as ShaderMaterial).set_shader_parameter("moon_dir", to)

# Depot 6's pixel size and colour steps (data/retro.json gives them by scene name; this scene borrows that entry).
func _retro() -> void:
	var r := RetroPass.new()
	r.name = "RetroPass"
	add_child(r)
	var cfg := RetroPass.for_place(GameData.load_data("retro")["RETRO"], "depot6")
	r.set("_cfg", cfg)
	var mat := r.get("_mat") as ShaderMaterial
	mat.set_shader_parameter("levels", float(cfg["levels"]))
	mat.set_shader_parameter("strength", float(cfg["dither"]))
	r.call("_apply")

# The title comes up over whatever scene was started; until a map leads here it is only in the way.
func _skip_title() -> void:
	var menu := get_node_or_null("/root/Menu")
	if menu == null or DisplayServer.get_name() == "headless" or get_tree().current_scene != self:
		return
	while menu.get("_mode") != "title":
		await get_tree().process_frame
	menu.call("_close")
