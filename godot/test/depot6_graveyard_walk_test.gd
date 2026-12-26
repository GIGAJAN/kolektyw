extends SceneTree
# Walking in the wagon graveyard of depot 6: the player must not catch on air.
#   godot --headless --fixed-fps 60 --path godot -s res://test/depot6_graveyard_walk_test.gd   -> GRAVEYARD WALK OK
# 1. Air: round every wreck and stack, a standing body that is stopped must have something drawn within reach.
# 2. Walks: the real player holds W along both sides of every wagon and the locomotive, both ways, turned 20 degrees into it, standing and
#    crouched: it must slide along to the other end. Only the graveyard is built (the real code), not the whole depot.

const GameData := preload("res://scripts/game_data.gd")
const RADIUS := 0.35
const STEP := 0.1            # m, the grid of the air check
const MAX_AIR := 0.5         # m between the body and the nearest drawn thing where it is stopped
const MEAN_AIR := 0.15       # m, the same on average round one object
const INTO := 20.0           # degrees the walk is turned into the side
const MIN_PACE := 0.6        # share of the free pace along the side

var _bad := 0
var _yard: Node3D
var _player: CharacterBody3D

func _initialize() -> void:
	_run()

func _check(ok: bool, what: String) -> void:
	if not ok:
		_bad += 1
		push_error("graveyard walk: " + what)

func _run() -> void:
	root.get_node("Places").set("autostart", false)
	var cfg: Dictionary = GameData.load_data("depot6/shells").duplicate()
	cfg["oldModels"] = {"graveyard": cfg["oldModels"]["graveyard"]}
	var world := Node3D.new()
	root.add_child(world)
	_yard = Depot6OldModels.build(world, [], cfg)["graveyard"]["node"]
	var floor_body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(200, 1, 200)
	cs.shape = bs
	floor_body.add_child(cs)
	floor_body.position = Vector3(70, -0.5, 110)
	world.add_child(floor_body)
	for i in 2:
		await physics_frame
	_air()
	_player = (load("res://scenes/player.tscn") as PackedScene).instantiate()
	world.add_child(_player)
	await _walks()
	if _bad == 0:
		print("GRAVEYARD WALK OK")
	quit(1 if _bad > 0 else 0)

# The grid cells with something drawn at body height.
func _drawn() -> Dictionary:
	var out := {}
	for mi: MeshInstance3D in _yard.find_children("*", "MeshInstance3D", true, false):
		var v: PackedVector3Array = mi.mesh.get_faces()
		for t in range(0, v.size(), 3):
			var a := mi.transform * v[t]
			var b := mi.transform * v[t + 1]
			var c := mi.transform * v[t + 2]
			if maxf(a.y, maxf(b.y, c.y)) < 0.35 or minf(a.y, minf(b.y, c.y)) > 1.8:
				continue
			var n := maxi(1, ceili(maxf(a.distance_to(b), maxf(b.distance_to(c), c.distance_to(a))) / STEP))
			for i in n + 1:
				for j in n + 1 - i:
					var p := a + (b - a) * (float(i) / n) + (c - a) * (float(j) / n)
					if p.y > 0.35 and p.y < 1.8:
						out[Vector2i(roundi(p.x / STEP), roundi(p.z / STEP))] = true
	return out

func _air() -> void:
	var drawn := _drawn()
	var near: Array = []   # cells round the body, nearest first
	for x in range(-15, 16):
		for z in range(-15, 16):
			near.append(Vector2i(x, z))
	near.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.length_squared() < b.length_squared())
	var cap := CapsuleShape3D.new()
	cap.radius = RADIUS
	cap.height = 1.82
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	var space := _yard.get_world_3d().direct_space_state
	var hit := {}
	for x in range(380, 990):
		for z in range(890, 1320):
			q.transform.origin = Vector3(x * STEP, 0.95, z * STEP)
			var h := space.intersect_shape(q, 1)
			if not h.is_empty():
				hit[Vector2i(x, z)] = int(h[0]["shape"])
	var by := {}   # what is hit -> [sum, count, worst, where]
	for at: Vector2i in hit:
		if [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN].all(func(d: Vector2i) -> bool: return hit.has(at + d)):
			continue
		var air := 1.5
		for d: Vector2i in near:
			if drawn.has(at + d):
				air = maxf(0.0, d.length() * STEP - RADIUS)
				break
		var name := _thing(Vector2(at) * STEP)
		var s: Array = by.get(name, [0.0, 0, 0.0, Vector2.ZERO])
		by[name] = [s[0] + air, s[1] + 1, maxf(s[2], air), Vector2(at) * STEP if air > s[2] else s[3]]
	for name: String in by:
		var s: Array = by[name]
		print("air round %-14s mean %.2f m, worst %.2f m at %s" % [name, s[0] / s[1], s[2], s[3]])
		_check(s[0] / s[1] <= MEAN_AIR and s[2] <= MAX_AIR, "%s stops the player %.2f m (mean %.2f) before anything drawn, at %s" % [name, s[2], s[0] / s[1], s[3]])

# The nearest wagon, the locomotive or a stack.
func _thing(at: Vector2) -> String:
	var best := 1.7
	var name := "stacks"
	for t: Array in _long():
		var rel := (at - (t[1] as Vector2)).rotated(float(t[2]))
		var d := Vector2(maxf(0.0, absf(rel.x) - float(t[3])), rel.y).length()
		if d < best + 0.4:
			best = d
			name = t[0]
	return name

# Everything long: [name, middle, turn, half its length].
func _long() -> Array:
	var gy: Dictionary = GameData.load_data("depot2")["GRAVEYARD"]
	var out := []
	for i in (gy["wagons"] as Array).size():
		var w: Dictionary = gy["wagons"][i]
		out.append(["%d %s" % [i, w["kind"]], Vector2(w["x"], w["z"]), fposmod(float(w.get("ry", 0.0)) + 0.01, PI) - 0.01, 4.4 if w["kind"] == "open" else 5.1])
	var lo: Dictionary = gy["loco"]
	out.append(["loco", Vector2((float(lo["x0"]) + float(lo["x1"])) * 0.5, lo["z"]), 0.0, (float(lo["x1"]) - float(lo["x0"])) * 0.5])
	return out

func _walks() -> void:
	var speed := {false: float(_player.get("_walk_speed")), true: float(_player.get("_crouch_speed"))}
	var n := 0
	for low: bool in [false, true]:
		for t: Array in _long():
			for side: float in [-1.0, 1.0]:
				for way: float in [-1.0, 1.0]:
					var along := Vector2(way, 0).rotated(-float(t[2]))
					var out := Vector2(0, side).rotated(-float(t[2]))
					var from: Vector2 = (t[1] as Vector2) - along * (float(t[3]) - 0.7) + out * 1.95
					var dir := (along * cos(deg_to_rad(INTO)) - out * sin(deg_to_rad(INTO)))
					var length: float = float(t[3]) * 2.0 - 1.6
					var limit := int(60.0 * length / (float(speed[low]) * cos(deg_to_rad(INTO)) * MIN_PACE)) + 20
					var got := await _walk(from, dir, along, length, limit, low)
					n += 1
					_check(got >= length, "%s: caught after %.1f of %.1f m (%s, side %d, way %d), at %s" % [t[0], got, length, "crouched" if low else "standing", side, way, _player.global_position])
	print("%d walks" % n)

func _walk(from: Vector2, dir: Vector2, along: Vector2, length: float, limit: int, low: bool) -> float:
	for a: String in ["move_forward", "crouch_hold"]:
		Input.action_release(a)
	_player.global_position = Vector3(from.x, 0.02, from.y)
	_player.velocity = Vector3.ZERO
	_player.rotation.y = atan2(-dir.x, -dir.y)
	if low:
		Input.action_press("crouch_hold")
	for i in 12:
		await physics_frame
	Input.action_press("move_forward")
	var got := 0.0
	for i in limit:
		await physics_frame
		got = (Vector2(_player.global_position.x, _player.global_position.z) - from).dot(along)
		if got >= length:
			break
	Input.action_release("move_forward")
	Input.action_release("crouch_hold")
	return got
