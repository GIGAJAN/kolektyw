# Headless test of the footstep sound by floor (#1242).
#   godot --headless --path godot -s res://test/step_surface_test.gd
# Prints "STEP SURFACE OK" (exit 0) or "STEP SURFACE FAIL: <reason>" (exit 1).
#  1. concrete, dirt, gravel and metal have four different step sounds, each in sfx.json, on disk and ringing with the room;
#     the floors without files yet and unknown names sound as concrete;
#  2. the real player stepping (_step_sound) on a floor body tagged metal / dirt / nothing asks for that floor's sound;
#  3. the same in the real places (#1255): the plots' bare ground, depot 6's ballast, footbridge deck and bar floor, so the
#     tag on the plots, the depot's surface map and the step call itself are all checked.
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const Sfx := preload("res://scripts/sfx.gd")
const PlayerScript := preload("res://scripts/player.gd")
const PlayerScene := preload("res://scenes/player.tscn")
const TIMEOUT_MS := 180000  # depot 6 takes a while to build
# [place, what, where, the sfx.json key a step there must ask for]
const SPOTS := [
	["plots", "bare ground", Vector3(0, 0, 0), "stepDirt"],
	["depot6", "ballast between the rails of the main line", Vector3(-50, 0, 0), "stepGravel"],
	["depot6", "footbridge deck", Vector3(31.5, 7.2, 7.0), "stepMetal"],
	["depot6", "bar floor", Vector3(-18, 0, -16), "step"],
]

var _root: Node3D

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	create_timer(TIMEOUT_MS / 1000.0).timeout.connect(_fail.bind("timed out"))
	var failed := _names()
	if failed != "":
		return _fail(failed)
	_run()

func _fail(reason: String) -> void:
	print("STEP SURFACE FAIL: %s" % reason)
	quit(1)

func _names() -> String:
	var sounds := GameData.load_data("sfx")["SFX"]["sounds"] as Dictionary
	var seen := {}
	for surface: String in ["concrete", "dirt", "gravel", "metal"]:
		var name := PlayerScript.step_sound_name(surface)
		if seen.has(name):
			return "%s and %s share the sound %s" % [surface, seen[name], name]
		seen[name] = surface
		if not sounds.has(name):
			return "%s is not in sfx.json" % name
		for f: String in sounds[name]["files"]:
			if not ResourceLoader.exists("res://places/%s/sounds/%s.wav" % [sounds[name]["dir"], f]):
				return "the file %s is missing" % f
		if not Sfx.ROOM_SOUNDS.has(name):
			return "%s would not ring with the room" % name
	var concrete := PlayerScript.step_sound_name("concrete")
	if concrete != "step":
		return "concrete should stay the old 'step', got %s" % concrete
	if PlayerScript.step_sound_name("grass") != PlayerScript.step_sound_name("dirt"):
		return "grass should sound as dirt"
	for surface: String in ["glass", "puddle", "water", "wood", "sand", "", "nonsense"]:
		if PlayerScript.step_sound_name(surface) != concrete:
			return "'%s' should sound as concrete, got %s" % [surface, PlayerScript.step_sound_name(surface)]
	return ""

# One real step of the player standing at `at`: the sfx.json key it asked for.
func _step_at(player: CharacterBody3D, at: Vector3) -> String:
	player.global_position = at + Vector3.UP * 0.05
	player.velocity = Vector3.ZERO
	for i in 20:
		await physics_frame
	Sfx.last_played = ""
	player.call("_step_sound", 0.5)
	return Sfx.last_played

# The real places, one after another: "" or what is wrong (every spot is printed first).
func _places() -> String:
	root.get_node("Places").set("autostart", false)
	load("res://scripts/depot6/depot6_guards.gd").set("roll_places", false)
	var wrong: Array[String] = []
	var id := ""
	var place: Node
	for spot: Array in SPOTS:
		if spot[0] != id:
			if place != null:
				place.queue_free()
				await process_frame
			id = spot[0]
			place = (load("res://scenes/places/%s.tscn" % id) as PackedScene).instantiate()
			root.add_child(place)
			for i in 10:
				await physics_frame
			for g in get_nodes_in_group("guard"):
				g.queue_free()  # nobody to catch the player we move about
		var player := place.get_node("Player") as CharacterBody3D
		player.global_position = spot[2]
		if place.has_method("update_cells"):
			place.call("update_cells")  # depot 6 switches on only what is near
		var got: String = await _step_at(player, spot[2])
		# "step" is also what no floor at all gives, so he must really stand there
		var stands := player.is_on_floor() and absf(player.global_position.y - (spot[2] as Vector3).y) < 0.3
		print("step surface: %s, %s: got %s, expected %s (at height %.2f)" % [id, spot[1], got, spot[3], player.global_position.y])
		if not stands:
			wrong.append("%s, %s: the player does not stand there: %s" % [id, spot[1], player.global_position])
		elif got != spot[3]:
			wrong.append("%s, %s: the step is '%s', not '%s'" % [id, spot[1], got, spot[3]])
	place.queue_free()
	return "; ".join(wrong)

func _run() -> void:
	await process_frame  # the tree is not ready inside _initialize
	_root = Node3D.new()
	root.add_child(_root)
	var floors := {"metal": Vector3(0, 0, 0), "dirt": Vector3(20, 0, 0), "": Vector3(40, 0, 0)}
	for tag: String in floors:
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(6, 1, 6)
		shape.shape = box
		body.add_child(shape)
		body.position = (floors[tag] as Vector3) + Vector3.DOWN * 0.5
		if tag != "":
			body.set_meta("surface", tag)
		_root.add_child(body)
	var player := PlayerScene.instantiate() as CharacterBody3D
	_root.add_child(player)
	for tag: String in floors:
		var want := PlayerScript.step_sound_name(tag if tag != "" else "concrete")
		var got: String = await _step_at(player, floors[tag])
		if got != want:
			return _fail("on the '%s' floor the step is '%s', not '%s'" % [tag, got, want])
	_root.queue_free()
	await process_frame
	var failed: String = await _places()
	if failed != "":
		return _fail(failed)
	print("STEP SURFACE OK")
	quit(0)
