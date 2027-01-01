# Headless test of the footstep sound by floor (#1242).
#   godot --headless --path godot -s res://test/step_surface_test.gd
# Prints "STEP SURFACE OK" (exit 0) or "STEP SURFACE FAIL: <reason>" (exit 1).
#  1. concrete, dirt, gravel and metal have four different step sounds, each in sfx.json, on disk and ringing with the room;
#     the floors without files yet and unknown names sound as concrete;
#  2. the real player standing on a floor body tagged metal / dirt / nothing would play that floor's sound.
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const Sfx := preload("res://scripts/sfx.gd")
const PlayerScript := preload("res://scripts/player.gd")
const PlayerScene := preload("res://scenes/player.tscn")
const TIMEOUT_MS := 60000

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
		player.global_position = (floors[tag] as Vector3) + Vector3.UP * 0.05
		for i in 20:
			await physics_frame
		var want := PlayerScript.step_sound_name(tag if tag != "" else "concrete")
		var got := PlayerScript.step_sound_name(player.call("step_surface"))
		if got != want:
			return _fail("on the '%s' floor the step is %s, not %s" % [tag, got, want])
	print("STEP SURFACE OK")
	quit(0)
