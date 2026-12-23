# Plays the ambience of one place, with the same rules as the JS game (src/cellar/courtyardAudio.js, cellarAudio.js):
# looping sounds, and 3D "spots" that play now and then after a random gap. The .wav files in
# places/<id>/sounds/ are the JS recipes rendered to files (src/cellar/courtyardSounds.js, sounds.js); the list of what
# plays where, how loud and how often is in data/place_setup.json under <place id>/"sounds".
#   loops: [{file, volume, position?, unitSize?}]       position = 3D, none = flat (heard the same everywhere)
#   spots: [{files|file, position?, unitSize, volume, volumeJitter?, rate, firstDelay, gap}]   random one-shots
# Volumes are Three.js gains: x data/audio.json masterVolume, then dB. unitSize = the JS refDistance.
extends Node3D

const GameData := preload("res://scripts/game_data.gd")
const CellarSounds := preload("res://scripts/cellar_sounds.gd")
const Acoustics := preload("res://scripts/acoustics.gd")

@export var place_id := ""

var _master := 1.0
var _max_distance := 60.0
var _spots: Array = []  # {player, cfg, timer}

func _ready() -> void:
	var echo := Acoustics.new()  # first: the players made below go on its bus (#968)
	echo.name = "Acoustics"
	echo.place_id = place_id
	add_child(echo)
	if place_id == "cellar":  # drips, pipes and the bad bulb (#659); also in headless, so the test sees the emitters
		add_child(CellarSounds.new())
	# Headless (the CI smoke test) has no sound card: a playing stream would be reported as leaked at exit.
	if DisplayServer.get_name() == "headless":
		set_process(false)
		return
	var audio := GameData.load_data("audio")["AUDIO"] as Dictionary
	_master = float(audio["masterVolume"])
	_max_distance = float(audio["maxDistance"])
	var setup := GameData.load_data("place_setup").get(place_id, {}) as Dictionary
	var sounds := setup.get("sounds", {}) as Dictionary
	for cfg in sounds.get("loops", []):
		var p := _make_player(cfg as Dictionary)
		p.stream = _load(String(cfg["file"]))
		p.volume_db = linear_to_db(float(cfg["volume"]) * _master)
		p.finished.connect(p.play)  # in case the wav carries no loop marks
		if p is AudioStreamPlayer3D:
			Acoustics.muffle(p, true)
		p.play()
	for cfg in sounds.get("spots", []):
		var c := cfg as Dictionary
		_spots.append({"player": _make_player(c), "cfg": c, "timer": _rnd(c["firstDelay"])})

# Stop everything when the place goes away (also lets the headless tests quit without leaked audio streams).
func _exit_tree() -> void:
	for child in get_children():
		if child is AudioStreamPlayer or child is AudioStreamPlayer3D:
			child.stop()
			child.stream = null

func _process(delta: float) -> void:
	for s in _spots:
		s["timer"] = float(s["timer"]) - delta
		if float(s["timer"]) > 0.0:
			continue
		var c := s["cfg"] as Dictionary
		s["timer"] = _rnd(c["gap"])
		var files: Array = c["files"] if c.has("files") else [c["file"]]
		var p: Node = s["player"]
		var jitter := _rnd(c["volumeJitter"]) if c.has("volumeJitter") else 1.0
		p.stream = _load(String(files[randi() % files.size()]))
		p.volume_db = linear_to_db(float(c["volume"]) * jitter * _master)
		p.pitch_scale = _rnd(c["rate"]) if c.has("rate") else 1.0
		if p is AudioStreamPlayer3D:
			Acoustics.muffle(p)
		p.play()

# A 3D player when the entry has a position, a flat one when it has none.
func _make_player(cfg: Dictionary) -> Node:
	if cfg.has("position"):
		var p := AudioStreamPlayer3D.new()
		p.bus = Acoustics.world_bus()
		var pos := cfg["position"] as Array
		p.position = Vector3(pos[0], pos[1], pos[2])
		p.unit_size = float(cfg.get("unitSize", 3.0))
		p.max_distance = _max_distance
		add_child(p)
		return p
	var f := AudioStreamPlayer.new()
	add_child(f)
	return f

func _load(file: String) -> AudioStream:
	return load("res://places/%s/sounds/%s.wav" % [place_id, file]) as AudioStream

func _rnd(range_pair: Variant) -> float:
	var r := range_pair as Array
	return randf_range(float(r[0]), float(r[1]))
