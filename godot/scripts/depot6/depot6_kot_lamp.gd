# The inspection lamp somebody left burning inside the unfinished boiler drum of the kotlarnia (#1276). The lit inside of the drum and the
# points of light in its rivet holes are paint (tools/depot_kot_paint.py, layer "glow"); here is only the bulb itself and ONE small light
# at the open end for what spills out on to the floor: no shadow, a few metres, gone at a distance. Numbers: data/depot6/power_rooms.json
# "LAMPS" (at = the bulb, spill = the light, colour = palette name, near = metres past which the bulb is not drawn). Added by depot6_builder.gd.
extends Node3D

const GameData := preload("res://scripts/game_data.gd")
const Pal := preload("res://scripts/palette.gd")

func _ready() -> void:
	name = "KotLamp"
	var colours := (Pal as GDScript).get_script_constant_map()
	for q: Dictionary in GameData.load_data("depot6/power_rooms").get("LAMPS", []):
		var colour: Color = colours[String(q["colour"])]
		var bulb := MeshInstance3D.new()
		var mesh := SphereMesh.new()  # coarse on purpose: a PS1 bulb
		mesh.radius = float(q["bulb"])
		mesh.height = mesh.radius * 2.4
		mesh.radial_segments = 6
		mesh.rings = 3
		var glass := StandardMaterial3D.new()
		glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		glass.albedo_color = colour.darkened(float(q["dull"]))
		mesh.material = glass
		bulb.mesh = mesh
		bulb.position = _at(q["at"])
		bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bulb.visibility_range_end = float(q["near"])
		add_child(bulb)
		var light := OmniLight3D.new()
		light.position = _at(q["spill"])
		light.light_color = colour
		light.light_energy = float(q["energy"])
		light.light_specular = 0.0
		light.omni_range = float(q["range"])
		light.omni_attenuation = float(q["attenuation"])
		light.shadow_enabled = false
		light.distance_fade_enabled = true
		light.distance_fade_begin = float(q["fadeBegin"])
		light.distance_fade_length = float(q["fadeLength"])
		add_child(light)

static func _at(p: Array) -> Vector3:
	return Vector3(p[0], p[1], p[2])
