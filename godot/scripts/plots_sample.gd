# The allotment sample (#827, first piece of the new base #825): one shed, 5 m of wire fence, mud with a dead tree. Only to judge the look.
# Open it: `godot --path godot res://scenes/places/plots_sample.tscn`, or F6 on the scene in the editor. No map leads here and nothing is
# saved here. Numbers: data/plots/sample.json. The look is baked (tools/bake_plots_sample.py, tools/build_plots_sample.gd); this
# script adds what the data places: the one warm lamp, the colliders, the spawn, and depot 6's fat pixels.
extends Node3D

const GameData := preload("res://scripts/game_data.gd")
const PaletteScript := preload("res://scripts/palette.gd")
const RetroPass := preload("res://scripts/retro_pass.gd")

var _cfg: Dictionary

func _enter_tree() -> void:
	# Started straight from the editor: stay here instead of jumping to the place in the save.
	if get_tree().current_scene == null or get_tree().current_scene == self:
		get_node("/root/Places").set("autostart", false)

func _ready() -> void:
	_cfg = GameData.load_data("plots/sample")
	_shed()
	_fence()
	_box("GroundBody", Vector3(110, 1, 110), Transform3D(Basis.IDENTITY, Vector3(0, -0.5, 0)))
	var t := _cfg["tree"] as Dictionary
	_post("TreeBody", Vector3(t["at"][0], 0, t["at"][1]), float(t["r"]) * 1.1, 2.2)
	var b := _cfg["bathtub"] as Dictionary
	var s := b["size"] as Array
	var turned := Basis(Vector3.UP, deg_to_rad(float(b["ry"])))
	_box("BathtubBody", Vector3(s[0], s[1], s[2] + 0.18), Transform3D(turned, Vector3(b["at"][0], s[1] * 0.5, b["at"][1]) + turned.z * 0.12))
	_spawn()
	_moon()
	_retro()
	_skip_title()

func _shed() -> void:
	var s := _cfg["shed"] as Dictionary
	var at := Transform3D(Basis(Vector3.UP, deg_to_rad(float(s["ry"]))), Vector3(s["at"][0], 0, s["at"][1]))
	var w := float(s["size"][0])
	var d := float(s["size"][1])
	_box("ShedBody", Vector3(w + 0.06, 2.6, d + 0.06), at * Transform3D(Basis.IDENTITY, Vector3(0, 1.3, 0)))
	var b := s["barrel"] as Dictionary
	_post("BarrelBody", at * Vector3(b["x"], 0, b["z"]), b["r"], b["h"])
	var l := s["lamp"] as Dictionary
	var o := OmniLight3D.new()
	o.name = "DoorLamp"
	var e := _cfg["light"] as Dictionary
	o.light_color = PaletteScript.TORCH_BULB
	o.light_energy = float(e["energy"])
	o.omni_range = float(e["range"])
	o.omni_attenuation = float(e["attenuation"])
	o.shadow_enabled = true
	o.shadow_blur = 0.0
	o.position = at * Vector3(l["x"], float(l["y"]) - float(e["drop"]), d * 0.5 + 0.02 + float(l["out"]))
	add_child(o)
	var bulb := MeshInstance3D.new()
	bulb.name = "Bulb"
	var m := SphereMesh.new()
	m.radius = 0.032
	m.height = 0.075
	m.radial_segments = 6
	m.rings = 3
	bulb.mesh = m
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = PaletteScript.TORCH_BULB
	bulb.material_override = glow
	bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bulb.position = o.position
	add_child(bulb)

# One upright box per span: high enough that nobody jumps it; the hole near the ground is only seen in this sample.
func _fence() -> void:
	var posts := _cfg["fence"]["posts"] as Array
	for i in posts.size() - 1:
		var a := Vector3(posts[i]["at"][0], 0, posts[i]["at"][1])
		var b := Vector3(posts[i + 1]["at"][0], 0, posts[i + 1]["at"][1])
		var x := (b - a).normalized()
		_box("FenceBody%d" % i, Vector3(a.distance_to(b) + 0.1, 2.2, 0.22), Transform3D(Basis(x, Vector3.UP, x.cross(Vector3.UP)), (a + b) * 0.5 + Vector3(0, 1.1, 0.06)))

func _box(n: String, size: Vector3, at: Transform3D) -> void:
	var s := BoxShape3D.new()
	s.size = size
	_body(n, s, at)

func _post(n: String, foot: Vector3, r: float, h: float) -> void:
	var s := CylinderShape3D.new()
	s.radius = r
	s.height = h
	_body(n, s, Transform3D(Basis.IDENTITY, foot + Vector3(0, h * 0.5, 0)))

func _body(n: String, shape: Shape3D, at: Transform3D) -> void:
	var c := CollisionShape3D.new()
	c.shape = shape
	var body := StaticBody3D.new()
	body.name = n
	body.transform = at
	body.add_child(c)
	add_child(body)

func _spawn() -> void:
	var s := _cfg["spawn"] as Dictionary
	var t := Transform3D(Basis(Vector3.UP, deg_to_rad(float(s["ry"]))), Vector3(s["at"][0], s["at"][1], s["at"][2]))
	($Spawn as Marker3D).transform = t
	($Player as Node3D).transform = t

# The same moon as over depot 6, standing where it rakes the long wall and the fence.
func _moon() -> void:
	Depot6Moon.apply(self)
	var m := _cfg["moon"] as Dictionary
	var yaw := deg_to_rad(float(m["yaw"]))
	var up := deg_to_rad(float(m["height"]))
	var to := Vector3(-sin(yaw) * cos(up), sin(up), -cos(yaw) * cos(up))
	($Moon as Node3D).basis = Basis.looking_at(-to)
	var sky := ($WorldEnvironment as WorldEnvironment).environment.sky.sky_material as ShaderMaterial
	sky.set_shader_parameter("moon_dir", to)

# Depot 6's pixel size and colour steps, so the sample looks as it will in play (retro.json is not touched for a sample).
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

# The title comes up over whatever scene was started; for the sample it is only in the way.
func _skip_title() -> void:
	var menu := get_node_or_null("/root/Menu")
	if menu == null or DisplayServer.get_name() == "headless" or get_tree().current_scene != self:
		return
	while menu.get("_mode") != "title":
		await get_tree().process_frame
	menu.call("_close")
