# Headless test of the echo (#968, #975, scripts/acoustics.gd + data/acoustics.json "GODOT"): one "Room" bus with one reverb;
# the reverb equals the preset after the blend and is in between during it; a table of named positions in every place
# gives the expected preset; a doorway changes the values in small steps; the boxes match the layout data; world sounds
# go on Room, coins, stamp and menu on Master; the clap key; the off switch; the cost of the box check.
#   godot --headless --path godot -s res://test/acoustics_test.gd
# Prints "ACOUSTICS OK" (exit 0) or "ACOUSTICS FAIL: <reason>" (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const Acoustics := preload("res://scripts/acoustics.gd")
const Sfx := preload("res://scripts/sfx.gd")
const PlaceSounds := preload("res://scripts/place_sounds.gd")
const MenuSounds := preload("res://scripts/menu_sounds.gd")

# place, name, position (camera), preset
const SPOTS := [
	["cellar", "den", Vector3(0, 1.6, 0), "small"],
	["cellar", "heat node", Vector3(0, 1.6, -6), "small"],
	["cellar", "corridor", Vector3(4.6, 1.6, 0), "corridor"],
	["cellar", "cage 3", Vector3(6.8, 1.6, -2.3), "small"],
	["cellar", "fuse niche", Vector3(2.8, 1.6, 4.8), "small"],
	["cellar", "stair landing", Vector3(8.0, 3.0, 5.2), "small"],
	["cellar", "doorway in a wall", Vector3(3.65, 1.6, 4.8), "small"],
	["courtyard", "courtyard", Vector3(0, 1.7, 0), "yard"],
	["depot", "wagon hall", Vector3(-60, 1.7, 42), "hall"],
	["depot", "loco hall", Vector3(-60, 1.7, 65), "hall"],
	["depot", "paint shop", Vector3(-60, 1.7, 27), "hall"],
	["depot", "workshops", Vector3(-60, 1.7, 80), "hall"],
	["depot", "smithy", Vector3(-33, 1.7, 80), "hall"],
	["depot", "foundry", Vector3(-35, 1.7, 125), "hall"],
	["depot", "loco shed", Vector3(70, 1.7, -15), "hall"],
	["depot", "warehouse", Vector3(80, 1.7, 38), "hall"],
	["depot", "back room", Vector3(-60, 1.7, 55), "small"],
	["depot", "office S2", Vector3(-83, 1.7, 143), "small"],
	["depot", "office corridor", Vector3(-75, 1.7, 146.8), "corridor"],
	["depot", "office 2nd floor", Vector3(-75, 8.3, 150), "small"],
	["depot", "tool hatch room", Vector3(-84, 1.7, 91), "small"],
	["depot", "inspection pit", Vector3(-60, 0.2, 35), "small"],
	["depot", "above the pit", Vector3(-60, 1.7, 35), "hall"],
	["depot", "tunnel", Vector3(-42.8, -0.9, 45), "corridor"],
	["depot", "gatehouse", Vector3(21, 1.7, 40), "small"],
	["depot", "office gatehouse", Vector3(-65, 1.7, 148), "small"],
	["depot", "canteen", Vector3(21, 1.7, 66), "small"],
	["depot", "depot yard", Vector3(0, 1.7, 100), "yard"],
	["depot", "warehouse yard", Vector3(62, 1.7, 50), "yard"],
	["depot", "open tracks", Vector3(0, 1.7, -35), "open"],
	["plots", "plots", Vector3(0, 1.7, 0), "open"],
	["pgr", "PGR yard", Vector3(20, 1.7, -20), "open"],
]

const CORRIDOR := Vector3(4.6, 1.6, 0.0)
const HALL := Vector3(-60.0, 1.7, 42.0)
const YARD := Vector3(0.0, 1.7, -35.0)  # open ground of the depot; in the cellar: outside every box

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
	_is("small", "outside the cellar boxes")

	_camera.position = CORRIDOR
	_until("corridor")
	_step(0.15)  # part of the blend
	var mid := _reverb().wet
	print("during the blend: wet %.3f" % mid)
	_check(mid > float(cfg["presets"]["small"]["wet"]) + 0.005 and mid < float(cfg["presets"]["corridor"]["wet"]) - 0.005, "wet %.3f is not in between" % mid)
	_step(0.5)
	_check(_echo.get("room") == "corridor", "not in the corridor")
	_is("corridor", "cellar corridor")

	_check_buses()
	_check_sources()
	_check_clap()
	_check_cost()
	_echo.get_parent().free()
	_check(_reverb().wet == 0.0, "leaving the place did not leave the bus dry")

	_echo = _place("depot")
	_check(AudioServer.get_bus_count() == 4 and AudioServer.get_bus_effect_count(1) == 1, "a second place doubled the bus or reverb")
	_camera.position = HALL
	_step(1.0)
	_is("hall", "wagon hall")
	_camera.position = YARD
	_until("open")
	_step(0.15)
	var out := _reverb().wet
	print("on the way out: wet %.3f" % out)
	_check(out > float(cfg["presets"]["open"]["wet"]) + 0.005 and out < float(cfg["presets"]["hall"]["wet"]) - 0.005, "no blend on the way out (%.3f)" % out)
	_step(0.5)
	_is("open", "open ground")
	_echo.get_parent().free()

	_check_spots()
	_check_doorways(cfg)

	cfg["enabled"] = false  # the data is cached, so this is what the next place reads
	_echo = _place("depot")
	_check(AudioServer.get_bus_index("Room") < 0, "enabled: false still has the Room bus")
	_check(AudioServer.get_bus_count() == 1 and AudioServer.get_bus_effect_count(0) == 0, "enabled: false left effects")
	var step := Sfx.flat_player("step", AudioStreamWAV.new(), 0.5)
	_check(step.bus == &"Master", "enabled: false, steps not on Master")
	step.free()
	_check(Acoustics.world_bus() == &"Master", "enabled: false, world sounds not on Master")
	_echo.get_parent().free()
	cfg["enabled"] = true

	await process_frame
	if not _bad:
		print("ACOUSTICS OK")
	quit(1 if _bad else 0)

# The boxes are copies of the places' own data: fail if a layout moves.
func _check_data(cfg: Dictionary) -> void:
	var cellar := JSON.parse_string(FileAccess.get_file_as_string("res://data/cellar/layout.json")) as Dictionary
	for r: Dictionary in cellar["rooms"]:
		var found := false
		for box: Dictionary in cfg["rooms"]["cellar"]:
			if box["id"] == r["id"]:
				found = box["a"] == r["a"] and box["b"] == r["b"]
		_check(found, "%s box differs from cellar/layout.json (run tools/gen_echo_rooms.py)" % r["id"])
	var halls := JSON.parse_string(FileAccess.get_file_as_string("res://data/depot6/halls/halaWag/buildings.json")) as Dictionary
	var rect := halls["ITEMS"][0]["rect"] as Dictionary
	var hall: Dictionary = {}
	for box: Dictionary in cfg["rooms"]["depot"]:
		if box["id"] == "halaWag":
			hall = box
	_check(hall["a"] == [rect["x0"], rect["z0"]] and hall["b"] == [rect["x1"], rect["z1"]], "hall box differs from halaWag/buildings.json")

func _check_spots() -> void:
	var places := {}
	for spot: Array in SPOTS:
		if not places.has(spot[0]):
			places[spot[0]] = _place(spot[0])
		var echo: Node = places[spot[0]]
		var got := String(echo.call("preset_at", spot[2]))
		_check(got == spot[3], "%s / %s is %s (%s), not %s" % [spot[0], spot[1], got, echo.call("room_at", spot[2]), spot[3]])
	print("%d named spots checked" % SPOTS.size())
	for echo: Node in places.values():
		echo.get_parent().free()
	for id in ["plots", "pgr"]:
		var scene := FileAccess.get_file_as_string("res://scenes/places/%s.tscn" % id)
		_check(scene.contains("scripts/acoustics.gd") and scene.contains('place_id = "%s"' % id), "%s.tscn has no echo node" % id)

# Walk through doorways at 60 frames a second: no value may jump, and each arrives at its new preset.
func _check_doorways(cfg: Dictionary) -> void:
	var walks := [
		["cellar", Vector3(2.5, 1.6, 0), Vector3(4.6, 1.6, 0), "corridor"],
		["depot", Vector3(-30, 1.7, 100), Vector3(-30, 1.7, 80), "hall"],
		["depot", Vector3(-75, 1.7, 143), Vector3(-75, 1.7, 146.8), "corridor"],
		["depot", Vector3(0, 1.7, -35), Vector3(-60, 1.7, 42), "hall"],
	]
	var limits := cfg["maxStep"] as Dictionary
	var worst := {}
	for walk: Array in walks:
		_echo = _place(walk[0])
		_camera.position = walk[1]
		_step(1.0)
		_camera.position = walk[2]
		var last := _reverb_values(limits)
		for frame in 60:
			_echo.call("_process", 1.0 / 60.0)
			var now := _reverb_values(limits)
			for key in now:
				worst[key] = maxf(float(worst.get(key, 0.0)), absf(float(now[key]) - float(last[key])))
			last = now
		_is(walk[3], "through a %s doorway" % walk[0])
		_echo.get_parent().free()
	for key in worst:
		print("biggest step %s %.4f (limit %.4f)" % [key, worst[key], limits[key]])
		_check(float(worst[key]) <= float(limits[key]), "%s jumps by %.4f" % [key, worst[key]])

func _reverb_values(keys: Dictionary) -> Dictionary:
	var out := {}
	for key in keys:
		if key != "_comment":
			out[key] = float(_reverb().get(key))
	return out

# Every file that makes a world sound asks for the world bus; the players need a sound card, so the source is checked.
func _check_sources() -> void:
	for f in ["sfx", "place_sounds", "npc/dog_sound", "npc/cuff_scene", "stone_sound", "bottle_sound", "can_sound",
			"cart_sound", "radio_station", "fuse_box_sound", "limp_sound", "police_raid"]:
		var code := FileAccess.get_file_as_string("res://scripts/%s.gd" % f)
		var made := code.count("AudioStreamPlayer.new()") + code.count("AudioStreamPlayer3D.new()")
		var routed := code.count("bus = Acoustics.world_bus()")
		# place_sounds: its one flat player is the ambience bed. sfx: flat_player picks the bus by name.
		var dry_players := 1 if f == "place_sounds" else 0
		_check(made > 0 and routed == made - dry_players, "%s: %d players, %d on the world bus" % [f, made, routed])
	for f in ["menu_sounds", "phone_station"]:
		_check(not FileAccess.get_file_as_string("res://scripts/%s.gd" % f).contains("world_bus"), "%s must stay dry" % f)
	var menu := MenuSounds.new()
	root.add_child(menu)
	for p: AudioStreamPlayer in menu.players.values():
		_check(p.bus == &"Master", "a menu sound is not on Master")
	menu.free()
	_check(Acoustics.world_bus() == &"Room", "the world bus is not Room")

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
	var depot := _place("depot")
	t = Time.get_ticks_usec()
	for i in n:
		depot.call("room_at", YARD)  # outside every box: the whole list is walked
	var worst := float(Time.get_ticks_usec() - t) / n
	print("depot: %d boxes, worst check %.2f us" % [(GameData.load_data("acoustics")["GODOT"]["rooms"]["depot"] as Array).size(), worst])
	_check(worst < 50.0, "the depot box check costs more than 0.05 ms")
	depot.get_parent().free()
	t = Time.get_ticks_usec()
	for i in n:
		_echo.call("_process", 0.0)
	var frame := float(Time.get_ticks_usec() - t) / n
	print("box check %.2f us (4 a second); idle frame %.2f us" % [check, frame])
	_check(check < 100.0 and frame < 100.0, "the echo costs more than 0.1 ms")
