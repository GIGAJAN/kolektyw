# The sounds of the finale (#867), made in code like elevator_sound.gd: "winch" (a loaded drum groaning round, teeth knocking)
# and "hum" (the taut cable singing low). Both loop; elevator_ending.gd raises their pitch as the capsule climbs.
extends RefCounted

const RATE := 22050
const SECONDS := 2.0  # every tone below is a whole number of half hertz, so the loop has no seam

static var _cache: Dictionary = {}

static func stream(kind: String) -> AudioStreamWAV:
	if not _cache.has(kind):
		_cache[kind] = _render(kind)
	return _cache[kind]

static func _render(kind: String) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 867 + kind.length()
	var n := int(SECONDS * RATE)
	var samples := PackedFloat32Array()
	samples.resize(n)
	var lp := 0.0
	var peak := 0.001
	for i in n:
		var t := float(i) / RATE
		var s := 0.0
		if kind == "hum":
			for h: Array in [[45.0, 1.0], [45.5, 0.8], [90.0, 0.5], [135.5, 0.3], [181.0, 0.15]]:
				s += float(h[1]) * sin(TAU * float(h[0]) * t)
		else:  # a sawtooth that strains twice a second, a knock of the pawl, grit
			var saw := 2.0 * fposmod(62.0 * t + 0.06 * sin(TAU * 2.0 * t), 1.0) - 1.0
			lp = lerpf(lp, saw + rng.randf_range(-0.5, 0.5), 0.16)
			s = lp * (0.7 + 0.3 * sin(TAU * 1.5 * t))
			var tooth := fposmod(t * 5.0, 1.0) / 5.0
			s += 0.9 * sin(TAU * 310.0 * tooth) * exp(-70.0 * tooth)
		samples[i] = s
		peak = maxf(peak, absf(s))
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	for i in n:
		bytes.encode_s16(i * 2, int(samples[i] / peak * 0.8 * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = bytes
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_end = n
	return w
