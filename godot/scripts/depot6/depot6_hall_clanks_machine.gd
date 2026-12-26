# Now and then a machine runs in the empty workshops (#1137): one of the lathes or presses that really stand there. Get close
# and its motor is cut; when you arrive it is cold and still. At most once a raid, in about one raid of three. Like the falling
# metal it is only sound, and never while a guard hunts. A child of depot6_hall_clanks.gd, which calls step().
# Numbers: data/depot6/hall_clanks.json "machine".
extends Node3D

const GameData := preload("res://scripts/game_data.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Acoustics := preload("res://scripts/acoustics.gd")
const Machine := preload("res://scripts/depot6/depot6_hall_clanks_sound.gd")
const Halls := preload("res://scripts/depot6/depot6_halls.gd")
const SLOWEST := 0.3  # pitch of a motor just starting or nearly stopped

var cfg: Dictionary      # the "machine" part
var spots := {}          # kind -> [Vector3]: the real machines of that kind
var state := "none"      # none (not this raid) | waiting | running | stopping | done
var kind := ""
var at := Vector3.ZERO
var time := 0.0          # s into the raid
var start_after := 0.0
var run_left := 0.0
var speed := 0.0         # 0 = still, 1 = full
var down := 1.0          # s the run-down takes
var after := 0.0         # s the falling metal still keeps quiet
var volume := 0.0       # gain of this sort
var motor: AudioStreamPlayer3D
var _clear := 15.0     # m no guard may be from it

# `skipped`: the props the hall builder found no room for, as "kind at x,z: why".
func setup(all: Dictionary, rng: RandomNumberGenerator, skipped: Dictionary) -> void:
	name = "Machine"
	cfg = all["machine"]
	_clear = float(all["guardClear"])
	var halls: Dictionary = GameData.load_data("depot6/interiors")["halls"]
	for id: String in cfg["kinds"]:
		var def: Dictionary = cfg["kinds"][id]
		var found: Array[Vector3] = []
		for p0: Dictionary in halls[def["hall"]]["props"]:
			for p: Dictionary in Halls.expand(p0):
				var label := "%s at %.1f,%.1f:" % [p["k"], p["x"], p["z"]] if p.has("x") else ""
				if p["k"] == def["k"] and not (skipped.get(def["hall"], []) as Array).any(func(s: String) -> bool: return s.begins_with(label)):
					found.append(Vector3(p["x"], def["y"], p["z"]))
		spots[id] = found
	motor = AudioStreamPlayer3D.new()
	motor.unit_size = float(all["unit"])
	motor.max_distance = float(all["max"])
	motor.volume_db = Sfx.db(0.0)
	add_child(motor)
	process_physics_priority = 1002  # after the muffle has put the loop on a bus (1000), see _physics_process
	roll(rng)

# This raid's one roll: whether a machine runs at all, which sort and from when.
func roll(rng: RandomNumberGenerator) -> void:
	state = "none"
	if rng.randf() >= float(cfg["chance"]):
		return
	state = "waiting"
	kind = (cfg["kinds"] as Dictionary).keys()[rng.randi() % (cfg["kinds"] as Dictionary).size()]
	volume = float(cfg["kinds"][kind]["volume"])
	start_after = rng.randf_range(cfg["start"][0], cfg["start"][1])
	run_left = rng.randf_range(cfg["run"][0], cfg["run"][1])
	motor.stream = Machine.stream(kind)  # loaded now, not in the middle of play

# True while the falling metal must stay quiet.
func busy() -> bool:
	return state == "running" or state == "stopping" or after > 0.0

# `calm` > 0 = a guard hunted lately; `quiet` = s since the last thing fell.
func step(dt: float, feet: Vector3, watch: Array, calm: float, quiet: float, rng: RandomNumberGenerator) -> void:
	time += dt
	if state != "running" and state != "stopping":
		after = maxf(0.0, after - dt)
	var guarded := func(p: Vector3) -> bool:
		return calm > 0.0 or watch.any(func(w: Dictionary) -> bool: return (w["pos"] as Vector3).distance_to(p) < _clear)
	if state == "waiting":
		if time > float(cfg["start"][1]):
			state = "done"  # you never came near enough in time
		elif time >= start_after and quiet >= float(cfg["dropGap"]):
			var fits: Array = (spots[kind] as Array).filter(func(p: Vector3) -> bool:
				var d := feet.distance_to(p)
				return d >= float(cfg["near"][0]) and d <= float(cfg["near"][1]) and not guarded.call(p))
			if not fits.is_empty():
				_start(fits[rng.randi() % fits.size()])
	elif state == "running" or state == "stopping":
		run_left -= dt
		if guarded.call(at):
			_stop(float(cfg["blockedDown"]))
		elif state == "running" and (feet.distance_to(at) <= float(cfg["cut"]) or run_left <= 0.0):
			_stop(float(cfg["runDown"]))

func _start(where: Vector3) -> void:
	at = where
	global_position = at
	state = "running"
	speed = 0.0
	after = float(cfg["dropGap"])
	motor.stream = Machine.stream(kind)
	_sound()
	motor.bus = Acoustics.world_bus()
	if Sfx.available():
		Acoustics.muffle(motor, true)
	motor.bus = Machine.dry(motor.bus)
	if Sfx.available():
		motor.play(randf() * motor.stream.get_length())  # never the same beginning twice

func _stop(seconds: float) -> void:
	if state == "stopping" and down <= seconds:
		return
	state = "stopping"
	down = seconds

# The muffle rechecks a loop and puts it back on a bus that rings with the room: take it off again in the same tick.
func _physics_process(_delta: float) -> void:
	if state == "running" or state == "stopping":
		motor.bus = Machine.dry(motor.bus)

# Spins up or runs down: pitch and volume of the motor follow its speed.
func ramp(dt: float) -> void:
	if state == "running":
		speed = minf(1.0, speed + dt / float(cfg["spinUp"]))
	elif state == "stopping":
		speed = maxf(0.0, speed - dt / down)
		if speed <= 0.0:
			state = "done"
			motor.stop()
	else:
		return
	_sound()

static func pitch_at(speed_: float) -> float:
	return lerpf(SLOWEST, 1.0, speed_)

static func gain_at(speed_: float) -> float:
	return speed_ * speed_ * (3.0 - 2.0 * speed_)  # soft in and out

func _sound() -> void:
	motor.pitch_scale = pitch_at(speed)
	motor.volume_db = Sfx.db(volume * gain_at(speed))

func _process(delta: float) -> void:
	ramp(delta)

func _exit_tree() -> void:
	motor.stop()
	motor.stream = null
