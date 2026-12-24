# Moonlight through the roof and windows of the depot 6 halls (#581): the baked map fits the hall as it stands, what is drawn fits the map,
# and MoonPatches.at() tells light from dark.
#   godot --headless --path godot -s res://test/depot6_moon_patches_test.gd
# Prints "DEPOT6_MOON_PATCHES OK" (exit 0) or "DEPOT6_MOON_PATCHES FAIL: <reason>" (exit 1).
extends SceneTree

const Bake := preload("res://tools/bake_moon_patches.gd")
const SAMPLES := 500
const MAX_STALE := 0.03     # share of the sampled rays that may differ from a fresh bake
const MAX_DRAWS := 15
const SHAFT_CAP := 0.03     # moodboard section 9: the exception for moon shafts

var fails: Array[String] = []

func _initialize() -> void:
	root.get_node("Places").set("autostart", false)
	root.get_node("Menu").queue_free()
	var map := (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(map)
	await process_frame
	_scene_numbers(map)
	for id: String in MoonPatches.halls():
		_hall(map, id)
	_dark_places()
	if fails.is_empty():
		print("DEPOT6_MOON_PATCHES OK")
	else:
		print("DEPOT6_MOON_PATCHES FAIL: " + "; ".join(fails))
	quit(0 if fails.is_empty() else 1)

func _check(ok: bool, what: String) -> void:
	if not ok:
		fails.append(what)

func _scene_numbers(map: Node) -> void:
	var env := (map.get_node("WorldEnvironment") as WorldEnvironment).environment
	var fog: Array = MoonPatches.look()["fog"]
	_check(absf(float(fog[0]) - env.fog_depth_begin) < 0.01 and absf(float(fog[1]) - env.fog_depth_end) < 0.01, "look.fog is not the fog of depot6.tscn")
	_check(float(MoonPatches.look()["shaft"]) <= SHAFT_CAP, "look.shaft is over the moodboard's cap %.2f" % SHAFT_CAP)
	for id: String in Bake.HALLS:
		_check(MoonPatches.halls().has(id), "%s is not baked" % id)

func _hall(map: Node, id: String) -> void:
	var h: Dictionary = MoonPatches.halls()[id]
	var hall := Bake.hall_rect(id)
	var m := Depot6Moon.numbers()
	_check(is_equal_approx(h["moon"][0], m["yaw"]) and is_equal_approx(h["moon"][1], m["height"]), "%s was baked for another moon: bake again" % id)
	_check(Rect2(h["rect"][0], h["rect"][1], float(h["rect"][2]) - float(h["rect"][0]), float(h["rect"][3]) - float(h["rect"][1])).is_equal_approx(hall), "%s has moved: bake again" % id)
	_check((h["shafts"] as Array).size() <= 5, "%s: %d shafts, at most 5" % [id, (h["shafts"] as Array).size()])
	_rays(map, id, h)
	var drawn := _drawn(map, id, hall)
	_check(not (h["patches"] as Array).is_empty(), "%s has no patches" % id)
	for p: Dictionary in h["patches"]:
		_patch(p, id, h, hall, drawn)

# Every sampled ray passes an opening, ends inside the hall, and a fresh ray says the same as the map.
func _rays(map: Node, id: String, h: Dictionary) -> void:
	var holes := Bake.openings(map, id)
	var inner := Bake.hall_rect(id).grow(-float(map.get("cfg")["wallT"]) + 0.03)
	var world := Bake.solids(map, Bake.hall_rect(id))
	var w := int(h["size"][0])
	var bytes := MoonPatches.unpack(h, "rays", w * int(h["size"][1]) * 2)
	var texel := float(h["texel"])
	var corner := Vector2(h["corner"][0], h["corner"][1])
	var lit := PackedInt32Array()
	for k in range(0, bytes.size() / 2):
		if bytes[k * 2] > 0:
			lit.append(k)
	var rng := RandomNumberGenerator.new()
	rng.seed = 581
	var stray := 0
	var stale := 0
	var asked := 0
	for i in SAMPLES * 2:
		var k := lit[rng.randi_range(0, lit.size() - 1)]
		if i >= SAMPLES:  # and some near by, most of them dark
			k = clampi(k + rng.randi_range(-30, 30) + w * rng.randi_range(-12, 12), 0, bytes.size() / 2 - 1)
		var q := corner + (Vector2(k % w, k / w) + Vector2.ONE * 0.5) * texel
		var hole: Variant = null
		for o: Dictionary in holes:
			if Geometry2D.is_point_in_polygon(q, Bake.outline(o, h["floor"])):
				hole = o
		if hole == null:
			stray += 1 if bytes[k * 2] > 0 else 0
			continue
		asked += 1
		var got := Bake.ray(world, hole, q, h["floor"], inner)
		if absf(got.x * 17.0 - bytes[k * 2]) > 40.0 or (got.x > 2.0 and absf(got.y - bytes[k * 2 + 1] * float(h["stepY"])) > 0.1):
			stale += 1
	_check(stray == 0, "%s: %d lit rays pass no opening" % [id, stray])
	_check(stale <= asked * MAX_STALE, "%s: %d of %d rays are not what the hall lets in now: run tools/bake_moon_patches.gd" % [id, stale, asked])
	print("%s: %d lit rays, %d of %d sampled differ from a fresh bake" % [id, lit.size(), stale, asked])

# The nodes in the hall's interior: no lights, no shadows, few draws, all of it inside the hall. Returns them as one shape for rays.
func _drawn(map: Node, id: String, hall: Rect2) -> TriangleMesh:
	var home: Node = null
	for c: Dictionary in map.get("cells").cells:
		if c["zone"] == map.get("cells").zone_of(id):
			home = (c["interior"] as Node).get_node_or_null(MoonPatches.NAME + "/" + id)
	var faces := PackedVector3Array()
	if home == null:
		fails.append("%s draws no moonlight" % id)
		return TriangleMesh.new()
	var draws := 0
	_check(home.find_children("*", "Light3D", true, false).is_empty(), "a real light among the fake ones")
	for mi: MeshInstance3D in home.get_children():
		draws += mi.mesh.get_surface_count()
		_check(mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "%s throws a shadow" % mi.name)
		if mi.name == &"Shafts":
			continue
		for s in mi.mesh.get_surface_count():
			var code := (mi.mesh.surface_get_material(s) as ShaderMaterial).shader.code
			for part: String in ["blend_add", "moon_at = ", "moon_here = ", "ALBEDO = moon_on("]:
				_check(code.count(part) == 1, "%s: '%s' did not get into the copy of its shader" % [mi.name, part])
		for p in mi.mesh.get_faces():
			faces.append(mi.global_transform * p)
	_check(draws <= MAX_DRAWS, "%s: %d draws of moonlight, at most %d" % [id, draws, MAX_DRAWS])
	print("%s: %d draws, %d triangles on surfaces" % [id, draws, faces.size() / 3])
	var out := TriangleMesh.new()
	out.create_from_faces(faces)
	return out

# One listed patch: inside the hall, lit, cut by the glazing bars, dark beside it, and drawn where it is listed.
func _patch(p: Dictionary, id: String, h: Dictionary, hall: Rect2, drawn: TriangleMesh) -> void:
	var name := "%s on the %s at %s" % [p["opening"], p["on"], p["centre"]]
	var size := Vector2(p["size"][0], p["size"][1])
	var box := Rect2(Vector2(p["centre"][0], p["centre"][1]) - size * 0.5, size)
	_check(hall.grow(-0.3).encloses(box), "%s leaves the hall" % name)
	var y := float(p["y"])
	_check(p["on"] != "floor" or absf(y - float(h["floor"])) < 0.03, "%s does not lie on the floor" % name)
	var best := 0.0
	var best_at := Vector3.ZERO
	var dark := 0
	var n := 0
	for j in 24:
		for i in 96:
			var q := box.position + Vector2((i + 0.5) / 96.0, (j + 0.5) / 24.0) * size
			var l := MoonPatches.at(Vector3(q.x, y, q.y))
			n += 1
			dark += 1 if l == 0.0 else 0
			if l > best:
				best = l
				best_at = Vector3(q.x, y, q.y)
	_check(best > 0.4, "%s: at() finds no light in it (%.2f)" % [name, best])
	_check(dark > n * 0.05, "%s: no bar throws a shadow in it" % name)
	for side: Vector2 in [Vector2(0, -0.35), Vector2(0, size.y + 0.35)]:
		var q := box.position + Vector2(size.x * 0.5, 0) + side
		_check(MoonPatches.at(Vector3(q.x, y, q.y)) == 0.0, "%s: light beside it" % name)
	_check(MoonPatches.at(best_at + Depot6Moon.direction() * 1.2) > 0.0, "%s: no light in the air on the way to it" % name)
	if y > 1.0:
		_check(MoonPatches.at(best_at + Depot6Moon.travel() * 1.5) == 0.0, "%s: light goes through it" % name)
	var hit := drawn.intersect_ray(best_at + Vector3(0, 0.05, 0), Vector3.DOWN)
	_check(not hit.is_empty() and absf((hit["position"] as Vector3).y - y) < MoonPatches.HIT, "%s: nothing is drawn there (%s, light at %s)" % [name, hit.get("position"), best_at])

func _dark_places() -> void:
	# in every baked hall, under the solid roof between the patches; then outside and in halls without a map
	for p: Vector3 in [Vector3(-60, 0.1, 45.5), Vector3(-50, 0.1, 38.5), Vector3(-40, 0.1, 33), Vector3(-86, 0.1, 34),
			Vector3(-60, 0.1, 82), Vector3(-45, 0.1, 86), Vector3(-80, 3.5, 90), Vector3(-60, 0.1, 71), Vector3(-40, 0.1, 60),
			Vector3(-50, 0.1, 54.5), Vector3(-50, 4.0, 55.5), Vector3(-60, 0.1, 28), Vector3(-40, 3.0, 24.5), Vector3(-36, 0.1, 121.3)]:
		_check(MoonPatches.at(p) == 0.0, "light under the solid roof at %s" % p)
	for p: Vector3 in [Vector3(-100, 0.1, 40), Vector3(-19, 0.1, 43), Vector3(-33, 0.1, 83), Vector3(76, 0.1, -18), Vector3(-13, 0.1, 118)]:
		_check(MoonPatches.at(p) == 0.0, "indoor moonlight outside or in a hall without a map at %s" % p)
	for id: String in MoonPatches.halls():  # patches stay patches: most of a hall's floor is black
		var r: Array = MoonPatches.halls()[id]["rect"]
		var lit := 0
		for j in 40:
			for i in 100:
				lit += 1 if MoonPatches.at(Vector3(lerpf(r[0], r[2], (i + 0.5) / 100.0), 0.1, lerpf(r[1], r[3], (j + 0.5) / 40.0))) > 0.0 else 0
		var most := 16 if id == "odlewnia" else 10  # %; the foundry's tall west windows let more in, agreed in PR #1089
		_check(lit < most * 40, "%s: %d %% of its floor is moonlit" % [id, lit / 40])
