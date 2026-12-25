# Who is about on the collective farm (#858): stray dogs that lie at their lairs, and a watchman who walks in some minutes
# into the raid, does a round and sits in the workshop's office. The depot's guard and dog (guard_patrol.gd, guard_brain.gd,
# dog_brain.gd), spawned from data/pgr/guards.json on a walkable mesh baked here; the car park's pattern (carpark_watch.gd).
# A dog is a child of a guard (the joint raid copies them in pairs, net_guards.gd), so each lair has a "handler" that is
# nobody: a guard parked under the ground, not drawn, no body, no eyes. What is the pair's own is its "Brain": the dog's
# ears for thrown things. The watchman is parked the same way until he arrives.
# The node is "Guards" and offers what net_guards.gd needs (guards, add_dog, place_id). Only the host thinks.
# Test: test/pgr_watch_test.gd.
extends Node

const GameData := preload("res://scripts/game_data.gd")
const Sense := preload("res://scripts/npc/guard_sense.gd")
const Farm := preload("res://scripts/pgr/pgr_farm.gd")
const CarparkWatch := preload("res://scripts/carpark/carpark_watch.gd")
const ALARMED := ["check", "chase", "search", "caught", "stagger"]
const PARK := Vector3(0.0, -30.0, 0.0)   # where a man who is not there waits
const SEAT_NEAR := 0.7                   # metres from the seat at which he sits down

var guards: Array[GuardPatrol] = []   # one handler per lair, then the watchman
var brains: Array[GuardBrain] = []    # the watchman's, once he has arrived (host)
var dogs: Array[DogBrain] = []
var watchman: GuardPatrol
var place_id := "kolkhoz"
var net_guards: Node = null   # tests put their own NetGuards here
var done := false
var arrive_in := 0.0          # seconds of the raid until he walks in (host)
var arrived := false
var seated := false
var next_round := 0.0         # seconds in the office before he goes out again
var seat := Vector3.ZERO
var region: NavigationRegion3D
var bake_ms := 0.0

var cfg: Dictionary
var _packs := {}              # dog -> what this file keeps about it (see _tick_dog)
var _round: Array = []
var _home: Array = []         # the seat, as often as the round has points (the patrol keeps its index)
var _full := {}               # his BRAIN numbers as he has them on his feet
var _seat_yaw := 0.0
var _host := true
var _was_cuffed := false

# The dog's ears, where the thrown things look for a guard's ("Brain" under its handler, Throwing.make_noise).
class LairEars extends Node:
	var state := "patrol"   # net_guards.gd reads these two of every "Brain"
	var peace := {}
	var watch: Node
	var lair := 0

	func hear_point(pos: Vector3, loudness: float, _source := Vector3.INF) -> bool:
		return watch.dog_hears(lair, pos, loudness)

# Plan (x, n) to the world, as pgr_site.gd.
static func at(p: Array, y := 0.05) -> Vector3:
	return Vector3(float(p[0]), y, -float(p[1]))

func start(place: Node3D) -> void:
	name = "Guards"
	place.add_child(self)
	cfg = GameData.load_data("pgr/guards")
	if not bool(cfg.get("enabled", true)):
		done = true
		return
	_host = not multiplayer.has_multiplayer_peer() or multiplayer.is_server()
	_bake(place)
	var w: Dictionary = cfg["watchman"]
	seat = at(w["seat"])
	_seat_yaw = deg_to_rad(float(w["seatYawDeg"]))
	for i in (cfg["dogs"]["lairs"] as Array).size():
		var g := _nobody({"id": "L%d" % i})
		g.collision_layer = 0
		g.collision_mask = 0
		if _host:
			var ears := LairEars.new()
			ears.name = "Brain"
			ears.watch = self
			ears.lair = i
			g.add_child(ears)
	watchman = _nobody({"id": "W", "variant": w["variant"], "speed": w["speed"], "runSpeed": w["runSpeed"]})
	for p: Dictionary in w["route"]:
		var yaw := deg_to_rad(float(p["look_yaw"])) if p.has("look_yaw") else NAN
		_round.append({"pos": at([p["x"], p["n"]]), "pause": float(p.get("pause_s", 0.0)), "yaw": yaw})
		_home.append({"pos": seat, "pause": 0.0, "yaw": NAN})
	watchman.floor_max_angle = deg_to_rad(float(w["floorMaxDeg"]))
	watchman.waypoint_reached.connect(_on_waypoint)
	if _host:
		for i in (cfg["dogs"]["lairs"] as Array).size():
			add_dog(i)
		var after: Array = w["arriveAfterS"]
		arrive_in = randf_range(float(after[0]), float(after[1]))
	var net := NetGuards.shared(self)
	if net != null:
		net.arrived(self)
	_show()
	done = true

func _nobody(def: Dictionary) -> GuardPatrol:
	var g := GuardPatrol.create(def, cfg["tuning"], false)
	add_child(g)
	g.drive_enabled = false
	g.global_position = PARK
	guards.append(g)
	return g

## The dog of lair `i`, lying there: the host at the start, a guest because the host has one.
func add_dog(i: int) -> DogBrain:
	var lair: Dictionary = cfg["dogs"]["lairs"][i]
	var dog := DogBrain.attach(guards[i])
	dog.stray = true
	dog.post = at(lair["at"])
	dog.chain = float(cfg["dogs"]["lairM"])
	dog.post_yaw = deg_to_rad(float(lair["yawDeg"]))
	dog.global_position = dog.post
	dog.rotation.y = dog.post_yaw
	dog.reset_physics_interpolation()
	dogs.append(dog)
	_packs[dog] = {"lair": i, "bark": 0.0, "loud": 0.0, "told": false, "heard": Vector3.INF, "sniff": Vector3.INF, "deaf": 0.0}
	return dog

func _physics_process(dt: float) -> void:
	if watchman == null:
		return
	_leave_the_caught()
	if _host:
		for dog in dogs:
			_tick_dog(dog, dt)
		_tick_watchman(dt)
	_show()

# ---- the stray dogs ------------------------------------------------------------------------------------------

## A noise at `pos` for the dog of lair `lair`: a lying dog with ears good enough goes to see (next step, so that a sausage,
## which lures it by itself in the same breath, is not taken for a pebble). Another dog's bark or bite is not such a noise:
## each dog comes only for what it smells or hears of YOU.
func dog_hears(lair: int, pos: Vector3, loudness: float) -> bool:
	for dog in dogs:
		var pack: Dictionary = _packs[dog]
		if int(pack["lair"]) != lair or dog.state != "heel" or float(pack["deaf"]) > 0.0:
			continue
		for other in dogs:
			if pos.distance_to(other.global_position) < 0.6:
				return false
		var ears := dog.global_position + Vector3(0.0, 0.4, 0.0)
		var walls: int = dog.call("_walls", ears, pos + Vector3(0.0, 0.1, 0.0), null)
		var threshold := Sense.hear_threshold(float(dog.cfg["hearRunning"]))
		if Sense.hearing_margin(loudness * 100.0, ears.distance_to(pos), threshold, Sense.wall_muffle(walls)) < 1.0:
			return false
		pack["heard"] = pos
		return true
	return false

func _tick_dog(dog: DogBrain, dt: float) -> void:
	var pack: Dictionary = _packs[dog]
	var c: Dictionary = cfg["dogs"]
	pack["deaf"] = maxf(0.0, float(pack["deaf"]) - dt)
	var heard: Vector3 = pack["heard"]
	if heard.is_finite():
		pack["heard"] = Vector3.INF
		var rest: float = dog.get("_rest")
		if dog.state == "heel" and dog.lure(heard):   # the sausage's way there, without its meal's rest
			dog.set("_rest", rest)
			pack["sniff"] = heard
			pack["deaf"] = float(c["noiseAgainS"])
	var sniff: Vector3 = pack["sniff"]
	if sniff.is_finite():
		if dog.state != "sausage" or dog.lure_pos != sniff:
			pack["sniff"] = Vector3.INF
		else:
			var man := _under_its_nose(dog)
			if man != null:
				pack["sniff"] = Vector3.INF
				dog.set("_rest", 0.0)
				dog.call("_set_state", "bark")   # let_go() refuses a dog busy with a sausage
				dog.let_go(man)
	# Nobody lets a stray off a lead: after a few barks it comes by itself.
	pack["bark"] = float(pack["bark"]) + dt if dog.state == "bark" else 0.0
	if float(pack["bark"]) >= float(c["comeAfterS"]) and not dog.best.is_empty() and is_instance_valid(dog.best["player"]):
		dog.let_go(dog.best["player"])
	if not dog.state in ["bark", "loose"]:
		pack["loud"] = 0.0
		pack["told"] = false
		return
	pack["loud"] = float(pack["loud"]) + dt
	if not pack["told"] and float(pack["loud"]) >= float(c["barkBringsS"]) and not brains.is_empty():
		# from his own ears: however far, he has heard it; he walks to the dog
		pack["told"] = brains[0].hear_point(dog.global_position, 1.0, watchman.eye_position())

func _under_its_nose(dog: DogBrain) -> Node3D:
	for p: Node3D in GuardBrain.senseable(get_tree()):
		if GuardBrain.is_cuffed(p) or (p.has_method("is_sensed") and not p.call("is_sensed")):
			continue
		var r := dog.perceive(p)
		if float(r["dist"]) <= float(cfg["dogs"]["noiseSniffM"]) and int(r["walls"]) == 0:
			return p
	return null

# ---- the watchman --------------------------------------------------------------------------------------------

func _tick_watchman(dt: float) -> void:
	if not arrived:
		arrive_in -= dt
		if arrive_in <= 0.0:
			_arrive()
		return
	var brain := brains[0]
	var alarmed := brain.state in ALARMED
	if not seated:
		if brain.state in ["patrol", "return"] and is_same(watchman.route, _home) and Vector2(watchman.global_position.x - seat.x, watchman.global_position.z - seat.z).length() <= SEAT_NEAR:
			_sit()
		return
	if alarmed:
		_stand_up()
		return
	if brain.state == "return":
		brain.set_state("patrol")   # he never left his chair
	if brain.state == "patrol":
		watchman.rotation.y = _seat_yaw
		next_round -= dt
		if next_round <= 0.0:
			_stand_up()
			_walk_round()

func _arrive() -> void:
	arrived = true
	var w: Dictionary = cfg["watchman"]
	watchman.global_position = at(w["from"], 0.1)
	watchman.rotation.y = 0.0   # north, in through the gate
	watchman.reset_physics_interpolation()
	watchman.drive_enabled = true
	watchman.model.set_torch(bool(cfg.get("night", true)))
	brains.append(GuardBrain.attach(watchman))
	for k: String in (w["brain"] as Dictionary):
		if not k.begins_with("_"):
			brains[0].cfg[k] = w["brain"][k]
	for k: String in (w["sit"] as Dictionary):
		if not k.begins_with("_"):
			_full[k] = brains[0].cfg[k]
	_walk_round()

func _walk_round() -> void:
	watchman.route = _round
	watchman.set("_idx", 0)
	watchman.resume_route(false)

func _sit() -> void:
	seated = true
	watchman.drive_enabled = false
	watchman.velocity = Vector3.ZERO
	watchman.stop()
	watchman.rotation.y = _seat_yaw
	for k: String in _full:
		brains[0].cfg[k] = cfg["watchman"]["sit"][k]
	var every: Array = cfg["watchman"]["everyS"]
	next_round = randf_range(float(every[0]), float(every[1]))

func _stand_up() -> void:
	seated = false
	watchman.drive_enabled = true
	watchman.route = _home
	for k: String in _full:
		brains[0].cfg[k] = _full[k]

# The last point of the round: home to the office.
func _on_waypoint(i: int) -> void:
	if is_same(watchman.route, _round) and i == _round.size() - 1:
		watchman.route = _home

# Not there yet = not drawn. From where he is, so a guest's copy does the same.
func _show() -> void:
	for i in guards.size() - 1:
		guards[i].model.visible = false
	watchman.model.visible = watchman.global_position.y > PARK.y + 5.0

# The cuffs have just gone on (the screen is still black): you are left inside the gate, facing the way to the edge you rub free on.
# Only my own player: in a joint raid each machine moves its own.
func _leave_the_caught() -> void:
	var player := get_parent().get_node_or_null("Player") as CharacterBody3D
	var cuffs: Variant = null if player == null else player.get("cuffs")
	var cuffed: bool = cuffs != null and bool(cuffs.cuffed)
	if cuffed and not _was_cuffed:
		var c := GameData.load_data("pgr/caught")
		var edge: Array = c["edges"][0]
		player.global_position = Vector3(c["at"][0], 0.1, c["at"][1])
		player.velocity = Vector3.ZERO
		player.rotation.y = atan2(player.global_position.x - float(edge[0]), player.global_position.z - float(edge[2]))
		player.reset_physics_interpolation()
	_was_cuffed = cuffed

# ---- the walkable mesh ---------------------------------------------------------------------------------------

# As the car park's (carpark_watch.gd), plus the workshop's pit cut out. No threaded updates: with them the mesh sometimes
# never joined the map.
func _bake(place: Node3D) -> void:
	var t0 := Time.get_ticks_usec()
	var n: Dictionary = cfg["nav"]
	var site: Dictionary = GameData.load_data("pgr/site")
	var size: Array = site["size"]
	var south := float(site["forecourt"]["south"])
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
	nm.filter_baking_aabb = AABB(Vector3(0.0, float(n["y0"]), -float(size[1])), Vector3(float(size[0]), float(n["y1"]) - float(n["y0"]), float(size[1]) - south))
	var src := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(nm, src, place)
	var pit := Farm.pit_rect().grow(float(n["pitMarginM"]))
	var y0 := float(n["y0"])
	src.add_projected_obstruction(PackedVector3Array([Vector3(pit.position.x, y0, pit.position.y), Vector3(pit.end.x, y0, pit.position.y),
		Vector3(pit.end.x, y0, pit.end.y), Vector3(pit.position.x, y0, pit.end.y)]), y0, float(n["y1"]) - y0, true)
	NavigationServer3D.bake_from_source_geometry_data(nm, src)
	var keep := CarparkWatch.new()   # only its island filter: keeps what is joined to `door`
	keep.door = at(n["seed"])
	if nm.get_polygon_count() > 0:
		keep.call("_keep_reachable", nm)
	keep.free()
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
