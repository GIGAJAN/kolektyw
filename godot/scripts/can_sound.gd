# One clatter of an empty tin (#756), made in code like stone_sound.gd: two or three quick contacts, each a tick of noise and a
# few thin ringing tones that die fast. Rendered once and kept; each hop plays it quieter and a bit higher. Silent in --headless.
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Acoustics := preload("res://scripts/acoustics.gd")

const RATE := 22050
const SECONDS := 0.22

static var _stream: AudioStreamWAV

static func stream() -> AudioStreamWAV:
	if _stream == null:
		_stream = _render()
	return _stream

static func play_at(tree: SceneTree, pos: Vector3, volume: float, pitch: float) -> AudioStreamPlayer3D:
	if not Sfx.available() or tree == null:
		return null
	var p := AudioStreamPlayer3D.new()
	p.bus = Acoustics.world_bus()
	p.stream = stream()
	p.volume_db = Sfx.db(volume)
	p.unit_size = float((GameData.load_data("throwing")["THROW"] as Dictionary)["unitSize"])
	p.pitch_scale = pitch + randf_range(-0.05, 0.05)
	p.finished.connect(p.queue_free)
	tree.root.add_child(p)
	p.global_position = pos
	Acoustics.muffle(p)
	p.play()
	return p

static func _render() -> AudioStreamWAV:
	var n := int(SECONDS * RATE)
	var rng := RandomNumberGenerator.new()
	rng.seed = 756
	var samples := PackedFloat32Array()
	samples.resize(n)
	for hit: Array in [[0.0, 1.0], [0.037, 0.55], [0.081, 0.35]]:   # [when, how hard]
		var start := int(float(hit[0]) * RATE)
		var last := 0.0
		for i in range(start, n):
			var t := float(i - start) / RATE
			var x := rng.randf_range(-1.0, 1.0)
			var v := (x - last) * exp(-160.0 * t) * 0.7
			last = x
			for k: Array in [[1180.0, 0.5, 38.0], [2710.0, 0.35, 52.0], [4330.0, 0.2, 70.0]]:
				v += float(k[1]) * sin(TAU * float(k[0]) * t) * exp(-float(k[2]) * t)
			samples[i] += v * float(hit[1])
	var peak := 0.001
	for v in samples:
		peak = maxf(peak, absf(v))
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	for i in n:
		bytes.encode_s16(i * 2, int(clampf(samples[i] / peak * 0.85, -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = bytes
	return w
