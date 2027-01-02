# The accent of the bogie hall (#1277): now and then the one lamp over the wheel lathe dips a few times, and under it something ticks,
# as a machine does while it cools. Only for eyes and ears: no noise for the guards, and the light never goes out, so what a guard
# sees by it hardly changes. Numbers: data/depot6/bogie_inside.json "lamp" (flicker, tick).
class_name Depot6BogieLamp
extends Node3D

const Sfx := preload("res://scripts/sfx.gd")
const Acoustics := preload("res://scripts/acoustics.gd")
const RATE := 11025

var light: Light3D  # made by the zone when it is finished, so found on the first frame
var ticks := 0
var _full := 0.0
var _flicker: Dictionary
var _tick: Dictionary
var _player: AudioStreamPlayer3D
var _wait := 0.0
var _dips := 0  # half-steps left of the present stutter
var _snap := 0.0
var _next_tick := 0.0
var _rng := RandomNumberGenerator.new()

func setup(lamp: Dictionary) -> void:
	name = "BogieLamp"
	_flicker = lamp["flicker"]
	_tick = lamp["tick"]
	_rng.seed = 1277
	_wait = _rnd(_flicker["every"])
	_player = AudioStreamPlayer3D.new()
	_player.position = Vector3(_tick["at"][0], _tick["at"][1], _tick["at"][2])
	_player.max_distance = float(_tick["max"])
	_player.unit_size = float(_tick["unit"])
	_player.volume_db = Sfx.db(float(_tick["volume"]))
	_player.bus = Acoustics.world_bus()
	_player.stream = _click()
	add_child(_player)

func _process(delta: float) -> void:
	_next_tick -= delta
	if _next_tick <= 0.0:
		_next_tick = _rnd(_tick["every"])
		ticks += 1
		if Sfx.available():
			_player.pitch_scale = _rng.randf_range(0.85, 1.15)
			Acoustics.muffle(_player)
			_player.play()
	if light == null:
		for l: Node in get_parent().find_children("*", "SpotLight3D", true, false):
			if l.has_meta("bogie_lamp"):
				light = l
				_full = light.light_energy
		return
	if _dips > 0:
		_snap -= delta
		if _snap <= 0.0:
			_dips -= 1
			_snap = _rng.randf_range(0.04, 0.13)
			light.light_energy = _full * (float(_flicker["low"]) if _dips % 2 == 1 else 1.0)
		return
	_wait -= delta
	if _wait <= 0.0:
		_wait = _rnd(_flicker["every"])
		_dips = 2 * _rng.randi_range(int(_flicker["dips"][0]), int(_flicker["dips"][1]))
		_snap = 0.0

func _rnd(range_pair: Array) -> float:
	return _rng.randf_range(float(range_pair[0]), float(range_pair[1]))

# A small dry tick of cooling iron: a short ring that dies at once.
static func _click() -> AudioStreamWAV:
	var data := PackedByteArray()
	var n := int(RATE * 0.06)
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in n:
		var t := float(i) / RATE
		var v := (sin(TAU * 2300.0 * t) * 0.6 + rng.randf_range(-0.4, 0.4)) * exp(-t * 130.0)
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 26000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = data
	return w
