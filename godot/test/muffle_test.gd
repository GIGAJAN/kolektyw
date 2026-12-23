# Headless test of the muffling (#980, scripts/muffle.gd + wall_count.gd + data/acoustics.json "GODOT"."muffle"): a wall
# and a real SwingDoor give Room / Wall1 / Wall2; a loop is re-bused after the door opens, its loudness ramping one way in
# small steps (also when its owner sets the volume every tick); steps stay on Room; round a corner through an open
# doorway = Corner, shut = Wall1, clear line = no extra rays (stage 4); the off switch; in depot 6 the guards'
# ears and the player's ears count the same walls; rays per second with 12 loops; the cellar's own sources.
#   godot --headless --path godot -s res://test/muffle_test.gd
# Prints "MUFFLE OK" (exit 0) or "MUFFLE FAIL: <reason>" (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const Acoustics := preload("res://scripts/acoustics.gd")
const Sfx := preload("res://scripts/sfx.gd")

var _bad := false
var _cfg: Dictionary
var _camera: Camera3D
var _echo: Node
var _muffle: Node
var _wav: AudioStreamWAV

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	create_timer(90.0).timeout.connect(func() -> void:
		print("MUFFLE FAIL: timed out")
		quit(1))
	_run.call_deferred()

func _check(ok: bool, why: String) -> void:
	if not ok and not _bad:
		_bad = true
		print("MUFFLE FAIL: ", why)

func _ticks(n: int) -> void:
	for i in n:
		await physics_frame

func _wall(at: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = at
	root.add_child(body)
	return body

func _source(at: Vector3) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = _wav
	p.bus = Acoustics.world_bus()
	p.position = at
	root.add_child(p)
	return p

# What the listener gets from a player's volume and its bus.
func _loudness(p: AudioStreamPlayer3D) -> float:
	return p.volume_db + AudioServer.get_bus_volume_db(AudioServer.get_bus_index(p.bus))

func _run() -> void:
	_cfg = GameData.load_data("acoustics")["GODOT"]["muffle"]
	_wav = AudioStreamWAV.new()
	var data := PackedByteArray()
	data.resize(22050)
	_wav.data = data
	_wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	_wav.loop_end = 11000
	await _scene()
	await _corner()
	await _depot()
	await _cellar()
	_off()
	await process_frame
	if not _bad:
		print("MUFFLE OK")
	quit(1 if _bad else 0)

# A wall with a door in it (z = 0) and a second wall behind (z = -6); the listener at z = +3.
func _scene() -> void:
	_echo = Acoustics.new()
	root.add_child(_echo)
	_muffle = _echo.get_node("Muffle")
	_camera = Camera3D.new()
	_camera.position = Vector3(0, 1.6, 3)
	root.add_child(_camera)
	_camera.make_current()
	var walls := [_wall(Vector3(-5.5, 1.5, 0), Vector3(10, 3, 0.3)), _wall(Vector3(5.5, 1.5, 0), Vector3(10, 3, 0.3)),
		_wall(Vector3(0, 1.5, -6), Vector3(21, 3, 0.3))]
	var door := SwingDoor.new()
	door.setup("x", -0.5, 0.5, 0.0, 0.0, 2.6, "steel", false, 60.0)
	root.add_child(door)
	await _ticks(3)

	var near := _source(Vector3(0, 1.2, 1.5))
	var behind := _source(Vector3(3, 1.2, -3))
	var far := _source(Vector3(3, 1.2, -9))
	var shut := _source(Vector3(0, 1.2, -3))
	for row: Array in [[near, &"Room"], [behind, &"Wall1"], [far, &"Wall2"], [shut, &"Wall1"]]:
		Acoustics.muffle(row[0])
		_check((row[0] as AudioStreamPlayer3D).bus == row[1], "source at %s is on %s, not %s" % [row[0].position, row[0].bus, row[1]])
	for n in 2:
		var i := AudioServer.get_bus_index("Wall%d" % (n + 1))
		var want: Dictionary = _cfg["walls"][n]
		var cut: float = (AudioServer.get_bus_effect(i, 0) as AudioEffectLowPassFilter).cutoff_hz
		print("Wall%d: %.1f dB, %.0f Hz -> %s" % [n + 1, AudioServer.get_bus_volume_db(i), cut, AudioServer.get_bus_send(i)])
		_check(is_equal_approx(AudioServer.get_bus_volume_db(i), want["db"]) and is_equal_approx(cut, want["cutoffHz"])
			and AudioServer.get_bus_send(i) == &"Room", "Wall%d is not the data's" % (n + 1))

	var casing := _wall(Vector3(2, 1.0, 2), Vector3(1, 1, 1))  # a sound inside a solid thing (the fire in the stove)
	await _ticks(2)
	var inner := _source(Vector3(2, 1.0, 2))
	Acoustics.muffle(inner)
	_check(inner.bus == &"Room", "a sound inside its own casing is on %s" % inner.bus)
	casing.free()
	inner.free()

	# loops: one left alone, one whose owner sets its volume every tick (as the stove and the live wire do)
	shut.volume_db = -6.0
	shut.play()
	Acoustics.muffle(shut, true)
	var owned := _source(Vector3(0.2, 1.2, -3))
	owned.volume_db = -6.0
	owned.play()
	Acoustics.muffle(owned, true)
	var drive := func() -> void: owned.volume_db = -6.0
	physics_frame.connect(drive)
	await _ticks(40)
	_check(shut.bus == &"Wall1" and owned.bus == &"Wall1", "the loops behind the shut door are not on Wall1")
	for open in [true, false]:
		var from := [_loudness(shut), _loudness(owned)]
		var last := from.duplicate()
		var worst := 0.0
		var took := [-1, -1]
		door.set_want(1 if open else 0, false, true)
		for t in 90:
			await physics_frame
			await process_frame
			var i := 0
			for p: AudioStreamPlayer3D in [shut, owned]:
				var now := _loudness(p)
				var step := (now - float(last[i])) * (1.0 if open else -1.0)
				# `owned` is read after its owner's reset and our offset: only whole ticks are seen
				_check(step > -0.01, "the loudness went back by %.2f dB" % -step)
				worst = maxf(worst, absf(step))
				last[i] = now
				if int(took[i]) < 0 and p.bus == (&"Room" if open else &"Wall1"):
					took[i] = t + 1
				i += 1
		print("door %s: re-bused after %d / %d ticks, %.1f -> %.1f dB, biggest step %.2f dB" % ["opened" if open else "shut", took[0], took[1], from[0], last[0], worst])
		for i in 2:
			_check(int(took[i]) > 0 and int(took[i]) <= 31, "not re-bused within 0.5 s (%d ticks)" % took[i])
			_check(is_equal_approx(float(last[i]), -6.0 if open else -15.0), "loudness ended at %.2f" % last[i])
		# one tick of the test may hold two physics ticks
		_check(worst <= float(_cfg["maxStepDb"]) * 2.0 + 0.01, "a step of %.2f dB" % worst)
	physics_frame.disconnect(drive)

	var step := Sfx.flat_player("step", _wav, 0.5)
	_check(step.bus == &"Room", "the player's steps are on %s" % step.bus)
	step.free()
	for p: AudioStreamPlayer3D in [near, behind, far, shut, owned]:
		p.stop()
		p.stream = null
		p.free()
	for w: Node in walls:
		w.free()
	door.free()
	_echo.free()
	_camera.free()

# What the sound is put on, its bus's numbers, and the rays it cost.
func _way(at: Vector3, label := "") -> StringName:
	var p := _source(at)
	var before: int = _muffle.get("rays")
	Acoustics.muffle(p)
	var bus := p.bus
	if label != "":
		var i := AudioServer.get_bus_index(bus)
		var cut := "no filter"
		if AudioServer.get_bus_effect_count(i) > 0 and AudioServer.get_bus_effect(i, 0) is AudioEffectLowPassFilter:
			cut = "%.0f Hz" % (AudioServer.get_bus_effect(i, 0) as AudioEffectLowPassFilter).cutoff_hz
		print("%s: %s, %.1f dB, %s, %d rays" % [label, bus, AudioServer.get_bus_volume_db(i), cut, int(_muffle.get("rays")) - before])
	p.free()
	return bus

# Room A (z < 0) and room B (z > 0): a wall with one doorway, the source and the listener both well off to the side of it.
func _corner() -> void:
	_echo = Acoustics.new()
	root.add_child(_echo)
	_muffle = _echo.get_node("Muffle")
	_camera = Camera3D.new()
	_camera.position = Vector3(3, 1.6, 3)
	root.add_child(_camera)
	_camera.make_current()
	var walls := [_wall(Vector3(-5.5, 1.5, 0), Vector3(10, 3, 0.3)), _wall(Vector3(5.5, 1.5, 0), Vector3(10, 3, 0.3))]
	var door := SwingDoor.new()
	door.setup("x", -0.5, 0.5, 0.0, 0.0, 2.6, "steel", false, 60.0)
	root.add_child(door)
	await _ticks(3)
	var at := Vector3(3, 1.2, -3)
	door.set_want(1, true, true)
	await _ticks(2)
	_check(_way(at, "round the corner, door open") == &"Corner", "no Corner through the open door")
	_check(_way(Vector3(3, 1.2, 1.5)) == &"Room", "a clear line is not on Room")
	var before: int = _muffle.get("rays")
	_way(Vector3(3, 1.2, 1.5), "clear line")
	_check(int(_muffle.get("rays")) - before == 1, "a clear line cast more than its one ray")
	door.set_want(0, true, true)
	await _ticks(2)
	_check(_way(at, "round the corner, door shut") == &"Wall1", "a shut door is not Wall1")
	door.free()
	var plug := _wall(Vector3(0, 1.5, 0), Vector3(1, 3, 0.3))
	await _ticks(2)
	_check(_way(at, "no doorway") == &"Wall1", "no doorway is not Wall1")
	walls.append(_wall(Vector3(0, 1.5, -6), Vector3(21, 3, 0.3)))
	await _ticks(2)
	_check(_way(Vector3(3, 1.2, -9), "no doorway, two walls") == &"Wall2", "two walls are not Wall2")
	for w: Node in walls:
		w.free()
	plug.free()
	_echo.free()
	_camera.free()

func _load_place(id: String) -> Node3D:
	var place := (load("res://scenes/places/%s.tscn" % id) as PackedScene).instantiate() as Node3D
	root.add_child(place)
	current_scene = place
	await _ticks(5)
	_echo = get_first_node_in_group("acoustics")
	_muffle = _echo.get_node("Muffle")
	_camera = Camera3D.new()
	root.add_child(_camera)
	_camera.make_current()
	return place

func _depot() -> void:
	root.get_node("Places").set("autostart", false)
	var depot := await _load_place("depot6")
	var guard: Node = null
	for n in depot.find_children("*", "", true, false):
		var s := n.get_script() as Script
		if s != null and s.resource_path == "res://scripts/npc/guard_brain.gd":
			guard = n
			break
	_check(guard != null, "no guard brain in depot 6")
	if guard == null:
		return
	guard.process_mode = Node.PROCESS_MODE_DISABLED
	var player := depot.get_node("Player") as CharacterBody3D
	player.process_mode = Node.PROCESS_MODE_DISABLED
	var pairs: Array = [  # name, listener (a head), source
		["wagon hall, open spot", Vector3(-60, 1.7, 36), Vector3(-58, 1.6, 36)],
		["wagon hall, 20 m along", Vector3(-70, 1.7, 40), Vector3(-50, 1.0, 40)],
		["yard -> wagon hall", Vector3(-60, 1.7, 22), Vector3(-60, 1.0, 42)],
		["paint shop -> loco hall", Vector3(-60, 1.7, 27), Vector3(-60, 1.0, 65)],
		["open tracks, clear", Vector3(0, 1.7, -35), Vector3(10, 0.5, -35)],
		["60 m, into the hall", Vector3(-60, 1.7, -18), Vector3(-60, 1.0, 42)],
		["over a wagon road", Vector3(-60, 1.7, 36), Vector3(-60, 0.3, 48)],
	]
	var doors: Array = depot.get("swing_doors").doors
	var shut := 0
	for d: SwingDoor in doors:
		if not d.is_open() and shut < 3:
			shut += 1
			pairs.append(["shut door %d" % shut, d.to_global(Vector3(d.width / 2.0, 1.6, 1.5)), d.to_global(Vector3(d.width / 2.0, 0.5, -1.5))])
	var behind := 0
	print("pair | guard | player")
	for pair: Array in pairs:
		_camera.global_position = pair[1]
		var p := _source(pair[2])
		var theirs: int = guard.call("_walls", pair[1], (pair[2] as Vector3) + Vector3.UP * float(_cfg["sourceLift"]), player)
		var ours: int = _muffle.call("walls_to", p)
		print("%s | %d | %d" % [pair[0], theirs, ours])
		_check(theirs == ours, "%s: guard %d, player %d" % [pair[0], theirs, ours])
		if String(pair[0]).begins_with("shut") or String(pair[0]).begins_with("60 m"):
			_check(ours >= 1, "%s has no wall" % pair[0])
			behind += 1
		p.free()
	_check(pairs.size() >= 10 and behind >= 4, "only %d pairs" % pairs.size())

	# the wagon hall from outside, next to the gate at z = 35, with a solid bit of wall on the straight line
	_camera.global_position = Vector3(-31, 1.7, 41)
	var dog := depot.find_child("*Dog*", true, false) as Node3D
	print("dog node: %s" % (str(dog.global_position) if dog != null else "none at the start"))
	_check(_way(Vector3(-37, 0.6, 37.5), "dog in the wagon hall, heard outside past the open gate") == &"Corner", "the gate lets nothing round")

	# 12 loops around a listener in the wagon hall: two seconds standing, four walking
	_camera.global_position = Vector3(-60, 1.7, 42)
	var loops: Array = []
	for i in 12:
		var p := _source(Vector3(-60, 1.0, 42) + Vector3(20, 0, 0).rotated(Vector3.UP, TAU * i / 12.0))
		p.play()
		Acoustics.muffle(p, true)
		loops.append(p)
	for walking: bool in [false, true]:
		var before: int = _muffle.get("rays")
		var ticks := 240 if walking else 120
		for t in ticks:
			if walking:
				_camera.global_position.x = -60.0 + 8.0 * sin(t / 60.0 * 0.4)
			await physics_frame
		var per_second := (int(_muffle.get("rays")) - before) / (ticks / 60.0)
		var on := {}
		for p: AudioStreamPlayer3D in loops:
			on[p.bus] = int(on.get(p.bus, 0)) + 1
		print("12 loops, %s: %.0f rays a second; %s" % ["walking" if walking else "standing", per_second, on])
		_check(per_second <= 40.0, "%.0f rays a second" % per_second)
	_camera.global_position = Vector3(-60, 1.7, 42)
	var rays_before: int = _muffle.get("rays")
	var t0 := Time.get_ticks_usec()
	for i in 1200:
		_muffle.call("route", loops[i % 12])
	print("a full check: %.1f us, %.1f rays on average" % [(Time.get_ticks_usec() - t0) / 1200.0, (int(_muffle.get("rays")) - rays_before) / 1200.0])
	for p: AudioStreamPlayer3D in loops:
		p.stop()
		p.stream = null
		p.free()
	_camera.free()
	depot.free()
	await _ticks(2)

# The cellar's own sources: nothing stands in its own way, and the walls between rooms count.
func _cellar() -> void:
	var cellar := await _load_place("cellar")
	var setup := GameData.load_data("place_setup")["cellar"] as Dictionary
	var at := {"radio": cellar.find_child("Radio*", true, false)}
	var sources: Array = []
	if at["radio"] != null:
		sources.append(["radio", at["radio"].get("radio_pos")])
	for c: Dictionary in setup["sounds"].get("spots", []) + setup["sounds"].get("loops", []):
		if c.has("position"):
			var q: Array = c["position"]
			sources.append([String(c.get("file", "spot")), Vector3(q[0], q[1], q[2])])
	var stove := cellar.find_child("*Stove*", true, false)
	_check(stove != null, "no stove in the cellar")
	sources.append(["stove fire light", (stove.get("fire").get("light") as Node3D).global_position])
	for spot: Array in [["den", Vector3(0, 1.6, 0)], ["corridor", Vector3(4.6, 1.6, 0)]]:
		_camera.global_position = spot[1]
		for s: Array in sources:
			var p := _source(s[1])
			print("cellar, from the %s: %s %s -> %d walls" % [spot[0], s[0], s[1], _muffle.call("walls_to", p)])
			var from: Vector3 = spot[1]
			var to: Vector3 = (s[1] as Vector3) + Vector3.UP * 0.1
			for i in 2:
				var q := PhysicsRayQueryParameters3D.create(from, to, 1)
				q.exclude = [(cellar.get_node("Player") as CollisionObject3D).get_rid()]
				var hit := p.get_world_3d().direct_space_state.intersect_ray(q)
				if hit.is_empty():
					break
				var c := hit["collider"] as Node3D
				print("    hit %s centre %s at %s" % [c.name, c.global_position, hit["position"]])
				from = (hit["position"] as Vector3) + (to - (spot[1] as Vector3)).normalized() * 0.2
			p.free()
	# the radio from the corridor: the den doorway as it is (open), then with a door shut in it
	var radio: Vector3 = sources[0][1]
	_check(sources[0][0] == "radio", "no radio in the cellar")
	var door := SwingDoor.new()
	door.setup("z", 0.3, 1.3, 3.65, 0.0, 2.0, "wood", false, 60.0)
	cellar.add_child(door)
	for spot: Vector3 in [Vector3(4.6, 1.6, 0), Vector3(4.6, 1.6, -3), Vector3(4.6, 1.6, 3.5)]:
		_camera.global_position = spot
		door.set_want(1, true, true)
		await _ticks(2)
		var open := _way(radio, "cellar radio from the corridor at z %.1f, door open" % spot.z)
		door.set_want(0, true, true)
		await _ticks(2)
		var shut := _way(radio, "cellar radio from the corridor at z %.1f, door shut" % spot.z)
		_check(open == &"Corner" or open == &"Room", "radio with the door open is on %s" % open)
		_check(shut == &"Wall1" or shut == &"Wall2", "radio with the door shut is on %s" % shut)
	_camera.free()
	cellar.free()
	await _ticks(2)

func _off() -> void:
	var cfg := GameData.load_data("acoustics")["GODOT"] as Dictionary
	cfg["enabled"] = false
	var echo := Acoustics.new()
	root.add_child(echo)
	_check(AudioServer.bus_count == 1, "enabled: false left %d buses" % AudioServer.bus_count)
	var p := _source(Vector3.ZERO)
	Acoustics.muffle(p)
	_check(p.bus == &"Master", "enabled: false, a source on %s" % p.bus)
	p.free()
	echo.free()
	cfg["enabled"] = true
