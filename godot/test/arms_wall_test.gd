# Headless test of the arms wall pull-back (player.gd _update_arm_pullback -> fp_arms.gd set_pullback).
#   godot --headless --path godot -s res://test/arms_wall_test.gd
# Prints "ARMS_WALL OK" or "ARMS_WALL FAIL: <reason>". Near a wall the pull is high; far from it, zero.
extends SceneTree

var _yard: Node
var _player: Node3D
var _step := 0
var _wait := 0
var _frames := 0

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	var places := root.get_node_or_null("Places")
	if places != null:
		places.autostart = false
		places.current = "test"
	_yard = _bare_place()
	root.add_child(_yard)
	current_scene = _yard

# A bare floor and the player: what is tested here is not about any one place.
func _bare_place() -> Node3D:
	var place := Node3D.new()
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(60, 1, 60)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position.y = -0.5
	place.add_child(floor_body)
	var player := (load("res://scenes/player.tscn") as PackedScene).instantiate()
	player.name = "Player"
	place.add_child(player)
	return place

func _place(p: Vector3, yaw: float) -> void:
	_player.global_position = p
	_player.rotation.y = yaw
	_wait = 40

func _process(_d: float) -> bool:
	_frames += 1
	if _frames > 1500:
		return _fail("timed out in step %d" % _step)
	if _wait > 0:
		_wait -= 1
		return false
	match _step:
		0:
			_player = _yard.get_node("Player") as Node3D
			var wall := StaticBody3D.new()
			var cs := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(4.0, 3.0, 0.2)
			cs.shape = box
			wall.add_child(cs)
			_yard.add_child(wall)
			wall.global_position = Vector3(-3.0, 1.5, 6.1)
			_place(Vector3(-3.0, 0.0, 5.7), PI)  # 0.3 m from our wall
			_step = 1
		1:
			var near := float(_player.get("_pull"))
			if near < 0.5:
				return _fail("0.3 m from a wall the pull is only %.2f" % near)
			_place(Vector3(-3.0, 0.0, 1.0), PI)  # 5 m from it, nothing else ahead
			_step = 2
		2:
			var far := float(_player.get("_pull"))
			if far > 0.05:
				return _fail("in the open the pull is %.2f" % far)
			print("ARMS_WALL OK")
			quit(0)
	return false

func _fail(msg: String) -> bool:
	print("ARMS_WALL FAIL: ", msg)
	quit(1)
	return true
