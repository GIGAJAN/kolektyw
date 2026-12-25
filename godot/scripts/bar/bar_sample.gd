# The look sample of the seedy station bar (#1123): the whole bar hall, closed for the night and empty. Only to judge the look; guests and the barman come later (their places: data/bar/sample.json "seats").
# Open it: F9 in the cellar until "Bar (próbka)", or F6 on res://scenes/places/bar_sample.tscn in the editor. No map leads here, nothing is saved here.
# Numbers: data/bar/sample.json. What you see is baked (tools/bake_bar_sample.py, tools/build_bar_sample.gd); this script adds what the data places:
# the two lamps, the neon sign's light and flicker, colliders, spawn, and depot 6's fat pixels (the bar will stand there).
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
	_lamp()
	_wash()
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
	light.add_child(_glowing(colour))

# The second lamp, over the tables: weaker, no shadow. A wide cone, because its enamel shade keeps the ceiling dark.
func _lamp() -> void:
	_cone("Lamp", _cfg["lamp"], false)

func _cone(title: String, b: Dictionary, shadow: bool) -> SpotLight3D:
	var colour := (Pal.new().get_script() as GDScript).get_script_constant_map()[String(b["color"])] as Color
	var light := SpotLight3D.new()
	light.name = title
	light.position = Vector3(b["at"][0], b["at"][1], b["at"][2])
	light.rotation = Vector3(-PI * 0.5, 0.0, 0.0)
	light.light_color = colour
	light.light_energy = float(b["energy"])
	light.light_specular = 0.0
	light.spot_range = float(b["range"])
	light.spot_attenuation = float(b["attenuation"])
	light.spot_angle = float(b["angle"])
	light.spot_angle_attenuation = float(b["edge"])
	light.shadow_enabled = shadow
	add_child(light)
	light.add_child(_glowing(colour.darkened(0.12)))
	return light

# The bulbs' light come back off the walls at the window end, without a lamp of its own: without it the net curtains drown in the dark.
func _wash() -> void:
	var b: Dictionary = _cfg["wash"]
	var light := OmniLight3D.new()
	light.name = "Wash"
	light.position = Vector3(b["at"][0], b["at"][1], b["at"][2])
	light.light_color = (Pal.new().get_script() as GDScript).get_script_constant_map()[String(b["color"])] as Color
	light.light_energy = float(b["energy"])
	light.light_specular = 0.0
	light.omni_range = float(b["range"])
	light.omni_attenuation = float(b["attenuation"])
	light.shadow_enabled = false
	add_child(light)

func _glowing(colour: Color) -> MeshInstance3D:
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
	return mi

func _neon() -> void:
	var sign_ := Neon.new()
	sign_.name = "Neon"
	add_child(sign_)
	sign_.setup(_cfg["neon"], $Look/NeonTiredLit as MeshInstance3D)

func _colliders() -> void:
	_shell()
	_furniture()

func _shell() -> void:
	var r: Dictionary = _cfg["room"]
	var t := float(r["wall"])
	var x := [float(r["x"][0]), float(r["x"][1])]
	var z := [float(r["z"][0]), float(r["z"][1])]
	var h := [0.0, float(r["body_h"])]
	var wide := [x[0] - t, x[1] + t]
	_span("FloorBody", wide, [-t, 0.0], [z[0] - t, z[1] + t])
	_slab("CeilingBody", wide, [z[0] - t, z[1] + t], float(r["h"]) - t * float(r["rise"]), float(r["rise"]), t)
	_span("WallNorth", wide, h, [z[0] - t, z[0]])
	_span("WallSouth", wide, h, [z[1], z[1] + t])  # the window and the closed door are part of it
	_span("WallWest", [x[0] - t, x[0]], h, z)
	_span("WallEast", [x[1], x[1] + t], h, z)

func _furniture() -> void:
	var c: Dictionary = _cfg["counter"]
	_span("Counter", c["x"], [0.0, c["h"]], c["z"])
	_span("Radiator", _cfg["radiator"]["body"]["x"], _cfg["radiator"]["body"]["y"], _cfg["radiator"]["body"]["z"])
	for title: String in ["Fridge", "Partition"]:  # nobody gets behind the counter on this side
		var q: Dictionary = _cfg[title.to_lower()]
		_span(title, q["x"], [0.0, q["h"]], q["z"])
	var s: Dictionary = _cfg["stool"]
	_stand("Stool", s["at"], float(s["r"]) * 2.0, float(s["h"]))
	var body: Dictionary = _cfg["furniture"]
	var tables := _cfg["tables"] as Array
	for i in tables.size():
		_stand("Table%d" % (i + 1), tables[i]["at"], float(body["table"][0]), float(tables[i].get("body_h", body["table"][1])))
	var n := 0
	for q: Dictionary in _cfg["chairs"]:
		if q.has("x"):  # not the ones put up on a table
			n += 1
			_stand("Chair%d" % n, [q["x"], q["z"]], float(body["chair"][0]), float(body["chair"][1]))

# One box tilted like the roof: its underside is at `low` where z begins and climbs by `rise` per metre.
func _slab(title: String, x: Array, z: Array, low: float, rise: float, thick: float) -> void:
	var tilt := atan(rise)
	var deep := float(z[1]) - float(z[0])
	var under := Vector3((x[0] + x[1]) * 0.5, low + rise * deep * 0.5, (z[0] + z[1]) * 0.5)
	_box(title, under + Vector3(0, cos(tilt), -sin(tilt)) * thick * 0.5, Vector3(x[1] - x[0], thick, deep / cos(tilt)))
	(get_node(title) as Node3D).rotation.x = -tilt

func _span(title: String, x: Array, y: Array, z: Array) -> void:
	var lo := Vector3(x[0], y[0], z[0])
	var hi := Vector3(x[1], y[1], z[1])
	_box(title, (lo + hi) * 0.5, hi - lo)

# A square box standing on the floor; furniture is never turned here, only in the picture.
func _stand(title: String, at: Array, side: float, height: float) -> void:
	_box(title, Vector3(at[0], height * 0.5, at[1]), Vector3(side, height, side))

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
	_stand_at(_cfg["spawn"])

func _stand_at(s: Dictionary) -> void:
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
