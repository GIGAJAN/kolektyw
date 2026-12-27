# Depot 6 ground map (#559): ballast under tracks, cinder beside roads, trodden dirt and mud in front of doors, plain grass in the
# open, and the map is off outside depot 6.
#   godot --headless --path godot -s res://test/depot6_ground_map_test.gd
# Prints "DEPOT6_GROUND_MAP OK" (exit 0) or "DEPOT6_GROUND_MAP FAIL: <reason>" (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")

var _fails: Array[String] = []

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	_run()

func _w(kind: String, x: float, z: float) -> float:
	return Depot6GroundMap.sample(kind, x, z)

# The photo pictures (#692): one per layer, closed on all sides at 512 px, at most 24 colours, every one of them in the palette.
func _check_pictures(mat: ShaderMaterial) -> void:
	var pics := mat.get_shader_parameter("pics") as Texture2DArray
	_check(pics != null and pics.get_layers() == Depot6GroundMap.LAYERS.size() and pics.has_mipmaps(), "one picture with mipmaps per layer")
	_check(mat.get_shader_parameter("masks") != null, "the wear masks")
	var allowed := {}
	for c in ((Palette.new().get_script() as GDScript).get_script_constant_map() as Dictionary).values():
		if c is Color:
			allowed[(c as Color).to_rgba32()] = true
	for n in Depot6GroundMap.LAYERS:
		var img := (load(Depot6GroundMap.TEX % n) as Texture2D).get_image()
		_check(img.get_size() == Vector2i(512, 512), "%s should be 512 x 512" % n)
		var seen := {}
		for y in range(0, 512, 3):
			for x in range(0, 512, 3):
				seen[img.get_pixel(x, y).to_rgba32()] = true
		_check(seen.size() <= 24, "%s has %d colours" % [n, seen.size()])
		for c in seen:
			_check(allowed.has(c), "%s: colour %08x is not in the palette" % [n, c])

func _run() -> void:
	_check(not Depot6GroundMap.on, "ground map should start off")
	var packed := load("res://scenes/places/depot6.tscn") as PackedScene
	var d := packed.instantiate()
	root.add_child(d)
	await process_frame
	_check(Depot6GroundMap.on and Depot6GroundMap.images.size() == Depot6GroundMap.KINDS.size(), "depot 6 should install the map")
	var mat := Depot6GroundMap.material()
	_check(mat.get_shader_parameter("map_on") == 1.0 and mat.get_shader_parameter("map_ballast") != null, "the shader should hold the map")
	for prm in mat.shader.get_shader_uniform_list():  # samplers only for the ground map and the photo pictures (#692)
		var pn := String(prm["name"])
		_check(prm["type"] != TYPE_OBJECT or pn.begins_with("map_") or pn in ["pics", "masks", "track_pics"], "unknown texture: %s" % pn)
	_check_pictures(mat)
	# the worn crossing at the east gatehouse (#724) lies on the ring road, and only while depot 6 is loaded
	var cr: Vector4 = mat.get_shader_parameter("cross_rect")
	_check(cr.z > 0.0 and cr.w > 0.0, "the crossing should have a size")
	_check(_w("asphalt", cr.x + cr.z * 0.5, cr.y + cr.w * 0.5) > 0.9 and _w("asphalt", cr.x + cr.z * 0.5, cr.y - 1.0) < 0.1, "the crossing should span the road")
	# main line z = 0 (ballast strip 3.4 m wide): strongly ballast on the line, ~1 m beside the rail still, far off none
	_check(_w("ballast", -50.0, 0.0) > 0.9, "ballast under the main line: %.2f" % _w("ballast", -50.0, 0.0))
	_check(_w("ballast", -50.0, 1.7) > 0.9, "ballast 1.7 m beside the track: %.2f" % _w("ballast", -50.0, 1.7))
	_check(_w("ballast", -75.0, -25.0) < 0.1, "no ballast 25 m from the track: %.2f" % _w("ballast", -75.0, -25.0))
	# fire road x = -95, 4 m wide (edge at -93): asphalt inside, cinder shoulder just outside, grass further out
	_check(_w("asphalt", -95.0, 60.0) > 0.9, "asphalt in the road middle: %.2f" % _w("asphalt", -95.0, 60.0))
	_check(_w("asphalt", -93.1, 60.0) < 0.5, "asphalt edge crumbles: %.2f" % _w("asphalt", -93.1, 60.0))
	_check(_w("cinder", -93.1, 60.0) > 0.9, "cinder under the road edge: %.2f" % _w("cinder", -93.1, 60.0))
	# rounded bends: ring road corner round (10, 30): grass outside the curve, asphalt filled in on the inside, whole road between
	_check(_w("asphalt", 10.8, 30.8) < 0.05 and _w("cinder", 10.1, 30.1) < 0.3, "the outside of a bend should be cut round")
	_check(_w("asphalt", 16.4, 36.4) > 0.9, "the inside of a bend should be filled: %.2f" % _w("asphalt", 16.4, 36.4))
	_check(_w("asphalt", 14.0, 34.0) > 0.9, "asphalt in the middle of a bend")
	_check(_w("asphalt", -29.0, 91.6) > 0.9 and _w("asphalt", 31.5, 155.5) > 0.9 and _w("asphalt", 29.7, 155.4) > 0.9, "road ends stay square")
	_check(_w("asphalt", 34.0, 67.0) > 0.9, "no cinder line where two road pieces meet")
	# real-life spacing: a fire road runs 5 m from the hall wall (x -88), the office's main door (x -63.5) does not open onto the gate road
	for rd in GameData.load_data("depot6/areas")["ROADS"]:
		if rd["id"] == "west":
			_check(-88.0 - (float(rd["pts"][0][0]) + float(rd["w"]) / 2.0) >= 5.0, "the fire road is closer than 5 m to the halls")
		elif rd["id"] == "north":
			_check(float(rd["pts"][0][0]) - float(rd["w"]) / 2.0 + 63.5 >= 1.9, "the gate road is closer than 1.9 m to the office door")
	var shoulder := 0.0
	for z in range(20, 100, 5):
		shoulder = maxf(shoulder, _w("cinder", -92.4, float(z)))
	_check(shoulder > 0.5, "cinder shoulder 0.6 m beside the road: %.2f" % shoulder)
	_check(_w("cinder", -89.0, 60.0) < 0.1, "no cinder 4 m from the road: %.2f" % _w("cinder", -89.0, 60.0))
	# gate of the przybudowka (x -78.75..-75.25 on z 100.2, opens to +z): dirt and mud in front, none behind the wall far off
	_check(_w("dirt", -77.0, 102.0) > 0.9, "trodden dirt in front of the gate: %.2f" % _w("dirt", -77.0, 102.0))
	_check(_w("mud", -77.0, 101.0) > 0.5, "mud right at the gate: %.2f" % _w("mud", -77.0, 101.0))
	_check(_w("mud", -77.0, 108.0) < 0.1, "no mud 8 m from the gate: %.2f" % _w("mud", -77.0, 108.0))
	# open field south of the main line (no track, road, area): only grass
	for k in Depot6GroundMap.KINDS:
		_check(_w(k, -75.0, -30.0) < 0.05, "open field should be plain grass, %s = %.2f" % [k, _w(k, -75.0, -30.0)])
	# stage 2: apron under a wall (odlewnia west wall x -46, no door there), coal dust at the heap, oil at a hall gate
	var apron := 0.0
	for z in range(112, 138, 2):
		apron = maxf(apron, _w("apron", -46.5, float(z)))
	_check(apron > 0.3, "gravel apron 0.5 m outside a wall: %.2f" % apron)
	_check(_w("apron", -46.0 - 4.0, 125.0) < 0.1, "no apron 4 m from the wall: %.2f" % _w("apron", -50.0, 125.0))
	_check(_w("coal", 2.0, 64.5) > 0.5, "coal dust next to the heap: %.2f" % _w("coal", 2.0, 64.5))
	_check(_w("coal", 2.0, 40.0) < 0.05, "no coal dust far from the heap")
	var oil := 0.0
	for x in range(0, 14):
		for z in range(0, 20):
			oil = maxf(oil, _w("oil", -34.0 + x * 0.25, 58.0 + z * 0.25))
	_check(oil > 0.0, "oil in front of the loco hall gate: %.2f" % oil)
	# what a stone lands on follows the map
	var sm := get_nodes_in_group("surface_map")
	_check(sm.size() == 1, "one surface node")
	if sm.size() == 1:
		var sf := sm[0]
		_check(sf.surface_at(Vector3(-50.0, 0.0, 1.7)) == "gravel", "ballast = gravel: " + sf.surface_at(Vector3(-50.0, 0.0, 1.7)))
		_check(sf.surface_at(Vector3(-93.1, 0.0, 60.0)) == "gravel", "cinder = gravel: " + sf.surface_at(Vector3(-93.1, 0.0, 60.0)))
		_check(sf.surface_at(Vector3(-98.0, 0.0, -6.0)) == "dirt" and _w("mud", -98.0, -6.0) > 0.5, "mud (ditch) = dirt: " + sf.surface_at(Vector3(-98.0, 0.0, -6.0)))
		_check(sf.surface_at(Vector3(-95.0, 0.0, 60.0)) == "concrete", "asphalt = concrete")
		_check(sf.surface_at(Vector3(-60.0, 0.0, 65.0)) == "concrete", "inside a building = concrete")
		var gauge := float(GameData.load_data("depot6/shells")["tracks"]["gauge"])
		_check(sf.surface_at(Vector3(-50.0, 0.0, gauge * 0.5)) == "metal", "rail = metal")
	d.queue_free()
	await process_frame
	await process_frame
	_check(not Depot6GroundMap.on and Depot6GroundMap.images.is_empty(), "the map should be off after leaving depot 6")
	_check(Depot6GroundMap.material().get_shader_parameter("map_on") == 0.0, "the shader should be switched off")
	_check(Depot6GroundMap.material().get_shader_parameter("cross_rect") == Vector4(), "no crossing outside depot 6")
	_check(Depot6GroundMap.material().get_shader_parameter("blend_rect") == Vector4(), "no scattered track ballast outside depot 6 (#1147)")
	if _fails.is_empty():
		print("DEPOT6_GROUND_MAP OK")
		quit(0)
	else:
		print("DEPOT6_GROUND_MAP FAIL: ", "; ".join(_fails))
		quit(1)
