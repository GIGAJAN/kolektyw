# The look sample of the seedy station bar (#1123): the corner with the counter. Only to judge the look; the whole bar comes after a person's OK.
# Open it: F9 in the cellar until "Bar (próbka)", or F6 on res://scenes/places/bar_sample.tscn in the editor. No map leads here, nothing is saved here.
# Numbers: data/bar/sample.json. What you see is baked (tools/bake_bar_sample.py, tools/build_bar_sample.gd); this script adds what the data places:
# the bulb, the neon sign's light and flicker, colliders, spawn, and depot 6's fat pixels (the bar will stand there).
extends Node3D

const GameData := preload("res://scripts/game_data.gd")
const RetroPass := preload("res://scripts/retro_pass.gd")
const Neon := preload("res://scripts/bar/bar_neon.gd")
const Pal := preload("res://scripts/palette.gd")

var _cfg: Dictionary

func _enter_tree() -> void:
	# Started straight from the editor: stay here instead of jumping to the place in the save.
	if get_tree().current_scene == null or get_tree().current_scene == self:
		get_node("/root/Places").set("autostart", false)

func _ready() -> void:
	_cfg = GameData.load_data("bar/sample")
	_bulb()
	_neon()
	_colliders()
	_spawn()
	_retro()
	_skip_title()

# The one bare bulb over the counter: weak, warm, and the only light that casts shadows.
func _bulb() -> void:
	var b: Dictionary = _cfg["bulb"]
	var colour := (Pal.new().get_script() as GDScript).get_script_constant_map()[String(b["color"])] as Color
	var light := OmniLight3D.new()
	light.name = "Bulb"
	light.position = Vector3(b["at"][0], b["at"][1], b["at"][2])
	light.light_color = colour
	light.light_energy = float(b["energy"])
	light.omni_range = float(b["range"])
	light.omni_attenuation = float(b["attenuation"])
	light.shadow_enabled = true
	light.shadow_bias = 0.03
	light.shadow_normal_bias = 0.6
	add_child(light)
	var ball := SphereMesh.new()
	ball.radius = 0.032
	ball.height = 0.078
	ball.radial_segments = 8
	ball.rings = 5
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = colour
	var mi := MeshInstance3D.new()
	mi.name = "Glass"
	mi.mesh = ball
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	light.add_child(mi)

func _neon() -> void:
	var sign_ := Neon.new()
	sign_.name = "Neon"
	add_child(sign_)
	sign_.setup(_cfg["neon"], $Look/NeonTiredLit as MeshInstance3D)

func _colliders() -> void:
	var r: Dictionary = _cfg["room"]
	var s := Vector3(r["size"][0], r["size"][1], r["size"][2])
	var t := float(r["wall"])
	_box("FloorBody", Vector3(s.x * 0.5, -t * 0.5, s.z * 0.5), Vector3(s.x + 2.0 * t, t, s.z + 2.0 * t))
	_box("CeilingBody", Vector3(s.x * 0.5, s.y + t * 0.5, s.z * 0.5), Vector3(s.x + 2.0 * t, t, s.z + 2.0 * t))
	_box("WallNorth", Vector3(s.x * 0.5, s.y * 0.5, -t * 0.5), Vector3(s.x + 2.0 * t, s.y, t))
	_box("WallSouth", Vector3(s.x * 0.5, s.y * 0.5, s.z + t * 0.5), Vector3(s.x + 2.0 * t, s.y, t))
	_box("WallWest", Vector3(-t * 0.5, s.y * 0.5, s.z * 0.5), Vector3(t, s.y, s.z))
	_box("WallEast", Vector3(s.x + t * 0.5, s.y * 0.5, s.z * 0.5), Vector3(t, s.y, s.z))
	var c: Dictionary = _cfg["counter"]
	var h := float(c["h"])
	_box("Counter", Vector3((float(c["x"][0]) + float(c["x"][1])) * 0.5, h * 0.5, (float(c["z"][0]) + float(c["z"][1])) * 0.5), Vector3(float(c["x"][1]) - float(c["x"][0]), h, float(c["z"][1]) - float(c["z"][0])))
	var r2: Dictionary = _cfg["radiator"]["body"]
	var lo := Vector3(r2["x"][0], r2["y"][0], r2["z"][0])
	var hi := Vector3(r2["x"][1], r2["y"][1], r2["z"][1])
	_box("Radiator", (lo + hi) * 0.5, hi - lo)
	var q: Dictionary = _cfg["stool"]
	_box("Stool", Vector3(q["at"][0], float(q["h"]) * 0.5, q["at"][1]), Vector3(float(q["r"]) * 2.0, q["h"], float(q["r"]) * 2.0))

func _box(title: String, centre: Vector3, size: Vector3) -> void:
	var s := BoxShape3D.new()
	s.size = size
	var c := CollisionShape3D.new()
	c.shape = s
	var body := StaticBody3D.new()
	body.name = title
	body.position = centre
	body.add_child(c)
	add_child(body)

func _spawn() -> void:
	var s: Dictionary = _cfg["spawn"]
	var t := Transform3D(Basis(Vector3.UP, deg_to_rad(float(s["ry"]))), Vector3(s["at"][0], s["at"][1], s["at"][2]))
	($Spawn as Marker3D).transform = t
	($Player as Node3D).transform = t

# The same fat pixels as depot 6 (data/retro.json gives them by scene name; this scene only borrows that entry).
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
