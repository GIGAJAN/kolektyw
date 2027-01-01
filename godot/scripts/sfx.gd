# One-shot and looping sound effects (the JS recipes rendered to .wav, see tools/export_sounds.html "common" + cellar).
# Usage: const Sfx := preload("res://scripts/sfx.gd");  Sfx.play("pickup", 0.65);  Sfx.play_at(parent, "hatch", 0.6, 1.6)
# What files a sound has (a random one is played) is in data/sfx.json; volumes are the JS volumes from the other data
# files (raidSounds.json, cellarSounds.json, ...), passed in by the caller. Volumes are Three.js gains: x masterVolume, then dB.
# Nothing plays in --headless (no sound card; the CI tests would report leaked streams), same guard as place_sounds.gd.
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const Acoustics := preload("res://scripts/acoustics.gd")

# Flat sounds that happen in the world and so ring with the room (#968); the rest (UI, coins, stamp) stays dry.
const ROOM_SOUNDS: Array[String] = ["step", "stepGravel", "stepMetal", "stepDirt"]

static var _cache: Dictionary = {}

static func available() -> bool:
	return DisplayServer.get_name() != "headless"

# Random file of the sound `name`, or null if unknown / missing.
static func stream(sound: String) -> AudioStream:
	var sounds := GameData.load_data("sfx")["SFX"]["sounds"] as Dictionary
	if not sounds.has(sound):
		return null
	var s := sounds[sound] as Dictionary
	var files := s["files"] as Array
	var path := "res://places/%s/sounds/%s.wav" % [String(s["dir"]), String(files[randi() % files.size()])]
	if not _cache.has(path):
		_cache[path] = load(path) if ResourceLoader.exists(path) else null
	return _cache[path] as AudioStream

static func _db(volume: float) -> float:
	var master := float((GameData.load_data("audio")["AUDIO"] as Dictionary)["masterVolume"])
	return linear_to_db(maxf(volume * master, 0.0001))

static func _pitch(jitter: float) -> float:
	return 1.0 + randf_range(-jitter, jitter)

static func _default_jitter() -> float:
	return float((GameData.load_data("sfx")["SFX"] as Dictionary)["pitchJitter"])

static var last_played := ""

# A flat (heard the same everywhere) one-shot. jitter < 0 = the default from sfx.json.
static func play(sound: String, volume: float, jitter := -1.0) -> AudioStreamPlayer:
	last_played = sound  # tests read which sound was asked for (#1255): headless plays nothing
	if not available():
		return null
	var st := stream(sound)
	var tree := Engine.get_main_loop() as SceneTree
	if st == null or tree == null:
		return null
	var p := flat_player(sound, st, volume)
	p.pitch_scale = _pitch(_default_jitter() if jitter < 0.0 else jitter)
	p.finished.connect(p.queue_free)
	tree.root.add_child(p)
	p.play()
	return p

# The flat player of `sound`, on its bus, not yet in the tree (apart so the test can check the bus without a sound card).
static func flat_player(sound: String, st: AudioStream, volume: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = st
	p.volume_db = _db(volume)
	p.bus = Acoustics.world_bus() if ROOM_SOUNDS.has(sound) else &"Master"
	return p

# A 3D one-shot at the node `at` (it plays from there); unit_size = the JS refDistance.
static func play_at(at: Node3D, sound: String, volume: float, unit_size := 3.0) -> AudioStreamPlayer3D:
	var p := _make_3d(at, sound, volume, unit_size)
	if p == null:
		return null
	p.pitch_scale = _pitch(_default_jitter())
	p.finished.connect(p.queue_free)
	Acoustics.muffle(p)
	p.play()
	return p

# A looping 3D sound under `at`. The caller sets volume_db (use db()) and stops it (stop_loop) when done.
static func loop_at(at: Node3D, sound: String, volume: float, unit_size := 3.0) -> AudioStreamPlayer3D:
	var p := _make_3d(at, sound, volume, unit_size)
	if p == null:
		return null
	p.finished.connect(p.play)  # in case the wav carries no loop marks
	Acoustics.muffle(p, true)
	p.play()
	return p

static func stop_loop(p: AudioStreamPlayer3D) -> void:
	if p != null and is_instance_valid(p):
		p.stop()
		p.stream = null
		p.queue_free()

static func db(volume: float) -> float:
	return _db(volume)

static func _make_3d(at: Node3D, sound: String, volume: float, unit_size: float) -> AudioStreamPlayer3D:
	if not available() or at == null or not at.is_inside_tree():
		return null
	var st := stream(sound)
	if st == null:
		return null
	var p := AudioStreamPlayer3D.new()
	p.bus = Acoustics.world_bus()  # every 3D sound made here is in the world
	p.stream = st
	p.volume_db = _db(volume)
	p.unit_size = unit_size
	p.max_distance = float((GameData.load_data("audio")["AUDIO"] as Dictionary)["maxDistance"])
	at.add_child(p)
	return p
