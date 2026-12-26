# The four things that fall in the empty halls (#1137), made in code like can_sound.gd. Struck metal: inharmonic partials that
# die at different rates plus a short noise tick. Longer and lower than anything the player throws, so the two are not confused.
extends RefCounted

const RATE := 22050
const KINDS := ["spanner", "nut", "pipe", "tin"]
const PEAK := 0.85
const ATTACK := 0.003  # no click: it must not startle

# [frequency Hz, strength, fade per second]
const SPANNER := [[418.0, 1.0, 7.0], [1127.0, 0.5, 10.0], [1893.0, 0.28, 15.0], [2671.0, 0.14, 22.0]]
const NUT := [[563.0, 1.0, 18.0], [1309.0, 0.5, 24.0], [2214.0, 0.2, 34.0]]
const PIPE := [[196.0, 1.0, 2.6], [541.0, 0.7, 3.4], [1058.0, 0.4, 5.0], [1749.0, 0.2, 8.0]]  # a free bar: 1 : 2.76 : 5.4 : 8.9
const TIN := [[127.0, 1.0, 9.0], [293.0, 0.8, 8.0], [471.0, 0.55, 10.0], [834.0, 0.35, 13.0], [1310.0, 0.18, 18.0]]

static var _cache: Dictionary = {}

static func stream(kind: String) -> AudioStreamWAV:
	if not KINDS.has(kind):
		return null
	if not _cache.has(kind):
		_cache[kind] = _wav(_samples(kind))
	return _cache[kind]

static func _samples(kind: String) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1137 + KINDS.find(kind)
	var s := PackedFloat32Array()
	match kind:
		"spanner":  # lands, hops twice on concrete
			s.resize(int(1.2 * RATE))
			for hit: Array in [[0.0, 1.0], [0.23, 0.55], [0.38, 0.3]]:
				_strike(s, rng, hit[0], hit[1], SPANNER, 0.5)
				_strike(s, rng, hit[0], hit[1] * 0.5, [[143.0, 1.0, 40.0]], 0.0)
		"nut":  # drops, then rolls in a shrinking circle: the knocks come faster and fainter till it lies still
			s.resize(int(2.1 * RATE))
			_strike(s, rng, 0.0, 1.0, NUT, 0.5)
			var t := 0.24
			var gap := 0.17
			while t < 1.85:
				_strike(s, rng, t, 0.42 * (1.0 - t / 2.2), NUT, 0.25)
				t += gap
				gap = maxf(0.022, gap * 0.9)
			_rumble(s, rng, 0.2, 1.7, 0.1, 0.12)
		"pipe":  # falls flat and rings
			s.resize(int(1.6 * RATE))
			_strike(s, rng, 0.0, 1.0, PIPE, 0.5)
			_strike(s, rng, 0.17, 0.45, PIPE, 0.3)
		"tin":  # a sheet slides off something and flops down
			s.resize(int(1.3 * RATE))
			_rumble(s, rng, 0.0, 0.5, 0.3, 0.3)
			_strike(s, rng, 0.48, 1.0, TIN, 0.8)
			_strike(s, rng, 0.62, 0.5, TIN, 0.4)
			_strike(s, rng, 0.71, 0.25, TIN, 0.3)
	return s

static func _strike(s: PackedFloat32Array, rng: RandomNumberGenerator, when: float, hard: float, tones: Array, tick: float) -> void:
	var start := int(when * RATE)
	var last := 0.0
	var slowest := 1000.0
	for k: Array in tones:
		slowest = minf(slowest, k[2])
	for i in range(start, mini(s.size(), start + int(minf(1.6, 5.5 / slowest) * RATE))):  # past -48 dB it is nothing: less to render
		var t := float(i - start) / RATE
		var x := rng.randf_range(-1.0, 1.0)
		var v := (x - last * 0.5) * tick * exp(-130.0 * t)
		last = x
		for k: Array in tones:
			v += float(k[1]) * sin(TAU * float(k[0]) * t) * exp(-float(k[2]) * t)
		s[i] += v * hard * minf(1.0, t / ATTACK)

# Dull scraping noise from `from` to `to`, grainy, faded at both ends. `bright` 0..1 = how much hiss.
static func _rumble(s: PackedFloat32Array, rng: RandomNumberGenerator, from: float, to: float, hard: float, bright: float) -> void:
	var low := 0.0
	var grain := 1.0
	for i in range(int(from * RATE), mini(s.size(), int(to * RATE))):
		var t := float(i) / RATE
		low = lerpf(low, rng.randf_range(-1.0, 1.0), bright)
		if i % 200 == 0:
			grain = rng.randf_range(0.4, 1.0)
		s[i] += low * grain * hard * clampf(minf((t - from) / 0.08, (to - t) / 0.1), 0.0, 1.0) * 2.0

static func _wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var peak := 0.001
	for v in samples:
		peak = maxf(peak, absf(v))
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	var fade := int(0.05 * RATE)
	for i in samples.size():
		var end := minf(1.0, float(samples.size() - 1 - i) / fade)
		bytes.encode_s16(i * 2, int(samples[i] / peak * PEAK * end * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = bytes
	return w
