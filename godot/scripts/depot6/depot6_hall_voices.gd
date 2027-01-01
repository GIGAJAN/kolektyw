# Voices in the empty halls (#1136): some raids a few men are heard talking low, deep in the wagon hall or the loco hall, and
# nobody is there. Never explained: no text, no reward, no penalty, and no noise for the guards or the noise bar. It keeps out
# of the way of stealth: silent while a guard is after somebody or stands near, and gone for good when you come to look.
# Each machine rolls on its own (not worldSeed, no network): one friend may hear it and another not.
# Numbers: data/depot6/hall_voices.json. The sound: depot6_hall_voices_sound.gd. Test: test/hall_voices_test.gd.
extends Node3D

const GameData := preload("res://scripts/game_data.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Acoustics := preload("res://scripts/acoustics.gd")
const Sound := preload("res://scripts/depot6/depot6_hall_voices_sound.gd")

var plan: Variant = null  # {} = not this raid, else {hall, spot, start, length, seed}; a test sets it before adding the node
var state := "off"  # off | waiting | talking | fading | done
var age := 0.0  # seconds of this raid
var player: AudioStreamPlayer3D
var stream: AudioStreamWAV
var talked := 0.0  # seconds of this conversation so far
var _cfg: Dictionary
var _level := 1.0
var _fade := 1.0
var _task := -1
var _job := {}  # shared with the render thread: cancel in, stream out

# A new node each raid, so nothing has to be reset between raids.
static func roll(cfg: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	if rng.randf() >= float(cfg["chance"]):
		return {}
	var halls: Array = (cfg["halls"] as Dictionary).keys()
	var hall := String(halls[rng.randi() % halls.size()])
	var spots: Array = cfg["halls"][hall]["spots"]
	var at: Array = spots[rng.randi() % spots.size()]
	return {"hall": hall, "spot": Vector3(at[0], at[1], at[2]),
			"start": rng.randf_range(cfg["startS"][0], cfg["startS"][1]),
			"length": rng.randf_range(cfg["lengthS"][0], cfg["lengthS"][1]), "seed": rng.randi()}

func _ready() -> void:
	name = "HallVoices"
	_cfg = GameData.load_data("depot6/hall_voices")
	if plan == null:
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		plan = roll(_cfg, rng)
	if (plan as Dictionary).is_empty():
		set_process(false)
		return
	state = "waiting"
	player = AudioStreamPlayer3D.new()
	player.name = "Voices"
	player.position = plan["spot"]
	player.max_distance = float(_cfg["max"])
	player.unit_size = float(_cfg["unit"])
	player.volume_db = Sfx.db(float(_cfg["volume"]))
	player.bus = Acoustics.world_bus()
	add_child(player)
	_job = {"cancel": false, "stream": null}
	# a minute of sound takes a second or two to make: on a worker thread, so the raid does not stall
	_task = WorkerThreadPool.add_task(Sound.render_job.bind(_job, int(plan["seed"]), float(plan["length"])), false, "hall voices")

func _process(delta: float) -> void:
	step(delta)

func step(delta: float) -> void:
	age += delta
	_collect(false)
	match state:
		"waiting":
			if stream != null and age >= float(plan["start"]) and _may_start():
				_start()
		"talking":
			talked += delta
			var ear := _ear()
			if ear.is_finite() and ear.distance_to(_spot()) < float(_cfg["breakM"]):
				_break_off(float(_cfg["breakFadeS"]))
			elif _guard_in_the_way():
				_break_off(float(_cfg["guardFadeS"]))
			elif talked >= float(plan["length"]):
				_finish()
		"fading":
			_level = move_toward(_level, 0.0, delta / _fade)
			player.volume_db = Sfx.db(float(_cfg["volume"]) * _level)
			if _level == 0.0:
				_finish()

func _collect(wait: bool) -> void:
	if _task >= 0 and (wait or WorkerThreadPool.is_task_completed(_task)):
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		stream = _job["stream"]

# My own player only; INF when there is none.
func _ear() -> Vector3:
	var p := get_tree().get_first_node_in_group("player") as Node3D
	return p.global_position if p != null else Vector3.INF

func _spot() -> Vector3:
	return to_global(plan["spot"])

func _may_start() -> bool:
	var ear := _ear()
	if not ear.is_finite() or ear.distance_to(_spot()) <= float(_cfg["startFarM"]):
		return false
	var r: Array = _cfg["halls"][plan["hall"]]["rect"]  # x0, x1, z0, z1
	var at := to_local(ear)
	var out := Vector2(maxf(0.0, maxf(r[0] - at.x, at.x - r[1])), maxf(0.0, maxf(r[2] - at.z, at.z - r[3])))
	return out.length() <= float(_cfg["hallNearM"]) and not _guard_in_the_way()

# Any guard who is after somebody, or one close to the spot (the railway worker counts the same, once he is in a raid).
# A guest has no brains: his copies carry the host's state (net_guards.gd).
func _guard_in_the_way() -> bool:
	var spot := _spot()
	var near := float(_cfg["guardNearM"])
	for g: Node in get_tree().get_nodes_in_group("guard"):
		var brain := g.get_node_or_null("Brain")
		var doing := String(brain.get("state")) if brain != null else String(g.get_meta("brain_state", "patrol"))
		if not (_cfg["calmStates"] as Array).has(doing) or (g as Node3D).global_position.distance_to(spot) < near:
			return true
	for w: Node in get_tree().get_nodes_in_group("railway_worker"):
		if (w as Node3D).global_position.distance_to(spot) < near:
			return true
	return false

func _start() -> void:
	state = "talking"
	player.stream = stream
	if Sfx.available():
		Acoustics.muffle(player, true)
		player.play()

func _break_off(seconds: float) -> void:
	state = "fading"
	_fade = seconds

# Once a raid: nothing starts again after this.
func _finish() -> void:
	state = "done"
	_release()
	set_process(false)

func _release() -> void:
	if player != null:
		player.stop()
		player.stream = null
	stream = null

func _exit_tree() -> void:
	if not _job.is_empty():
		_job["cancel"] = true  # leaving mid-render must not stall the way home
	_collect(true)
	_release()
	_job = {}
