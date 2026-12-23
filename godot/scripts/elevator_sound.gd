# The sounds of the elevator growing (#990), made in code like stone_sound.gd: "clank" (a heavy steel part set down), "clink"
# (a small one, quieter) and "bell" (a length of steel struck once when the stage stands: dull, no fanfare). Silent in --headless.
extends RefCounted

const Sfx := preload("res://scripts/sfx.gd")
const Acoustics := preload("res://scripts/acoustics.gd")

const RATE := 22050
const KINDS := ["clank", "clink", "bell"]

static var _cache: Dictionary = {}

static func stream(kind: String) -> AudioStreamWAV:
	if not _cache.has(kind):
		_cache[kind] = _render(kind)
	return _cache[kind]

# cfg = data/plots/elevator.json grow.sounds: a gain per kind, unitSize, the pitch jitter.
static func play_at(tree: SceneTree, kind: String, pos: Vector3, cfg: Dictionary) -> AudioStreamPlayer3D:
	if not Sfx.available() or tree == null:
		return null
	var p := AudioStreamPlayer3D.new()
	p.bus = Acoustics.world_bus()
	p.stream = stream(kind)
	p.volume_db = Sfx.db(float(cfg[kind]))
	p.unit_size = float(cfg["unitSize"])
	var jitter := 0.0 if kind == "bell" else float(cfg["pitchJitter"])
	p.pitch_scale = 1.0 + randf_range(-jitter, jitter)
	p.finished.connect(p.queue_free)
	tree.root.add_child(p)
	p.global_position = pos
	Acoustics.muffle(p)
	p.play()
	return p

# tones: [frequency Hz, strength, fade per second]; noise: [strength, fade per second, smoothing 0..1].
static func _recipe(kind: String) -> Dictionary:
	match kind:
		"clank":
			return {"seconds": 0.6, "tones": [[140.0, 1.0, 14.0], [392.0, 0.7, 9.0], [961.0, 0.45, 12.0], [1730.0, 0.25, 18.0]], "noise": [0.9, 60.0, 0.5]}
		"clink":
			return {"seconds": 0.3, "tones": [[870.0, 0.8, 22.0], [1960.0, 0.5, 30.0], [3110.0, 0.25, 40.0]], "noise": [0.5, 130.0, 0.9]}
		_:  # bell: close partials beat against each other, the high ones die first
			return {"seconds": 2.6, "tones": [[196.0, 1.0, 1.6], [199.5, 0.7, 1.8], [431.0, 0.6, 2.4], [702.0, 0.35, 3.6], [1140.0, 0.15, 6.0]], "noise": [0.35, 45.0, 0.3]}

static func _render(kind: String) -> AudioStreamWAV:
	var rc := _recipe(kind)
	var n := int(float(rc["seconds"]) * RATE)
	var rng := RandomNumberGenerator.new()
	rng.seed = 990 + kind.length()  # the same sound every run
	var nz: Array = rc["noise"]
	var samples := PackedFloat32Array()
	samples.resize(n)
	var lp := 0.0
	var peak := 0.001
	for i in n:
		var t := float(i) / RATE
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), float(nz[2]))
		var s := lp * float(nz[0]) * exp(-float(nz[1]) * t)
		for tone in rc["tones"]:
			s += float(tone[1]) * sin(TAU * float(tone[0]) * t) * exp(-float(tone[2]) * t)
		s *= minf(1.0, t / 0.002) * minf(1.0, float(n - i) / (0.02 * RATE))  # no click at either end
		samples[i] = s
		peak = maxf(peak, absf(s))
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	for i in n:
		bytes.encode_s16(i * 2, int(clampf(samples[i] / peak * 0.85, -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = bytes
	return w
