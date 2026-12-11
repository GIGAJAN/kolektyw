# Headless smoke test: loads the main scene, drops the player from 1 m, waits ~120 physics ticks, then reports.
# Run: godot --headless --path godot -s res://test/smoke.gd [-- res://scenes/places/<id>.tscn]   (no argument = the main scene)
# Prints "SMOKE OK" (exit 0) or "SMOKE FAIL: <reason>" (exit 1).
# Script parse errors in other files are caught by the workflow, which scans the log for SCRIPT ERROR.
extends SceneTree

const FRAMES := 120
const REQUIRED := ["res://scripts/palette.gd", "res://scripts/game_data.gd", "res://scripts/player.gd"]
const PHYSICS_TICKS := 120  # ~2 s of physics; frames in headless run faster than real time
const TIMEOUT_MS := 20000

var _frames := 0
var _scene: Node
var _player: CharacterBody3D
var _ticks := 0
var _started_ms := 0
var _failed := false
var _dropped := false

func _initialize() -> void:
	for path in REQUIRED:
		if load(path) == null:
			_fail("cannot load %s" % path)
			return
	# Every material in godot/materials must load as a StandardMaterial3D.
	var dir := DirAccess.open("res://materials")
	if dir == null:
		_fail("res://materials missing")
		return
	for file in dir.get_files():
		if file.get_extension() != "tres":
			continue
		if not (load("res://materials/" + file) is StandardMaterial3D):
			_fail("bad material %s" % file)
			return
	var main_path: String = ProjectSettings.get_setting("application/run/main_scene", "")
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		main_path = args[0]  # smoke any scene: ... -s res://test/smoke.gd -- res://scenes/places/courtyard.tscn
	var packed := load(main_path) as PackedScene
	if packed == null:
		_fail("cannot load main scene '%s'" % main_path)
		return
	_scene = packed.instantiate()
	if _scene == null:
		_fail("cannot instantiate main scene")
		return
	root.add_child(_scene)
	_player = _scene.get_node_or_null("Player") as CharacterBody3D
	if _player == null:
		_fail("no Player (CharacterBody3D) in the main scene")
		return

func _physics_process(_delta: float) -> bool:
	_ticks += 1
	return false

func _process(_delta: float) -> bool:
	if _scene == null or _failed:
		return false
	if not _dropped:
		# The scene is in the tree only from the first frame on: drop the player from 1 m, the floor collider must catch it.
		_dropped = true
		_ticks = 0
		_player.global_position.y = 1.0
		_started_ms = Time.get_ticks_msec()
		return false
	_frames += 1
	var timed_out := Time.get_ticks_msec() - _started_ms > TIMEOUT_MS
	if _frames >= FRAMES and (_ticks >= PHYSICS_TICKS or timed_out):
		# Collisions work if the dropped player came to rest on the floor (feet at y ~ 0), not fell through.
		var y := _player.global_position.y
		if not _player.is_on_floor() or y < -0.05 or y > 0.2:
			_fail("player not standing on the floor after %d physics ticks (y=%.3f, on_floor=%s)" % [_ticks, y, _player.is_on_floor()])
			return false
		print("SMOKE OK (%d frames, %d physics ticks, player y=%.3f)" % [_frames, _ticks, y])
		quit(0)
	return false

func _fail(reason: String) -> void:
	_failed = true
	print("SMOKE FAIL: %s" % reason)
	quit(1)
