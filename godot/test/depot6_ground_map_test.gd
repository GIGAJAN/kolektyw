# Depot 6 ground map (#559): ballast under tracks, cinder beside roads, trodden dirt and mud in front of doors, plain grass in the
# open, and the map is off outside depot 6.
#   godot --headless --path godot -s res://test/depot6_ground_map_test.gd
# Prints "DEPOT6_GROUND_MAP OK" (exit 0) or "DEPOT6_GROUND_MAP FAIL: <reason>" (exit 1).
extends SceneTree

var _fails: Array[String] = []

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	_run()

func _w(kind: String, x: float, z: float) -> float:
	return Depot6GroundMap.sample(kind, x, z)

func _run() -> void:
	_check(not Depot6GroundMap.on, "ground map should start off")
	var packed := load("res://scenes/places/depot6.tscn") as PackedScene
	var d := packed.instantiate()
	root.add_child(d)
	await process_frame
	_check(Depot6GroundMap.on and Depot6GroundMap.images.size() == Depot6GroundMap.KINDS.size(), "depot 6 should install the map")
	var mat := Depot6GroundMap.material()
	_check(mat.get_shader_parameter("map_on") == 1.0 and mat.get_shader_parameter("map_ballast") != null, "the shader should hold the map")
	for prm in mat.shader.get_shader_uniform_list():  # samplers only for the ground map, never a tile
		_check(prm["type"] != TYPE_OBJECT or String(prm["name"]).begins_with("map_"), "no tile texture: %s" % prm["name"])
	# main line z = 0 (ballast strip 3.4 m wide): strongly ballast on the line, ~1 m beside the rail still, far off none
	_check(_w("ballast", -50.0, 0.0) > 0.9, "ballast under the main line: %.2f" % _w("ballast", -50.0, 0.0))
	_check(_w("ballast", -50.0, 1.7) > 0.9, "ballast 1.7 m beside the track: %.2f" % _w("ballast", -50.0, 1.7))
	_check(_w("ballast", -75.0, -25.0) < 0.1, "no ballast 25 m from the track: %.2f" % _w("ballast", -75.0, -25.0))
	# ring road x = -92.5, 6 m wide (edge at -89.5): asphalt inside, cinder shoulder just outside, grass further out
	_check(_w("asphalt", -92.5, 60.0) > 0.9, "asphalt in the road middle: %.2f" % _w("asphalt", -92.5, 60.0))
	_check(_w("asphalt", -89.6, 60.0) < 0.5, "asphalt edge crumbles: %.2f" % _w("asphalt", -89.6, 60.0))
	_check(_w("cinder", -89.6, 60.0) > 0.9, "cinder under the road edge: %.2f" % _w("cinder", -89.6, 60.0))
	var shoulder := 0.0
	for z in range(20, 100, 5):
		shoulder = maxf(shoulder, _w("cinder", -88.9, float(z)))
	_check(shoulder > 0.5, "cinder shoulder 0.6 m beside the road: %.2f" % shoulder)
	_check(_w("cinder", -85.5, 60.0) < 0.1, "no cinder 4 m from the road: %.2f" % _w("cinder", -85.5, 60.0))
	# gate of the przybudowka (x -78.75..-75.25 on z 100.2, opens to +z): dirt and mud in front, none behind the wall far off
	_check(_w("dirt", -77.0, 102.0) > 0.9, "trodden dirt in front of the gate: %.2f" % _w("dirt", -77.0, 102.0))
	_check(_w("mud", -77.0, 101.0) > 0.5, "mud right at the gate: %.2f" % _w("mud", -77.0, 101.0))
	_check(_w("mud", -77.0, 108.0) < 0.1, "no mud 8 m from the gate: %.2f" % _w("mud", -77.0, 108.0))
	# open field south of the main line (no track, road, area): only grass
	for k in Depot6GroundMap.KINDS:
		_check(_w(k, -75.0, -30.0) < 0.05, "open field should be plain grass, %s = %.2f" % [k, _w(k, -75.0, -30.0)])
	d.queue_free()
	await process_frame
	await process_frame
	_check(not Depot6GroundMap.on and Depot6GroundMap.images.is_empty(), "the map should be off after leaving depot 6")
	_check(Depot6GroundMap.material().get_shader_parameter("map_on") == 0.0, "the shader should be switched off")
	if _fails.is_empty():
		print("DEPOT6_GROUND_MAP OK")
		quit(0)
	else:
		print("DEPOT6_GROUND_MAP FAIL: ", "; ".join(_fails))
		quit(1)
