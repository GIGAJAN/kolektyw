# The sounds of being hurt (#763), made in code like stone_sound.gd (no .wav files): the scrape of the dragged foot, a short grunt
# on a hard landing, and hard breathing with a heartbeat when you are nearly done for. All yours only (flat, no 3D).
# Nothing plays in --headless (see sfx.gd); the streams can still be built there, the test checks them.
extends RefCounted

const Sfx := preload("res://scripts/sfx.gd")
const Acoustics := preload("res://scripts/acoustics.gd")

const RATE := 22050
const SECONDS := {"drag": 0.26, "grunt": 0.3, "breath": 3.0}   # breath: one breath and four heartbeats (80 a minute), looped

static var _cache: Dictionary = {}

static func stream(kind: String) -> AudioStreamWAV:
	if not _cache.has(kind):
		_cache[kind] = _render(kind)
	return _cache[kind]

# A one-shot under `parent`; null in --headless.
static func play(parent: Node, kind: String, volume: float, jitter := 0.08) -> AudioStreamPlayer:
	if not Sfx.available():
		return null
	var p := _make(parent, kind, volume)
	p.pitch_scale = 1.0 + randf_range(-jitter, jitter)
	p.finished.connect(p.queue_free)
	p.play()
	return p

# The looping breath; the caller frees it when you are better.
static func loop(parent: Node, volume: float) -> AudioStreamPlayer:
	if not Sfx.available():
		return null
	var p := _make(parent, "breath", volume)
	p.play()
	return p

static func _make(parent: Node, kind: String, volume: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = Acoustics.world_bus()
	p.stream = stream(kind)
	p.volume_db = Sfx.db(volume)
	parent.add_child(p)
	return p

static func _render(kind: String) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = kind.hash()   # the same sound every time
	var length := float(SECONDS[kind])
	var n := int(length * RATE)
	var samples := PackedFloat32Array()
	samples.resize(n)
	var low := 0.0
	var high := 0.0
	var phase := 0.0
	for i in n:
		var t := float(i) / RATE
		var k := t / length
		var white := rng.randf_range(-1.0, 1.0)
		var v := 0.0
		match kind:
			"drag":   # a sole scraping grit: band noise, rough, fading
				low += 0.3 * (white - low)
				high += 0.03 * (low - high)
				v = (low - high) * minf(1.0, t / 0.03) * pow(1.0 - k, 1.5) * (0.6 + 0.4 * absf(sin(TAU * 23.0 * t)))
			"grunt":  # a man's "uh": a falling voice through a closed mouth, a bit of breath
				phase += TAU * lerpf(120.0, 82.0, k) / RATE
				for h in range(1, 9):
					var f := h * lerpf(120.0, 82.0, k)
					var formant := exp(-pow((f - 520.0) / 260.0, 2.0)) + 0.6 * exp(-pow(f / 200.0, 2.0))
					v += sin(phase * h) * formant * 0.4
				low += 0.15 * (white - low)
				v = (v + low * 0.25) * minf(1.0, t / 0.025) * pow(1.0 - k, 1.2)
			"breath":
				low += (0.22 if t < 1.1 else 0.09) * (white - low)   # in: thinner; out: darker
				high += 0.02 * (low - high)
				var air := 0.0
				if t < 1.1:
					air = sin(PI * t / 1.1)
				elif t > 1.35 and t < 2.7:
					air = sin(PI * (t - 1.35) / 1.35) * 0.8
				v = (low - high) * air * 0.8
				var beat := fmod(t, 0.75)   # lub-dub
				for thump in [[0.0, 1.0], [0.17, 0.65]]:
					var u: float = beat - thump[0]
					if u >= 0.0:
						v += sin(TAU * 55.0 * u) * exp(-u * 28.0) * minf(1.0, u / 0.006) * thump[1] * 0.7
		samples[i] = v
	var peak := 0.001
	for v in samples:
		peak = maxf(peak, absf(v))
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	for i in n:
		bytes.encode_s16(i * 2, int(samples[i] / peak * 0.9 * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = bytes
	if kind == "breath":
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_end = n
	return wav
