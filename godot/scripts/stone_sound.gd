# The sound of a stone hitting the ground (#323), made in code (no .wav files) the way the JS game made its sounds: a few damped
# sine waves and a burst of noise, rendered once into an AudioStreamWAV and kept. Three kinds, picked by the floor
# (data/throwing.json THROW.impact): "metal" rings, "hard" knocks (concrete, gravel, wood), "soft" thuds (grass, earth, sand).
# Nothing plays in --headless (see sfx.gd); the streams can still be built there, the test checks them.
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Acoustics := preload("res://scripts/acoustics.gd")

const RATE := 22050
const KINDS := ["metal", "hard", "soft"]

static var _cache: Dictionary = {}

# The sound of one kind; an unknown name gives "hard".
static func stream(kind: String) -> AudioStreamWAV:
	if not KINDS.has(kind):
		kind = "hard"
	if not _cache.has(kind):
		_cache[kind] = _render(kind)
	return _cache[kind]

# Plays it at `pos` (world), `volume` = a gain like the other sfx. Returns the player node or null (headless, no tree).
static func play_at(tree: SceneTree, kind: String, pos: Vector3, volume: float) -> AudioStreamPlayer3D:
	if not Sfx.available() or tree == null:
		return null
	var p := AudioStreamPlayer3D.new()
	p.bus = Acoustics.world_bus()
	p.stream = stream(kind)
	p.volume_db = Sfx.db(volume)
	p.unit_size = float((GameData.load_data("throwing")["THROW"] as Dictionary)["unitSize"])
	p.pitch_scale = 1.0 + randf_range(-0.06, 0.06)
	p.finished.connect(p.queue_free)
	tree.root.add_child(p)
	p.global_position = pos
	Acoustics.muffle(p)
	p.play()
	return p

# Each part: [frequency Hz, strength, fade rate per second] for a ringing tone; noise: [strength, fade rate, smoothing 0..1 (1 = raw hiss)].
static func _recipe(kind: String) -> Dictionary:
	match kind:
		"metal":  # a steel plate or a rail: a sharp tick, then a few bright partials that die away
			return {"seconds": 0.7, "tones": [[520.0, 1.0, 7.0], [1180.0, 0.6, 10.0], [2240.0, 0.4, 14.0], [3470.0, 0.25, 20.0]],
				"noise": [0.5, 110.0, 1.0]}
		"soft":  # earth or grass: a dull thump and a bit of rustle
			return {"seconds": 0.22, "tones": [[95.0, 1.0, 26.0]], "noise": [0.45, 55.0, 0.08]}
		_:  # concrete, gravel, wood: a short knock
			return {"seconds": 0.28, "tones": [[170.0, 0.6, 38.0], [430.0, 0.25, 55.0]], "noise": [1.0, 38.0, 0.35]}

static func _render(kind: String) -> AudioStreamWAV:
	var rc := _recipe(kind)
	var n := int(float(rc["seconds"]) * RATE)
	var rng := RandomNumberGenerator.new()
	rng.seed = 323 + kind.length()  # the same sound every run
	var nz: Array = rc["noise"]
	var samples := PackedFloat32Array()
	samples.resize(n)
	var lp := 0.0
	var peak := 0.001
	for i in n:
		var t := float(i) / RATE
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), float(nz[2]))
		var s := lp * float(nz[0]) * exp(-float(nz[1]) * t)
		for tone in rc["tones"]:
			s += float(tone[1]) * sin(TAU * float(tone[0]) * t) * exp(-float(tone[2]) * t)
		samples[i] = s
		peak = maxf(peak, absf(s))
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	for i in n:
		bytes.encode_s16(i * 2, int(clampf(samples[i] / peak * 0.85, -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = bytes
	return w
