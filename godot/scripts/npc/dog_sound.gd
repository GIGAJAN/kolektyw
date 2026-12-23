# The dog's voice (#542), made in code (no .wav files) like stone_sound.gd: the JS recipes bark() and whine() of
# src/raid/sounds/raidSounds.js rendered once into an AudioStreamWAV and kept. A bark is a rough buzz (a falling saw plus a
# little noise) pushed through two resonances (700 and 1500 Hz) with a sharp attack: a big, hoarse "wuf". The whine is a thin sine
# that rises and wobbles. The growl of a bite (#770) is a low buzz shaken fast; the yelp is the whine, pitched up.
# Nothing plays in --headless (see sfx.gd); the streams can still be built there, the test checks them.
extends RefCounted

const Sfx := preload("res://scripts/sfx.gd")
const Acoustics := preload("res://scripts/acoustics.gd")

const RATE := 22050
const BARK_PITCHES := [380.0, 420.0, 460.0]   # three barks that differ a little, so nothing sounds copy-pasted (JS: 380..460)

static var _cache: Dictionary = {}

## One of the barks (index 0..2, anything else picks one at random).
static func bark(variant := -1) -> AudioStreamWAV:
	if variant < 0 or variant >= BARK_PITCHES.size():
		variant = randi() % BARK_PITCHES.size()
	var key := "bark%d" % variant
	if not _cache.has(key):
		_cache[key] = _render_bark(float(BARK_PITCHES[variant]), 4100 + variant)
	return _cache[key]

static func whine() -> AudioStreamWAV:
	if not _cache.has("whine"):
		_cache["whine"] = _render_whine()
	return _cache["whine"]

static func growl() -> AudioStreamWAV:
	if not _cache.has("growl"):
		_cache["growl"] = _render_growl()
	return _cache["growl"]

## Plays `sound` ("bark" | "whine" | "growl" | "yelp") from the node `at` (it follows him). Returns the player or null (headless, not in the tree).
static func play_on(at: Node3D, sound: String, volume: float, unit_size := 5.0) -> AudioStreamPlayer3D:
	if not Sfx.available() or at == null or not at.is_inside_tree():
		return null
	var p := AudioStreamPlayer3D.new()
	p.bus = Acoustics.world_bus()
	p.stream = whine() if sound == "whine" or sound == "yelp" else (growl() if sound == "growl" else bark())
	p.volume_db = Sfx.db(volume)
	p.unit_size = unit_size
	p.pitch_scale = (1.8 if sound == "yelp" else 1.0) + randf_range(-0.08, 0.08)
	p.finished.connect(p.queue_free)
	at.add_child(p)
	Acoustics.muffle(p)
	p.play()
	return p

# A resonance that rings at `hz` (state-variable filter, JS resonator()): small `damp` = narrow and whistly, big = soft.
class Resonator:
	var low := 0.0
	var band := 0.0
	func step(x: float, hz: float, damp: float) -> float:
		var f := 2.0 * sin(PI * minf(hz, 4500.0) / float(RATE))
		low += f * band
		var high := x - low - damp * band
		band += f * high
		return band * damp

static func _render_bark(pitch: float, seed_value: int) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var n := int(0.4 * RATE)
	var f1 := Resonator.new()
	var f2 := Resonator.new()
	var phase := 0.0
	var samples := PackedFloat32Array()
	samples.resize(n)
	for i in n:
		var d := float(i) / RATE
		phase = fposmod(phase + pitch * (1.25 - d * 2.2) / RATE, 1.0)   # the pitch falls through the bark
		var src := (phase * 2.0 - 1.0) * 0.8 + rng.randf_range(-1.0, 1.0) * 0.35
		var a := d / 0.006 if d < 0.006 else exp(-(d - 0.006) / 0.09)
		samples[i] = tanh((f1.step(src, 700.0, 0.3) + 0.8 * f2.step(src, 1500.0, 0.35)) * a * 4.5)
	return _to_wav(samples, 0.85)

static func _render_whine() -> AudioStreamWAV:
	var n := int(0.9 * RATE)
	var phase := 0.0
	var samples := PackedFloat32Array()
	samples.resize(n)
	for i in n:
		var t := float(i) / RATE
		var f := 620.0 + 450.0 * sin(PI * t / 0.9) + 25.0 * sin(TAU * 7.0 * t)
		phase += f / RATE
		samples[i] = sin(TAU * phase) * pow(sin(PI * t / 0.9), 0.8) * 0.4
	return _to_wav(samples, 0.5)

static func _render_growl() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 770
	var n := int(0.7 * RATE)
	var f1 := Resonator.new()
	var f2 := Resonator.new()
	var phase := 0.0
	var samples := PackedFloat32Array()
	samples.resize(n)
	for i in n:
		var t := float(i) / RATE
		phase = fposmod(phase + (95.0 + 25.0 * sin(TAU * 3.0 * t)) / RATE, 1.0)
		var src := (phase * 2.0 - 1.0) * 0.8 + rng.randf_range(-1.0, 1.0) * 0.5
		var a := minf(1.0, t / 0.03) * minf(1.0, (0.7 - t) / 0.2) * (0.65 + 0.35 * sin(TAU * 27.0 * t))   # the rattle in the throat
		samples[i] = tanh((f1.step(src, 320.0, 0.45) + 0.6 * f2.step(src, 950.0, 0.5)) * a * 4.0)
	return _to_wav(samples, 0.8)

static func _to_wav(samples: PackedFloat32Array, level: float) -> AudioStreamWAV:
	var peak := 0.001
	for s in samples:
		peak = maxf(peak, absf(s))
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i] / peak * level, -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = bytes
	return w
