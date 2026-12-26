# What the depot sounds like as it wakes (#1131): level 2 a dog barking far off, level 3 somebody beating a hanging piece of
# rail with a hammer, five slow strokes, answered by three from another side. Far (30-50 m) toward the edge of the works, but clear of the night noise,
# through the same echo and walls as every world sound, so nobody takes it for a man beside him. Only sound: no guard hears
# these (no hear_point). Played on every player's own machine by Depot6Alertness. Numbers: data/depot6/alertness.json "sounds".
# The bark is the guard dog's (dog_sound.gd); the rail is made here in code, as stone_sound.gd makes its knocks.
class_name Depot6AlertSound
extends Node

const Sfx := preload("res://scripts/sfx.gd")
const Acoustics := preload("res://scripts/acoustics.gd")
const DogSound := preload("res://scripts/npc/dog_sound.gd")

const RATE := 22050
# A length of rail hung on a wire: low, dull partials that do not agree with each other, the upper ones gone first.
# [Hz, strength, fade rate per second]
const RAIL_TONES := [[214.0, 1.0, 2.2], [347.0, 0.55, 3.0], [583.0, 0.3, 5.0], [911.0, 0.12, 9.0]]

static var _rail: AudioStreamWAV

var cfg: Dictionary          # alertness.json "sounds"
var queue: Array = []        # still to sound: {in, what, pos, pitch}
var rng := RandomNumberGenerator.new()

static func create(cfg_: Dictionary) -> Depot6AlertSound:
	var s := Depot6AlertSound.new()
	s.name = "AlertSound"
	s.cfg = cfg_
	s.rng.randomize()
	return s

## The sign of `level` (2 or 3) for a listener standing at `at`.
func play(level: int, at: Vector3) -> void:
	queue.clear()
	if level == 2:
		var c: Dictionary = cfg["bark"]
		var from := _place(at, Vector3.ZERO)
		var t := 0.0
		for i in rng.randi_range(int(c["count"][0]), int(c["count"][1])):
			queue.append({"in": t, "what": "bark", "pos": from, "pitch": float(c["pitch"]) + rng.randf_range(-0.04, 0.04)})
			t += rng.randf_range(float(c["gap"][0]), float(c["gap"][1]))
	elif level == 3:
		var c: Dictionary = cfg["rail"]
		var from := _place(at, Vector3.ZERO)
		var other := _place(at, from - at)
		var t := 0.0
		for i in int(c["strokes"]):
			queue.append({"in": t, "what": "rail", "pos": from, "pitch": 1.0 + rng.randf_range(-0.015, 0.015)})
			t += float(c["gap"])
		t += float(c["answerAfter"]) - float(c["gap"])
		for i in int(c["answerStrokes"]):
			queue.append({"in": t, "what": "rail", "pos": other, "pitch": float(c["answerPitch"]) + rng.randf_range(-0.015, 0.015)})
			t += float(c["gap"])

func _process(dt: float) -> void:
	tick(dt)

func tick(dt: float) -> void:
	var due: Array = []
	for q: Dictionary in queue:
		q["in"] = float(q["in"]) - dt
		if float(q["in"]) <= 0.0:
			due.append(q)
	for q: Dictionary in due:
		queue.erase(q)
		_sound(q)

# A spot toward a point of the works' edge, minM..maxM from the listener; `not_toward` (zero = any) = on another side.
func _place(at: Vector3, not_toward: Vector3) -> Vector3:
	var ways: Array = []
	for e: Array in cfg["edges"]:
		var d := Vector2(float(e[0]) - at.x, float(e[1]) - at.z)
		if d.length() > 1.0 and (not_toward == Vector3.ZERO or d.normalized().dot(Vector2(not_toward.x, not_toward.z).normalized()) < 0.0):
			ways.append(d)
	var way: Vector2 = ways[rng.randi_range(0, ways.size() - 1)] if not ways.is_empty() \
			else -Vector2(not_toward.x, not_toward.z) * 1.0
	if way.length() < 1.0:
		way = Vector2(1.0, 0.0)
	var far := way.normalized() * clampf(way.length(), float(cfg["minM"]), float(cfg["maxM"]))
	return Vector3(at.x + far.x, float(cfg["height"]), at.z + far.y)

func _sound(q: Dictionary) -> void:
	if not Sfx.available() or not is_inside_tree():
		return
	var c: Dictionary = cfg[q["what"]]
	var p := AudioStreamPlayer3D.new()
	p.bus = Acoustics.world_bus()
	p.stream = DogSound.bark() if q["what"] == "bark" else rail()
	p.volume_db = Sfx.db(float(c["volume"]))
	p.unit_size = float(c["unitSize"])
	p.pitch_scale = float(q["pitch"])
	p.finished.connect(p.queue_free)
	add_child(p)
	p.global_position = q["pos"]
	Acoustics.muffle(p)
	# It comes over the roofs: never as dead as a sound two walls away next door.
	if p.bus == &"Wall2":
		p.bus = &"Wall1"
	p.play()

static func rail() -> AudioStreamWAV:
	if _rail == null:
		_rail = _render_rail()
	return _rail

static func _render_rail() -> AudioStreamWAV:
	var rng_ := RandomNumberGenerator.new()
	rng_.seed = 1131
	var n := int(1.9 * RATE)
	var samples := PackedFloat32Array()
	samples.resize(n)
	var lp := 0.0
	var peak := 0.001
	for i in n:
		var t := float(i) / RATE
		lp = lerpf(lp, rng_.randf_range(-1.0, 1.0), 0.12)
		var s := lp * 0.5 * exp(-45.0 * t)   # the hammer itself, dull
		for tone: Array in RAIL_TONES:
			s += float(tone[1]) * sin(TAU * float(tone[0]) * t) * exp(-float(tone[2]) * t)
		s *= minf(1.0, t / 0.012) * minf(1.0, (1.9 - t) / 0.2)   # soft in, no click out
		samples[i] = s
		peak = maxf(peak, absf(s))
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	for i in n:
		bytes.encode_s16(i * 2, int(clampf(samples[i] / peak * 0.8, -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = bytes
	return w
