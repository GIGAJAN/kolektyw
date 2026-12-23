# Headless test of "look at it and press E" (scripts/interactor.gd, interactable.gd, interact_hud.gd):
# a door shows "[E] ..." only while you look at it; a hold-type thing needs E held long enough; a wall blocks the look.
#   godot --headless --path godot -s res://test/interact_test.gd
# Prints "INTERACT OK" (exit 0) or "INTERACT FAIL: <reason>" (exit 1).
extends SceneTree

const TIMEOUT_MS := 20000
const InteractableScript := preload("res://scripts/interactable.gd")

var _step := 0
var _wait := 0
var _started_ms := 0
var _yard: Node
var _player: Node3D
var _hud: CanvasLayer
var _thing: Node  # the test Interactable
var _used := 0
var _t0 := 0

func _initialize() -> void:
	_started_ms = Time.get_ticks_msec()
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
	var door: Node3D = (load("res://scripts/place_door.gd") as GDScript).new()
	door.name = "PlaceDoor01"
	door.set("prompt_text", "Drzwi")
	door.position = Vector3(-6.0, 1.05, 11.9)
	place.add_child(door)
	return place

func _process(_delta: float) -> bool:
	if Time.get_ticks_msec() - _started_ms > TIMEOUT_MS:
		return _fail("timed out in step %d" % _step)
	if _wait > 0:
		_wait -= 1
		return false
	match _step:
		0:  # in front of the door (2 m away, as in door_test), looking at it
			_player = _yard.get_node("Player") as Node3D
			_hud = _player.get_node("InteractHud") as CanvasLayer
			_place(Vector3(-6.0, 0.0, 9.9), PI)
			_wait = 4
			_step = 1
		1:
			var door := _yard.get_node("PlaceDoor01")
			var aimed: Object = _player.get("aimed")
			if aimed == null or aimed != door.get_node("Interactable"):
				return _fail("not aiming at the door in front of it (aimed: %s)" % aimed)
			if not door.call("can_use"):
				return _fail("can_use() false while aimed at the door")
			var label := _label()
			if not label.visible or not label.text.begins_with("[E] "):
				return _fail("prompt not shown for the door (visible=%s text='%s')" % [label.visible, label.text])
			_place(Vector3(-6.0, 0.0, 9.9), 0.0)  # turn away
			_wait = 4
			_step = 2
		2:
			if _player.get("aimed") != null:
				return _fail("still aiming at something after turning away")
			if _label().visible:
				return _fail("prompt still visible after turning away")
			# A hold-type thing on open ground: 0.5 s hold, 1.5 m in front of the player (who looks towards +z).
			_place(Vector3(-3.0, 0.0, 5.0), PI)
			_thing = InteractableScript.new()
			_thing.set("prompt_text", "Test")
			_thing.set("hold_seconds", 0.5)
			_thing.add_box(Vector3(0.6, 0.6, 0.6))
			_yard.add_child(_thing)
			_thing.global_position = Vector3(-3.0, 1.6, 6.8)
			_thing.connect("used", func() -> void: _used += 1)
			_wait = 4
			_step = 3
		3:
			if _player.get("aimed") != _thing:
				return _fail("not aiming at the test thing (aimed: %s)" % _player.get("aimed"))
			if not _label().text.ends_with("Test"):
				return _fail("prompt text wrong: '%s'" % _label().text)
			Input.action_press("interact")
			_t0 = Time.get_ticks_msec()
			_step = 4
		4:
			var ms := Time.get_ticks_msec() - _t0
			if ms < 250:
				return false
			if _used != 0:
				return _fail("used after only %d ms of a 500 ms hold" % ms)
			var p: float = _player.get("interactor").progress
			if p <= 0.0 or p >= 1.0:
				return _fail("progress %.2f should be between 0 and 1 mid-hold" % p)
			Input.action_release("interact")  # let go early
			_wait = 4
			_step = 5
		5:
			if _player.get("interactor").progress != 0.0:
				return _fail("progress did not reset after releasing early")
			if _used != 0:
				return _fail("used after an early release")
			Input.action_press("interact")
			_t0 = Time.get_ticks_msec()
			_step = 6
		6:
			if _used == 0:
				if Time.get_ticks_msec() - _t0 > 3000:
					return _fail("held E for 3 s, never used")
				return false
			if Time.get_ticks_msec() - _t0 < 480:
				return _fail("used too early (%d ms)" % (Time.get_ticks_msec() - _t0))
			Input.action_release("interact")
			# Now a solid wall between the player and the thing.
			var wall := StaticBody3D.new()
			var cs := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(3.0, 3.0, 0.2)
			cs.shape = box
			wall.add_child(cs)
			_yard.add_child(wall)
			wall.global_position = Vector3(-3.0, 1.5, 6.0)
			_wait = 4
			_step = 7
		7:
			if _player.get("aimed") != null:
				return _fail("aiming through a wall")
			print("INTERACT OK (door prompt, hold, early release, wall)")
			quit(0)
	return false

func _place(pos: Vector3, yaw: float) -> void:
	_player.global_position = pos
	_player.rotation.y = yaw
	(_player.get_node("Head") as Node3D).rotation.x = 0.0

func _label() -> Label:
	return _hud.get_child(0) as Label

func _fail(reason: String) -> bool:
	Input.action_release("interact")
	print("INTERACT FAIL: %s" % reason)
	quit(1)
	return false
