# Headless smoke test: loads the main scene, drops the player a little (home's spawn is under a low roof), waits ~120 physics ticks, then reports.
# Run: godot --headless --path godot -s res://test/smoke.gd [-- res://scenes/places/<id>.tscn]   (no argument = the main scene)
# Prints "SMOKE OK" (exit 0) or "SMOKE FAIL: <reason>" (exit 1).
# Script parse errors in other files are caught by the workflow, which scans the log for SCRIPT ERROR.
extends SceneTree

const FRAMES := 120
const REQUIRED := ["res://scripts/palette.gd", "res://scripts/game_data.gd", "res://scripts/player.gd"]
const PHYSICS_TICKS := 120  # ~2 s of physics; frames in headless run faster than real time
const TIMEOUT_MS := 20000
const DROP := 0.15  # m: home's spawn is under the lean-to's roof

var _frames := 0
var _scene: Node
var _player: CharacterBody3D
var _ticks := 0
var _started_ms := 0
var _failed := false
var _floor_y := 0.0
var _dropped := false
# Phase 2: place switching and saving.
var _switched := false
var _switch_ms := 0
var _settle_from := -1  # physics tick when the fade finished

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")  # a clean slate, whatever an earlier run left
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
		main_path = args[0]  # smoke any scene: ... -s res://test/smoke.gd -- res://scenes/places/depot6.tscn
	var packed := load(main_path) as PackedScene
	if packed == null:
		_fail("cannot load main scene '%s'" % main_path)
		return
	_scene = packed.instantiate()
	if _scene == null:
		_fail("cannot instantiate main scene")
		return
	root.add_child(_scene)
	current_scene = _scene  # Places swaps current_scene
	_player = _scene.get_node_or_null("Player") as CharacterBody3D
	if _player == null:
		_fail("no Player (CharacterBody3D) in the main scene")
		return

func _physics_process(_delta: float) -> bool:
	_ticks += 1
	return false

func _process(_delta: float) -> bool:
	if _failed:
		return false  # (_scene is freed after the switch: do not test it)
	if _started_ms > 0 and Time.get_ticks_msec() - _started_ms > 60000:
		_fail("overall timeout (switched=%s)" % _switched)
		return false
	if _switched:
		_frames += 1
		if Time.get_ticks_msec() - _switch_ms > 3 * TIMEOUT_MS:
			_fail("place switch did not finish in time")
		else:
			_check_switch()
		return false
	if not _dropped:
		# The scene is in the tree only from the first frame on: drop the player, the floor collider must catch it.
		_dropped = true
		_ticks = 0
		_floor_y = _player.global_position.y  # the spawn's floor (the cellar spawn is on the stair landing, 1.4 m up)
		_player.global_position.y = _floor_y + DROP
		_started_ms = Time.get_ticks_msec()
		return false
	_frames += 1
	var timed_out := Time.get_ticks_msec() - _started_ms > TIMEOUT_MS
	if _frames >= FRAMES and (_ticks >= PHYSICS_TICKS or timed_out):
		# Collisions work if the dropped player came to rest on the floor (feet at y ~ 0), not fell through.
		var y := _player.global_position.y - _floor_y
		if not _player.is_on_floor() or y < -0.05 or y > 0.2:
			_fail("player not standing on the floor after %d physics ticks (y=%.3f, on_floor=%s)" % [_ticks, y, _player.is_on_floor()])
			return false
		print("floor test ok (%d frames, %d physics ticks, player y=%.3f)" % [_frames, _ticks, y])
		_start_switch()
	return false

func _start_switch() -> void:
	var places := root.get_node_or_null("Places")
	var gs := root.get_node_or_null("GameState")
	if places == null or gs == null:
		_fail("autoloads Places / GameState missing")
		return
	_switched = true
	_switch_ms = Time.get_ticks_msec()
	places.go("cellar")

# After the fade the cellar (still a place, though nobody lives there) must be the current scene, the player on its floor, and the save written and readable.
func _check_switch() -> void:
	var places := root.get_node("Places")
	var gs := root.get_node("GameState")
	var elapsed := Time.get_ticks_msec() - _switch_ms
	if places.fading:
		if elapsed > TIMEOUT_MS:
			_fail("fade did not finish in %d ms" % TIMEOUT_MS)
		return
	if _settle_from < 0:
		_settle_from = _ticks  # give the new player ~30 physics ticks on the new floor
	if _ticks - _settle_from < 30:
		return
	if places.current != "cellar":
		_fail("current place is '%s', expected 'cellar'" % places.current)
		return
	var scene := current_scene
	if scene == null or scene.name != "Cellar":
		_fail("current scene is not Cellar")
		return
	var player := scene.get_node_or_null("Player") as CharacterBody3D
	if player == null:
		_fail("no Player in the cellar")
		return
	var y := player.global_position.y - (scene.get_node("Spawn") as Node3D).global_position.y
	if not player.is_on_floor() or y < -0.05 or y > 0.2:
		_fail("cellar player not on the floor (y=%.3f, on_floor=%s)" % [y, player.is_on_floor()])
		return
	if not gs.has_save():
		_fail("save.json was not written")
		return
	gs.reset_state()
	if not gs.load_game() or gs.state["place"] != "cellar":
		_fail("save did not load back with place 'cellar'")
		return
	gs.add_item("extension_cord", 2)
	if gs.count_item("extension_cord") != 2 or not gs.remove_item("extension_cord", 2) or gs.count_item("extension_cord") != 0:
		_fail("inventory helpers broken")
		return
	print("SMOKE OK (%d frames, cellar player y=%.3f, save place=%s)" % [_frames, y, gs.state["place"]])
	quit(0)

func _fail(reason: String) -> void:
	_failed = true
	print("SMOKE FAIL: %s" % reason)
	quit(1)
