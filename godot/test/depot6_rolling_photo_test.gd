# Depot 6 tracks and rolling stock from photos (#699): the baked pictures (size, palette colours only, at most 24), every vehicle has the
# photo paint, covered wagons, coaches and open wagons have a real shape (wheels on the rails, boards behind the posts, windows and doors set
# into the wall, pressed relief, arched roof, a hollow body with scrap below the rim, inside the collider, budget), vehicles of one kind get different wear, ballast / sleepers / rails carry their place on the track.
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
	for f in ["boards", "red", "green", "steel", "black", "yellow", "rust", "planks", "white"]:
		names.append("rolling_" + f)
	for l in Depot6TrackMesh.LAYERS:
		names.append("track_" + l)
	for m in [1, 2, 3]:
		names.append_array(["wagon_marks_%d_0" % m, "wagon_marks_%d_1" % m])
	names.append_array(["shunter_marks_0", "shunter_marks_2", "coach_windows", "coach_marks_1", "coach_marks_2", "coach_marks_3", "open_marks_1", "open_marks_2", "tank_marks_1", "tank_marks_2", "tank_marks_3", "flat_marks"])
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
	var coaches := {}  # the different meshes in use -> how many
	var opens := {}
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
			if id.begins_with("Wagon_coach"):
				coaches[mi.mesh] = int(coaches.get(mi.mesh, 0)) + 1
				_coach(mi.mesh, id)
			if id.begins_with("Wagon_open"):
				opens[mi.mesh] = int(opens.get(mi.mesh, 0)) + 1
				_open(mi.mesh, id)
			if id.begins_with("BoxWagon"):
				doors += _door(mi, id)
				_shape(mi.mesh, id)
				if (mi.mesh.surface_get_material(0) as ShaderMaterial).get_shader_parameter("stake_w") != null:
					steel += 1
	_check(vehicles == 21, "%d vehicle meshes (want 18 wagons and shunters + 2 VL10 sections + its gear)" % vehicles)
	_check(spots.size() >= 20, "only %d different wear seeds for %d vehicles" % [spots.size(), vehicles])  # the VL10 gear stands where its section B stands
	_check(doors == 6, "%d of 6 covered wagons have their sliding door" % doors)
	_check(steel == 2, "%d covered wagons with steel sheets (want 2 of the 6)" % steel)
	_check(coaches.size() == 3 and opens.size() == 2, "%d different coaches (want 3) and %d different open wagons (want 2)" % [coaches.size(), opens.size()])
	_check(tracks > 20, "only %d track meshes" % tracks)
	if _fails.is_empty():
		print("DEPOT6_ROLLING_PHOTO OK (%d vehicles, %d covered wagons of steel and %d of boards, %d track meshes)" % [vehicles, steel, doors - steel, tracks])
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

# What every real-shaped vehicle must keep: budget, one surface, faces turned outwards, wheels on the rails, everything inside `box`
# (half width, height, half length). Returns [points, normals, UV2, triangles].
func _common(mesh: Mesh, id: String, budget: int, box: Vector3) -> Array:
	_check(mesh.get_surface_count() == 1, "%s: %d surfaces (want 1)" % [id, mesh.get_surface_count()])
	var arr := mesh.surface_get_arrays(0)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var tread := Vector2(9, -9)
	var deep := 0.0
	var turned := 0
	for i in range(0, v.size(), 3):
		if (v[i + 1] - v[i]).cross(v[i + 2] - v[i]).dot(n[i]) > 0.0:
			turned += 1
	for q in v:
		deep = minf(deep, q.y)
		if absf(q.y) < 0.0095 and absf(q.x) < 1.0:
			tread = Vector2(minf(tread.x, absf(q.x)), maxf(tread.y, absf(q.x)))
	var bb := mesh.get_aabb()
	_check(v.size() / 3 <= budget, "%s: %d triangles (budget %d)" % [id, v.size() / 3, budget])
	_check(turned == 0, "%s: %d triangles face inwards" % [id, turned])
	_check(tread.x >= 0.755 and tread.x <= 0.775 and tread.y >= 0.84 and tread.y <= 0.90, "%s: the wheels touch the rail at |x| %s (rail head 0.76..0.84)" % [id, tread])
	_check(deep < -0.02 and deep > -0.03, "%s: the flanges reach %.3f m below the rail head" % [id, deep])
	_check(maxf(-bb.position.x, bb.end.x) <= box.x and bb.end.y <= box.y and maxf(-bb.position.z, bb.end.z) <= box.z + 0.001, "%s: sticks out of its box %s (%s)" % [id, box, bb])
	return [v, n, arr[Mesh.ARRAY_TEX_UV2], v.size() / 3]

# The coach: glass and doors set back into the wall, real pressed ribs, an arched roof, air between the bogies.
func _coach(mesh: Mesh, id: String) -> void:
	var a := _common(mesh, id, 7000, Vector3(1.42, 4.05, 12.25))
	var wall := 0.0      # |x| of the flat wall above the windows
	var glass := {}      # window (side, number) -> |x| of its glass
	var rib := 0.0
	var leaf := 9.0
	var arch := {}
	for i in (a[0] as PackedVector3Array).size():
		var q: Vector3 = a[0][i]
		var part := int(a[2][i].y)
		if part == Depot6WagonPen.BODY and absf(a[1][i].x) > 0.99 and absf(q.z) < 9.0:
			if q.y > 3.2:
				wall = maxf(wall, absf(q.x))
			elif q.y < 2.0:
				rib = maxf(rib, absf(q.x))
		if part == Depot6WagonPen.BODY and absf(a[1][i].x) > 0.99 and absf(absf(q.z) - Depot6Coach.DOOR.x) < 0.41 and q.y > 3.2 and q.y < 3.3 and absf(q.x) < 1.38:
			leaf = minf(leaf, absf(q.x))
		if part == Depot6WagonPen.PANE and absf(q.z) < 9.0:
			glass[Vector2(signf(q.x), roundf(q.z / Depot6Coach.WIN_STEP))] = absf(q.x)
		if part == Depot6WagonPen.ROOF and a[1][i].y > 0.2:
			arch[snappedf(absf(q.x), 0.01)] = maxf(q.y, arch.get(snappedf(absf(q.x), 0.01), 0.0))
	_check(glass.size() == 22, "%s: %d windows (want 11 a side)" % [id, glass.size()])
	for w: Vector2 in glass:
		_check(wall - float(glass[w]) > 0.045, "%s: window %s lies only %.3f m deep" % [id, w, wall - float(glass[w])])
	_check(rib - wall > 0.02 and rib - wall < 0.035, "%s: the pressed ribs stand %.3f m proud" % [id, rib - wall])
	_check(wall - leaf > 0.075, "%s: the doors lie %.3f m deep" % [id, wall - leaf])
	_arched(arch, 0.45, id)

# The open wagon: hollow, posts proud of pressed sheets, scrap below the rim, flaps under the floor.
func _open(mesh: Mesh, id: String) -> void:
	var a := _common(mesh, id, 5500, Vector3(1.49, 3.0, 6.95))
	var post := 0.0
	var sheet := 9.0
	var heap := 0.0
	var inside := 0
	for i in (a[0] as PackedVector3Array).size():
		var q: Vector3 = a[0][i]
		var part := int(a[2][i].y)
		if part == Depot6WagonPen.FRAME and absf(a[1][i].x) > 0.9 and q.y > 1.27 and q.y < 1.35 and absf(q.z) < 6.0:
			post = maxf(post, absf(q.x))
		if part == Depot6WagonPen.BODY and a[1][i].x * q.x > 0.9 and q.y > 1.3:
			sheet = minf(sheet, absf(q.x))
		if part == Depot6WagonPen.SCRAP:
			heap = maxf(heap, q.y)
		if part == Depot6WagonPen.BODY and a[1][i].x * q.x < -0.9:
			inside += 1
	_check(post - sheet > 0.07, "%s: posts at %.3f, sheets at %.3f: no depth" % [id, post, sheet])
	_check(inside > 0, id + ": no inner sheets, it is not hollow")
	_check(heap > 1.8 and heap < Depot6Gondola.TOP - 0.02, "%s: the scrap reaches %.2f m (the rim is at 3.0)" % [id, heap])

# An arch: high enough, and every corner above the straight line between its neighbours.
func _arched(arch: Dictionary, high: float, id: String) -> void:
	var xs := arch.keys()
	xs.sort()
	_check(xs.size() >= 5 and float(arch[xs[0]]) - float(arch[xs[-1]]) > high, "%s: the roof is not arched (%s)" % [id, arch])
	for k in range(1, xs.size() - 1):
		var line := lerpf(arch[xs[k - 1]], arch[xs[k + 1]], (xs[k] - xs[k - 1]) / (xs[k + 1] - xs[k - 1]))
		_check(float(arch[xs[k]]) > line - 0.035, "%s: the roof caves in at x %.2f" % [id, xs[k]])

# The covered wagon imitates a real one: measured on the finished mesh, in its own frame (z along, y from the rail head).
func _shape(mesh: Mesh, id: String) -> void:
	var tris := 0
	var tread := Vector2(9, -9)    # |x| of what stands on the rail head
	var deep := 0.0
	var boards := 0.0
	var posts := 0.0
	var arch := {}                 # |x| of the roof's corners -> height
	var turned := 0
	for s in mesh.get_surface_count():
		var arr := mesh.surface_get_arrays(s)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var u: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV2]
		tris += v.size() / 3
		for i in range(0, v.size(), 3):
			if (v[i + 1] - v[i]).cross(v[i + 2] - v[i]).dot(n[i]) > 0.0:
				turned += 1
		for i in v.size():
			var ax := absf(v[i].x)
			deep = minf(deep, v[i].y)
			if absf(v[i].y) < 0.0095 and ax < 1.0:
				tread = Vector2(minf(tread.x, ax), maxf(tread.y, ax))
			if u[i].y == Depot6WagonPen.BODY and absf(n[i].x) > 0.9 and v[i].y > 3.0 and absf(v[i].z) > 5.5:
				boards = maxf(boards, ax)
			if u[i].y == Depot6WagonPen.FRAME and absf(n[i].x) > 0.9:
				posts = maxf(posts, ax)
			if u[i].y == Depot6WagonPen.ROOF and n[i].y > 0.3:
				arch[snappedf(ax, 0.01)] = v[i].y
	_check(tris <= 5000 and mesh.get_surface_count() <= 4, "%s: %d triangles in %d surfaces (budget 5000 in 4)" % [id, tris, mesh.get_surface_count()])
	_check(turned == 0, "%s: %d triangles face inwards" % [id, turned])
	_check(tread.x >= 0.755 and tread.x <= 0.775 and tread.y >= 0.84 and tread.y <= 0.90, "%s: the wheels touch the rail at |x| %s (rail head 0.76..0.84)" % [id, tread])
	_check(deep < -0.02 and deep > -0.03, "%s: the flanges reach %.3f m below the rail head" % [id, deep])
	_check(posts - boards > 0.055 and posts <= 1.57, "%s: boards at %.3f, posts at %.3f: no depth" % [id, boards, posts])
	_arched(arch, 0.3, id)
