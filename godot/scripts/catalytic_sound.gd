# The sounds of cutting out a catalytic converter (#862, MOODBOARD "Catalytic cut"), made in code like fuse_box_sound.gd: a harsh
# rasp of a blade in a rusty pipe (loops while you work) and the clunk of the can dropping. Your own work is never muffled.
# Nothing plays in --headless (see sfx.gd); the streams can still be built.
extends RefCounted

const Sfx := preload("res://scripts/sfx.gd")
const Acoustics := preload("res://scripts/acoustics.gd")
const RATE := 22050
const SECONDS := {"grind": 1.2, "whine": 1.0, "jack": 1.5, "clunk": 0.6}

static var _cache: Dictionary = {}

static func stream(kind: String) -> AudioStreamWAV:
	if not _cache.has(kind):
		_cache[kind] = _render(kind)
	return _cache[kind]

# A player at `at` with the sound loaded, not yet playing.
static func player(at: Node3D, kind: String, volume: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.bus = Acoustics.world_bus()
	p.stream = stream(kind)
	p.volume_db = Sfx.db(volume)
	p.unit_size = 4.0
	at.add_child(p)
	return p

static func _render(kind: String) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = kind.hash()
	var length := float(SECONDS[kind])
	var n := int(length * RATE)
	var samples := PackedFloat32Array()
	samples.resize(n)
	var low := 0.0
	for i in n:
		var t := float(i) / RATE
		var white := rng.randf_range(-1.0, 1.0)
		var v := 0.0
		if kind == "grind":
			# four strokes a loop: each bites, screeches in the pipe and lets go; whole periods, so the loop has no click
			var stroke := absf(sin(PI * t * 4.0 / length))
			low += 0.5 * (white - low)
			var teeth := 0.55 + 0.45 * signf(sin(TAU * 95.0 * t))
			var ring := sin(TAU * 1180.0 * t + 2.5 * sin(TAU * 7.5 * t)) * 0.35 + sin(TAU * 2340.0 * t) * 0.18
			v = (low * teeth + ring) * (0.2 + 0.8 * stroke)
		elif kind == "whine":
			# the grinder (#864): a motor's high whine and the disc screaming in the steel; whole periods, no click
			low += 0.8 * (white - low)
			var bite := 0.75 + 0.25 * sin(TAU * 3.0 * t)
			var motor := signf(sin(TAU * 410.0 * t)) * 0.18 + sin(TAU * 1640.0 * t + 1.5 * sin(TAU * 11.0 * t)) * 0.35
			v = motor + (sin(TAU * 3150.0 * t + 3.0 * sin(TAU * 23.0 * t)) * 0.3 + (white - low) * 0.9) * bite
		elif kind == "jack":   # five ratchet clicks of the handle, each a little lower as the car's weight comes on
			var since := fmod(t, length / 5.0)
			var step := floorf(t / (length / 5.0))
			v = white * exp(-since * 120.0) + sin(TAU * (900.0 - 60.0 * step) * since) * exp(-since * 40.0) * 0.6 + sin(TAU * 110.0 * since) * exp(-since * 18.0) * 0.5
		else:   # steel can on asphalt: a thud and a dull bell
			low += 0.3 * (white - low)
			v = low * exp(-t * 30.0) + sin(TAU * 66.0 * t) * exp(-t * 14.0)
			for tone in [[240.0, 0.5, 10.0], [610.0, 0.3, 16.0], [1390.0, 0.15, 24.0]]:
				v += float(tone[1]) * sin(TAU * float(tone[0]) * t) * exp(-float(tone[2]) * t)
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
	if kind == "grind" or kind == "whine":
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_end = n
	return wav
