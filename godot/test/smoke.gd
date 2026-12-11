# Headless smoke test: loads the main scene, runs ~120 frames, then reports.
# Run: godot --headless --path godot -s res://test/smoke.gd
# Prints "SMOKE OK" (exit 0) or "SMOKE FAIL: <reason>" (exit 1).
# Script parse errors in other files are caught by the workflow, which scans the log for SCRIPT ERROR.
extends SceneTree

const FRAMES := 120
const REQUIRED := ["res://scripts/palette.gd"]

var _frames := 0
var _scene: Node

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
	var packed := load(main_path) as PackedScene
	if packed == null:
		_fail("cannot load main scene '%s'" % main_path)
		return
	_scene = packed.instantiate()
	if _scene == null:
		_fail("cannot instantiate main scene")
		return
	root.add_child(_scene)

func _process(_delta: float) -> bool:
	if _scene == null:
		return false
	_frames += 1
	if _frames >= FRAMES:
		print("SMOKE OK (%d frames)" % _frames)
		quit(0)
	return false

func _fail(reason: String) -> void:
	print("SMOKE FAIL: %s" % reason)
	quit(1)
