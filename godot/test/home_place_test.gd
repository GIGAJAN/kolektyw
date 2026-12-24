# Headless test of #826: "home" is declared once (places.gd home_id). Point it at the cellar and the raid's end (time, caught,
# the exit door), the knock-out wake-up, a new game, the joint raid's way back, the save's default and the police all follow.
#   godot --headless --path godot --fixed-fps 60 -s res://test/home_place_test.gd
# Prints "HOME PLACE OK" (exit 0) or "HOME PLACE FAIL: <reason>" (exit 1).
extends SceneTree

const PlacesScript := preload("res://scripts/places.gd")
const PlayerScene := preload("res://scenes/player.tscn")
const RaidRunScript := preload("res://scripts/raid_run.gd")
const DoorScript := preload("res://scripts/place_door.gd")

const OTHER := "cellar"

var _gs: Node
var _places: Node
var _was := ""
var _player: CharacterBody3D
var _raid: Node3D

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	_gs = root.get_node("GameState")
	_places = root.get_node("Places")
	_places.autostart = false
	_was = PlacesScript.home_id
	if _was != "plots":
		return _fail("home is %s, expected the plots" % _was)
	PlacesScript.home_id = OTHER

	_gs.reset_state()
	if _gs.state["place"] != OTHER:
		return _fail("a fresh save starts in %s" % _gs.state["place"])
	_gs.state["place"] = "gone_place"
	_gs.call("_forget_removed_places")
	if _gs.state["place"] != OTHER:
		return _fail("a removed place wakes you in %s" % _gs.state["place"])

	for how: String in ["time_up", "caught", "door", "knocked_out"]:
		await _raid_scene()
		match how:
			"time_up":
				_raid.time_up()
			"caught":
				_raid.caught()
			"door":
				var door: Node3D = DoorScript.new()
				door.set("target_place", "ps1_gallery")  # whatever a raid door was baked with
				current_scene.add_child(door)
				door.call("use")
			"knocked_out":
				_raid.knocked_out(_player)
				if _gs.state["place"] != OTHER:
					return _fail("knock-out saves %s" % _gs.state["place"])
		if not await _arrived(how):
			return

	await _raid_scene(false)
	root.get_node("Menu").call("_start_new")
	if not await _arrived("new game"):
		return

	await _raid_scene(false)
	root.get_node("Net").raid.call("_default_home")
	if not await _arrived("joint raid's way back"):
		return

	# The police only come when you stand at home.
	PlacesScript.home_id = _was
	await _places.go(_was)
	var police := current_scene.find_child("PoliceRaid", true, false)
	if police == null:
		return _fail("no PoliceRaid at home")
	PlacesScript.home_id = OTHER
	_gs.state["policeDue"] = true
	await _ticks(5)
	if bool(police.get("running")):
		return _fail("the police came although home is elsewhere")
	PlacesScript.home_id = _was
	await _ticks(5)
	if not bool(police.get("running")):
		return _fail("the police did not come at home")
	paused = false

	print("HOME PLACE OK (home -> %s: raid end, exit door, knock-out, new game, joint raid, save and police follow)" % OTHER)
	quit(0)

# A bare place with a floor and the player; `with_raid` = a raid place.
func _raid_scene(with_raid := true) -> void:
	if current_scene != null:
		var old := current_scene
		root.remove_child(old)
		old.queue_free()
	var scene := Node3D.new()
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(60, 1, 60)
	shape.shape = box
	body.add_child(shape)
	body.position.y = -0.5
	scene.add_child(body)
	_player = PlayerScene.instantiate() as CharacterBody3D
	_player.name = "Player"
	scene.add_child(_player)
	if with_raid:
		_raid = RaidRunScript.new()
		_raid.name = "RaidRun"
		_raid.set("place_id", "homeTest")
		_raid.set("vehicle_position", Vector3(20, 0, 20))
		scene.add_child(_raid)
	root.add_child(scene)
	current_scene = scene
	_places.current = "homeTest"
	_gs.state["bag"] = []
	await _ticks(30)

func _arrived(how: String) -> bool:
	for i in 1200:
		await physics_frame
		if _places.current == OTHER and not _places.fading:
			return true
	_fail("%s: ended in %s" % [how, _places.current])
	return false

func _ticks(n: int) -> void:
	for i in n:
		await physics_frame

func _fail(reason: String) -> void:
	PlacesScript.home_id = _was
	print("HOME PLACE FAIL: %s" % reason)
	quit(1)
