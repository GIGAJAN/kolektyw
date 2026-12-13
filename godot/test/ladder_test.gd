# Headless test of ladders (ladder.gd + player_ladder.gd + the hook in player.gd).
#   godot --headless --path godot -s res://test/ladder_test.gd
# Prints "LADDER OK" (exit 0) or "LADDER FAIL: <reason>" (exit 1).
extends SceneTree

const TIMEOUT_MS := 60000
const PlayerScene := preload("res://scenes/player.tscn")

var _root: Node3D
var _player: CharacterBody3D
var _ladder: Node3D
var _started_ms := 0

func _initialize() -> void:
	_started_ms = Time.get_ticks_msec()
	DirAccess.remove_absolute("user://save.json")
	_root = Node3D.new()
	root.add_child(_root)
	_box(Vector3(0, -0.5, 0), Vector3(60, 1, 60))      # floor, top at y = 0
	_box(Vector3(0, 2.0, -6), Vector3(10, 4, 6))       # platform, top at y = 4, south face at z = -3
	_player = PlayerScene.instantiate() as CharacterBody3D
	_root.add_child(_player)
	# Climbing line at z = -2.65, rungs 0.35 m further, against the platform's face.
	_ladder = Ladder.make(_root, Vector3(0, 0, -2.65), 4.0, Vector3(0, 0, -1), Vector3(0, 4, -4.0))
	_run()

func _box(at: Vector3, size: Vector3) -> void:
	var b := StaticBody3D.new()
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	c.shape = s
	b.add_child(c)
	b.position = at
	_root.add_child(b)

func _ticks(n: int) -> void:
	for i in n:
		await physics_frame

func _fail(reason: String) -> void:
	Input.action_release("move_forward")
	Input.action_release("move_back")
	print("LADDER FAIL: %s" % reason)
	quit(1)

func _run() -> void:
	await _ticks(5)
	_player.global_position = Vector3(0, 0, 0)
	await _ticks(20)
	if _ladder.get_node_or_null("Rails") == null or _ladder.get_node_or_null("ClimbSpot") == null:
		return _fail("ladder has no rails or no climb spot")
	# Up: 4 m at 1.3 m/s = ~3.1 s = 185 ticks at 60 Hz; give it 5 s.
	_player.call("start_climb", _ladder)
	await _ticks(2)
	if not bool(_player.get("ladder_active")):
		return _fail("start_climb did not start the climb")
	var y0 := _player.global_position.y
	Input.action_press("move_forward")
	await _ticks(60)
	var y1 := _player.global_position.y
	if y1 - y0 < 1.0 or y1 - y0 > 1.6:
		return _fail("1 s of W climbed %.2f m, wanted about 1.3" % (y1 - y0))
	if absf(_player.global_position.z + 2.65) > 0.01:
		return _fail("left the climbing line: z=%.2f" % _player.global_position.z)
	for i in 400:  # until it steps off the top (W is let go at once, or the player would walk on)
		if not bool(_player.get("ladder_active")):
			break
		await _ticks(1)
	Input.action_release("move_forward")
	await _ticks(30)
	var p := _player.global_position
	if bool(_player.get("ladder_active")):
		return _fail("still on the ladder after 6 s")
	if absf(p.y - 4.0) > 0.1 or p.distance_to(Vector3(0, 4, -4.0)) > 0.4:
		return _fail("not on the platform near exit: %s" % p)
	# Down from the top.
	_player.call("start_climb", _ladder)
	await _ticks(2)
	if _player.global_position.y > 4.0 or _player.global_position.y < 3.8:
		return _fail("climb from the top did not start below the edge: y=%.2f" % _player.global_position.y)
	Input.action_press("move_back")
	for i in 400:
		if not bool(_player.get("ladder_active")):
			break
		await _ticks(1)
	Input.action_release("move_back")
	await _ticks(30)
	p = _player.global_position
	if bool(_player.get("ladder_active")) or absf(p.y) > 0.1:
		return _fail("not back on the ground: %s" % p)
	# E lets go mid-way: the player falls to the ground.
	_player.call("start_climb", _ladder)
	await _ticks(2)
	Input.action_press("move_forward")
	await _ticks(60)
	Input.action_release("move_forward")
	Input.action_press("interact")
	await _ticks(3)
	Input.action_release("interact")
	await _ticks(120)
	p = _player.global_position
	if bool(_player.get("ladder_active")) or absf(p.y) > 0.1:
		return _fail("E did not let go and fall to the ground: %s" % p)
	print("LADDER OK")
	quit(0)

func _process(_delta: float) -> bool:
	if Time.get_ticks_msec() - _started_ms > TIMEOUT_MS:
		_fail("timed out")
	return false
