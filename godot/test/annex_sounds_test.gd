# Headless test of the depot 6 annex sounds (#945, data/place_setup.json "depot", scripts/place_sounds.gd) and its echo boxes:
#  - the boiler hum, the sink drip and the echoing drip on the cellar stairs have a 3D player where they belong;
#  - each is audible 2 m away, silent at its range, and close by quieter than the player's walking step;
#  - each annex room has its own echo box.
#   godot --headless --path godot -s res://test/annex_sounds_test.gd
# Prints "ANNEX_SOUNDS OK" (exit 0) or "ANNEX_SOUNDS FAIL: <reason>" (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Acoustics := preload("res://scripts/acoustics.gd")

# id -> [sample, x, y, z]
const WANT := {"boilers": ["pipeHum", -69.4, 1.2, 99.05], "sink": ["drip", -87.2, 0.9, 99.6], "cellarStairs": ["dripEcho", -49.0, -2.2, 99.1]}
const CLOSEST := 0.8  # m: nobody's ear gets nearer to one of them than this

var _fails: Array[String] = []

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	_run.call_deferred()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

# Loudness (rms) of the first file of a sound, read from the 16-bit mono source wav (the imported stream is compressed).
func _rms(sound: String) -> float:
	var s := GameData.load_data("sfx")["SFX"]["sounds"][sound] as Dictionary
	var d := FileAccess.get_file_as_bytes("res://places/%s/sounds/%s.wav" % [s["dir"], s["files"][0]])
	var start := 12
	while start + 8 < d.size() and d.slice(start, start + 4).get_string_from_ascii() != "data":
		start += 8 + d.decode_u32(start + 4)
	var sum := 0.0
	for i in range(start + 8, d.size() - 1, 2):
		var v := d.decode_s16(i) / 32768.0
		sum += v * v
	return sqrt(sum / maxf((d.size() - start - 8) / 2.0, 1.0))

# Linear gain at `dist`, as AudioStreamPlayer3D does it (inverse distance, capped at +3 dB, fading to max_distance).
func _gain(p: AudioStreamPlayer3D, dist: float) -> float:
	var db := minf(p.volume_db + linear_to_db(p.unit_size / maxf(dist, 0.001)), 3.0)
	return db_to_linear(db) * maxf(0.0, 1.0 - dist / p.max_distance)

func _run() -> void:
	var place: Node3D = (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(place)
	current_scene = place
	await physics_frame
	var walk := float(GameData.load_data("raidSounds")["RAID_SOUNDS"]["player"]["walkVolume"])
	var step_loud := db_to_linear(Sfx.db(walk)) * _rms("step")
	for id in WANT:
		var want: Array = WANT[id]
		var p := place.get_node_or_null("Sounds/" + String(id)) as AudioStreamPlayer3D
		if p == null:
			_fails.append("no player Sounds/%s" % id)
			continue
		var st := Sfx.stream(want[0])
		_check(st != null, "%s does not load" % want[0])
		if st == null:
			continue
		_check(p.global_position.is_equal_approx(Vector3(want[1], want[2], want[3])), "%s is at %s" % [id, p.global_position])
		_check(p.bus == Acoustics.world_bus(), "%s is not on the world bus" % id)
		var near := _gain(p, CLOSEST) * _rms(want[0])
		var two := _gain(p, 2.0) * _rms(want[0])
		print("%s: rms %.4f closest, %.4f at 2 m, range %.0f m (walking step %.4f)" % [id, near, two, p.max_distance, step_loud])
		_check(two > 0.001, "%s is not heard at 2 m" % id)
		_check(_gain(p, p.max_distance) == 0.0, "%s is heard at its range" % id)
		_check(p.max_distance <= 15.0, "%s carries too far" % id)
		_check(near < step_loud, "%s is louder than the steps close by" % id)
	var echo := place.get_node("Sounds/Acoustics")
	var rooms: Array = (GameData.load_data("depot6/buildings")["ITEMS"] as Array).filter(func(i: Dictionary) -> bool: return i["id"] == "przybudowka")
	_check(rooms.size() == 1, "no przybudowka")
	for r: Dictionary in GameData.load_data("depot6/buildings")["ANNEX"]["rooms"]:
		var at := Vector3((float(r["x"][0]) + float(r["x"][1])) / 2.0, 1.7, 97.6)
		_check(String(echo.call("room_at", at)) == "annex_" + String(r["id"]), "no echo box of its own in %s: %s" % [r["id"], echo.call("room_at", at)])
	_check(String(echo.call("room_at", Vector3(-48, -0.9, 99.1))) == "zejPiw", "the cellar stairs have no echo box")
	place.queue_free()
	await process_frame
	DirAccess.remove_absolute("user://save.json")
	for f in _fails:
		print("ANNEX_SOUNDS FAIL: ", f)
	if _fails.is_empty():
		print("ANNEX_SOUNDS OK")
	quit(0 if _fails.is_empty() else 1)
