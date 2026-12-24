# Headless test of how the first-person hands move (#837, scripts/fp_sway.gd) with the real player and keys: in step with the footsteps
# you hear, how far the fist goes on the screen (walking, running, crouched, standing), how fast it comes and goes, how far the pool of
# light goes on a wall 5 m away, the wall pose (smooth, does not twitch at its edge, a throw starts from the same place), and at every
# moment looked at: nothing of hands, sleeves, torch, rag or held thing crosses the hands camera's near plane or comes near the crosshair,
# and the skin still lies on the torch. Hidden hands and the pushing arm are left alone; "sway": 0 turns it off.
#   godot --headless --path godot --fixed-fps 60 -s res://test/fp_sway_test.gd
# Prints the numbers, then "FP SWAY OK" (exit 0) or "FP SWAY FAIL: <reason>" (exit 1). Whether it feels right is not tested.
extends SceneTree

const PlayerScene := preload("res://scenes/player.tscn")
const Grip := preload("res://tools/torch_hand_grip.gd")
const WALL_AT := 5.0            # metres to the wall the pool of light is measured on
const ASPECT := 2.4             # the widest screen we look at the near plane for
const CLEAR := 0.1              # nothing nearer to the crosshair than this share of the height
const MOVES := {"stand": [], "crouch": ["move_forward", "crouch_hold"], "walk": ["move_forward"], "run": ["move_forward", "sprint"], "strafe": ["move_right"], "strafe_left": ["move_left"]}
# share of the view's height, in %: [least, most] the fist may go from end to end
const TRAVEL := {"stand": [0.05, 0.6], "crouch": [0.2, 0.8], "walk": [1.0, 2.0], "run": [2.8, 4.5], "strafe": [1.0, 2.0], "strafe_left": [1.0, 2.0]}

# Looks after everything has moved for this frame: the hands camera must stand where the eyes do.
class Late extends Node:
	var player: Node
	var off := 0.0
	func _init(p: Node) -> void:
		player = p
		process_priority = 100
	func _process(_delta: float) -> void:
		var cam := player.get("_hands_cam") as Camera3D
		var drawn := cam.get_global_transform_interpolated() if cam.is_physics_interpolated_and_enabled() else cam.global_transform
		off = maxf(off, drawn.origin.distance_to((player.get("_camera") as Camera3D).global_position))

var _late: Late
var _fails: Array[String] = []
var _gs: Node
var _player: CharacterBody3D
var _arms: Node3D
var _hand: Node3D
var _cam: Camera3D
var _beam: Node3D
var _wall: StaticBody3D
var _cfg: Dictionary
var _cache := {}
var _nearest := 9.0             # to the crosshair, over one look

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	_run()

func _check(ok: bool, why: String) -> void:
	if not ok and not why in _fails:
		_fails.append(why)

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _keys(names: Array, down: bool) -> void:
	for k: String in names:
		if down:
			Input.action_press(k)
		else:
			Input.action_release(k)

func _put(z: float) -> void:
	_player.global_position = Vector3(0.0, 0.0, z)
	_player.velocity = Vector3.ZERO

# The middle of the fist on the screen, in shares of its height.
func _fist() -> Vector2:
	var skel: Skeleton3D = _arms.get("_skel")
	var p: Vector3 = _cam.global_transform.affine_inverse() * skel.global_transform * ((_arms.get("_torch_axis") as Array)[0] as Vector3)
	return Vector2(p.x, p.y) / -p.z / tan(deg_to_rad((_player.get("_hands_cam") as Camera3D).fov) * 0.5) * 0.5

# Where the middle of the light falls on a wall 5 m ahead, metres.
func _pool() -> Vector2:
	var d := -_beam.transform.basis.z
	var at := _beam.position + d * ((WALL_AT + _beam.position.z) / -d.z)
	return Vector2(at.x, at.y)

static func _span(all: PackedVector2Array) -> Vector2:
	var box := Rect2(all[0], Vector2.ZERO)
	for p in all:
		box = box.expand(p)
	return box.size

# --- clipping ------------------------------------------------------------------------------------------------------------------

# The corners of a mesh as drawn, three by three, in its own node's space (a skinned one: the skeleton's).
func _corners(m: MeshInstance3D, key: String) -> PackedVector3Array:
	if _cache.has(key):
		return _cache[key]
	var out := PackedVector3Array()
	var skel := m.get_node_or_null(m.skeleton) as Skeleton3D
	if m.skin == null or skel == null:
		out = m.mesh.get_faces()
	else:
		var arr := m.mesh.surface_get_arrays(0)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
		var mats: Array[Transform3D] = []
		for i in m.skin.get_bind_count():
			var b := m.skin.get_bind_bone(i)
			if b < 0:
				b = skel.find_bone(m.skin.get_bind_name(i))
			mats.append(skel.get_bone_global_pose(b) * m.skin.get_bind_pose(i))
		var n := bones.size() / verts.size()
		var at := PackedVector3Array()
		for v in verts.size():
			var p := Vector3.ZERO
			for k in n:
				if weights[v * n + k] > 0.0:
					p += (mats[bones[v * n + k]] * verts[v]) * weights[v * n + k]
			at.append(p)
		for i: int in arr[Mesh.ARRAY_INDEX]:
			out.append(at[i])
	_cache[key] = out
	return out

# Everything the hands camera sees now. The right arm does not bend, the left hand keeps its grip while it holds a thing.
func _look(what: String) -> void:
	var eyes := _cam.global_transform.affine_inverse()
	var half := tan(deg_to_rad((_player.get("_hands_cam") as Camera3D).fov) * 0.5)
	var near := (_player.get("_hands_cam") as Camera3D).near
	var window := Vector2(half * ASPECT, half) * near
	var all: Array = _arms.find_children("*", "MeshInstance3D", true, false)
	var throwing: Throwing = _player.get_node("Throwing")
	if throwing.holding:
		all.append(throwing._hand_of(throwing.kind))
	for m: MeshInstance3D in all:
		if not m.is_visible_in_tree():
			continue
		var left := _hand.is_ancestor_of(m)
		var key := "%s %s" % [m.get_path(), _hand.get("item") if left else ""]
		var skinned := m.skin != null and m.get_node_or_null(m.skeleton) != null
		var to_eyes := eyes * ((m.get_node(m.skeleton) as Node3D).global_transform if skinned else m.global_transform)
		var c := _corners(m, key)
		for i in range(0, c.size(), 3):
			var t := [to_eyes * c[i], to_eyes * c[i + 1], to_eyes * c[i + 2]]
			var cut := PackedVector2Array()
			var flat := PackedVector2Array()
			for k in 3:
				var a: Vector3 = t[k]
				var b: Vector3 = t[(k + 1) % 3]
				if (a.z + near) * (b.z + near) < 0.0:
					var on := a.lerp(b, (-near - a.z) / (b.z - a.z))
					cut.append(Vector2(on.x, on.y))
				if a.z < -near and b.z < -near:
					var p := Vector2(a.x, a.y) / -a.z / half * 0.5
					var q := Vector2(b.x, b.y) / -b.z / half * 0.5
					_nearest = minf(_nearest, Geometry2D.get_closest_point_to_segment(Vector2.ZERO, p, q).length())
					flat.append(p)
			if flat.size() == 3 and Geometry2D.is_point_in_polygon(Vector2.ZERO, flat):
				_nearest = 0.0
			if cut.size() == 2 and (Rect2(-window, window * 2.0).has_point(cut[0]) or Rect2(-window, window * 2.0).has_point(cut[1]) or _crosses(cut, window)):
				_check(false, "%s: %s is cut by the near plane" % [what, m.name])

static func _crosses(cut: PackedVector2Array, w: Vector2) -> bool:
	var c := [Vector2(-w.x, -w.y), Vector2(w.x, -w.y), Vector2(w.x, w.y), Vector2(-w.x, w.y)]
	for i in 4:
		if Geometry2D.segment_intersects_segment(cut[0], cut[1], c[i], c[(i + 1) % 4]) != null:
			return true
	return false

func _on_torch(what: String) -> void:
	var skel: Skeleton3D = _arms.get("_skel")
	var to_torch := (_arms.get("_torch") as Node3D).global_transform.affine_inverse() * skel.global_transform
	var gap := Grip.gap(Grip.faces(skel, _arms.call("_skin")), to_torch) * 1000.0
	print("FP SWAY %-12s skin to the torch %.2f mm, nearest to the crosshair %.0f%% of the height" % [what, gap, _nearest * 100.0])
	_check(gap > -0.5 and gap < 3.0, "%s: the skin is %.2f mm from the torch" % [what, gap])
	_check(_nearest > CLEAR, "%s: %.0f%% from the crosshair" % [what, _nearest * 100.0])

# --- the run -------------------------------------------------------------------------------------------------------------------

func _run() -> void:
	_gs = root.get_node("GameState")
	_cfg = load("res://scripts/game_data.gd").load_data("player")["HANDS"]
	var place := Node3D.new()
	root.add_child(place)
	current_scene = place
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	ground.add_child(shape)
	place.add_child(ground)
	_wall = StaticBody3D.new()
	var side := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(20, 4, 0.2)
	side.shape = box
	_wall.add_child(side)
	place.add_child(_wall)
	_wall.position = Vector3(0, 2, -100.1)   # its face at z = -100
	_player = PlayerScene.instantiate() as CharacterBody3D
	place.add_child(_player)
	await _frames(40)
	_arms = _player.get("_hands")
	_hand = _arms.get("_left")
	_cam = _player.get("_camera")
	_beam = _player.get("_flashlight")
	_late = Late.new(_player)
	place.add_child(_late)
	var home := _fist()
	# the measure itself: a hand put through the eyes must be seen
	_arms.position = Vector3(-0.2, 0.3, 0.45)
	await _frames(2)
	_look("measure")
	_arms.position = Vector3.ZERO
	_check(not _fails.is_empty() and _nearest < CLEAR, "the measure misses a hand in front of the eyes")
	_fails = _fails.filter(func(f: String) -> bool: return not f.begins_with("measure"))
	for what: String in MOVES:
		await _move(what, home)
	print("FP SWAY %-12s at most %.1f cm from the eyes" % ["hands camera", _late.off * 100.0])
	_check(_late.off < 0.001 and not (_player.get("_hands_cam") as Node).is_physics_interpolated_and_enabled(), "the hands camera is %.1f cm from the eyes" % (_late.off * 100.0))
	await _turn()
	await _at_wall()
	await _left_hand()
	await _others()

	if _fails.is_empty():
		print("FP SWAY OK")
	for f in _fails:
		print("FP SWAY FAIL: ", f)
	quit(0 if _fails.is_empty() else 1)

func _move(what: String, home: Vector2) -> void:
	_put(0.0)
	await _frames(40)
	_keys(MOVES[what], true)
	await _frames(40)
	var fists := PackedVector2Array()
	var pools := PackedVector2Array()
	var hop := 0.0
	var late := 0.0
	var steps := 0
	var before: float = _player.step_progress()
	_nearest = 9.0
	for i in 90:   # two whole steps and more, before a runner is out of breath
		await process_frame
		fists.append(_fist())
		pools.append(_pool())
		if i > 0:
			hop = maxf(hop, pools[i].distance_to(pools[i - 1]))
		var now: float = _player.step_progress()
		if now < before - 0.5:   # this tick a foot came down, and was heard
			steps += 1
			var p: float = _arms.sway.phase
			late = maxf(late, absf(p - roundf(p)))
		before = now
		if i < 60 and i % 6 == 0:
			_look(what)
	var travel := _span(fists) * 100.0
	var most := maxf(travel.x, travel.y)
	var pool := _span(pools) * 100.0
	print("FP SWAY %-12s fist %.1f x %.1f %% of the height, light at 5 m %.1f x %.1f cm (%.2f cm a frame), %d steps, off the step by %.2f" % [
		what, travel.x, travel.y, pool.x, pool.y, hop * 100.0, steps, late])
	_on_torch(what)
	_check(most > float(TRAVEL[what][0]) and most < float(TRAVEL[what][1]), "%s: the fist goes %.2f %% of the height" % [what, most])
	_check((steps >= 2) == (what != "stand"), "%s: %d steps" % [what, steps])
	_check(late < 0.2, "%s: the hand is %.2f of a step off the footstep" % [what, late])
	_check(maxf(pool.x, pool.y) < 12.0 and hop < 0.02, "%s: the light goes %s cm, %.1f cm a frame" % [what, pool, hop * 100.0])
	_keys(MOVES[what], false)
	await _frames(24)   # it stops walking in a few frames, then eases out
	_check(_fist().distance_to(home) < 0.006, "%s: %.2f %% from its place 0.4 s after stopping" % [what, _fist().distance_to(home) * 100.0])

# A fast turn of the view: the hand stays behind, then catches up. No faster than the most it may.
func _turn() -> void:
	_put(0.0)
	await _frames(40)
	var home := _fist()
	var most := 0.0
	_nearest = 9.0
	for i in 12:   # 90 degrees in 0.2 s
		_player.rotation.y += deg_to_rad(7.5)
		await process_frame
		most = maxf(most, absf(_arms.sway.turned.x))
		_look("turn")
	_on_torch("turn")
	await _frames(30)
	print("FP SWAY %-12s behind by %.1f degrees, %.2f %% from its place after 0.5 s" % ["turn", most, _fist().distance_to(home) * 100.0])
	_check(most > 1.0 and most <= float(_cfg["sway"]["turn"]["maxDeg"]) + 0.01, "a fast turn leaves the hand %.1f degrees behind" % most)
	_check(_fist().distance_to(home) < 0.006, "the hand does not catch up with a turn")
	_player.rotation.y = 0.0
	await _frames(40)

func _at_wall() -> void:
	_put(-98.0)
	await _frames(40)
	var free := _torch_ahead()
	_nearest = 9.0
	Input.action_press("move_forward")
	var hop := 0.0
	var last := _torch_ahead()
	var back := 0.0
	for i in 60:
		await process_frame
		var now := _torch_ahead()
		hop = maxf(hop, now.distance_to(last))
		if now.z - last.z < -0.004:
			back = maxf(back, last.z - now.z)
		last = now
		if i % 5 == 0:
			_look("wall")
	Input.action_release("move_forward")
	await _frames(40)
	_look("wall")
	_on_torch("wall")
	var there := _torch_ahead()
	var pool := _beam.position
	print("FP SWAY %-12s eyes %.2f m from it: the lens drawn back %.0f cm (to %.2f m ahead) and down %.0f cm, at most %.1f cm a frame; the light starts at %s" % [
		"wall", _cam.global_position.z + 100.0, (there.z - free.z) * 100.0, -there.z, (free.y - there.y) * 100.0, hop * 100.0, pool.snappedf(0.01)])
	_check(_arms.sway.wall > 0.95 and there.z - free.z > 0.08 and free.y - there.y > 0.02, "at a wall the lens goes from %s to %s" % [free, there])
	_check(hop < 0.03 and back < 0.01, "the hand jumps %.1f cm in a frame on the way to the wall" % (hop * 100.0))
	# at the edge: the eyes going 2 cm to and fro where the hand begins to give way
	_player.set_physics_process(false)
	var edge: float = float(_cfg["wallPose"]["from"]) + float(_cfg["wallPose"]["full"])
	var seen := PackedVector2Array()
	for i in 120:
		_player.global_position.z = -100.0 + edge * 0.5 + 0.01 * sin(i * 0.4)
		_player.call("_update_arm_pullback", 1.0 / 60.0)
		await process_frame
		if i > 40:
			seen.append(Vector2(_arms.sway.wall, 0.0))
	print("FP SWAY %-12s 2 cm to and fro half way in: the pose changes by %.3f" % ["edge", _span(seen).x])
	_check(_span(seen).x < 0.01, "the hand twitches at a wall: %.3f" % _span(seen).x)
	_player.set_physics_process(true)
	_put(-98.0)
	await _frames(60)
	_check(_torch_ahead().distance_to(free) < 0.006 and _arms.sway.wall < 0.01, "the hand does not come back from the wall")

# The torch's own lens in view (not where the light starts).
func _torch_ahead() -> Vector3:
	return _cam.global_transform.affine_inverse() * (_arms.get("_torch").call("lens_position") as Vector3)

# With every throwable in the left hand and the rag on a hurt right one, moving and at a wall; a throw let go there.
func _left_hand() -> void:
	var throwing: Throwing = _player.get_node("Throwing")
	var starts := []
	throwing.thrown.connect(func(body: Node3D) -> void: starts.append(_cam.global_transform.affine_inverse() * (body.get_meta("start") as Vector3)))
	_gs.state["health"] = {"legs": 60.0, "arms": 24.0}
	for id: String in ["stone", "sausage", "bottle", "tin_can"]:
		for where: String in ["run", "wall"]:
			_gs.state["bag"].clear()
			_gs.bag_add(id)
			_gs.state["throwKind"] = id
			_put(0.0 if where == "run" else -99.62)
			Input.action_press("throw")
			_keys(MOVES["run"] if where == "run" else [], true)
			await _frames(40)
			_nearest = 9.0
			for i in 5:
				await _frames(9)
				_look("%s, %s" % [id, where])
			_check(_hand.visible and _nearest > CLEAR, "%s, %s: %.0f%% from the crosshair" % [id, where, _nearest * 100.0])
			_check((_hand.get("_now")[0] as Vector3).is_finite(), id)
			print("FP SWAY %-12s %s: nearest to the crosshair %.0f%% of the height" % [where, id, _nearest * 100.0])
			Input.action_release("throw")
			_keys(MOVES["run"], false)
			await _frames(4)
			_cache.clear()   # the fingers open
			_look("%s, %s, let go" % [id, where])
			_cache.clear()
			await _frames(40)
		_check(starts.size() == 2 and (starts[0] as Vector3).distance_to(starts[1]) < 0.02, "%s: thrown from %s" % [id, starts])
		starts.clear()
	_gs.state["health"] = {"legs": 10.0, "arms": 40.0}
	for id: String in ["bandage", "dressing", "splint", "vodka"]:
		_gs.state["bag"].clear()
		_gs.bag_add(id)
		_put(-99.62)
		_check(_player.get_node("Health").start_use(id), "cannot use %s" % id)
		_nearest = 9.0
		for i in 5:
			await _frames(30)
			_look("%s, wall" % id)
		_check(_nearest > CLEAR, "%s at a wall: %.0f%% from the crosshair" % [id, _nearest * 100.0])
		print("FP SWAY %-12s %s: nearest to the crosshair %.0f%% of the height" % ["wall", id, _nearest * 100.0])
		_player.get_node("Health").cancel_use()
		await _frames(40)
	_gs.state["health"] = {"legs": 60.0, "arms": 40.0}

func _push_hand() -> Vector3:
	var skel: Skeleton3D = _arms.get("_skel")
	return _cam.global_transform.affine_inverse() * skel.global_transform * skel.get_bone_global_pose(skel.find_bone("hand.L")).origin

func _others() -> void:
	# the arm that pushes a door is where the clip puts it, at a wall as in the open
	var seen := []
	var pose: SkeletonModifier3D = _arms.get("_pose")
	pose.modification_processed.connect(func() -> void: seen.append(_push_hand()))
	var hands := []
	for z: float in [0.0, -99.62]:
		_put(z)
		await _frames(60)
		_player.call("hand_door_push")
		await _frames(18)
		_look("push")
		hands.append(seen[-1])
		await _frames(120)
	print("FP SWAY %-12s the pushing hand in the open %s, at a wall %s" % ["push", hands[0].snappedf(0.001), hands[1].snappedf(0.001)])
	_check((hands[0] as Vector3).distance_to(hands[1]) < 0.01, "the wall moves the hand that pushes a door: %s" % [hands])
	# other hands (cuffs, a station, the film): the light stays still, and nothing is left over when these come back
	_put(0.0)
	_keys(MOVES["walk"], true)
	await _frames(40)
	_player.call("show_arms", false)
	await _frames(3)
	_check(_beam.rotation.length() < 0.0001 and _arms.sway.turned == Vector2.ZERO, "the light follows hidden hands")
	_player.call("show_arms", true)
	_keys(MOVES["walk"], false)
	await _frames(30)
	# the switch
	_cfg["sway"]["sway"] = 0.0
	_keys(MOVES["run"], true)
	await _frames(30)
	var fists := PackedVector2Array()
	for i in 60:
		await process_frame
		fists.append(_fist())
	_keys(MOVES["run"], false)
	_check(_span(fists).length() < 0.006 and _beam.rotation.length() < 0.0001, "sway 0 does not turn it off: %s" % _span(fists))
	_cfg["sway"]["sway"] = 1.0
