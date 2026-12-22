# Depot 6 tracks and rolling stock from photos (#699): the baked pictures (size, palette colours only, at most 24), every vehicle has the
# photo paint, vehicles of one kind get different wear, ballast / sleepers / rails carry their place on the track.
#   godot --headless --path godot -s res://test/depot6_rolling_photo_test.gd
extends SceneTree

const TEX := "res://textures/photo/"
var _fails: Array[String] = []

func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails.append(what)

func _initialize() -> void:
	_run()

func _run() -> void:
	var pal := {}
	for c in (Palette.new().get_script() as GDScript).get_script_constant_map().values():
		if c is Color:
			pal[(c as Color).to_html(false)] = true
	var names: Array = []
	for f in ["boards", "red", "green", "steel", "black", "yellow", "rust"]:
		names.append("rolling_" + f)
	for l in Depot6TrackMesh.LAYERS:
		names.append("track_" + l)
	for m in [1, 2, 3]:
		names.append_array(["wagon_marks_%d_0" % m, "wagon_marks_%d_1" % m])
	names.append_array(["shunter_marks_0", "shunter_marks_2"])
	for n: String in names:
		var img := (load(TEX + n + ".png") as Texture2D).get_image()
		_check(img.has_mipmaps(), n + " has no mipmaps: it would shimmer")
		_check(maxi(img.get_width(), img.get_height()) <= 512, n + " is bigger than 512 px")
		var seen := {}
		for y in img.get_height():
			for x in img.get_width():
				var c := img.get_pixel(x, y)
				if c.a > 0.5:
					seen[c.to_html(false)] = true
		_check(seen.size() <= 24, "%s has %d colours" % [n, seen.size()])
		for h in seen:
			_check(pal.has(h), "%s: #%s is not in the palette" % [n, h])
	root.get_node("Places").set("autostart", false)
	var b := (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(b)
	await physics_frame
	var vehicles := 0
	var tracks := 0
	var spots := {}
	var doors := 0
	var steel := 0
	for mi: MeshInstance3D in b.find_children("*", "MeshInstance3D", true, false):
		var id := String(mi.name)
		if id.begins_with("Track_"):
			tracks += 1
			var arr := mi.mesh.surface_get_arrays(0)
			_check(arr[Mesh.ARRAY_TEX_UV] != null and arr[Mesh.ARRAY_TEX_UV2] != null, id + " does not know its place on the track")
		if id.begins_with("Wagon_") or id.begins_with("VL10_") or id.begins_with("BoxWagon") or id.begins_with("Shunter"):
			vehicles += 1
			spots[Vector2i(floori(mi.global_position.x * 2.0), floori(mi.global_position.z * 2.0))] = true  # what the shader seeds the wear from
			var painted := 0
			for s in mi.mesh.get_surface_count():
				var sm := mi.mesh.surface_get_material(s) as ShaderMaterial
				if sm != null and sm.get_shader_parameter("pics") != null:
					painted += 1
			_check(painted > 0, id + " has no photo paint")
			if id.begins_with("BoxWagon"):
				doors += _door(mi, id)
				for s in mi.mesh.get_surface_count():
					var side := mi.mesh.surface_get_material(s) as ShaderMaterial
					if side != null and side.get_shader_parameter("marks") != null and side.get_shader_parameter("stake_w") != null:
						steel += 1  # its two sides
						_check(side.get_shader_parameter("paint") == 1.0, id + ": steel sides are not painted steel")
	_check(vehicles == 16, "%d vehicle meshes (want 13 wagons and shunters + 2 VL10 sections + its gear)" % vehicles)
	_check(spots.size() >= 15, "only %d different wear seeds for %d vehicles" % [spots.size(), vehicles])  # the VL10 gear stands where its section B stands
	_check(doors == 6, "%d of 6 covered wagons have their sliding door" % doors)
	_check(steel == 4, "%d steel wagon sides (want 4: 2 of the 6 covered wagons)" % steel)
	_check(tracks > 20, "only %d track meshes" % tracks)
	if _fails.is_empty():
		print("DEPOT6_ROLLING_PHOTO OK (%d vehicles, %d covered wagons of steel and %d of boards, %d track meshes)" % [vehicles, steel / 2, doors - steel / 2, tracks])
	else:
		print("DEPOT6_ROLLING_PHOTO FAIL: ", "; ".join(_fails))
	quit(0 if _fails.is_empty() else 1)

# The sliding door of a covered wagon (#705) in the photo paint (#723): 1 when leaf and hardware are there on both sides, with lettering.
func _door(mi: MeshInstance3D, id: String) -> int:
	for s in mi.mesh.get_surface_count():
		var arr := mi.mesh.surface_get_arrays(s)
		if arr[Mesh.ARRAY_TEX_UV2] == null:
			continue
		var parts := {}
		for i in (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size():
			parts[Vector2(arr[Mesh.ARRAY_TEX_UV2][i].y, signf(arr[Mesh.ARRAY_VERTEX][i].x))] = true
		if not parts.has(Vector2(1.0, 1.0)):
			continue
		var m := mi.mesh.surface_get_material(s) as ShaderMaterial
		for want: Vector2 in [Vector2(1, 1), Vector2(1, -1), Vector2(2, 1), Vector2(2, -1)]:
			_check(parts.has(want), "%s: a part of the door is missing (%s)" % [id, want])
		_check(m.get_shader_parameter("pics") != null and m.get_shader_parameter("door_box") == Depot6BoxDoor.LEAF, id + ": the door has no photo paint")
		_check(m.get_shader_parameter("marks") != null and m.get_shader_parameter("marks2") != null, id + ": no lettering on the door")
		return 1
	return 0
