# The night car park raid place (#861): the map entry and its night rules, the trip there and home with the raid's bookkeeping, the scene and its parts,
# a way on foot from the gate to the free side of every car marked workable, clear ground there, no way off the lot, the dying lamp, and the pictures' limits.
#   godot --headless --path godot --fixed-fps 60 -s res://test/carpark_site_test.gd        prints "CARPARK SITE OK"
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const Travel := preload("res://scripts/travel.gd")
const NightGate := preload("res://scripts/night_gate.gd")
const RaidRunScript := preload("res://scripts/raid_run.gd")
const PlacesScript := preload("res://scripts/places.gd")
const Pal := preload("res://scripts/palette.gd")
const CELL := 0.25        # the walking map
const CLEAR_LONG := 2.2   # length of the clear ground beside a workable car
const PARTS := ["Look/SiteGround00", "Look/SiteGround35", "Look/Garages", "Look/GaragesB", "Look/Booth", "Look/SitePuddles", "LampCars/Light", "LampGarages/Light", "LampNorth/Light", "LampDying/Flicker",
	"BoothBulb", "DarkEdge/Wood", "DarkEdge/Blocks", "DarkEdgeEnd/Wood", "FarGround", "RetroPass", "RaidRun/Vehicle", "BikeDoor", "ExitMarkers", "Pickups"]
const SHEETS := ["garages_b", "skips", "kiosk", "trees", "kerb", "junk", "site_puddles"]

var _bad := 0
var _cfg: Dictionary
var _player: CharacterBody3D
var _places: Node
var _gs: Node

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, what: String) -> void:
	if not ok:
		_bad += 1
		print("FAIL: ", what)

func _run() -> void:
	await process_frame
	_places = root.get_node("Places")
	_places.autostart = false
	_gs = root.get_node("GameState")
	_gs.reset_state()
	_cfg = GameData.load_data("carpark/site")
	var entry: Dictionary = root.get_node("Net").raid.place_info("carpark")
	_check(entry.get("scene") == "carpark" and entry.get("raid", false) and entry.get("name") == "Parking", "map entry: %s" % entry)
	_check(NightGate.has_rule("carpark") and NightGate.wait_text("carpark", _gs, Travel.minutes_for(entry, _gs)) != "", "no night rule / waiting")
	_check(RaidRunScript.duration_for("carpark") == RaidRunScript.duration_for("depot"), "raid length differs from the depot")
	var info := {}
	for id: String in ["kolkhoz", "depot"]:
		info[id] = Travel.minutes_for(root.get_node("Net").raid.place_info(id), _gs)
	_check(Travel.minutes_for(entry, _gs) > info["kolkhoz"] and Travel.minutes_for(entry, _gs) < info["depot"], "the trip takes %d min, PGR and depot %s" % [Travel.minutes_for(entry, _gs), info])

	await _places.go(PlacesScript.home_id)
	var before := NightGate.abs_now(_gs)
	Travel.go(current_scene, entry, 0.05, 0.05)
	for i in 600:
		await physics_frame
		if current_scene != null and current_scene.scene_file_path.ends_with("carpark.tscn"):
			break
	if current_scene == null or not current_scene.scene_file_path.ends_with("carpark.tscn"):
		_check(false, "the trip did not arrive")
		return _end()
	var place := current_scene as Node3D
	for i in 40:
		await physics_frame
	_check(_places.current == "carpark", "current place is %s" % _places.current)
	_check(NightGate.abs_now(_gs) - before > Travel.minutes_for(entry, _gs), "no waiting until night")
	for p: String in PARTS:
		_check(place.has_node(p), "missing part " + p)
	_player = place.get_node("Player")
	_check(absf(_player.global_position.y) < 0.03, "player at y %.3f" % _player.global_position.y)
	_check(_player.global_position.z > float(_cfg["lot"]["fence"][3]) + 1.0, "the player does not start outside the gate")
	_looks(place)
	_pictures()
	_cars(place)
	_edges(place)
	_dying(place.get_node("LampDying"))

	# home through the vehicle
	_gs.state["bag"] = ["medal"]
	var run := place.get_node("RaidRun")
	_check(bool(run.get("running")) and float(run.get("remaining")) > 1700.0, "the raid clock does not run")
	place.get_node("BikeDoor").call("use")
	for i in 900:
		await physics_frame
		if _places.current == PlacesScript.home_id and not _places.fading:
			break
	_check(_places.current == PlacesScript.home_id and _gs.state["place"] == PlacesScript.home_id, "home is not where we ended: %s" % _places.current)
	_check(_gs.state["bag"] == ["medal"], "the bag did not come home: %s" % [_gs.state["bag"]])
	_check(String(_places.last_note).begins_with("Przywiozłeś: 1"), "no end-of-raid note: %s" % _places.last_note)
	_end()

func _end() -> void:
	print("CARPARK SITE OK" if _bad == 0 else "CARPARK SITE FAILED: %d" % _bad)
	quit(0 if _bad == 0 else 1)

# Nothing is one flat colour, one shadow lamp at most, a car for every line of the data.
func _looks(place: Node3D) -> void:
	var shadows := 0
	for l: Light3D in place.find_children("*", "Light3D", true, false):
		var worn := _player.is_ancestor_of(l) or place.get_node("RaidRun").is_ancestor_of(l)  # the torch, the lamp inside the wrist watch's own picture
		if not l is DirectionalLight3D and l.shadow_enabled and not worn:
			shadows += 1
	_check(shadows <= 1, "%d shadow lamps, at most 1" % shadows)
	var tris := 0
	var meshes := place.get_node("Look").get_children()
	for mi: MeshInstance3D in meshes:
		tris += mi.mesh.get_faces().size() / 3
		_check((mi.material_override as StandardMaterial3D).albedo_texture != null, "one flat colour on " + mi.name)
	var cars: Array = _cfg["cars"]["list"]
	var work := cars.filter(func(c: Dictionary) -> bool: return c.has("work"))
	_check(cars.size() >= 12 and cars.size() <= 14 and work.size() >= 5 and work.size() <= 6, "%d cars, %d workable" % [cars.size(), work.size()])
	for c: Dictionary in cars:
		var id := String(c["id"]).to_pascal_case()
		_check(place.has_node("Look/" + id) and place.has_node(id), "no picture or no collider for " + id)
	print("carpark site: %d meshes, %d triangles, %d cars, %d workable" % [meshes.size(), tris, cars.size(), work.size()])

func _pictures() -> void:
	var allowed := {}
	var consts := (Pal.new().get_script() as GDScript).get_script_constant_map()
	for k: String in consts:
		if consts[k] is Color:
			allowed[(consts[k] as Color).to_rgba32() >> 8] = true
	var sheets := SHEETS.duplicate()
	for c: Dictionary in _cfg["cars"]["list"]:
		if not c.has("sample"):
			sheets.append(c["id"])
	for i in int(_cfg["ground"]["count"][1]):
		for k in int(_cfg["ground"]["count"][0]):
			sheets.append("site_ground_%d%d" % [i, k])
	for f: String in sheets:
		var im := (load("res://materials/carpark/%s.png" % f) as Texture2D).get_image()
		_check(im.get_width() <= 512 and im.get_height() <= 512, f + " is bigger than 512 px")
		_check(im.has_mipmaps(), f + " has no mipmaps: it would shimmer")
		var seen := {}
		var outside := 0
		for y in range(0, im.get_height(), 3):
			for x in range(0, im.get_width(), 3):
				var c := im.get_pixel(x, y)
				if c.a > 0.5:
					var key := c.to_rgba32() >> 8
					seen[key] = true
					outside += 0 if allowed.has(key) else 1
		_check(outside == 0, "%s: %d pixels outside the palette" % [f, outside])
		_check(seen.size() >= 6 and seen.size() <= 24, "%s: %d colours" % [f, seen.size()])

# Everywhere the player's own body can walk to from the gate, on a grid; then the free side of each workable car has to be in it, and empty.
func _cars(place: Node3D) -> void:
	var space := place.get_world_3d().direct_space_state
	var body: CollisionShape3D = null
	for n in _player.get_children():
		if n is CollisionShape3D:
			body = n
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = body.shape
	q.exclude = [_player.get_rid()]
	q.collision_mask = _player.collision_mask
	var lift := body.position + Vector3.UP * 0.06  # just off the ground
	var free := func(c: Vector2i) -> bool:
		q.transform = Transform3D(Basis.IDENTITY, Vector3(c.x * CELL, 0, c.y * CELL) + lift)
		return space.intersect_shape(q, 1).is_empty()
	var start := Vector2i(roundi(5.0 / CELL), roundi(12.0 / CELL))
	_check(free.call(start), "the ground before the gate is not free")
	var seen := {start: true}
	var todo: Array[Vector2i] = [start]
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n := c + d
			if not seen.has(n):
				seen[n] = free.call(n)
				if seen[n]:
					todo.append(n)
	var walked := 0
	var f: Array = _cfg["lot"]["fence"]
	for c: Vector2i in seen:
		if seen[c]:
			walked += 1
			var x := c.x * CELL
			var z := c.y * CELL
			var out: Dictionary = _cfg["forecourt"]
			if not (x > f[0] and x < f[2] and z > f[1] and z < f[3]) and not (x > out["x"][0] and x < out["x"][1] and z >= f[3] - 0.1 and z < out["south"]):
				_check(false, "one can walk off the lot at %.2f, %.2f" % [x, z])
				break
	_check(walked * CELL * CELL > 1900.0, "only %.0f m2 can be walked on" % (walked * CELL * CELL))
	print("  %.0f m2 to walk on" % (walked * CELL * CELL))
	var sizes := GameData.load_data("carpark/cars")
	for c: Dictionary in _cfg["cars"]["list"]:
		if not c.has("work"):
			continue
		var s: Dictionary = sizes[c["id"]]
		var side := float(c["work"]["side"])
		var clear := float(c["work"]["clear"])
		var at := Transform3D(Basis(Vector3.UP, deg_to_rad(float(c["ry"]))), Vector3(c["at"][0], 0, c["at"][1]))
		var cat := Vector3(s["cat"][0], s["cat"][1], s["cat"][2])
		_check(clear >= 0.9 and cat.x * side > 0.0, "%s: the converter hangs on the other side, or %.2f m is too little" % [c["id"], clear])
		_check(float(s["sill"]) >= 0.34, "%s: its sill is only %.2f m up" % [c["id"], s["sill"]])
		var ground := BoxShape3D.new()  # a lying person's place: as wide as promised, as long as he is with bent knees, up to standing height
		ground.size = Vector3(clear - 0.02, 1.6, CLEAR_LONG)
		var g := PhysicsShapeQueryParameters3D.new()
		g.shape = ground
		var half := float(s["size"][0]) * 0.5
		g.transform = at * Transform3D(Basis.IDENTITY, Vector3(side * (half + clear * 0.5 + 0.01), 0.87, cat.z))
		g.exclude = [_player.get_rid()]
		var hit := space.intersect_shape(g, 4)
		_check(hit.is_empty(), "%s: the ground beside it is taken by %s" % [c["id"], hit.map(func(h: Dictionary) -> String: return h["collider"].name)])
		var stand := at * Vector3(side * (half + clear * 0.55), 0, cat.z)
		var cell := Vector2i(roundi(stand.x / CELL), roundi(stand.z / CELL))
		_check(seen.get(cell, false), "%s: cannot walk from the gate to its free side at %.2f, %.2f" % [c["id"], stand.x, stand.z])
		var pipe := at * cat
		print("  %-9s at %6.2f, %6.2f  free side %6.2f, %6.2f  converter %6.2f, %4.2f, %6.2f  sill %.2f" % [c["id"], c["at"][0], c["at"][1], stand.x, stand.z, pipe.x, pipe.y, pipe.z, s["sill"]])

# No hole in the edge of the lot and of the yard before the gate, also from the top of a garage or a skip.
func _edges(place: Node3D) -> void:
	var f: Array = _cfg["lot"]["fence"]
	var o: Dictionary = _cfg["forecourt"]
	var g: Array = GameData.load_data("carpark/sample")["fence"]["gate"]
	var ring := [[Vector2(g[0], f[3]), Vector2(f[0], f[3])], [Vector2(f[0], f[3]), Vector2(f[0], f[1])], [Vector2(f[0], f[1]), Vector2(f[2], f[1])], [Vector2(f[2], f[1]), Vector2(f[2], f[3])], [Vector2(f[2], f[3]), Vector2(g[1], f[3])],
		[Vector2(o["x"][0], f[3]), Vector2(o["x"][0], o["south"])], [Vector2(o["x"][0], o["south"]), Vector2(o["x"][1], o["south"])], [Vector2(o["x"][1], o["south"]), Vector2(o["x"][1], f[3])]]
	var space := place.get_world_3d().direct_space_state
	var ball := SphereShape3D.new()
	ball.radius = 0.2
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = ball
	var holes := 0
	for r: Array in ring:
		var a: Vector2 = r[0]
		var b: Vector2 = r[1]
		var n := ceili(a.distance_to(b) / 0.35)
		for i in n + 1:
			var p := a.lerp(b, float(i) / n)
			for y: float in [0.5, 3.0, 6.0]:
				q.transform.origin = Vector3(p.x, y, p.y)
				holes += 1 if space.intersect_shape(q, 1).is_empty() else 0
	_check(holes == 0, "%d holes in the edge of the lot" % holes)
	_check(not _player.test_move(Transform3D(Basis.IDENTITY, Vector3(5.0, 0.03, 13.0)), Vector3(0, 0, -9)), "cannot walk in through the gate")

# The dying lamp is dark most of the time but does catch.
func _dying(lamp: Node3D) -> void:
	var flicker := lamp.get_node("Flicker")
	var on := 0
	for i in 6000:
		flicker.call("_process", 0.02)
		on += 1 if (lamp.get_node("Light") as Light3D).visible else 0
	_check(on > 60 and on < 2400, "the dying lamp is lit %d of 6000 steps" % on)
	print("  the dying lamp is lit %.0f %% of the time" % (on / 60.0))
