# The torch and anvil, made in code (the old game had no sounds here): a gas hiss, the hammer ringing on the anvil, a dull drop.
# Played on the world bus; nothing plays in --headless.
extends RefCounted

const Acoustics := preload("res://scripts/acoustics.gd")
const Sfx := preload("res://scripts/sfx.gd")

const RATE := 22050
const SECONDS := {"hiss": 0.62, "clang": 0.55, "drop": 0.25}

static var _cache := {}

static func stream(sound: String) -> AudioStreamWAV:
	if _cache.has(sound):
		return _cache[sound]
	if not SECONDS.has(sound):
		return null
	var rng := RandomNumberGenerator.new()
	rng.seed = 1033
	var n := int(float(SECONDS[sound]) * RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	var low := 0.0
	var prev := 0.0
	for i in n:
		var t := float(i) / RATE
		var x := rng.randf_range(-1.0, 1.0)
		var v := 0.0
		match sound:
			"hiss":  # gas through a nozzle: bright noise over a low roar, fading in and out so repeats overlap
				low += (x - low) * 0.06
				v = ((x - prev) * 0.22 + low * 0.9) * minf(1.0, minf(t / 0.1, (float(SECONDS[sound]) - t) / 0.1))
			"clang":  # hammer on the anvil: a knock and an uneven ring
				v = x * 0.6 * exp(-t * 90.0)
				for p: Array in [[523.0, 0.3, 7.0], [1340.0, 0.28, 9.0], [2210.0, 0.2, 13.0], [3350.0, 0.12, 18.0]]:
					v += sin(TAU * float(p[0]) * t) * float(p[1]) * exp(-t * float(p[2]))
			"drop":  # heavy metal put down
				low += (x - low) * 0.12
				v = low * 1.4 * exp(-t * 18.0) + sin(TAU * 140.0 * t) * 0.4 * exp(-t * 22.0)
		prev = x
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = data
	_cache[sound] = w
	return w

static func play(parent: Node, sound: String, volume := 0.6) -> AudioStreamPlayer:
	if not Sfx.available() or stream(sound) == null:
		return null
	var p := AudioStreamPlayer.new()
	p.stream = stream(sound)
	p.bus = Acoustics.world_bus()
	p.volume_db = Sfx.db(volume)
	p.pitch_scale = randf_range(0.95, 1.05)
	p.process_mode = Node.PROCESS_MODE_ALWAYS  # the game is paused while you work
	p.finished.connect(p.queue_free)
	parent.add_child(p)
	p.play()
	return p
