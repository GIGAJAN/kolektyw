# The light over the allotments by the game clock (#979): the night is exactly what site.json "night" says, the day is brighter and grey,
# the evening glows in the west, nothing jumps from one minute to the next, the lamps burn from dusk to dawn only, a sleep till
# morning leaves daylight outside, and a second visit at night finds the same night.
#   godot --headless --path godot -s res://test/plots_daylight_test.gd        prints "PLOTS_DAYLIGHT OK"
extends SceneTree

const Pal := preload("res://scripts/palette.gd")

var _bad := 0
var _gs: Node
var _site: Node3D
var _light: Node

func _initialize() -> void:
	_run()

func _check(ok: bool, what: String) -> void:
	if not ok:
		_bad += 1
		print("PLOTS_DAYLIGHT FAIL: " + what)

func _go() -> void:
	if _site != null:
		_site.free()
	_site = (load("res://scenes/places/plots.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(_site)
	_light = _site.get_node("Daylight")
	await process_frame

func _at(hour: float) -> void:
	_gs.state["minutes"] = hour * 60.0
	await create_timer(0.4).timeout

func _env() -> Environment:
	return (_site.get_node("WorldEnvironment") as WorldEnvironment).environment

# How much light falls on the ground from the whole sky and from the one directional light.
func _ground() -> float:
	var sun := _site.get_node("Moon") as DirectionalLight3D
	return _env().ambient_light_energy * _env().ambient_light_color.srgb_to_linear().get_luminance() + sun.light_energy * sun.light_color.srgb_to_linear().get_luminance() * sun.basis.z.y

func _run() -> void:
	root.get_node("Places").set("autostart", false)
	root.get_node("WorldClock").set_process(false)
	_gs = root.get_node("GameState")
	_gs.reset_state()
	_gs.state["minutes"] = 13.0 * 60.0
	await process_frame
	await _go()
	var cfg: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/plots/site.json"))
	await _day(cfg)
	await _night(cfg)
	await _lamps()
	_smooth()
	await _at(13.0)  # leave by day, come back at night: nothing of the day may stay in the scene's own sky and fog
	_gs.state["minutes"] = 23.0 * 60.0
	await _go()
	await _night(cfg)
	await _sleep()
	print("PLOTS_DAYLIGHT %s" % ("OK" if _bad == 0 else "FAIL"))
	quit(0 if _bad == 0 else 1)

func _day(cfg: Dictionary) -> void:
	var seen := {}
	for h: float in [3.0, 6.0, 13.0, 19.0, 23.0]:
		await _at(h)
		seen[h] = [_ground(), _env().fog_light_color.srgb_to_linear().get_luminance(), _light.now["sky_horizon"].srgb_to_linear().get_luminance()]
		print("PLOTS_DAYLIGHT: %02d:00 ground %.4f, fog %.4f, sky %.4f" % [int(h), seen[h][0], seen[h][1], seen[h][2]])
	var margin: Dictionary = cfg["daylight"]["day_over_night"]
	for i in 3:
		var least := float(margin[["ground", "fog", "sky"][i]])
		_check(seen[13.0][i] >= seen[23.0][i] * least, "13:00 is only %.1f times as bright as 23:00 (%s), at least %.1f" % [seen[13.0][i] / seen[23.0][i], ["ground", "fog", "sky"][i], least])
	_check(seen[13.0][0] > seen[6.0][0] and seen[6.0][0] > seen[3.0][0] and seen[13.0][0] > seen[19.0][0], "the day is not the brightest: %s" % [seen])
	await _at(13.0)
	for k: String in ["sky_top", "sky_horizon", "fog", "ambient", "sun"]:
		_check((_light.now[k] as Color).s < 0.15, "%s is no grey by day: %s" % [k, _light.now[k]])
	_check(not (_site.get_node("FarGlow") as Node3D).visible, "the town glows by day")
	await _at(18.5)
	var glow := _site.get_node("FarGlow") as MeshInstance3D
	_check(glow.visible and _light.now["glow_yaw"] > 60.0 and _light.now["glow_yaw"] < 120.0, "no light in the west at dusk")

# The accepted night (#949): every number as site.json "night" and depot 6's moon give it.
func _night(cfg: Dictionary) -> void:
	await _at(23.0)
	var n: Dictionary = cfg["night"]
	var pal := (Pal as GDScript).get_script_constant_map()
	var env := _env()
	_check(env.ambient_light_color == pal[n["sky"]["color"]] and is_equal_approx(env.ambient_light_energy, n["sky"]["energy"]), "the night's light from the sky changed")
	_check(env.fog_light_color.is_equal_approx(pal[n["fog"]["color"]] * float(n["fog"]["share"])) and is_equal_approx(env.fog_depth_begin, n["fog"]["begin"]) and is_equal_approx(env.fog_depth_end, 48.6875), "the night's fog changed")
	var sun := _site.get_node("Moon") as DirectionalLight3D
	var yaw := deg_to_rad(float(cfg["moon"]["yaw"]))
	var up := deg_to_rad(float(cfg["moon"]["height"]))
	_check(is_equal_approx(sun.light_energy, float(Depot6Moon.numbers()["energy"]) * float(n["moon"])) and sun.light_color == pal[Depot6Moon.numbers()["color"]] and is_equal_approx(sun.shadow_opacity, 1.0)
		and sun.basis.z.is_equal_approx(Vector3(-sin(yaw) * cos(up), sin(up), -cos(yaw) * cos(up))), "the moonlight changed")
	var sky := env.sky.sky_material as ShaderMaterial
	_check((sky.get_shader_parameter("top") as Color).is_equal_approx(Color(0.08235294, 0.101960786, 0.13725491)) and (sky.get_shader_parameter("horizon") as Color).is_equal_approx(Color(0.13725491, 0.16470589, 0.17254902))
		and is_equal_approx(sky.get_shader_parameter("cloud"), 0.6) and is_equal_approx(sky.get_shader_parameter("stars"), 0.43) and is_equal_approx(sky.get_shader_parameter("moon_vis"), Depot6Moon.numbers()["disc"]["vis"]), "the night sky changed")
	var glow := _site.get_node("FarGlow") as MeshInstance3D
	_check(glow.visible and glow.transform.is_equal_approx(Transform3D.IDENTITY) and is_equal_approx((glow.material_override as ShaderMaterial).get_shader_parameter("strength"), n["glow"]["strength"]), "the far glow changed at night")
	var wood := (_site.get_node("DarkEdge/Wood") as MeshInstance3D).material_override as ShaderMaterial
	_check((wood.get_shader_parameter("fog_color") as Color).is_equal_approx(env.fog_light_color) and is_equal_approx(wood.get_shader_parameter("tone_spread"), cfg["edge"]["shader"]["tone_spread"]), "the wood changed at night")

func _lamps() -> void:
	var tower := _site.get_node("ElevatorSite")
	for stage: int in [0, 6]:
		tower.call("set_stage", stage)
		for h: float in [0.0, 5.5, 8.0, 13.0, 17.0, 18.0, 23.5]:
			await _at(h)
			var on := h < 7.0 or h > 17.0
			for l: Light3D in [_site.get_node("LampPost/Light"), _site.get_node("Shelter/Lamp"), tower.get("light")]:
				_check(l.is_visible_in_tree() == on, "%s at %.1f, stage %d: lit = %s" % [_site.get_path_to(l), h, stage, l.visible])
	await _at(13.0)
	var red: StandardMaterial3D = tower.get("_glow")["Stage6_LampLit"]
	var seen := {}
	for i in 40:
		seen[red.emission_energy_multiplier > 0.0] = true
		await create_timer(0.1).timeout
	_check(red.emission_enabled and seen.size() == 2, "the red lamp on the capsule does not blink by day")

# Every number from one minute to the next, round the clock: no jump the eye could catch.
func _smooth() -> void:
	var last: Dictionary = _light.at_hour(1439.0 / 60.0)
	for m in 1440:
		var p: Dictionary = _light.at_hour(m / 60.0)
		for k: String in ["ambient_energy", "sun_energy", "glow_strength"]:
			_check(absf(p[k] - last[k]) < 0.05, "%s jumps at %02d:%02d" % [k, m / 60, m % 60])
		for k: String in ["sky_top", "sky_horizon", "fog", "wood_fog_color"]:
			_check(absf((p[k] as Color).v - (last[k] as Color).v) < 0.02, "%s jumps at %02d:%02d" % [k, m / 60, m % 60])
		if p["sun_yaw"] != last["sun_yaw"]:
			_check(p["sun_energy"] < 0.02, "the light turns while it shines at %02d:%02d" % [m / 60, m % 60])
		last = p

func _sleep() -> void:
	await _at(23.0)
	var night := _ground()
	var sky: float = _light.now["sky_horizon"].srgb_to_linear().get_luminance()
	_site.get_node("Bed").call("apply", "morning")
	_check(is_equal_approx(_gs.state["minutes"], 420.0), "woke at minute %s" % _gs.state["minutes"])
	await create_timer(0.4).timeout
	print("PLOTS_DAYLIGHT: ground %.4f at 23:00, %.4f after the sleep" % [night, _ground()])
	_check(_ground() > night * 1.4 and _light.now["sky_horizon"].srgb_to_linear().get_luminance() > sky * 5.0 and not _light.lamps_lit, "still night outside after sleeping till morning")
