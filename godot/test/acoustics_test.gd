# Headless test of the echo (#968, scripts/acoustics.gd + data/acoustics.json "GODOT"): one "Room" bus with one reverb;
# the reverb equals the corridor / hall / dry preset after the blend and is in between during it; the boxes match the
# layout data; footsteps go on Room, coins and stamp on Master; the clap key; the off switch; the cost of the box check.
#   godot --headless --path godot -s res://test/acoustics_test.gd
# Prints "ACOUSTICS OK" (exit 0) or "ACOUSTICS FAIL: <reason>" (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const Acoustics := preload("res://scripts/acoustics.gd")
const Sfx := preload("res://scripts/sfx.gd")
const PlaceSounds := preload("res://scripts/place_sounds.gd")

const CORRIDOR := Vector3(4.6, 1.6, 0.0)
const HALL := Vector3(-60.0, 1.7, 42.0)
const YARD := Vector3(0.0, 1.7, 60.0)

var _camera: Camera3D
var _echo: Node
var _bad := false

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, why: String) -> void:
	if not ok and not _bad:
		_bad = true
		print("ACOUSTICS FAIL: ", why)

func _place(id: String) -> Node:
	var p := PlaceSounds.new()
	p.place_id = id
	root.add_child(p)
	var echo := p.get_node("Acoustics")
	echo.set_process(false)  # the test drives the time itself
	return echo

func _step(seconds: float) -> void:
	for i in int(round(seconds / 0.01)):
		_echo.call("_process", 0.01)

# Run until the listener's new place is noticed (at most one check interval).
func _until(want: String) -> void:
	for i in 40:
		if _echo.get("preset") == want:
			return
		_step(0.01)
	_check(false, "the %s preset was not picked up within 0.4 s" % want)

func _reverb() -> AudioEffectReverb:
	return AudioServer.get_bus_effect(AudioServer.get_bus_index("Room"), 0) as AudioEffectReverb

func _is(name_: String, label: String) -> void:
	var want := (GameData.load_data("acoustics")["GODOT"]["presets"] as Dictionary)[name_] as Dictionary
	var r := _reverb()
	var got := "%s: room_size %.2f damping %.2f wet %.2f predelay %.0f" % [label, r.room_size, r.damping, r.wet, r.predelay_msec]
	print(got)
	for key in want:
		_check(absf(float(r.get(key)) - float(want[key])) < 0.001, "%s is not the %s preset (%s)" % [label, name_, key])

func _run() -> void:
	_camera = Camera3D.new()
	root.add_child(_camera)
	_camera.make_current()
	var cfg := GameData.load_data("acoustics")["GODOT"] as Dictionary

	_check_data(cfg)
	_camera.position = YARD
	_echo = _place("cellar")
	_check(AudioServer.get_bus_index("Room") >= 0, "no Room bus")
	_check(AudioServer.get_bus_effect_count(AudioServer.get_bus_index("Room")) == 1, "Room must have exactly one effect")
	_check(AudioServer.get_bus_send(AudioServer.get_bus_index("Room")) == &"Master", "Room must send to Master")
	_step(0.5)
	_is("dry", "outside the cellar boxes")

	_camera.position = CORRIDOR
	_until("corridor")
	_step(0.15)  # part of the blend
	var mid := _reverb().wet
	print("during the blend: wet %.3f" % mid)
	_check(mid > 0.01 and mid < float(cfg["presets"]["corridor"]["wet"]) - 0.005, "wet %.3f is not in between" % mid)
	_step(0.5)
	_check(_echo.get("room") == "corridor", "not in the corridor")
	_is("corridor", "cellar corridor")

	_check_buses()
	_check_clap()
	_check_cost()
	_echo.get_parent().free()
	_check(_reverb().wet == 0.0, "leaving the place did not leave the bus dry")

	_echo = _place("depot")
	_check(AudioServer.get_bus_count() == 2 and AudioServer.get_bus_effect_count(1) == 1, "a second place doubled the bus or reverb")
	_camera.position = HALL
	_step(1.0)
	_is("hall", "wagon hall")
	_camera.position = YARD
	_until("dry")
	_step(0.15)
	var out := _reverb().wet
	print("on the way out: wet %.3f" % out)
	_check(out > 0.01 and out < float(cfg["presets"]["hall"]["wet"]) - 0.005, "no blend on the way out (%.3f)" % out)
	_step(0.5)
	_is("dry", "depot yard")
	_echo.get_parent().free()

	cfg["enabled"] = false  # the data is cached, so this is what the next place reads
	_echo = _place("depot")
	_check(AudioServer.get_bus_index("Room") < 0, "enabled: false still has the Room bus")
	_check(AudioServer.get_bus_count() == 1 and AudioServer.get_bus_effect_count(0) == 0, "enabled: false left effects")
	var step := Sfx.flat_player("step", AudioStreamWAV.new(), 0.5)
	_check(step.bus == &"Master", "enabled: false, steps not on Master")
	step.free()
	_echo.get_parent().free()
	cfg["enabled"] = true

	await process_frame
	if not _bad:
		print("ACOUSTICS OK")
	quit(1 if _bad else 0)

# The boxes are copies of the places' own data: fail if a layout moves.
func _check_data(cfg: Dictionary) -> void:
	var cellar := JSON.parse_string(FileAccess.get_file_as_string("res://data/cellar/layout.json")) as Dictionary
	var corridor: Dictionary = cfg["rooms"]["cellar"][0]
	for r: Dictionary in cellar["rooms"]:
		if r["id"] == "corridor":
			_check(r["a"] == corridor["a"] and r["b"] == corridor["b"], "corridor box differs from cellar/layout.json")
	var halls := JSON.parse_string(FileAccess.get_file_as_string("res://data/depot6/halls/halaWag/buildings.json")) as Dictionary
	var rect := halls["ITEMS"][0]["rect"] as Dictionary
	var hall: Dictionary = cfg["rooms"]["depot"][0]
	_check(hall["a"] == [rect["x0"], rect["z0"]] and hall["b"] == [rect["x1"], rect["z1"]], "hall box differs from halaWag/buildings.json")

func _check_buses() -> void:
	for s in ["step", "coins", "accepted", "click"]:
		var p := Sfx.flat_player(s, AudioStreamWAV.new(), 0.5)
		_check(p.bus == (&"Room" if s == "step" else &"Master"), "%s is on %s" % [s, p.bus])
		p.free()

func _check_clap() -> void:
	var before := _echo.get_child_count()
	var ev := InputEventKey.new()
	ev.physical_keycode = OS.find_keycode_from_string(String(GameData.load_data("acoustics")["GODOT"]["clap"]["key"]))
	ev.pressed = true
	_echo.call("_unhandled_input", ev)
	_check(_echo.get_child_count() == before + 1, "the clap key did not make one sound")
	if _echo.get_child_count() == before + 1:
		var p := _echo.get_child(before) as AudioStreamPlayer
		_check(p.bus == &"Room" and p.stream != null, "the clap is not on Room")
		p.stop()
		p.stream = null

func _check_cost() -> void:
	var n := 100000
	var t := Time.get_ticks_usec()
	for i in n:
		_echo.call("room_at", CORRIDOR)
	var check := float(Time.get_ticks_usec() - t) / n
	t = Time.get_ticks_usec()
	for i in n:
		_echo.call("_process", 0.0)
	var frame := float(Time.get_ticks_usec() - t) / n
	print("box check %.2f us (4 a second); idle frame %.2f us" % [check, frame])
	_check(check < 100.0 and frame < 100.0, "the echo costs more than 0.1 ms")
