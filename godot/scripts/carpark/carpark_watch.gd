# The watchman of the night car park and his dog (#863): the depot's guard and dog (guard_patrol.gd, guard_brain.gd,
# dog_brain.gd: same brains, models and sounds), spawned from data/carpark/guards.json on a walkable mesh baked here.
# What is this place's own: he SITS IN THE BOOTH (not drawn, its window lit, short sight out of it), steps out when his brain
# has something to look into, does a short round now and then, and goes back in. He hears the saw from above the car.
# The node is "Guards" and offers what net_guards.gd needs (guards, add_dog, place_id). Only the host thinks. A guest has no
# brain: what he shows (man in or out, window) follows from where the host's man is. Test: test/carpark_watch_test.gd.
extends Node

const GameData := preload("res://scripts/game_data.gd")
const Pal := preload("res://scripts/palette.gd")
const ALARMED := ["check", "chase", "search", "caught", "stagger"]
const SEAT_NEAR := 0.3   # metres from the seat at which he counts as sitting in it

var guards: Array[GuardPatrol] = []
var brains: Array[GuardBrain] = []
var dogs: Array[DogBrain] = []
var done := false
var place_id := "carpark"
var net_guards: Node = null   # tests put their own NetGuards here
var seated := true
var region: NavigationRegion3D
var bake_ms := 0.0
var next_round := 0.0         # seconds in the booth before he goes on a round
var heard := 0                # times the saw has turned him (the test reads it)
var window: MeshInstance3D
var seat := Vector3.ZERO
var door := Vector3.ZERO

var cfg: Dictionary
var _round: Array = []
var _home: Array = []         # the door, as often as the round has points (the patrol keeps its index)
var _cars: Array = []
var _window_yaw := 0.0
var _out_in := -1.0
var _hear_in := 0.0
var _full := {}               # his BRAIN numbers as he has them on his feet
var _was_cuffed := false

func start(place: Node3D) -> void:
	name = "Guards"
	place.add_child(self)
	cfg = GameData.load_data("carpark/guards")
	if not bool(cfg.get("enabled", true)):
		done = true
		return
	var b: Dictionary = cfg["booth"]
	seat = Vector3(b["seat"][0], 0, b["seat"][1])
	door = Vector3(b["door"][0], 0, b["door"][1])
	_build_window()
	_bake(place)
	_cars = place.get_children().filter(func(n: Node) -> bool: return String(n.name).begins_with("Cat_"))
	var g := GuardPatrol.create(cfg["guards"][0], cfg["tuning"], bool(cfg.get("night", true)))
	add_child(g)
	guards.append(g)
	_round = g.route
	for p in _round:
		_home.append({"pos": door, "pause": 0.0, "yaw": NAN})
	var host := not multiplayer.has_multiplayer_peer() or multiplayer.is_server()
	g.drive_enabled = false
	g.route = _home
	g.waypoint_reached.connect(_on_waypoint)
	if host:
		brains.append(GuardBrain.attach(g))
		for k: String in (cfg["brain"] as Dictionary):
			if not k.begins_with("_"):
				brains[0].cfg[k] = cfg["brain"][k]
		for k: String in (b["sit"] as Dictionary):
			if not k.begins_with("_"):
				_full[k] = brains[0].cfg[k]
	_sit()
	if host:
		add_dog(0)
	var net := NetGuards.shared(self)
	if net != null:
		net.arrived(self)
	_show()
	done = true

## Gives him his dog, on its chain: the host at the start, a guest because the host's man has one.
func add_dog(i: int) -> DogBrain:
	var c: Dictionary = cfg["dog"]
	var dog := DogBrain.attach(guards[i])
	dog.post = Vector3(c["post"][0], 0, c["post"][1])
	dog.chain = float(c["chainM"])
	dog.post_yaw = deg_to_rad(float(c["yawDeg"]))
	dog.global_position = dog.post
	dog.rotation.y = dog.post_yaw
	dog.reset_physics_interpolation()
	dogs.append(dog)
	return dog

func _physics_process(dt: float) -> void:
	if guards.is_empty():
		return
	_out_from_under()
	_leave_the_caught()
	if not brains.is_empty():
		_hear_saw(dt)
		_think(dt)
	_show()

func _think(dt: float) -> void:
	var g := guards[0]
	var brain := brains[0]
	var alarmed := brain.state in ALARMED
	if not seated:
		if alarmed:
			g.route = _home   # after a scare he goes back in, not on with the round
		elif brain.state in ["patrol", "return"] and is_same(g.route, _home) and Vector2(g.global_position.x - door.x, g.global_position.z - door.z).length() <= 0.7:
			_sit()
		return
	if alarmed:
		if _out_in < 0.0:
			_out_in = float(cfg["booth"]["comeOutS"])
		_out_in -= dt
		if _out_in <= 0.0:
			_step_out(_home)
		return
	_out_in = -1.0
	if brain.state == "return":
		brain.set_state("patrol")   # he never left his chair
	if brain.state == "patrol":
		g.rotation.y = _window_yaw
		next_round -= dt
		if next_round <= 0.0:
			_step_out(_round)

func _sit() -> void:
	var g := guards[0]
	seated = true
	_out_in = -1.0
	g.drive_enabled = false
	g.velocity = Vector3.ZERO
	g.stop()
	g.route = _home
	g.global_position = seat
	g.rotation.y = _window_yaw
	g.reset_physics_interpolation()
	g.model.set_torch(false)
	if not brains.is_empty():
		for k: String in _full:
			brains[0].cfg[k] = cfg["booth"]["sit"][k]
	var every: Array = cfg["round"]["everyS"]
	next_round = randf_range(float(every[0]), float(every[1]))

func _step_out(route: Array) -> void:
	var g := guards[0]
	seated = false
	_out_in = -1.0
	g.global_position = door + Vector3.UP * 0.05
	g.reset_physics_interpolation()
	g.drive_enabled = true
	g.model.set_torch(bool(cfg.get("night", true)))
	for k: String in _full:
		brains[0].cfg[k] = _full[k]
	g.route = route
	if brains[0].state == "patrol":
		g.resume_route(true)   # a round; when alarmed the brain has already told him where to

# The last point of the round: head home.
func _on_waypoint(i: int) -> void:
	var g := guards[0]
	if is_same(g.route, _round) and i == _round.size() - 1:
		g.route = _home

# In the chair he is inside the booth: not drawn, the window lit. From where he is, so a guest's copy does the same.
func _show() -> void:
	var g := guards[0]
	var there := Vector2(g.global_position.x - seat.x, g.global_position.z - seat.z).length() < SEAT_NEAR
	g.model.visible = not there
	window.visible = there

# Grabbed while lying under a car: out from under at once, or you would watch your own cuffing from below (the car alone
# only lets go when the cuffs are on). CuffScene has already stopped your feet; letting go of the car must not give them back.
func _out_from_under() -> void:
	for car: Node3D in _cars:
		if String(car.get("state")) == "idle":
			continue
		var player := get_parent().get_node_or_null("Player")
		var cuffs: Variant = null if player == null else player.get("cuffs")
		if cuffs != null and bool(cuffs.grabbed):
			car.call("_release")
			player.set_physics_process(false)

# The cuffs have just gone on (the screen is still black): you are left beside the booth, facing the edge you rub free on (#1005).
# Only my own player: in a joint raid each machine moves its own.
func _leave_the_caught() -> void:
	var player := get_parent().get_node_or_null("Player") as CharacterBody3D
	var cuffs: Variant = null if player == null else player.get("cuffs")
	var cuffed: bool = cuffs != null and bool(cuffs.cuffed)
	if cuffed and not _was_cuffed:
		var c := GameData.load_data("carpark/caught")
		var edge: Array = c["edges"][0]
		player.global_position = Vector3(c["at"][0], 0.05, c["at"][1])
		player.velocity = Vector3.ZERO
		player.rotation.y = atan2(player.global_position.x - float(edge[0]), player.global_position.z - float(edge[2]))
		player.reset_physics_interpolation()
	_was_cuffed = cuffed

# ---- the saw -------------------------------------------------------------------------------------------------

func _hear_saw(dt: float) -> void:
	_hear_in -= dt
	var car := _cutting_car()
	if car == null:
		_hear_in = 0.0
		return
	if _hear_in > 0.0:
		return
	var c: Dictionary = cfg["cut"]
	_hear_in = float(c["heardEveryS"])
	# (reading the car's own numbers: catalytic_car.gd keeps them to itself)
	var cat: Vector3 = car.get("_cat")
	var at: Vector3 = car.to_global(Vector3(float(car.get("_side")) * (float(car.get("_half")) + 0.55), 0, cat.z))  # beside it: where he walks
	var over: Vector3 = car.to_global(cat)
	over.y = float(c["heardHeightM"])
	if brains[0].hear_point(at, _saw_heard(car), over):
		heard += 1

# How loud the booth takes it: by the tool (cut.json). A friend's tool never comes over the net, his noise does.
func _saw_heard(car: Node3D) -> float:
	var tools: Dictionary = GameData.load_data("carpark/cut")["tools"]
	if bool(car.get("cutting")):
		return float(tools[car.get("tool_id")]["heard"])
	var between := (float(tools["hacksaw"]["noise"]) + float(tools["angle_grinder"]["noise"])) * 0.5
	for s: Node3D in get_tree().get_nodes_in_group(GuardBrain.STAND_IN_GROUP):
		if bool(s.call("is_sensed")) and float(s.get("stealth_noise")) >= between and s.global_position.distance_to(car.to_global(car.get("_cat"))) <= float(cfg["cut"]["guestNearM"]):
			return float(tools["angle_grinder"]["heard"])
	return float(tools["hacksaw"]["heard"])

# Mine, or a friend's in a joint raid (his saw runs on his machine: the host has his car's flag and his noise).
func _cutting_car() -> Node3D:
	var loud := float(GameData.load_data("carpark/cut")["tools"]["hacksaw"]["noise"]) - 0.05
	for car: Node3D in _cars:
		if bool(car.get("cutting")):
			return car
		var taken: Object = car.get("_taken")
		if taken == null or not bool(taken.get("raised")):
			continue
		for s: Node3D in get_tree().get_nodes_in_group(GuardBrain.STAND_IN_GROUP):
			if bool(s.call("is_sensed")) and float(s.get("stealth_noise")) >= loud and s.global_position.distance_to(car.to_global(car.get("_cat"))) <= float(cfg["cut"]["guestNearM"]):
				return car
	return null

# ---- the booth's window --------------------------------------------------------------------------------------

# A lit pane in front of the painted dark glass: the bulb inside, the wall behind it, the rag for a curtain, dirt on the glass.
func _build_window() -> void:
	var booth: Dictionary = GameData.load_data("carpark/sample")["booth"]
	var w: Dictionary = cfg["booth"]["window"]
	var turn := Basis(Vector3.UP, deg_to_rad(float(booth["ry"])))
	var out := turn * Vector3.LEFT
	_window_yaw = atan2(-out.x, -out.z)
	var size := Vector2(float(w["z"][1]) - float(w["z"][0]), float(w["y"][1]) - float(w["y"][0]))
	var img := Image.create(28, 32, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 863
	for y in 32:
		for x in 28:
			var glow := Vector2(x - 9, (y - 6) * 1.2).length() + rng.randf_range(-2.0, 2.0)
			var c: Color = Pal.TORCH_BULB if glow < 6.0 else (Pal.SODIUM_LAMP if glow < 12.0 else (Pal.WALLPAPER if glow < 20.0 else Pal.WALLPAPER_DARK))
			if x > 15 and y < 26 + int(2.0 * sin(x * 1.4)):   # the curtain
				c = Pal.VARNISH if int(x + 0.6 * sin(y * 0.3)) % 4 < 2 else Pal.WOOD_DARK
			if y > 25 and x < 8:   # the shelf with a kettle
				c = Pal.WOOD_DARK if y > 28 or x > 2 else Pal.GUARD_BOOTS
			if rng.randf() < 0.06 + 0.10 * float(y) / 32.0:
				c = Pal.WALLPAPER_DARK   # grime, more of it at the foot
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture = ImageTexture.create_from_image(img)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	var quad := QuadMesh.new()
	quad.size = size
	window = MeshInstance3D.new()
	window.name = "BoothWindow"
	window.mesh = quad
	window.material_override = mat
	window.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var at := Vector3(float(w["x"]), (float(w["y"][0]) + float(w["y"][1])) * 0.5, (float(w["z"][0]) + float(w["z"][1])) * 0.5)
	window.transform = Transform3D(turn * Basis(Vector3.UP, -PI * 0.5), Vector3(booth["at"][0], 0, booth["at"][1]) + turn * at)
	add_child(window)

# ---- the walkable mesh ---------------------------------------------------------------------------------------

# As depot6_nav.gd, but small: baked at once from the place's static colliders, only what the booth door reaches is kept
# (no roofs of cars, garages or skips). No threaded updates: with them the mesh sometimes never joined the map.
func _bake(place: Node3D) -> void:
	var t0 := Time.get_ticks_usec()
	var n: Dictionary = cfg["nav"]
	var site: Dictionary = GameData.load_data("carpark/site")
	var fence: Array = site["lot"]["fence"]
	var nm := NavigationMesh.new()
	nm.cell_size = float(n["cellSize"])
	nm.cell_height = float(n["cellHeight"])
	nm.agent_radius = float(n["agentRadius"])
	nm.agent_height = float(n["agentHeight"])
	nm.agent_max_climb = float(n["maxClimb"])
	nm.agent_max_slope = float(n["maxSlope"])
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_collision_mask = 1
	nm.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_ROOT_NODE_CHILDREN
	nm.filter_baking_aabb = AABB(Vector3(fence[0], float(n["y0"]), fence[1]), Vector3(fence[2] - fence[0], float(n["y1"]) - float(n["y0"]), float(site["forecourt"]["south"]) - float(fence[1])))
	var src := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(nm, src, place)
	NavigationServer3D.bake_from_source_geometry_data(nm, src)
	_keep_reachable(nm)
	var map := place.get_world_3d().navigation_map
	NavigationServer3D.map_set_cell_size(map, float(n["cellSize"]))
	NavigationServer3D.map_set_cell_height(map, float(n["cellHeight"]))
	NavigationServer3D.map_set_use_async_iterations(map, false)
	region = NavigationRegion3D.new()
	region.name = "NavRegion"
	NavigationServer3D.region_set_use_async_iterations(region.get_rid(), false)
	region.navigation_mesh = nm
	add_child(region)
	bake_ms = (Time.get_ticks_usec() - t0) / 1000.0

# Keeps the polygons joined to the one nearest the booth door.
func _keep_reachable(nm: NavigationMesh) -> void:
	var verts := nm.get_vertices()
	var polys: Array[PackedInt32Array] = []
	var edges := {}   # edge -> the polygons on it
	var start := 0
	var best := INF
	for i in nm.get_polygon_count():
		var p := nm.get_polygon(i)
		polys.append(p)
		var centre := Vector3.ZERO
		for k in p.size():
			centre += verts[p[k]] / float(p.size())
			var key := Vector2i(mini(p[k], p[(k + 1) % p.size()]), maxi(p[k], p[(k + 1) % p.size()]))
			if not edges.has(key):
				edges[key] = []
			(edges[key] as Array).append(i)
		var d := centre.distance_to(door)
		if d < best:
			best = d
			start = i
	var near := {}
	for on: Array in edges.values():
		for a: int in on:
			if not near.has(a):
				near[a] = []
			(near[a] as Array).append_array(on)
	var seen := {start: true}
	var todo: Array = [start]
	while not todo.is_empty():
		for j: int in near[todo.pop_back()]:
			if not seen.has(j):
				seen[j] = true
				todo.append(j)
	nm.clear_polygons()
	for i in polys.size():
		if seen.has(i):
			nm.add_polygon(polys[i])
