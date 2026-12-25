# Headless test of the raid's time on the wristwatch (#676: raid_watch.gd, wristwatch.gd show_left, raid_run.gd time_left):
# no strip with the time is left on the screen; the key raises the arm and its hands show what the raid's timer says; letting go lowers
# it; it comes up by itself at the times of data/wristwatch.json; nothing is ever paused by it; it blocks throwing and gives way to it;
# cuffs, a ladder and the pause keep it down; at a place that closes at dawn it shows the time to the dawn; outside a raid (the
# cellar) the same key shows the time of day (#952).
#   godot --headless --path godot --fixed-fps 60 -s res://test/raid_watch_test.gd
# Prints "RAID WATCH OK" (exit 0) or "RAID WATCH FAIL: <reason>" (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const Controls := preload("res://scripts/controls.gd")
const RaidRun := preload("res://scripts/raid_run.gd")
const NightGate := preload("res://scripts/night_gate.gd")

var _failed := false
var _paused_by_us := false
var _gs: Node
var _scene: Node3D
var _player: CharacterBody3D
var _run_: Node3D
var _view: Control
var _raise := 0.0   # seconds the arm needs

func _initialize() -> void:
	load("res://scripts/depot6/depot6_guards.gd").set("roll_places", false)  # walks laid out with the guards on their own beats (#1117)
	DirAccess.remove_absolute("user://save.json")
	root.get_node("Places").autostart = false
	_run()

func _check(ok: bool, reason: String) -> void:
	if not ok:
		print("RAID WATCH FAIL: %s" % reason)
		_failed = true

func _wait(seconds: float) -> void:
	for i in ceili(seconds * 60.0):
		await process_frame
		_paused_by_us = _paused_by_us or paused

func _key(action: String, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = Controls.key_of(action) as Key
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func _run() -> void:
	await process_frame
	_gs = root.get_node("GameState")
	_gs.reset_state()
	_raise = float(GameData.load_data("wristwatch")["WRISTWATCH"]["raise"]["seconds"]) + 0.1
	await _small_place()
	await _by_key()
	await _by_itself()
	await _one_arm()
	await _pause()
	_check(not _paused_by_us, "the watch paused the game")
	_scene.queue_free()
	await process_frame
	await _depot()
	await _cellar()
	DirAccess.remove_absolute("user://save.json")
	if not _failed:
		print("RAID WATCH OK")
	quit(1 if _failed else 0)

func _small_place() -> void:
	_scene = Node3D.new()
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(200, 1, 200)
	body.position.y = -0.5
	body.add_child(shape)
	_scene.add_child(body)
	_player = (load("res://scenes/player.tscn") as PackedScene).instantiate()
	_scene.add_child(_player)
	_run_ = RaidRun.new()
	_run_.place_id = "watchTest"
	_run_.vehicle_position = Vector3(40, 0, 40)
	_scene.add_child(_run_)
	root.add_child(_scene)
	current_scene = _scene
	_view = _run_.watch.view
	await _wait(0.5)

# The hands against the raid's timer. Prints both.
func _reads_right(what: String) -> void:
	var left: float = _run_.time_left()
	var r: Vector3 = _view.watch.reads()
	var minute := 60.0 - left / 60.0
	var second := fposmod(-ceilf(left), 60.0)
	var hour := fposmod(float(_gs.state["minutes"]) / 60.0, 12.0)
	print("  %s: timer %s -> minute hand at %.2f of 60 (wanted %.2f), red hand at %.0f (%.0f), hour hand %.2f (%.2f), band %s" % [what, RaidRun.clock_text(left), r.y, minute, r.z, second, r.x, hour, _view.watch.band()])
	_check(absf(r.y - minute) < 0.01, "%s: the minute hand is at %.3f, not at %.3f" % [what, r.y, minute])
	_check(absf(angle_difference(r.z / 60.0 * TAU, second / 60.0 * TAU)) < 0.01, "%s: the red hand is at %.2f, not at %.2f" % [what, r.z, second])
	_check(absf(r.x - hour) < 0.01, "%s: the hour hand does not keep the hour" % what)
	var band: Vector2 = _view.watch.band()
	_check(band.y == 60.0 and absf(band.x - (second if left <= 60.0 else minute)) < 0.18, "%s: the red band lies from %.2f to %.2f" % [what, band.x, band.y])

func _by_key() -> void:
	_check(not _view.is_up() and not _view.visible, "the arm is up without the key")
	for left: float in [872.0, 305.5]:
		_run_.set_remaining(left)
		_key("watch", true)
		var z := _player.global_position.z
		_key("move_forward", true)
		var timer: float = _run_.remaining
		await _wait(_raise)
		_check(_view.is_up() and _view.visible and _view.k == 1.0, "the key does not raise the arm")
		_check(_run_.remaining < timer - 0.3, "the raid's time stands still under the watch")
		_check(_run_.time_left() == _run_.remaining, "without a dawn the time left is not the raid's timer")
		_reads_right("key held")
		var other: Node = root.get_node("WorldClock").watch
		_check(other != null and not other.view.is_up(), "a second arm comes up in a raid")
		await _wait(0.5)
		_check(_player.global_position.z < z - 0.5, "you cannot walk while looking")
		_key("move_forward", false)
		_key("watch", false)
		await _wait(_raise)
		_check(not _view.is_up() and not _view.visible, "letting go does not lower the arm")

func _by_itself() -> void:
	for a: Dictionary in GameData.load_data("wristwatch")["WRISTWATCH"]["raid"]["auto"]:
		var at := float(a["at"])
		_run_.set_remaining(at + 0.5)
		await _wait(0.3)
		_check(not _view.is_up(), "the arm is up before %d s" % at)
		await _wait(0.4)
		_check(_view.is_up(), "the arm does not come up by itself at %d s" % at)
		await _wait(0.6)
		_reads_right("by itself at %d s" % at)
		if float(a["seconds"]) < at:
			await _wait(float(a["seconds"]) - 1.3)
			_check(_view.is_up(), "at %d s it goes down before its %.1f s" % [at, a["seconds"]])
			await _wait(1.0)
			_check(not _view.is_up(), "at %d s it stays up longer than %.1f s" % [at, a["seconds"]])
			await _wait(2.0)
			_check(not _view.is_up(), "at %d s it comes up twice" % at)
		else:
			await _wait(6.0)
			_check(_view.is_up() and _run_.running, "it does not stay up to the end")
	_run_.set_remaining(900.0)
	await _wait(0.1)
	_check(not _view.is_up(), "with time put back the arm stays up")
	await _wait(_raise)

func _one_arm() -> void:
	_gs.state["bag"] = ["stone", "stone"]
	var throwing := _player.get_node("Throwing")
	_key("throw", true)
	await _wait(0.1)
	_check(throwing.holding, "the test itself: G does not take the stone")
	_key("watch", true)
	await _wait(0.2)
	_check(throwing.holding and not _view.is_up(), "the watch comes up in the middle of a throw")
	throwing.cancel()
	_key("throw", false)
	await _wait(0.2)
	_check(_view.is_up(), "the arm stays down after the throw")
	_key("throw", true)
	await _wait(0.2)
	_check(not throwing.holding, "you can throw with the watch up")
	_key("watch", false)
	await _wait(0.2)
	_check(not throwing.holding, "a throw starts by itself when the watch goes down")
	_key("throw", false)
	await _wait(0.1)
	_key("throw", true)
	await _wait(0.1)
	_check(throwing.holding, "throwing stays blocked after the watch")
	throwing.cancel()
	_key("throw", false)
	# Cuffed hands show no watch; the last minute waits for a free hand
	_player.cuffs.cuffed = true
	_key("watch", true)
	_run_.set_remaining(50.0)
	await _wait(0.5)
	_check(not _view.is_up(), "the watch comes up in handcuffs")
	_key("watch", false)
	_player.cuffs.cuffed = false
	await _wait(0.2)
	_check(_view.is_up(), "the last minute is forgotten when the hands come free")
	_run_.set_remaining(900.0)
	await _wait(_raise)

func _pause() -> void:   # its own arm shows the clock; ours waits
	var menu := root.get_node("Menu")
	_key("watch", true)
	await _wait(0.2)
	var before := _paused_by_us
	menu.call("open_pause")
	_check(paused and not _run_.watch.visible, "two arms with watches in the pause")
	_check(menu.get("_watch").view.watch.band() == Vector2(-1, -1) and is_equal_approx(menu.get("_watch").view.cfg["at"][2], 0.2), "the raid's look got into the pause")
	menu.call("_close")
	_key("watch", false)
	await _wait(_raise)
	_check(_run_.watch.visible and not _view.is_up(), "the arm stays up after the pause")
	_paused_by_us = before

func _depot() -> void:
	_gs.reset_state()
	_gs.state["minutes"] = 1380.0
	_scene = (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(_scene)
	current_scene = _scene
	await _wait(0.2)
	_run_ = _scene.get_node("RaidRun")
	_view = _run_.watch.view
	for l: Node in root.find_children("*", "Label", true, false):
		_check(not String(l.get("text")).begins_with("Czas:"), "the time is still written on the screen: %s" % l.get_path())
	_check(_run_.find_children("*", "Label", true, false).is_empty(), "RaidRun still has words on the screen")
	var dawn: float = (_run_.dawn_deadline - NightGate.abs_now(_gs)) / float(GameData.load_data("time")["TIME"]["minutesPerSecond"])
	print("  depot at %.2f: timer %s, to the dawn %s" % [float(_gs.state["minutes"]) / 60.0, RaidRun.clock_text(_run_.remaining), RaidRun.clock_text(dawn)])
	_check(dawn < _run_.remaining and absf(_run_.time_left() - dawn) < 0.01, "the watch does not know about the dawn")
	_key("watch", true)
	await _wait(_raise)
	_reads_right("depot, dawn first")
	_key("watch", false)
	_scene.queue_free()
	await process_frame

# No raid: the arm of WorldClock, with the time of day and no red band.
func _cellar() -> void:
	_gs.reset_state()
	_gs.state["minutes"] = 462.0
	_scene = (load("res://scenes/places/cellar.tscn") as PackedScene).instantiate()
	root.add_child(_scene)
	current_scene = _scene
	await _wait(0.3)
	_key("watch", true)
	await _wait(_raise)
	var watch: Node = root.get_node("WorldClock").watch
	_view = watch.view
	_check(_view.is_up() and _view.visible and _view.k == 1.0, "V does not raise the arm in the cellar")
	var minutes := float(_gs.state["minutes"])
	var r: Vector3 = _view.watch.reads()
	print("  cellar at %.2f min: hour hand %.2f, minute hand %.2f, band %s" % [minutes, r.x, r.y, _view.watch.band()])
	_check(absf(r.x - fposmod(minutes / 60.0, 12.0)) < 0.01 and absf(r.y - fposmod(minutes, 60.0)) < 0.05, "the cellar watch shows %s at %.2f min" % [r, minutes])
	_check(_view.watch.band() == Vector2(-1, -1), "a raid's red band in the cellar")
	_key("watch", false)
	await _wait(_raise)
	_check(not _view.is_up() and not _view.visible, "letting go does not lower the arm in the cellar")
	_scene.queue_free()
	await process_frame
