# The sounds of the big valve of the water works (#1125, MOODBOARD "The big valve"), made in code like fuse_box_sound.gd: a dry
# spindle screeching as you haul on the wheel (loop), the dull clunk in the main when the gate lets go, and the basins running
# off through the pipe, hollow and gulping (loop). Nothing plays in --headless (see sfx.gd); the streams can still be built.
extends RefCounted

const Sfx := preload("res://scripts/sfx.gd")
const Acoustics := preload("res://scripts/acoustics.gd")
const RATE := 22050
const SECONDS := {"screech": 2.0, "clunk": 1.4, "drain": 3.0}

static var _cache: Dictionary = {}

static func stream(kind: String) -> AudioStreamWAV:
	if not _cache.has(kind):
		_cache[kind] = _render(kind)
	return _cache[kind]

static func play_at(at: Node3D, kind: String, volume: float) -> void:
	var p := player(at, kind, volume)
	if p != null:
		p.finished.connect(p.queue_free)
		p.play()

# A player at `at` with the sound loaded, not yet playing; null in --headless.
static func player(at: Node3D, kind: String, volume: float) -> AudioStreamPlayer3D:
	if not Sfx.available():
		return null
	var p := AudioStreamPlayer3D.new()
	p.bus = Acoustics.world_bus()
	p.stream = stream(kind)
	p.volume_db = Sfx.db(volume)
	p.unit_size = 5.0
	at.add_child(p)
	Acoustics.muffle(p, kind != "clunk")
	return p

static func _render(kind: String) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = kind.hash()
	var length := float(SECONDS[kind])
	var n := int(length * RATE)
	var samples := PackedFloat32Array()
	samples.resize(n)
	var low := 0.0
	var deep := 0.0
	var gulp := 0.0
	var phase := 0.0
	for i in n:
		var t := float(i) / RATE
		var white := rng.randf_range(-1.0, 1.0)
		var v := 0.0
		match kind:
			"screech":   # two hauls a loop: each starts low, climbs and sticks; silent at both ends, so no click
				var k := fmod(t, 1.0)
				var pull := pow(sin(PI * k), 0.6)
				phase += TAU * (330.0 + 190.0 * k + 14.0 * sin(TAU * 27.0 * t)) / RATE
				low += 0.25 * (white - low)
				v = (sin(phase) * 0.5 + sin(phase * 2.76) * 0.28 + sin(phase * 5.4) * 0.12 + low * 0.5) * pull * (0.75 + 0.25 * signf(sin(TAU * 27.0 * t)))
			"clunk":   # the gate lets go, and the empty main answers
				low += 0.2 * (white - low)
				v = low * exp(-t * 22.0) + sin(TAU * 49.0 * t) * exp(-t * 6.0)
				for tone: Array in [[131.0, 0.5, 4.0], [287.0, 0.3, 7.0], [640.0, 0.12, 14.0]]:
					v += float(tone[1]) * sin(TAU * float(tone[0]) * t) * exp(-float(tone[2]) * t)
			_:   # water into a wide pipe: a dull rush with slow gulps of air
				low += 0.12 * (white - low)
				deep += 0.02 * (low - deep)
				if rng.randf() < 0.00025:
					gulp = 1.0
					phase = 0.0
				gulp *= 0.99965
				phase += TAU * (62.0 + 70.0 * (1.0 - gulp)) / RATE
				v = low * (0.7 + 0.3 * sin(TAU * t * 2.0 / length)) + deep * 3.0 + sin(phase) * gulp * 0.35 * (1.0 - gulp)
		samples[i] = v
	if kind == "drain":   # the end runs into the beginning
		var over := int(0.25 * RATE)
		for i in over:
			var k := float(i) / over
			samples[n - over + i] = lerpf(samples[n - over + i], samples[i], k)
		samples = samples.slice(over)
		n -= over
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
	if kind != "clunk":
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_end = n
	return wav
