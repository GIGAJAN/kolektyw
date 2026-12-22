# What the pushed scrap cart sounds like (#851), made in code like can_sound.gd: a dry wheel squeak once per turn of the wheel,
# loose planks knocking (more with a load and on rough ground) and one iron clank for a wall, a step or a rail.
# Only the sound: what guards hear is scrap_cart.gd _rattle(). Silent in --headless (the counters still count, for the test).
# Numbers: data/cart.json SOUND.
extends Node3D

const GameData := preload("res://scripts/game_data.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Acoustics := preload("res://scripts/acoustics.gd")
const Art := preload("res://scripts/scrap_cart_art.gd")

const RATE := 22050

var squeaks := 0
var knocks := 0
var clank_count := 0
var _cfg: Dictionary
var _turn_m := 0.0
var _knock_m := 0.0

static var _streams: Dictionary = {}

func _ready() -> void:
	_cfg = GameData.load_data("cart")["SOUND"]

# The cart rolled `metres`.
func roll(metres: float, load_share: float, rough: float) -> void:
	_turn_m += metres
	_knock_m += metres
	if _turn_m >= TAU * Art.WHEEL_R:
		_turn_m -= TAU * Art.WHEEL_R
		squeaks += 1
		_play("squeak", float(_cfg["squeakVolume"]), 1.0 + randf_range(-0.04, 0.04))
	if _knock_m >= float(_cfg["knockEveryM"]):
		_knock_m = 0.0
		knocks += 1
		_play("knock", float(_cfg["knockVolume"]) * (0.3 + 0.7 * load_share) * rough, randf_range(0.8, 1.25))

func clank(load_share: float) -> void:
	clank_count += 1
	_play("clank", float(_cfg["clankVolume"]) * (0.6 + 0.4 * load_share), lerpf(1.15, 0.85, load_share))

func _play(kind: String, volume: float, pitch: float) -> void:
	if not Sfx.available() or not is_inside_tree():
		return
	var p := AudioStreamPlayer3D.new()
	p.bus = Acoustics.world_bus()
	p.stream = stream(kind)
	p.volume_db = Sfx.db(volume)
	p.unit_size = float(_cfg["unitSize"])
	p.pitch_scale = pitch
	p.finished.connect(p.queue_free)
	add_child(p)
	p.position = Vector3(0.0, Art.WHEEL_R, 0.0)
	if get_parent().get("pusher") == null:  # the cart you push is your own sound: never muffled
		Acoustics.muffle(p)
	p.play()

static func stream(kind: String) -> AudioStreamWAV:
	if not _streams.has(kind):
		_streams[kind] = _render(kind)
	return _streams[kind]

static func _render(kind: String) -> AudioStreamWAV:
	var seconds: float = {"squeak": 0.22, "knock": 0.12, "clank": 0.55}[kind]
	var n := int(seconds * RATE)
	var rng := RandomNumberGenerator.new()
	rng.seed = 851
	var samples := PackedFloat32Array()
	samples.resize(n)
	var phase := 0.0
	var low := 0.0
	for i in n:
		var t := float(i) / RATE
		var x := rng.randf_range(-1.0, 1.0)
		var v := 0.0
		match kind:
			"squeak":  # a dry axle: a thin tone that slides up and down with a stick-and-slip chatter
				var k := t / seconds
				phase += TAU * (1650.0 + 500.0 * sin(PI * k) + 60.0 * sin(TAU * 43.0 * t)) / RATE
				v = (sin(phase) + 0.4 * sin(2.0 * phase) + 0.08 * x) * pow(sin(PI * k), 2.0) * (0.7 + 0.3 * sin(TAU * 31.0 * t))
			"knock":  # a loose plank on angle iron
				low += (x - low) * 0.25
				v = low * exp(-70.0 * t) + sin(TAU * 190.0 * t) * exp(-45.0 * t) + 0.5 * sin(TAU * 430.0 * t) * exp(-65.0 * t)
			"clank":  # the whole iron frame rings
				v = x * exp(-90.0 * t) * 0.8
				for r: Array in [[310.0, 0.7, 9.0], [742.0, 0.5, 12.0], [1365.0, 0.35, 16.0], [2890.0, 0.2, 26.0]]:
					v += float(r[1]) * sin(TAU * float(r[0]) * t) * exp(-float(r[2]) * t)
		samples[i] = v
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
