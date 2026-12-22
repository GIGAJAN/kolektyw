# The depot 6 station platform look (#648): photo materials on the station and platform, exactly one working lamp with hard
# shadows, the cold window light, dark ambient, the moon; the numbers come from data/depot6/lamps.json. Guards against a re-export of the
# station model that renames its brick, or a platform that falls back to the old concrete.
#   godot --headless --path godot -s res://test/depot6_station_look_test.gd      prints "DEPOT6_STATION_LOOK OK"
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const Pal := preload("res://scripts/palette.gd")

var _fails := 0

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	_run()

func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL: " + what)

func _run() -> void:
	var map := (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(map)
	await physics_frame
	await physics_frame
	var cfg: Dictionary = GameData.load_data("depot6/lamps")["platform"]

	# photo materials: area of every surface that carries them
	var area := {StationPhoto.BRICK: 0.0, StationPhoto.DEPOT6_PLATFORM: 0.0}
	for n in map.find_children("*", "MeshInstance3D", true, false):
		var m := n as MeshInstance3D
		for s in (m.mesh.get_surface_count() if m.mesh != null else 0):
			var mat := m.get_active_material(s) as ShaderMaterial
			if mat == null or mat.shader != StationPhoto.PHOTO:
				continue
			for p in ["gable", "front", "back", "wing"] if mat.get_shader_parameter("kind") == StationPhoto.BRICK else ["top", "east", "east_ends"]:
				var t: Variant = mat.get_shader_parameter(p)
				_check(t != null and (not t is Array or not (t as Array).has(null)), "photo material without its picture '%s'" % p)
			var a := m.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var ix := PackedInt32Array() if a[Mesh.ARRAY_INDEX] == null else a[Mesh.ARRAY_INDEX] as PackedInt32Array
			var count := v.size() if ix.is_empty() else ix.size()
			for i in range(0, count, 3):
				var q: Array = [v[i], v[i + 1], v[i + 2]] if ix.is_empty() else [v[ix[i]], v[ix[i + 1]], v[ix[i + 2]]]
				area[mat.get_shader_parameter("kind")] += (q[1] - q[0]).cross(q[2] - q[0]).length() * 0.5
	print("photo brick %.0f m2, photo platform %.0f m2" % [area[StationPhoto.BRICK], area[StationPhoto.DEPOT6_PLATFORM]])
	_check(area[StationPhoto.BRICK] > 400.0, "the station's walls lost their photo brick")
	_check(area[StationPhoto.DEPOT6_PLATFORM] > 260.0, "the platform (264 m2 on top) lost its photo slabs")

	# lights
	var lamps := map.find_children("*", "SpotLight3D", true, false).filter(func(l): return l.has_meta("platform_lamp"))
	_check(lamps.size() == 1, "%d platform lamps give light (want 1)" % lamps.size())
	for l: SpotLight3D in lamps:
		var c: Dictionary = cfg["light"]
		_check(is_equal_approx(l.light_energy, c["energy"]) and is_equal_approx(l.spot_range, c["range"]) and is_equal_approx(l.spot_angle, c["angle"]), "lamp numbers are not from lamps.json")
		_check(l.shadow_enabled and l.shadow_blur == 0.0, "the lamp has no hard shadow")
		_check(l.light_color.is_equal_approx(Pal.SODIUM_LAMP), "the lamp is not sodium orange")
		_check(absf(l.global_position.x - 13.5) < 0.1 and absf(l.global_position.z + 4.4) < 0.1, "the working lamp is not by the lit window: %s" % l.global_position)
	var w: SpotLight3D = map.get("station_window")["light"]
	var wc: Dictionary = cfg["window"]
	_check(w.is_visible_in_tree() and w.shadow_enabled and w.shadow_blur == 0.0, "the window light is off or has no hard shadow")
	_check(is_equal_approx(w.light_energy, wc["energy"]) and is_equal_approx(w.spot_range, wc["range"]) and w.light_color.is_equal_approx(Pal.DAYLIGHT_COLD), "window light numbers are not from lamps.json")
	var pane: MeshInstance3D = map.get("station_window")["pane"]
	_check(absf(pane.global_position.x - (float(wc["rect"][0]) + float(wc["rect"][2])) / 2.0) < 0.01, "the lit pane is not in its window")
	var house := pane.get_parent().get_node("Look") as MeshInstance3D
	_check((w.shadow_caster_mask & house.layers) == 0, "the station's own wall blocks its window light")
	for id in ["StationWindowFrame", "StationWindowPosts"]:
		var m := pane.get_parent().get_node_or_null(id) as MeshInstance3D
		_check(m != null and m.mesh.get_surface_count() > 0 and (w.shadow_caster_mask & m.layers) != 0, "%s throws no shadow in the window light" % id)
	if w.light_projector != null:  # where the light goes: glass lit, corners black
		var pic := w.light_projector.get_image()
		_check(pic.get_pixel(0, 0).v < 0.01 and pic.get_pixel(pic.get_width() / 2, pic.get_height() / 2 + 4).v > 0.2, "the light's window picture is empty")
	else:
		_check(false, "the window light has no picture of the glass")
	# the patch must end on the platform, not on the ballast: top edge of the glass, seen from the light, down to the slab
	var g := float(wc["glassZ"])
	var reach := w.global_position.z + (w.global_position.y - 0.76) * (g - w.global_position.z) / (w.global_position.y - float(wc["rect"][3]))
	print("window light reaches z %.2f on the platform (edge at -1.65)" % reach)
	_check(reach < -1.65, "the window light runs past the platform edge")
	var env := (map.get_node("WorldEnvironment") as WorldEnvironment).environment
	_check(env.ambient_light_energy <= 0.2, "ambient %.2f: the night is too bright for this look" % env.ambient_light_energy)
	_check(is_equal_approx(env.ambient_light_energy, 0.15), "ambient %.2f, want 0.15: the moon lights the map, not the ambient" % env.ambient_light_energy)

	# the moon: one direction for the disc, the light and the painted window patches (lamps.json "moon")
	var moon := map.get_node_or_null("Moon") as DirectionalLight3D
	_check(moon != null, "no Moon light")
	if moon != null:
		print("moon energy %.2f, light travels %s, disc towards %s" % [moon.light_energy, -moon.global_basis.z, Depot6Moon.direction()])
		_check(moon.is_visible_in_tree() and moon.shadow_enabled, "the moon is off or casts no shadow")
		_check(moon.light_energy >= 0.25 and moon.light_energy <= 0.45, "moon energy %.2f is outside 0.25..0.45" % moon.light_energy)
		_check(moon.light_color.is_equal_approx(Pal.DAYLIGHT_COLD), "the moonlight is not the cold palette colour")
		var sky := env.sky.sky_material as ShaderMaterial
		var to_disc: Vector3 = sky.get_shader_parameter("moon_dir")
		_check(to_disc.normalized().dot(moon.global_basis.z.normalized()) > 0.9999, "the disc in the sky is not where the moonlight comes from")
		_check(to_disc.normalized().y > 0.3 and to_disc.normalized().y < 0.6, "the moon does not hang fairly low")
		_check(float(sky.get_shader_parameter("moon_vis")) > 0.5 and float(sky.get_shader_parameter("moon_cloud_max")) < 0.8, "clouds or haze can hide the moon")
		_check(float(sky.get_shader_parameter("moon_pixels")) >= 8.0 and float(sky.get_shader_parameter("moon_size")) > 0.03, "the moon lost its hard pixels")
		_check(float(sky.get_shader_parameter("moon_halo")) == 0.0, "the moon has a halo (moodboard 9: no glow)")
	map.queue_free()
	await process_frame
	print("DEPOT6_STATION_LOOK OK" if _fails == 0 else "DEPOT6_STATION_LOOK FAIL: %d" % _fails)
	quit(0 if _fails == 0 else 1)
