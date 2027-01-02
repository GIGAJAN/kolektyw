# A railway guard that WALKS (#538): a CharacterBody3D with the guard model (scenes/npc/railway_guard.tscn) as a child, a
# capsule collider (radius 0.3, height 1.8) and a NavigationAgent3D that follows the baked walkable mesh. No brain yet:
# he walks a looping route of points, stops at some and looks around. The brain (#539) takes the wheel through the API:
#   go_to(point, run)     walk or run to a point and stop there (signal `arrived`)
#   stop()                stand still (pose idle) until told otherwise
#   resume_route(nearest) go back to the beat, to the nearest route point (default) or the one he was heading for
#   is_arrived()          has he reached the point he was sent to (a route point or a go_to point)
#   set_running(on)       walk speed / run speed (and the walk / run animation) while patrolling or going somewhere
#   signals               waypoint_reached(index), arrived, stuck_skipped(index)
# MULTIPLAYER LATER: movement and route logic should run on the HOST only. `drive_enabled` = false makes this node a
# puppet (it never moves itself; a client would just copy the host's position, yaw and `state`). No networking here.
# Facing: his forward is -Z (the model's), so rotation.y = atan2(-dir.x, -dir.z). Numbers: data/depot6/guards.json.
# Test: test/guard_patrol_test.gd. Stairs and kerbs: player_stairs.gd.
class_name GuardPatrol
extends CharacterBody3D

signal waypoint_reached(index: int)
signal arrived
signal stuck_skipped(index: int)

const GUARD_SCENE := preload("res://scenes/npc/railway_guard.tscn")
const NavReady := preload("res://scripts/npc/nav_ready.gd")
const StairsScript := preload("res://scripts/player_stairs.gd")   # low steps and kerbs, as the player takes them
const GameData := preload("res://scripts/game_data.gd")
const WORLD_MASK := 1     # what he walks on and bumps into (physics layer "world")
const GUARD_LAYER := 2    # his own layer: rays and the player's body do not hit him yet (the brain decides when they should)
const RADIUS := 0.3       # = the navmesh agent (shells.json "nav")
const HEIGHT := 1.8
const EDGE_REACH := 0.02  # m: _slide() looks this far round him for what holds him ...
const EDGE_HEIGHTS := [0.4, 0.8, 1.2, 1.5]   # ... at these heights
const UNDER := 1.3        # m: a corner of the path no higher over his feet than this is on his floor
const CLIMB_FOR := 1.5    # s: so long he feels for steps after something held him
const SLOWED := 0.6       # s without getting on (_watch_stuck) that count as held
const OFF_WAY := 0.3     # m beside the walkable mesh that count as off it
const CRAWL := 0.35      # he got less far than this share of what he wanted: something holds him
const ANEW_EVERY := 1.0  # s: not more often than this he looks for his way again (_way_anew)
const LEDGE := 0.8        # m: something this high in his way he hops onto, when the mesh leads up there (the platform)
const EDGE_STEP := 0.005  # m: how far it moves him off it

var guard_id := ""
var variant := "kaban"
var walk_speed := 1.05
var run_speed := 2.25
var route: Array = []         # [{pos: Vector3, pause: float, yaw: float (radians, NAN = keep heading)}]
var start_index := 0
var torch_on := true
var drive_enabled := true     # false = a puppet: it does not move itself (see the header)
var follower := false         # has no beat of his own, only a place to start: GuardDuo walks him (#1105)
var check_speed := 0.0        # m/s when walking over to look at something; 0 = his walking speed
var brain_over := {}          # this man's own brain numbers, over data/guard_brain.json
var tuning := {}
var model: RailwayGuard
var agent: NavigationAgent3D
var _stairs := StairsScript.new(GameData.load_data("player")["PLAYER"])
var _climb_left := 0.0
var _put_from := Vector3.INF   # where _put_back last took him from
var _anew_left := 0.0
var _corner := 0   # which corner of the path he walks to, see _next_corner()
var stuck_count := 0          # how many times he gave up a point (the test and the debug print read it)
var visits := {}              # route index -> how many times he got there

var _state := "patrol"        # patrol | pause | goto | hold
var _idx := 0
var _speed := 1.05
var _own_pace := 0.0       # walk_speed before set_pace
var _hurrying := false   # until the next route point (hurry)
var _running := false
var _target := Vector3.ZERO
var _arrived := false
var _pause_left := 0.0
var _pause_yaw := NAN
var _stuck_ref := Vector3.ZERO
var _stuck_t := 0.0
var _nav_ok := false         # the walkable mesh has answered (#791): until then he stands still and asks it nothing

## Builds a guard from one entry of data/depot6/guards.json ("tuning" = the shared numbers). Add him to the tree afterwards.
static func create(def: Dictionary, tuning_cfg: Dictionary, night := true) -> GuardPatrol:
	var g := GuardPatrol.new()
	g.guard_id = String(def.get("id", ""))
	g.name = "Guard" + g.guard_id
	g.variant = String(def.get("variant", "kaban"))
	g.walk_speed = float(def.get("speed", 1.05))
	g.run_speed = float(def.get("runSpeed", 2.25))
	g.check_speed = float(def.get("checkSpeed", 0.0))
	g.brain_over = def.get("brain", {})
	g.follower = def.has("follows")
	g.start_index = int(def.get("start", 0))
	g.tuning = tuning_cfg
	g.torch_on = night
	g.route = parse_route(def.get("route", []))
	return g

## A route of guards.json ({x, z, pause_s, look_yaw}) as `route` wants it.
static func parse_route(points: Array) -> Array:
	var out: Array = []
	for p: Dictionary in points:
		var yaw := NAN
		if p.has("look_yaw"):
			yaw = deg_to_rad(float(p["look_yaw"]))
		out.append({"pos": Vector3(float(p["x"]), 0.0, float(p["z"])), "pause": float(p.get("pause_s", 0.0)), "yaw": yaw})
	return out

func _ready() -> void:
	add_to_group("guard")
	collision_layer = 1 << (GUARD_LAYER - 1)
	collision_mask = WORLD_MASK | WorldLayers.MESH
	floor_snap_length = 0.2
	# Godot stops a body dead that walks into a wall within 15 degrees of head-on. On the corner of a garage that held him for good, his path
	# leading round the corner just past it (#1165): he slides along at any angle.
	wall_min_slide_angle = 0.0
	var shape := CapsuleShape3D.new()
	shape.radius = RADIUS
	shape.height = HEIGHT
	var col := CollisionShape3D.new()
	col.name = "Collider"
	col.shape = shape
	col.position = Vector3(0.0, HEIGHT / 2.0, 0.0)
	add_child(col)
	agent = NavigationAgent3D.new()
	agent.name = "NavAgent"
	agent.radius = RADIUS
	agent.height = HEIGHT
	agent.path_desired_distance = float(tuning.get("pathDesired", 0.35))
	agent.target_desired_distance = float(tuning.get("arriveRadius", 0.5))
	agent.avoidance_enabled = false
	agent.path_search_max_polygons = 0  # no limit, as Depot6Nav.path(): the default stops short on a long way
	add_child(agent)
	agent.link_reached.connect(_on_link)
	agent.path_changed.connect(func() -> void: _corner = 0)
	model = GUARD_SCENE.instantiate() as RailwayGuard
	model.variant = variant
	add_child(model)
	model.set_torch(torch_on)
	_speed = walk_speed
	_idx = clampi(start_index, 0, maxi(route.size() - 1, 0))
	if not route.is_empty():
		global_position = route[_idx].pos + Vector3(0.0, 0.05, 0.0)   # moved onto the mesh by _nav_sync()
		reset_physics_interpolation()
		if follower:
			stop()
		else:
			_go_to_waypoint()
		NavReady.wait(self)
		_nav_sync()

# --- API for the brain ---------------------------------------------------------------------------------

func go_to(point: Vector3, run := false, speed := 0.0) -> void:
	_state = "goto"
	_running = run
	_speed = speed if speed > 0.0 else (run_speed if run else walk_speed)
	_set_target(point)
	_play_move()

## go_to for a target that moves: the stuck watch keeps counting, or re-aiming twice a second would never let it end.
func retarget(point: Vector3, run: bool, speed: float) -> void:
	if _state != "goto":
		go_to(point, run, speed)
		return
	_running = run
	_speed = speed
	_aim(point)
	_play_move()

func stop() -> void:
	_state = "hold"
	_arrived = false
	model.play("idle")

## Back to the beat: to the nearest route point (nearest = true) or to the one he was heading for before.
func resume_route(nearest := true) -> void:
	if route.is_empty():
		return
	if follower:
		stop()   # he goes back to the man he follows, not to a point
		return
	if nearest:
		var best := INF
		for i in route.size():
			var d := _flat(route[i].pos - global_position).length()
			if d < best:
				best = d
				_idx = i
	_hurrying = false
	_running = false
	_speed = walk_speed
	_go_to_waypoint()

## His strolling pace times `k`, from now on (the depot's alarm, #1131); 1 = his own again.
func set_pace(k: float) -> void:
	if _own_pace <= 0.0:
		_own_pace = walk_speed
	walk_speed = _own_pace * k
	if _state == "patrol" and not _running and not _hurrying:
		_speed = walk_speed
		_play_move()

## A brisk walk to the route point he is heading for now, his own pace again from there on (#1131).
func hurry(speed: float) -> void:
	_hurrying = true
	_speed = maxf(walk_speed, speed)
	_play_move()

func set_running(on: bool) -> void:
	_running = on
	_speed = run_speed if on else walk_speed
	if _state == "patrol" or _state == "goto":
		_play_move()

func is_arrived() -> bool:
	return _arrived

func get_state() -> String:
	return _state

func current_index() -> int:
	return _idx

func forward() -> Vector3:
	return -global_basis.z

func eye_position() -> Vector3:
	return global_position + Vector3(0.0, model.eye_height(), 0.0)

# --- movement ------------------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if drive_enabled:
		step(delta)

## One movement step. _physics_process calls it with the physics step; tests call it by hand (with drive_enabled = false).
func step(dt: float) -> void:
	if not _nav_sync():
		velocity = Vector3.ZERO
		return
	match _state:
		"pause":
			_step_pause(dt)
		"hold":
			_slow_down(dt)
		_:
			_step_walk(dt)
	velocity.y -= float(tuning.get("gravity", 9.8)) * dt
	_slide(dt)
	if is_on_floor() and velocity.y < 0.0:
		velocity.y = 0.0
	if _state == "patrol" or _state == "goto":
		_watch_stuck(dt)

# move_and_slide, plus a way out of a Godot trap (#1130): when he touches the upright edge of a box (a wagon's corner, a post) at
# exactly his own radius, the engine stops the whole move but reports only the floor, so nothing slides him off and he stands
# there for good at full `velocity`. The same when he walks straight at such an edge (#1165): there the engine takes the velocity away.
func _slide(dt: float) -> void:
	var was := global_position
	var wanted := velocity
	var want := _flat(velocity)
	# Kerbs and steps as the player takes them (#1165): the mesh leads over 0.3 m, a capsule alone climbs hardly any of it. The search for
	# steps costs as much as the rest of his walk, so only where his way goes up and for a while after something has held him.
	_climb_left = maxf(0.0, _climb_left - dt)
	if _stuck_t > SLOWED or _way_goes_up():
		_climb_left = CLIMB_FOR
	var stood := is_on_floor() or _stairs.active
	var stepped := false
	if (_climb_left > 0.0 or _stairs.active) and (is_on_floor() or _stairs.active) and velocity.y <= 0.01:
		stepped = _stairs.walk(self, dt)
		# On a steep ramp a ledge beside him too narrow to stand on keeps the feet at one height (#1302): he then walks into the ramp as into a
		# wall and stood there for good (the heat node's door, the head of the cellar stairs, #1317). No way on like that: the same step on foot.
		if stepped and want.length() >= 0.05 and _flat(global_position - was).length() <= want.length() * dt * CRAWL:
			_stairs.stop()
			global_position = was
			velocity = wanted
			stepped = false
	if not stepped:
		move_and_slide()
	if want.length() < 0.05 or _flat(global_position - was).length() > want.length() * dt * CRAWL:
		return
	_climb_left = CLIMB_FOR
	# A hop that did not get him off the ground is held by such an edge too: then off the edge, not the same hop again for good (#1317).
	if stood and wanted.y <= 0.0 and _hop_up(want.normalized()):
		return
	# Ask what is beside him and step a few millimetres off it. With spheres: a capsule (or cylinder) is blind to the edge here.
	var ball := SphereShape3D.new()
	ball.radius = RADIUS + EDGE_REACH
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = ball
	q.collision_mask = collision_mask
	q.exclude = [get_rid()]
	for h: float in EDGE_HEIGHTS:
		q.transform = Transform3D(Basis.IDENTITY, global_position + Vector3(0.0, h, 0.0))
		var hit := get_world_3d().direct_space_state.get_rest_info(q)
		var off := _flat(hit.get("normal", Vector3.ZERO))
		if off.length() > 0.5:   # not the floor or a ceiling
			off = off.normalized()
			var aside := want.slide(off).normalized() if want.dot(off) < 0.0 else Vector3.ZERO   # and round it, the way he is going
			global_position += off * EDGE_STEP
			if not test_move(global_transform, aside * EDGE_STEP):
				global_position += aside * EDGE_STEP
			return

# Held by a ledge that the way leads onto: up he goes, as at a link (_on_link). The link does not cover a man who was sent off anew
# right at the platform edge: he has it behind him already (#1165).
func _hop_up(dir: Vector3) -> bool:
	if not _way_goes_up() or test_move(global_transform, Vector3.UP * LEDGE):
		return false
	if test_move(global_transform.translated(Vector3.UP * LEDGE), dir * RADIUS):
		return false   # a wall
	velocity.y = float(tuning.get("hopSpeed", 4.6))
	return true

# Do the next corners lie higher than flat ground ever has them (0.2 m over it)? Else the low thing is one to walk round.
func _way_goes_up() -> bool:
	var path := agent.get_current_navigation_path()
	for i in range(_corner, mini(_corner + 3, path.size())):
		if path[i].y > global_position.y + 0.25:
			return true
	return false

# A link in the walkable mesh leads over an edge (the platform of depot 6, #724): up = he hops, down = he just walks off it.
func _on_link(d: Dictionary) -> void:
	if (d["link_exit_position"] as Vector3).y > global_position.y + 0.3 and (is_on_floor() or _stairs.active):
		_stairs.stop()
		velocity.y = float(tuning.get("hopSpeed", 4.6))

# The corner of the path to walk to. The agent ticks a corner off by its distance in space, and over rough slopes the mesh runs up to half a
# metre above the ground: he stood right under a corner for good (#1165). Here a corner he stands under counts as passed.
func _next_corner(pos: Vector3) -> Vector3:
	var next := agent.get_next_path_position()
	var path := agent.get_current_navigation_path()
	if path.is_empty():
		return next
	_corner = clampi(maxi(_corner, agent.get_current_navigation_path_index()), 0, path.size() - 1)
	if path[_corner].y - pos.y >= UNDER and _flat(path[_corner] - pos).length() < agent.path_desired_distance:
		_way_anew()   # he fell off the side of a flight and stands under it: to and fro there for good (#1317)
	while _corner < path.size() - 1 and absf(path[_corner].y - pos.y) < UNDER and _flat(path[_corner] - pos).length() < agent.path_desired_distance:
		_corner += 1
	return path[_corner]

# The way to where he is going, looked for again from where he stands now: he may have slipped off the old one.
func _way_anew() -> void:
	if _anew_left > 0.0:
		return
	_anew_left = ANEW_EVERY
	agent.target_position = _target

func _step_walk(dt: float) -> void:
	var pos := global_position
	if _flat(_target - pos).length() <= float(tuning.get("arriveRadius", 0.5)) or agent.is_navigation_finished():
		_reached()
		return
	var to := _flat(_next_corner(pos) - pos)
	if to.length() < 0.02:
		_slow_down(dt)
		return
	var dir := to.normalized()
	var diff := angle_difference(rotation.y, atan2(-dir.x, -dir.z))
	var turn := float(tuning.get("turnRate", 4.0)) * dt
	rotation.y += clampf(diff, -turn, turn)
	# Slow down while he is still turning, so he does not walk sideways round a corner.
	var align := clampf(1.0 - absf(diff) / (PI / 2.0), 0.0, 1.0)
	var hv := Vector2(velocity.x, velocity.z).move_toward(Vector2(dir.x, dir.z) * _speed * align, float(tuning.get("accel", 4.0)) * dt)
	velocity.x = hv.x
	velocity.z = hv.y

func _step_pause(dt: float) -> void:
	_slow_down(dt)
	if not is_nan(_pause_yaw):
		var turn := float(tuning.get("turnRate", 4.0)) * dt
		rotation.y += clampf(angle_difference(rotation.y, _pause_yaw), -turn, turn)
	_pause_left -= dt
	if _pause_left <= 0.0:
		_next_waypoint()

func _slow_down(dt: float) -> void:
	var hv := Vector2(velocity.x, velocity.z).move_toward(Vector2.ZERO, float(tuning.get("accel", 4.0)) * dt)
	velocity.x = hv.x
	velocity.z = hv.y

# He is at the point he was heading for.
func _reached() -> void:
	_arrived = true
	if _state == "goto":
		_state = "hold"
		model.play("idle")
		arrived.emit()
		return
	if _hurrying:
		_hurrying = false
		_speed = walk_speed
	visits[_idx] = int(visits.get(_idx, 0)) + 1
	waypoint_reached.emit(_idx)
	var p: Dictionary = route[_idx]
	if float(p.pause) > 0.0:
		_state = "pause"
		_pause_left = float(p.pause)
		_pause_yaw = float(p.yaw)
		model.play("look_around")
	else:
		_next_waypoint()

func _next_waypoint() -> void:
	_idx = (_idx + 1) % route.size()
	_go_to_waypoint()

func _go_to_waypoint() -> void:
	_state = "patrol"
	_set_target(route[_idx].pos)
	_play_move()

func _set_target(p: Vector3) -> void:
	_aim(p)
	_stuck_ref = global_position
	_stuck_t = 0.0

func _aim(p: Vector3) -> void:
	_target = p
	if _nav_ok:   # not yet: _nav_sync() hands the point to the agent when the mesh answers
		_target = _snap(p)
		agent.target_position = _target
	_arrived = false

func _play_move() -> void:
	model.play("run" if _running else "walk")
	model.speed_scale = _speed / float(tuning.get("animRunSpeed" if _running else "animWalkSpeed", 1.0))

# No progress for stuckSeconds: skip this point (debug builds say so).
func _watch_stuck(dt: float) -> void:
	_stuck_t += dt
	_anew_left = maxf(0.0, _anew_left - dt)
	if _stuck_t > SLOWED:
		_way_anew()
	if _flat(global_position - _stuck_ref).length() >= float(tuning.get("stuckDistance", 0.3)):
		_stuck_ref = global_position
		_stuck_t = 0.0
	elif _stuck_t >= float(tuning.get("stuckSeconds", 4.0)) and _put_back():
		_stuck_ref = global_position
		_stuck_t = 0.0
	elif _stuck_t >= float(tuning.get("stuckSeconds", 4.0)):
		stuck_count += 1
		if OS.is_debug_build():
			print("GUARD %s stuck at %s heading for %s (point %d), skipping" % [guard_id, global_position, _target, _idx])
		stuck_skipped.emit(_idx)
		if _state == "patrol":
			_next_waypoint()
		else:
			stop()

# The last resort for a man who fell off his way and cannot get back (an inspection pit, #1165): onto the nearest spot of it.
# Once per spot: held there again, he gives the point up as ever.
func _put_back() -> bool:
	if _flat(global_position - _put_from).length() < 1.0:
		return false
	var on := _snap(global_position)
	if _flat(on - global_position).length() <= OFF_WAY and absf(on.y - global_position.y) < UNDER:
		return false
	_put_from = global_position
	global_position = on + Vector3(0.0, 0.05, 0.0)
	velocity = Vector3.ZERO
	reset_physics_interpolation()
	return true

# The first time the walkable mesh answers: put him on it and give the agent the point he was told to walk to.
func _nav_sync() -> bool:
	if _nav_ok:
		return true
	if not NavReady.ready(self):
		return false
	_nav_ok = true
	if not route.is_empty():
		global_position = _snap(global_position) + Vector3(0.0, 0.05, 0.0)
		reset_physics_interpolation()
	if _state == "patrol" or _state == "goto":
		_set_target(_target)
	return true

# The nearest spot on the walkable mesh.
func _snap(p: Vector3) -> Vector3:
	return NavigationServer3D.map_get_closest_point(get_world_3d().navigation_map, p)

static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)
