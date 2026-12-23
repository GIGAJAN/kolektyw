# The sounds of the electrical box (#847, MOODBOARD "Live wires"), made in code like stone_sound.gd (no .wav files): a
# 100 Hz mains buzz you only hear close, the hard crackle and thump of a shock, the heavy clunk of the main switch (with
# the buzz running down after it when it goes off). Nothing plays in --headless (see sfx.gd); the streams can still be built.
extends RefCounted

const Sfx := preload("res://scripts/sfx.gd")
const Acoustics := preload("res://scripts/acoustics.gd")

const RATE := 22050
const SECONDS := {"hum": 1.0, "crack": 0.45, "leverOn": 0.35, "leverOff": 1.1}

static var _cache: Dictionary = {}

static func stream(kind: String) -> AudioStreamWAV:
	if not _cache.has(kind):
		_cache[kind] = _render(kind)
	return _cache[kind]

# A one-shot from the box `at`; null in --headless.
static func play_at(at: Node3D, kind: String, volume: float) -> AudioStreamPlayer3D:
	if not Sfx.available() or not at.is_inside_tree():
		return null
	var p := _make(at, kind, volume)
	p.finished.connect(p.queue_free)
	Acoustics.muffle(p)
	p.play()
	return p

# The buzz of a live box, silent past `reach` metres; the caller frees it when the power is off.
static func hum(at: Node3D, volume: float, reach: float) -> AudioStreamPlayer3D:
	if not Sfx.available():
		return null
	var p := _make(at, "hum", volume)
	p.unit_size = 1.0
	p.max_distance = reach
	p.autoplay = true   # the box may not be in the tree yet
	Acoustics.muffle(p, true)
	if p.is_inside_tree():
		p.play()
	return p

static func _make(at: Node3D, kind: String, volume: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.bus = Acoustics.world_bus()
	p.stream = stream(kind)
	p.volume_db = Sfx.db(volume)
	p.unit_size = 4.0
	at.add_child(p)
	return p

static func _render(kind: String) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = kind.hash()   # the same sound every time
	var length := float(SECONDS[kind])
	var n := int(length * RATE)
	var samples := PackedFloat32Array()
	samples.resize(n)
	var low := 0.0
	var spit := 0.0
	var phase := 0.0
	for i in n:
		var t := float(i) / RATE
		var white := rng.randf_range(-1.0, 1.0)
		var v := 0.0
		match kind:
			"hum":   # whole periods in one second, so the loop has no click
				v = sin(TAU * 100.0 * t) + 0.45 * sin(TAU * 200.0 * t) + 0.2 * sin(TAU * 300.0 * t) + 0.08 * sin(TAU * 700.0 * t)
			"crack":   # a snap, a spray of sparks, and a thump in the chest
				if rng.randf() < 0.012 * exp(-t * 4.0):
					spit = 1.0
				spit *= 0.985
				v = white * (exp(-t * 60.0) * 1.4 + spit * 0.8) + sin(TAU * 58.0 * t) * exp(-t * 14.0) * 0.9
			_:   # the clunk: a steel blade out of (or into) its jaws
				low += 0.35 * (white - low)
				v = low * exp(-t * 45.0) + sin(TAU * 74.0 * t) * exp(-t * 20.0)
				for tone in [[410.0, 0.5, 18.0], [930.0, 0.3, 26.0], [1720.0, 0.18, 34.0]]:
					v += float(tone[1]) * sin(TAU * float(tone[0]) * t) * exp(-float(tone[2]) * t)
				if kind == "leverOff":   # the buzz sags and dies
					phase += TAU * lerpf(100.0, 35.0, t / length) / RATE
					v += (sin(phase) + 0.4 * sin(2.0 * phase)) * 0.3 * pow(1.0 - t / length, 2.0)
		samples[i] = v
	var peak := 0.001
	for v in samples:
		peak = maxf(peak, absf(v))
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	for i in n:
		bytes.encode_s16(i * 2, int(samples[i] / peak * 0.85 * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = bytes
	if kind == "hum":
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_end = n
	return wav
