# The weak warm bulb inside the depot 6 gatehouse (#693): someone is in there. The gatehouse has real window holes and a real doorway, so
# one bulb under a tin shade is enough (one wide spot = one shadow pass; a bare bulb shining all round would need six): walls, table and window bars cut its light into hard shapes on the ground outside
# (the lit station window, station_photo.gd, needs a light picture and a shadow frame because its window is only painted on).
# The porter and the dispatcher in the office have the same bulb.
# Numbers: data/depot6/lamps.json "gatehouse" and "office".
class_name Depot6GatehouseLight
extends RefCounted

const Pal := preload("res://scripts/palette.gd")
const GLOW := "TORCH_BULB@glow"

# Before the zone is finished: wooden bars in the window holes, the bulb, its shade and its cord (looks only, no colliders).
static func props(zone: Depot6Zone, cfg: Dictionary) -> void:
	var t := float(cfg["bar"])
	var col := String(cfg["barColor"])
	for w: Dictionary in cfg["windows"]:
		var a0 := float(w["a"][0])
		var a1 := float(w["a"][1])
		var y0 := float(w["y"][0])
		var y1 := float(w["y"][1])
		var c0 := float(w["c"]) - t * 0.5
		var c1 := c0 + t
		var bar := func(a: float, b: float, ya: float, yb: float) -> void:
			if w["axis"] == "z":
				zone.merge.box(c0, c1, ya, yb, a, b, col)
			else:
				zone.merge.box(a, b, ya, yb, c0, c1, col)
		bar.call(a0, a1, y0, y0 + t)
		bar.call(a0, a1, y1 - t, y1)
		bar.call(a0, a0 + t, y0 + t, y1 - t)
		bar.call(a1 - t, a1, y0 + t, y1 - t)
		var n := int(w["panes"])  # upright bars between the panes, and one bar across at two thirds: the small top pane (fortochka)
		for i in range(1, n):
			var a := lerpf(a0, a1, float(i) / n)
			bar.call(a - t * 0.5, a + t * 0.5, y0 + t, y1 - t)
		var ym := lerpf(y0, y1, 0.68)
		bar.call(a0 + t, a1 - t, ym - t * 0.5, ym + t * 0.5)
	bulb(zone, cfg["at"], float(cfg["ceiling"]))

static func bulb(zone: Depot6Zone, p: Array, ceiling: float) -> void:
	zone.merge.box(p[0] - 0.012, p[0] + 0.012, p[1] + 0.13, ceiling, p[2] - 0.012, p[2] + 0.012, "STEEL_DARK")
	zone.merge.box(p[0] - 0.14, p[0] + 0.14, p[1] + 0.09, p[1] + 0.13, p[2] - 0.14, p[2] + 0.14, "STEEL_DARK")  # tin shade: why the top of the walls stays dark
	zone.merge.box(p[0] - 0.035, p[0] + 0.035, p[1] + 0.02, p[1] + 0.09, p[2] - 0.035, p[2] + 0.035, GLOW)

# The warm windows of the office seen from outside, before its zone is finished.
static func glow(zone: Depot6Zone, w: Dictionary) -> void:
	var key := "layer:office_lit"
	if not Depot6Merge._materials.has(key):
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/lit_window.gdshader")
		m.set_shader_parameter("wall", load("res://textures/photo/hall_plaster_base.png"))
		m.set_shader_parameter("masks", load("res://textures/photo/wall_masks.png"))
		m.set_shader_parameter("bulb", Pal.TORCH_BULB)
		m.set_shader_parameter("strength", float(w["strength"]))
		m.set_shader_parameter("top", float(w["y"][1]))
		m.set_shader_parameter("tall", float(w["y"][1]) - float(w["y"][0]))
		m.set_shader_parameter("near_m", float(w["near"]))
		m.set_shader_parameter("far_m", float(w["far"]))
		Depot6Merge._materials[key] = m
	var h := float(w["w"]) * 0.5
	var z := float(w["z"])
	var y0 := float(w["y"][0])
	var y1 := float(w["y"][1])
	for x: float in w["x"]:
		zone.merge.quad(Vector3(x - h, y0, z), Vector3(x + h, y0, z), Vector3(x + h, y1, z), Vector3(x - h, y1, z), Vector3(0, 0, 1), key)

# After: the light itself, just under the bulb.
static func build(parent: Node3D, cfg: Dictionary, p: Array = cfg["at"], tag := "gatehouse") -> SpotLight3D:
	var l := SpotLight3D.new()
	l.name = "%sLight" % tag.capitalize()
	l.set_meta(tag, true)
	l.light_color = Pal.TORCH_BULB
	l.light_energy = float(cfg["energy"])
	l.spot_range = float(cfg["range"])
	l.spot_attenuation = float(cfg["attenuation"])
	l.spot_angle = float(cfg["angle"])
	l.spot_angle_attenuation = float(cfg["angleAttenuation"])
	l.shadow_enabled = true
	l.shadow_blur = 0.0
	l.shadow_bias = float(cfg.get("shadowBias", l.shadow_bias))
	l.shadow_normal_bias = float(cfg.get("shadowNormalBias", l.shadow_normal_bias))
	l.light_size = 0.0
	l.distance_fade_enabled = true
	l.distance_fade_begin = float(cfg["fadeBegin"])
	l.distance_fade_length = float(cfg["fadeLength"])
	parent.add_child(l)
	l.global_position = Vector3(p[0], p[1], p[2])
	l.rotation_degrees = Vector3(-90, 0, 0)  # straight down
	return l
