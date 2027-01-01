# Debug rides of the bike on the allotments (#1178): numbers for "does it stop, pass through, hop or shake".
#   godot --headless --path godot --fixed-fps 60 -s res://tools/bike_debug_ride.gd -- targets     every solid thing, from four sides
#   godot --headless --path godot --fixed-fps 144 -s res://tools/bike_debug_ride.gd -- free <csv>  a free ride; the view logged every drawn frame
#   godot --headless --path godot --fixed-fps 60 -s res://tools/bike_debug_ride.gd -- gate [x z yaw]   from where the bike stands by
#       the gate (or from that spot: the bike's middle, yaw as in data/plots/site.json): W alone, W + A and W + D for 4 s each
#   godot --headless --path godot --fixed-fps 60 -s res://tools/bike_debug_ride.gd -- free_after_block [only=<part of a name>]
#       the `targets` rides again; after each one that ended blocked (it rode, then stood for the last 2 s): S for 1.5 s,
#       W + left 2 s, W + right 2 s. How many bikes end within 2 m of where they blocked (#1178 audit: at most one).
# The person's save is not written.
extends SceneTree

var scene: Node
var player: CharacterBody3D
var bike: Node

func _initialize() -> void:
	root.get_node("Places").set("autostart", false)
	root.get_node("Menu").queue_free()
	_run()

func _ticks(n: int) -> void:
	for i in n:
		await physics_frame

func _keys_up() -> void:
	for a in ["move_forward", "move_back", "move_left", "move_right", "sprint"]:
		Input.action_release(a)

func _put(at: Vector3, yaw: float) -> void:
	_keys_up()
	bike.set("speed", 0.0)
	bike.set("steer", 0.0)
	bike.set("yaw_rate", 0.0)
	bike.set("lean", 0.0)
	player.velocity = Vector3.ZERO
	player.global_position = at
	player.rotation.y = yaw

func _box_of(co: CollisionObject3D) -> Variant:
	var box := AABB()
	var first := true
	for s in co.find_children("*", "CollisionShape3D", true, false):
		var cs := s as CollisionShape3D
		if cs.shape == null or cs.disabled:
			continue
		var a: AABB = cs.global_transform * cs.shape.get_debug_mesh().get_aabb()
		box = a if first else box.merge(a)
		first = false
	return null if first else box

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var gs := root.get_node("GameState")
	gs.save_path = "user://dbg_save.json"
	gs.state["minutes"] = 1320.0
	gs.state["cart_repaired"] = true
	await process_frame
	scene = (load("res://scenes/places/plots.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	player = scene.get_node("Player") as CharacterBody3D
	player.set_process_input(false)
	await _ticks(30)
	bike = scene.get_node("BikeRide")
	if not bike.call("mount", player):
		print("DBG FAIL: could not get on")
		quit(1)
		return
	await _ticks(10)
	if args[0] == "free_after_block":
		_escape = true
		for a in args:
			if a.begins_with("only="):
				_only = a.substr(5)
		await _targets()
		print("DBG BIKE FREE AFTER BLOCK: %d rides ended blocked | ended within 2 m of there after S 1.5 s, W + left 2 s, W + right 2 s: %d | ticks with the rider inside something: %d | ticks sliding sideways off a wall: %d" % [
				_escapes["blocked"], _escapes["near"], _escapes["inside"], _escapes["side"]])
	elif args[0] == "targets":
		await _targets()
	elif args[0] == "gate":
		await _gate(args)
	elif args[0] == "movie":
		await _movie()
	elif args[0] == "trace":
		_trace = true
		var co := scene.get_node(args[1]) as CollisionObject3D
		var box: AABB = _box_of(co)
		var d := Vector3(float(args[2]), 0.0, float(args[3]))
		var mid := box.get_center()
		var half := absf(d.x) * box.size.x * 0.5 + absf(d.z) * box.size.z * 0.5
		await _one(args[1], co, box, Vector3(mid.x, 0.05, mid.z) + -d * (half + 5.0), d)
	else:
		await _free(args[1], args[2] if args.size() > 2 else "all")
	quit(0)

var _escape := false
var _only := ""
var _escapes := {"blocked": 0, "near": 0, "inside": 0, "side": 0}

# After a ride that ended blocked: what a rider would try.
func _get_free(label: String) -> void:
	var from := player.global_position
	var by_s := 0.0
	var ground := bike.get("ground") as RefCounted
	for step: Array in [[["move_back"], 90], [["move_forward", "move_left"], 120], [["move_forward", "move_right"], 120]]:
		_keys_up()
		for k: String in step[0]:
			Input.action_press(k)
		for t in int(step[1]):
			var was := player.global_position
			var walls := int(ground.get("wall_ticks"))
			await physics_frame
			var p := player.global_position
			if _in_any():
				_escapes["inside"] += 1
			# sideways travel is allowed only in a tick that met a wall (the slide along it), nowhere else
			if int(ground.get("wall_ticks")) == walls and absf(Vector3(p.x - was.x, 0.0, p.z - was.z).dot(player.global_basis.x)) * 60.0 > 0.05:
				_escapes["side"] += 1
		if step[0] == ["move_back"]:
			by_s = Vector2(player.global_position.x - from.x, player.global_position.z - from.z).length()
	_keys_up()
	var off := Vector2(player.global_position.x - from.x, player.global_position.z - from.z).length()
	_escapes["blocked"] += 1
	_escapes["near"] += int(off < 2.0)
	var met: Variant = ground.get("met")
	print("FREE|%s|S 1.5 s moved it %.2f m|ends %.2f m from where it blocked|%s|last met %s|inside so far %d, sideways so far %d" % [label, by_s, off, "NEAR" if off < 2.0 else "free", (met as Node).name if met is Node else "-", _escapes["inside"], _escapes["side"]])

# Is the rider's capsule (0.03 m thinner, held clear of the floor) in anything taller than the bike rides over?
func _in_any() -> bool:
	_in(player)   # builds the probe
	_probe.transform = (player.get_node("CollisionShape3D") as Node3D).global_transform.translated(Vector3.UP * 0.05)
	for hit: Dictionary in player.get_world_3d().direct_space_state.intersect_shape(_probe, 8):
		var co := hit["collider"] as CollisionObject3D
		var box: Variant = _box_of(co) if co != null else null
		if co != null and co.name != "GroundBody" and box != null and (box as AABB).end.y > float(bike.get("cfg")["rollOverM"]) + 0.05:
			return true
	return false

func _targets() -> void:
	for b in scene.find_children("*", "CollisionObject3D", true, false):
		var co := b as CollisionObject3D
		if _only != "" and not String(scene.get_path_to(co)).contains(_only):
			continue
		if co == player or (co.collision_layer & player.collision_mask) == 0 or co is Area3D:
			continue
		var got: Variant = _box_of(co)
		if got == null:
			continue
		var box: AABB = got
		if box.position.y > 1.5 or box.size.x > 30.0 or box.size.z > 30.0:
			continue
		var mid := box.get_center()
		for d: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
			var half := absf(d.x) * box.size.x * 0.5 + absf(d.z) * box.size.z * 0.5
			var start := Vector3(mid.x, 0.05, mid.z) + d * (half + 5.0)
			await _one(String(scene.get_path_to(co)), co, box, start, -d)
	print("DBG TARGETS: %d runs, worst dy/tick %.3f m, worst air ticks %d, runs sliding sideways %d, runs inside a box %d (the body's own worst step %.3f m, at %s)" % [
			_runs, _worst_view, _worst_air, _side_runs, _inside_runs, _worst_dy, _worst_at])

# Is the rider's capsule, 0.03 m thinner all round, inside one of this thing's shapes?
var _probe: PhysicsShapeQueryParameters3D
func _in(co: CollisionObject3D) -> bool:
	var own := player.get_node("CollisionShape3D") as CollisionShape3D
	if _probe == null:
		var thin := CapsuleShape3D.new()
		thin.radius = (own.shape as CapsuleShape3D).radius - 0.03
		thin.height = (own.shape as CapsuleShape3D).height - 0.06
		_probe = PhysicsShapeQueryParameters3D.new()
		_probe.shape = thin
		_probe.collision_mask = player.collision_mask
		_probe.exclude = [player.get_rid()]
	_probe.transform = own.global_transform
	for hit: Dictionary in player.get_world_3d().direct_space_state.intersect_shape(_probe, 8):
		if hit["collider"] == co:
			return true
	return false

# Totals over the `targets` rides. dy/tick = how far the eyes rise or drop in one tick (what the player sees); the body itself
# steps onto a low obstacle at once and the view follows eased (#1183). Sideways = more than 3 ticks moving faster than
# 0.05 m/s across where the bike points. Air = the longest run of ticks off the floor while faster than 0.5 m/s.
# Inside = the rider's capsule (0.03 m thinner) in one of the target's shapes; things up to rollOverM are ridden over, not counted.
var _runs := 0
var _worst_dy := 0.0
var _worst_view := 0.0
var _worst_at := ""
var _worst_air := 0
var _side_runs := 0
var _inside_runs := 0

func _one(label: String, co: CollisionObject3D, box: AABB, start: Vector3, dir: Vector3) -> void:
	_put(start, atan2(-dir.x, -dir.z))
	await _ticks(3)
	if player.test_move(player.global_transform, Vector3(0.0, 0.0, 0.0001)) or absf(player.global_position.y) > 0.3:
		return   # the start is inside something else or off the ground
	await _ticks(20)
	if player.global_position.distance_to(start) > 0.2 or player.global_position.y > 0.02:
		return   # pushed off its start, or standing on top of something: not a ride from the floor
	Input.action_press("move_forward")
	var top := 0.0
	var max_y := -9.0
	var max_dy := 0.0
	var view_dy := 0.0
	var cam := player.get_node("Head/Camera3D") as Node3D
	var eye_y := cam.global_position.y
	var inside := 0
	var hits := {}
	var air := 0       # the longest run of ticks off the floor while faster than 0.5 m/s
	var air_now := 0
	var side := 0
	var tail_move := 0.0      # metres moved in the last 2 s
	var tail_speed: Array[float] = []
	var first_hit := -1
	var prev := player.global_position
	for t in 360:
		await physics_frame
		var p := player.global_position
		var sp := float(bike.get("speed"))
		top = maxf(top, sp)
		max_y = maxf(max_y, p.y)
		max_dy = maxf(max_dy, absf(p.y - prev.y))
		view_dy = maxf(view_dy, absf(cam.global_position.y - eye_y))
		eye_y = cam.global_position.y
		air_now = air_now + 1 if not player.is_on_floor() and absf(sp) > 0.5 else 0
		air = maxi(air, air_now)
		if absf(Vector3(p.x - prev.x, 0.0, p.z - prev.z).dot(player.global_basis.x)) * 60.0 > 0.05:
			side += 1
		if box.size.y > float(bike.get("cfg")["rollOverM"]) and _in(co):
			inside += 1
		for i in player.get_slide_collision_count():
			var c := player.get_slide_collision(i)
			if absf(c.get_normal().y) < 0.7:
				hits[String((c.get_collider() as Node).name)] = true
				if first_hit < 0:
					first_hit = t
		if _trace:
			var names := []
			for i in player.get_slide_collision_count():
				var c := player.get_slide_collision(i)
				names.append("%s n(%.2f %.2f %.2f)" % [(c.get_collider() as Node).name, c.get_normal().x, c.get_normal().y, c.get_normal().z])
			print("T|%d|%.3f %.3f %.3f|sp %.3f|vy %.2f|fl %d|%s" % [t, p.x, p.y, p.z, sp, player.velocity.y, int(player.is_on_floor()), "; ".join(names)])
		if t >= 240:
			tail_move += Vector2(p.x - prev.x, p.z - prev.z).length()
			tail_speed.append(sp)
		prev = p
	Input.action_release("move_forward")
	var lo := 9.0
	var hi := -9.0
	for s in tail_speed:
		lo = minf(lo, s)
		hi = maxf(hi, s)
	var end := player.global_position
	_runs += 1
	if max_dy > _worst_dy:
		_worst_dy = max_dy
		_worst_at = "%s %d %d" % [label, int(dir.x), int(dir.z)]
	_worst_view = maxf(_worst_view, view_dy)
	_worst_air = maxi(_worst_air, air)
	_side_runs += int(side > 3)
	_inside_runs += int(inside > 0)
	var went := Vector2(end.x - start.x, end.z - start.z).length()
	print("RUN|%s|%s|dir %d %d|size %.2f %.2f %.2f|went %.2f|top %.2f|hit@%d %s|maxy %.3f|maxdy %.3f|viewdy %.3f|air %d|side %d|inside %d|tail_move %.3f|tail_speed %.2f..%.2f|yaw_off %.1f" % [
		label, co.get_class(), int(dir.x), int(dir.z), box.size.x, box.size.y, box.size.z, went, top, first_hit, ",".join(hits.keys()),
		max_y, max_dy, view_dy, air, side, inside, tail_move, lo, hi, rad_to_deg(angle_difference(atan2(-dir.x, -dir.z), player.rotation.y))])
	if _escape and top > 0.5 and tail_move < 0.05:
		await _get_free("%s dir %d %d" % [label, int(dir.x), int(dir.z)])

# A free ride along the main path: straight, slalom, full-lock circles, sprint, brake. Every drawn frame: where the eyes are.
var _trace := false
var _log: FileAccess
var _phase := ""
func _free(csv: String, _what: String) -> void:
	_log = FileAccess.open(csv, FileAccess.WRITE)
	_log.store_line("frame,tick,phase,t,cx,cy,cz,cyaw,croll,cpitch,bx,by,bz,byaw,speed,steer,lean,floor")
	_put(Vector3(1.9, 0.02, 21.0), 0.0)
	bike.set("head_yaw", 0.0)
	var probe := Probe.new()   # after every other _process of the frame: what is really drawn
	probe.process_priority = 10000
	probe.tick = _frame
	root.add_child(probe)
	# Where there is room for it (#1178 audit): the slalom and the circles on the widest free ground of the site (6.8 m to
	# the nearest thing all round), at speeds whose circles fit there. [phase, ticks, keys, start or null, yaw, cruise].
	var gate := Vector3(1.9, 0.02, 21.0)
	var open := Vector3(-23.0, 0.02, 12.0)
	var cruise := float(bike.get("cfg")["cruiseSpeed"])
	bike.set("cfg", (bike.get("cfg") as Dictionary).duplicate(true))   # never into the GameData cache
	var plan := [["settle", 60, [], null, 0.0, cruise], ["straight", 420, ["move_forward"], null, 0.0, cruise],
		["slalom_l", 40, ["move_forward", "move_left"], open + Vector3(0, 0, 5.5), 0.0, 3.0], ["slalom_r", 80, ["move_forward", "move_right"], null, 0.0, 3.0],
		["slalom_l", 80, ["move_forward", "move_left"], null, 0.0, 3.0], ["slalom_r", 40, ["move_forward", "move_right"], null, 0.0, 3.0],
		["coast", 120, [], gate, 0.0, cruise], ["brake", 120, ["move_back"], null, 0.0, cruise],
		["circle_slow", 480, ["move_forward", "move_left"], open + Vector3(1.4, 0, 0), 0.0, 1.5],   # full lock at 1.5 m/s: 1.4 m
		["circle_fast", 600, ["move_forward", "move_left"], open + Vector3(2.6, 0, 1.5), 0.0, 3.0],  # 3 m/s: 2.6 m
		["sprint", 240, ["move_forward", "sprint"], gate, 0.0, cruise], ["stop", 150, ["move_back"], null, 0.0, cruise]]
	for step: Array in plan:
		_keys_up()
		_phase = step[0]
		(bike.get("cfg") as Dictionary)["cruiseSpeed"] = float(step[5])
		if step[3] != null:
			_put(step[3], float(step[4]))
			if _phase in ["coast", "sprint", "slalom_l"]:
				bike.set("speed", float(step[5]))   # already rolling
		for k: String in step[2]:
			Input.action_press(k)
		var walls := int((bike.get("ground") as RefCounted).get("wall_ticks"))
		var slowest := 99.0
		var fastest := 0.0
		for t in int(step[1]):
			await physics_frame
			slowest = minf(slowest, float(bike.get("speed")))
			fastest = maxf(fastest, float(bike.get("speed")))
		var met: Variant = (bike.get("ground") as RefCounted).get("met")
		var hit := int((bike.get("ground") as RefCounted).get("wall_ticks")) - walls
		print("PHASE|%s|%d ticks|speed %.2f..%.2f|walls met %d%s" % [_phase, step[1], slowest, fastest, hit, " (%s): NO ROOM HERE, move the route" % (met as Node).name if hit > 0 and met is Node else ""])
	_keys_up()
	_log.close()

var _n := 0
func _frame() -> void:
	if _log == null or not _log.is_open():
		return
	var cam := root.get_viewport().get_camera_3d()
	var c := cam.global_transform
	var e := c.basis.get_euler(EULER_ORDER_YXZ)
	var p := player.global_position
	_log.store_line("%d,%d,%s,%.5f,%.5f,%.5f,%.5f,%.5f,%.5f,%.5f,%.4f,%.4f,%.4f,%.5f,%.4f,%.4f,%.4f,%d" % [_n, Engine.get_physics_frames(), _phase,
		Time.get_ticks_usec() / 1e6, c.origin.x, c.origin.y, c.origin.z, e.y, e.z, e.x, p.x, p.y, p.z, player.rotation.y,
		float(bike.get("speed")), float(bike.get("steer")), float(bike.get("lean")), int(player.is_on_floor())])
	_n += 1

class Probe extends Node:
	var tick: Callable
	func _process(_d: float) -> void:
		tick.call()

# A film of the ride and of each thing the target rides found (run with a window and --write-movie).
func _at(path: String, d: Vector3) -> void:
	var box: AABB = _box_of(scene.get_node(path) as CollisionObject3D)
	var mid := box.get_center()
	var half := absf(d.x) * box.size.x * 0.5 + absf(d.z) * box.size.z * 0.5
	_put(Vector3(mid.x, 0.05, mid.z) - d * (half + 5.0), atan2(-d.x, -d.z))

func _movie() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 60
	root.add_child(layer)
	var label := Label.new()
	label.position = Vector2(24, 60)
	label.add_theme_font_size_override("font_size", 26)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 8)
	layer.add_child(label)
	bike.set("head_yaw", 0.0)
	bike.set("pitch", deg_to_rad(-8.0))
	await _ticks(270)   # the note with the keys has gone
	var gate := Vector3(1.9, 0.02, 21.0)
	var shots := [
		["1. Jazda prosto i slalom", "", Vector3.ZERO, [[300, ["move_forward"]], [70, ["move_forward", "move_left"]], [140, ["move_forward", "move_right"]], [140, ["move_forward", "move_left"]], [70, ["move_forward", "move_right"]], [90, ["move_back"]]]],
		["2. Czolowo w plot", "Thing2_fence", Vector3(0, 0, -1), [[260, ["move_forward"]]]],
		["3. Ukosem w sciane szopy", "Sheds/Bench/BackWall", Vector3(1, 0, 0), [[360, ["move_forward"]]]],
		["4. Lezaca sztacheta (12 cm)", "Thing27_palea", Vector3(1, 0, 0), [[260, ["move_forward"]]]],
		["5. Betonowy klocek (8 cm)", "Thing16_block1", Vector3(0, 0, 1), [[400, ["move_forward"]]]],
		["6. Zwalony pien", "Thing40_trunk", Vector3(-1, 0, 0), [[330, ["move_forward"]]]],
		["7. Zakret az do przeszkody", "", Vector3.ZERO, [[480, ["move_forward", "move_left"]]]],
	]
	for shot: Array in shots:
		label.text = shot[0]
		if shot[1] == "":
			_put(gate, 0.0)
		else:
			_at(shot[1], shot[2])
		await _ticks(40)
		for step: Array in shot[3]:
			_keys_up()
			for k: String in step[1]:
				Input.action_press(k)
			await _ticks(int(step[0]))
		_keys_up()
		await _ticks(30)
	label.text = "8. Zsiadanie"
	_put(gate, 0.0)
	await _ticks(60)
	bike.call("dismount")
	await _ticks(120)
	print("DBG MOVIE OK")

# Getting away from the gate (#1183): straight, full left and full right from standstill, 4 s each. How long before anything
# is met and what, and how near the body and the front tyre come to the watchman's hut and to the south fence.
func _gate(args: PackedStringArray) -> void:
	var back := float(bike.get("cfg")["seatBackM"])
	var start := player.global_position
	var yaw := player.rotation.y
	if args.size() > 3:
		yaw = deg_to_rad(float(args[3])) - PI / 2.0
		start = Vector3(float(args[1]), 0.02, float(args[2])) + Vector3(sin(yaw), 0.0, cos(yaw)) * back
	var hut: Array[AABB] = []
	for b in scene.get_node("Guardhouse").find_children("*", "CollisionObject3D", true, false):
		var got: Variant = _box_of(b as CollisionObject3D)
		if got != null and not (b is Area3D) and (got as AABB).position.y < 1.5:
			hut.append(got)
	var fence: Array[AABB] = [_box_of(scene.get_node("FenceSouth") as CollisionObject3D)]
	print("GATE the bike's middle at %.2f, %.2f, pointing %.0f deg (0 = east, 90 = north)" % [start.x - sin(yaw) * back, start.z - cos(yaw) * back, rad_to_deg(yaw) + 90.0])
	for way: Array in [["straight", []], ["full left", ["move_left"]], ["full right", ["move_right"]]]:
		_put(start, yaw)
		await _ticks(20)
		Input.action_press("move_forward")
		for k: String in way[1]:
			Input.action_press(k)
		var ground := bike.get("ground") as RefCounted
		var walls := int(ground.get("wall_ticks"))
		var met_at := -1
		var met := ""
		var near := [1e9, 1e9]
		for t in 240:
			await physics_frame
			if met_at < 0 and int(ground.get("wall_ticks")) > walls:
				met_at = t
				met = String(scene.get_path_to(ground.get("met") as Node))
			var tyre := (bike.call("front_ball") as Node3D).global_position
			for i in 2:
				for box: AABB in ([hut, fence][i] as Array[AABB]):
					for p: Array in [[player.global_position, 0.35], [tyre, 0.22]]:
						var q: Vector3 = p[0]
						var d := Vector2(maxf(maxf(box.position.x - q.x, q.x - box.end.x), 0.0), maxf(maxf(box.position.z - q.z, q.z - box.end.z), 0.0)).length() - float(p[1])
						near[i] = minf(near[i], d)
		_keys_up()
		print("GATE %s: %s; nearest to the hut %.2f m, to the south fence %.2f m; after 4 s at %.1f, %.1f doing %.2f m/s" % [way[0],
				"nothing met in 4 s" if met_at < 0 else "met %s after %.2f s" % [met, met_at / 60.0], near[0], near[1],
				player.global_position.x, player.global_position.z, float(bike.get("speed"))])
