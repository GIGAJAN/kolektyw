# The hands of the full-run audit (tools/full_run.gd, #1080): on top of the test-video kit (reel_kit.gd) it walks by
# itself (a grid path round the walls, then only W and the mouse), aims, presses E and clicks the game's own screens.
# Keys go in once, through Input, so the game's own input path handles them; the view turns through player.look().
extends "res://tools/reel_kit.gd"

const LogScript := preload("res://tools/full_run_log.gd")
const CELL := 0.4
const TURN_PER_TICK := 0.07   # radians: about 240 degrees a second

var log: LogScript
var gs: Node
var _look_told := false

func _init(t: SceneTree, l: LogScript) -> void:
	super._init(t, "thief")
	log = l
	gs = t.root.get_node("GameState")

# The kit also calls player._input (its players are cut off from the mouse); here the player hears Input himself.
func key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	Input.parse_input_event(e)

func release_all() -> void:
	for c: Key in [KEY_W, KEY_A, KEY_S, KEY_D, KEY_SHIFT, KEY_ALT, KEY_CTRL, KEY_SPACE, KEY_E]:
		key(c, false)

func tick(n: int = 1) -> void:
	for i in n:
		await tree.physics_frame

# Take up the place that is on screen now (after the game itself changed it).
func attach(seconds: float = 1.0) -> void:
	await frames(10)
	for i in 600:
		var places := tree.root.get_node("Places")
		if tree.current_scene != null and not places.get("fading"):
			break
		await tree.physics_frame
	await wait(0.3)
	# A recording run shows the loading screen (#1172) and waits for Space; headless it passes by itself.
	var loading: Node = tree.root.get_node("Places").get("loading")
	if loading != null and loading.get("offering"):
		await press(KEY_SPACE)
		await wait(1.0)
	place = tree.current_scene
	player = place.get_node_or_null("Player")
	log.player = player
	if player != null:
		head = player.get_node("Head")
	for n in tree.root.find_children("*", "Label", true, false):
		if "F6" in (n as Label).text:   # a developer's note on the screen
			if (n as Label).visible:
				log.shortcut("a developer's F6 caption hidden by script")
			(n as Label).visible = false
	log.skip(10)
	await wait(seconds)

# ---- the view ----

# The kit's walk_to steers by setting the player's rotation itself: say so each time.
func walk_to(target: Vector3, near := 0.3, limit := 8.0, codes: Array = [KEY_W]) -> void:
	log.shortcut("walk towards %s: the view is turned by setting player.rotation.y (reel_kit walk_to)" % target.snapped(Vector3.ONE * 0.1))
	await super.walk_to(target, near, limit, codes)

func look_by(yaw: float, pitch: float) -> void:
	if player == null:
		return
	if not _look_told:   # once a run: the whole view is turned this way
		_look_told = true
		log.shortcut("the view turns by calling player.look(), not by moving a mouse (the whole segment)")
	var k := float(player.get("_mouse_rad")) * float(player.get("_mouse_sens")) * float(Engine.get_meta("mouse_mult", 1.0))
	player.call("look", Vector2(-yaw / k, -pitch / k))
	log.turned += Vector2(yaw, pitch).length()

func _angles_to(target: Vector3) -> Vector2:
	var eye: Vector3 = player.get_node("Head/Camera3D").global_position
	var d := target - eye
	return Vector2(atan2(-d.x, -d.z), atan2(d.y, Vector2(d.x, d.z).length()))

# One tick of turning towards yaw / pitch; returns how far off it still is (radians).
func steer(yaw: float, pitch: float, most: float = TURN_PER_TICK) -> float:
	var dy := angle_difference(player.rotation.y, yaw)
	var dp := pitch - head.rotation.x
	look_by(clampf(dy, -most, most), clampf(dp, -most, most))
	return Vector2(dy, dp).length()

func aim(target: Vector3, limit: int = 120) -> void:
	for i in limit:
		var a := _angles_to(target)
		if steer(a.x, a.y) < 0.01:
			break
		await tree.physics_frame
	await tick(2)

func sweep(degrees: float, seconds: float, pitch: float = -0.08) -> void:
	var y0 := player.rotation.y
	var n := int(seconds * 60.0)
	for i in n:
		steer(y0 + deg_to_rad(degrees) * sin(TAU * float(i + 1) / n), pitch)
		await tree.physics_frame

# The kit's smooth turn sets the angles directly: count it, so that it is not read as the camera turning by itself.
func turn(yaw: float, pitch: float, seconds: float) -> void:
	var y1 := player.rotation.y + angle_difference(player.rotation.y, deg_to_rad(yaw))
	var n := maxi(1, int(round(seconds * 60.0)))
	for i in n:
		var left := float(n - i)
		look_by(angle_difference(player.rotation.y, y1) / left, (deg_to_rad(pitch) - head.rotation.x) / left)
		await tree.physics_frame

# ---- the way ----

var _query := PhysicsShapeQueryParameters3D.new()
var _memo := {}

func _exclude() -> Array[RID]:
	return [player.get_rid()]

# The floor under (x, z) near height y, or INF.
func _floor(x: float, z: float, y: float) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, y + 0.55, z), Vector3(x, y - 0.8, z), 1, _exclude())
	var hit := player.get_world_3d().direct_space_state.intersect_ray(q)
	return INF if hit.is_empty() else float(hit["position"].y)

func _fits(at: Vector3) -> bool:
	var shape := CapsuleShape3D.new()
	shape.radius = 0.37
	shape.height = 1.35
	_query.shape = shape
	_query.collision_mask = 1
	_query.exclude = _exclude()
	_query.transform = Transform3D(Basis.IDENTITY, at + Vector3.UP * (0.42 + shape.height * 0.5))
	return player.get_world_3d().direct_space_state.intersect_shape(_query, 1).is_empty()

func _node(c: Vector2i, y: float) -> float:
	var k := Vector3i(c.x, c.y, roundi(y))
	if not _memo.has(k):
		var f := _floor(c.x * CELL, c.y * CELL, y)
		if f != INF and not _fits(Vector3(c.x * CELL, f, c.y * CELL)):
			f = INF
		_memo[k] = f
	return _memo[k]

# A* over the grid; `near` = close enough to the goal. Empty = no way found.
func path(goal: Vector3, near: float = 0.3, budget: int = 250000) -> PackedVector3Array:
	_memo.clear()
	var from := player.global_position
	var start := Vector2i(roundi(from.x / CELL), roundi(from.z / CELL))
	var open: Array = [[0.0, start]]
	var came := {}
	var cost := {start: 0.0}
	var high := {start: from.y}
	var best: Vector2i = start
	var best_d := INF
	while not open.is_empty() and budget > 0:
		budget -= 1
		var top: Array = _pop(open)
		var c: Vector2i = top[1]
		var d := Vector2(c.x * CELL - goal.x, c.y * CELL - goal.z).length()
		if d < best_d:
			best_d = d
			best = c
		if d <= near + CELL * 0.5:
			best = c
			break
		for step: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]:
			var n := c + step
			var g: float = cost[c] + Vector2(step).length()
			if cost.has(n) and cost[n] <= g:
				continue
			var y := _node(n, high[c])
			if y == INF or absf(y - float(high[c])) > 0.4:
				continue
			cost[n] = g
			came[n] = c
			high[n] = y
			_push(open, [g + Vector2(n.x * CELL - goal.x, n.y * CELL - goal.z).length() / CELL * 1.1, n])
	var out := PackedVector3Array()
	var c := best
	while came.has(c):
		out.insert(0, Vector3(c.x * CELL, high[c], c.y * CELL))
		c = came[c]
	if best_d > maxf(near + 1.0, 1.5):
		return PackedVector3Array()
	if out.is_empty():
		out.append(Vector3(goal.x, from.y, goal.z))
	return out

static func _push(heap: Array, item: Array) -> void:
	heap.append(item)
	var i := heap.size() - 1
	while i > 0:
		var p := (i - 1) / 2
		if heap[p][0] <= heap[i][0]:
			break
		var t: Array = heap[p]
		heap[p] = heap[i]
		heap[i] = t
		i = p

static func _pop(heap: Array) -> Array:
	var out: Array = heap[0]
	var last: Array = heap.pop_back()
	if not heap.is_empty():
		heap[0] = last
		var i := 0
		while true:
			var j := i * 2 + 1
			if j >= heap.size():
				break
			if j + 1 < heap.size() and heap[j + 1][0] < heap[j][0]:
				j += 1
			if heap[i][0] <= heap[j][0]:
				break
			var t: Array = heap[j]
			heap[j] = heap[i]
			heap[i] = t
			i = j
	return out

# A straight walk from a to b without brushing anything.
func _clear_line(a: Vector3, b: Vector3) -> bool:
	if absf(a.y - b.y) > 0.3:
		return false
	var n := int(a.distance_to(b) / 0.3) + 1
	for i in n + 1:
		var p := a.lerp(b, float(i) / n)
		if _floor(p.x, p.z, p.y) == INF or not _fits(Vector3(p.x, _floor(p.x, p.z, p.y), p.z)):
			return false
	return true

# Walk there on the keys. False = no way, or stuck for good.
func go(goal: Vector3, near: float = 0.3, run: bool = false, pitch: float = -0.08, tries: int = 3) -> bool:
	for attempt in tries:
		if Vector2(goal.x - player.global_position.x, goal.z - player.global_position.z).length() <= near:
			return true
		var way := path(goal, near)
		if way.is_empty():
			log.note("no path to %s from %s" % [goal.snapped(Vector3.ONE * 0.1), player.global_position.snapped(Vector3.ONE * 0.1)])
			return false
		var i := 0
		var last := player.global_position
		var since := 0
		key(KEY_W, true)
		if run:
			key(KEY_SHIFT, true)
		var stuck := false
		for t in 60 * 120:
			var p := player.global_position
			if Vector2(goal.x - p.x, goal.z - p.z).length() <= near:
				break
			while i < way.size() - 1 and Vector2(way[i].x - p.x, way[i].z - p.z).length() < 0.35:
				i += 1
			while i < way.size() - 1 and i % 1 == 0 and t % 6 == 0 and _clear_line(p, way[i + 1]):
				i += 1
			var w := way[i]
			if i == way.size() - 1 and Vector2(w.x - p.x, w.z - p.z).length() < 0.25:
				break
			var yaw := atan2(-(w.x - p.x), -(w.z - p.z))
			var off := absf(angle_difference(player.rotation.y, yaw))
			steer(yaw, pitch)
			key(KEY_W, off < 1.2)
			await tree.physics_frame
			since += 1
			if since >= 60:
				if player.global_position.distance_to(last) < 0.25 and off < 0.5:
					stuck = true
					break
				last = player.global_position
				since = 0
		key(KEY_W, false)
		key(KEY_SHIFT, false)
		await tick(6)
		if not stuck:
			return true
		log.note("walk stuck at %s going to %s" % [player.global_position.snapped(Vector3.ONE * 0.01), goal.snapped(Vector3.ONE * 0.1)])
		await press(KEY_SPACE)
		await hold([KEY_S], 0.4)
		await hold([KEY_A if attempt % 2 == 0 else KEY_D], 0.5)
	return false

# The last resort, always written down: a step could not be walked.
func jump_to(at: Vector3, why: String) -> void:
	log.shortcut("teleport to %s: %s" % [at.snapped(Vector3.ONE * 0.1), why])
	log.skip(10)
	player.global_position = at
	player.velocity = Vector3.ZERO
	await tick(20)

# On the allotments the walker finds every spot: a teleport there means the way is gone, so the step fails. In the
# raids it misses on its own (crude grid path, random start point), so there it is only announced.
func walk_failed(at: Vector3, why: String) -> void:
	if place.scene_file_path.ends_with("plots.tscn"):
		log.fail("nie da się dojść: " + why)
	await jump_to(at, why)

func middle(it: Area3D) -> Vector3:
	for c in it.get_children():
		if c is CollisionShape3D:
			return (c as CollisionShape3D).global_position
	return it.global_position

# A spot to stand at that sees the thing, the nearest first. INF = none.
func spot_for(target: Vector3, dist: float) -> Vector3:
	var space := player.get_world_3d().direct_space_state
	var list: Array = []
	for r: float in [dist, dist * 0.7, dist * 1.3]:
		for i in 16:
			var a := TAU * i / 16.0
			var x := target.x + sin(a) * r
			var z := target.z + cos(a) * r
			var y := _floor(x, z, player.global_position.y)
			if y == INF:
				y = _floor(x, z, maxf(0.0, target.y - 1.0))
			if y == INF or not _fits(Vector3(x, y, z)):
				continue
			var eye := Vector3(x, y + 1.7, z)
			var q := PhysicsRayQueryParameters3D.create(eye, eye.lerp(target, 0.8), 1, _exclude())
			if space.intersect_ray(q).is_empty():
				list.append(Vector3(x, y, z))
		if not list.is_empty():
			break
	var from := player.global_position
	list.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_to(from) < b.distance_to(from))
	return Vector3.INF if list.is_empty() else list[0]

# Walk up to an Interactable and look at it until "[E]" shows. False = the line never came.
func approach(it: Area3D, dist: float = 1.3, near: float = 0.15) -> bool:
	if it == null or not is_instance_valid(it):
		log.note("the thing is not there")
		return false
	var target := middle(it)
	# Reach is measured from the eyes (2.2 m unless the thing says more), so a low thing must be stood close to.
	var reach: float = it.max_distance if it.max_distance > 0.0 else 2.2
	var drop := absf(player.global_position.y + 1.7 - target.y)
	dist = clampf(sqrt(maxf(0.0, reach * reach - drop * drop)) * 0.85, 0.45, dist)
	var at := spot_for(target, dist)
	if at == Vector3.INF:
		log.note("nowhere to stand in front of %s at %s" % [it.get("prompt_text"), target.snapped(Vector3.ONE * 0.1)])
		return false
	if not await go(at, near):
		await walk_failed(at, "could not walk to " + String(it.get("prompt_text")))
	await aim(target)
	await tick(10)
	if not is_instance_valid(it):
		return false
	if player.aimed == it:
		return true
	for off: Vector3 in [Vector3(0, 0.2, 0), Vector3(0, -0.2, 0), Vector3(0, -0.4, 0)]:
		await aim(target + off, 40)
		await tick(4)
		if player.aimed == it:
			log.note("prompt '%s' needed aiming %.1f m off the middle of its box" % [it.get("prompt_text"), off.y])
			return true
	var cam: Camera3D = player.get_node("Head/Camera3D")
	log.note("NO PROMPT for '%s' from %.2f m (eye to box middle); aimed instead: %s" % [it.get("prompt_text"),
		cam.global_position.distance_to(target), "nothing" if player.aimed == null else String(player.aimed.prompt_text)])
	log.event("no_prompt", cam.global_position.distance_to(target), String(it.get("prompt_text")))
	return false

# Approach and press E the way a player does.
func use(it: Area3D, dist: float = 1.3, held: float = 0.0) -> bool:
	if not await approach(it, dist):
		return false
	key(KEY_E, true)
	await wait(maxf(0.1, held))
	key(KEY_E, false)
	await tick(8)
	return true

func find_it(node: Node) -> Area3D:
	if node == null:
		return null
	if node is Area3D and node.has_signal("used"):
		return node
	for n in node.find_children("*", "Area3D", true, false):
		if n.has_signal("used") and n.get("enabled"):
			return n
	return null

func esc() -> void:
	await press(KEY_ESCAPE)
	await wait(0.5)

func mouse(at: Vector2, down: int = -1) -> void:
	var e: InputEventMouse
	if down < 0:
		e = InputEventMouseMotion.new()
	else:
		var b := InputEventMouseButton.new()
		b.button_index = MOUSE_BUTTON_LEFT
		b.pressed = down == 1
		e = b
	e.position = at
	e.global_position = at
	Input.parse_input_event(e)

# Point at a place of the screen and click it, a hand moving at a hand's pace.
func click(at: Vector2) -> void:
	for i in 12:
		mouse(at + Vector2(60, 40) * (1.0 - float(i + 1) / 12.0))
		await tree.process_frame
	mouse(at, 1)
	await wait(0.1)
	mouse(at, 0)
	await wait(0.3)

# A thing on a walked-up screen (world_screen.gd) by its id. False = there is no such thing there.
func click_control(screen: Node, id: String) -> bool:
	if screen == null:
		return false
	for i in 240:
		if float(screen.get("k")) >= 1.0 and not screen.call("is_moving"):
			break
		await tree.process_frame
	if (screen.call("control", id) as Dictionary).is_empty():
		log.note("screen has no control '%s' (has %s)" % [id, (screen.get("controls") as Array).map(func(c: Dictionary) -> String: return c["id"])])
		return false
	await click(screen.call("on_picture", id))
	return true

# A thing on a bench screen (bench_view.gd: scrapyard, kiosk, pawnshop, elevator board) by its id.
func click_bench(view: Control, id: String) -> bool:
	if view == null:
		return false
	await wait(1.0)
	var ids: Array = view.call("ids")
	if not ids.has(id):
		log.note("screen has no '%s' (has %s)" % [id, ids])
		return false
	var vp: SubViewport = view.get("vp")
	var at: Vector2 = view.call("on_picture", id)
	await click(view.get_global_transform_with_canvas() * (at / Vector2(vp.size) * view.size))
	return true
