# The smash of a bottle (#755), made in code like stone_sound.gd: a hard crack of noise, then shards tinkling (short high pings,
# each starting a little later and quieter). Rendered once and kept. Silent in --headless.
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Acoustics := preload("res://scripts/acoustics.gd")

const RATE := 22050
const SECONDS := 0.75

static var _stream: AudioStreamWAV

static func stream() -> AudioStreamWAV:
	if _stream == null:
		_stream = _render()
	return _stream

static func play_at(tree: SceneTree, pos: Vector3, volume: float) -> AudioStreamPlayer3D:
	if not Sfx.available() or tree == null:
		return null
	var p := AudioStreamPlayer3D.new()
	p.bus = Acoustics.world_bus()
	p.stream = stream()
	p.volume_db = Sfx.db(volume)
	p.unit_size = float((GameData.load_data("throwing")["THROW"] as Dictionary)["unitSize"])
	p.pitch_scale = 1.0 + randf_range(-0.08, 0.08)
	p.finished.connect(p.queue_free)
	tree.root.add_child(p)
	p.global_position = pos
	Acoustics.muffle(p)
	p.play()
	return p

static func _render() -> AudioStreamWAV:
	var n := int(SECONDS * RATE)
	var rng := RandomNumberGenerator.new()
	rng.seed = 755
	var samples := PackedFloat32Array()
	samples.resize(n)
	var last := 0.0
	for i in n:
		var t := float(i) / RATE
		var x := rng.randf_range(-1.0, 1.0)
		samples[i] = (x - last) * exp(-22.0 * t) * 0.9   # differenced noise: thin and bright, not a thud
		last = x
	for k in 16:   # the shards
		var start := int((0.015 + 0.42 * pow(rng.randf(), 1.6)) * RATE)
		var hz := rng.randf_range(2200.0, 7800.0)
		var amp := rng.randf_range(0.2, 0.55) * (1.0 - float(start) / n)
		var fade := rng.randf_range(30.0, 75.0)
		for i in range(start, n):
			var t := float(i - start) / RATE
			samples[i] += amp * sin(TAU * hz * t) * exp(-fade * t)
	var peak := 0.001
	for v in samples:
		peak = maxf(peak, absf(v))
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	for i in n:
		bytes.encode_s16(i * 2, int(clampf(samples[i] / peak * 0.9, -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = bytes
	return w
