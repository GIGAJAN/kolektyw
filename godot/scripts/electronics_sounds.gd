# The electronics bench's small sounds, made in code (the recipes of src/minigames/dismantlingSounds.js): dull and dry, quiet
# clinks and hisses, nothing bright. Played on the world bus; nothing plays in --headless.
extends RefCounted

const Acoustics := preload("res://scripts/acoustics.gd")
const Sfx := preload("res://scripts/sfx.gd")

const RATE := 22050
const SECONDS := {"squeak": 0.14, "hiss": 0.5, "crackle": 0.7, "clink": 0.22}

static var _cache := {}

static func _env(t: float, attack: float, decay: float) -> float:
	return t / attack if t < attack else exp(-(t - attack) / decay)

static func stream(sound: String) -> AudioStreamWAV:
	if _cache.has(sound):
		return _cache[sound]
	if not SECONDS.has(sound):
		return null
	var rng := RandomNumberGenerator.new()
	rng.seed = 1032
	var n := int(float(SECONDS[sound]) * RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev := 0.0
	var pop := 0.0
	for i in n:
		var t := float(i) / RATE
		var v := 0.0
		match sound:
			"squeak":  # a screw turning in a rusty thread: a short falling chirp
				v = sin(TAU * (2400.0 * t - 1500.0 * t * t)) * _env(t, 0.005, 0.05) * 0.3
			"hiss":  # hot solder: noise with the lows taken out
				var x := rng.randf_range(-1.0, 1.0)
				v = (x - prev) * 0.5 * 0.45 * _env(t, 0.03, 0.35)
				prev = x
			"crackle":  # a burning board: little pops that die away
				pop = maxf(pop * 0.995, 0.5 + rng.randf() * 0.5 if rng.randf() < 0.008 else 0.0)
				v = rng.randf_range(-1.0, 1.0) * pop * 0.7 * exp(-t * 2.5)
			"clink":  # a small part dropping into a tin
				v = sin(TAU * 3200.0 * t) * _env(t, 0.002, 0.05) * 0.4 + sin(TAU * 4870.0 * t) * _env(t, 0.002, 0.03) * 0.25
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = data
	_cache[sound] = w
	return w

static func play(parent: Node, sound: String, volume := 0.6, rate := 1.0) -> AudioStreamPlayer:
	if not Sfx.available() or stream(sound) == null:
		return null
	var p := AudioStreamPlayer.new()
	p.stream = stream(sound)
	p.bus = Acoustics.world_bus()
	p.volume_db = Sfx.db(volume)
	p.pitch_scale = rate * randf_range(0.95, 1.05)
	p.process_mode = Node.PROCESS_MODE_ALWAYS  # the game is paused while you work
	p.finished.connect(p.queue_free)
	parent.add_child(p)
	p.play()
	return p
